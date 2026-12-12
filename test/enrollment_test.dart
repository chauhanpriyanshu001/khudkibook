import 'package:flutter_test/flutter_test.dart';
import 'package:khudkibook/utils/enrollment.dart';

void main() {
  final now = DateTime(2026, 11, 15);

  group('EnrollmentNumber', () {
    test('normalizes dashes and spaces', () {
      expect(EnrollmentNumber.normalize('21-663-03-16-001'), '216630316001');
      expect(EnrollmentNumber.normalize('21663 0316001'), '216630316001');
    });

    test('parses diploma enrollment', () {
      final enrollment = EnrollmentNumber.parse('216630316001');
      expect(enrollment.admissionYear, 2021);
      expect(enrollment.instituteCode, '663');
      expect(enrollment.typeCode, '03');
      expect(enrollment.branchCode, '16');
      expect(enrollment.serial, '001');
      expect(enrollment.formatted, '21-663-03-16-001');
      expect(enrollment.programType, ProgramTypes.diploma);
    });

    test('parses master enrollment', () {
      final enrollment = EnrollmentNumber.parse('200190739005');
      expect(enrollment.admissionYear, 2020);
      expect(enrollment.instituteCode, '019');
      expect(enrollment.typeCode, '07');
      expect(enrollment.branchCode, '39');
      expect(enrollment.programType, ProgramTypes.master);
    });

    test('parses degree and D2D enrollments', () {
      expect(
        EnrollmentNumber.parse('180190119119').programType,
        ProgramTypes.degree,
      );
      final d2d = EnrollmentNumber.parse('221433142036');
      expect(d2d.programType, ProgramTypes.d2d);
      expect(d2d.formatted, '22-143-31-42-036');
    });

    test('rejects invalid lengths', () {
      expect(
        () => EnrollmentNumber.parse('21663031600'),
        throwsFormatException,
      );
      expect(EnrollmentNumber.tryParse('abc'), isNull);
      expect(EnrollmentNumber.isValid('21-663-03-16-001'), isTrue);
    });

    test('unknown type is not guessed', () {
      final enrollment = EnrollmentNumber.parse('219969991234');
      expect(enrollment.typeCode, '99');
      expect(enrollment.hasKnownType, isFalse);
      expect(enrollment.programType, isNull);
    });
  });

  group('ProgramType', () {
    test('lookup by code', () {
      expect(ProgramTypes.byCode('01'), ProgramTypes.degree);
      expect(ProgramTypes.byCode('31'), ProgramTypes.d2d);
      expect(ProgramTypes.byCode('03'), ProgramTypes.diploma);
      expect(ProgramTypes.byCode('07'), ProgramTypes.master);
      expect(ProgramTypes.byCode('99'), isNull);
    });

    test('D2D starts at semester 3', () {
      expect(ProgramTypes.d2d.startSemester, 3);
      expect(ProgramTypes.d2d.semesterOptions.first, 3);
      expect(ProgramTypes.d2d.semesterOptions.last, 8);
    });

    test('maps catalog keys to app course ids', () {
      expect(courseIdForProgramType(ProgramTypes.degree), 'be');
      expect(courseIdForProgramType(ProgramTypes.d2d), 'be');
      expect(courseIdForProgramType(ProgramTypes.diploma), 'diploma');
      expect(courseIdForProgramType(ProgramTypes.master), 'me');
    });
  });

  group('semester estimate', () {
    SemesterEstimate estimate(String code, int year) =>
        estimateSemester(ProgramTypes.byCode(code)!, year, now: now);

    test('regular degree: July 2024 batch is in semester 5', () {
      final result = estimate('01', 2024);
      expect(result.semester, 5);
      expect(result.completed, isFalse);
      expect(result.label, 'Semester 5');
    });

    test('D2D starts at semester 3 and is in semester 7', () {
      expect(estimate('31', 2024).semester, 7);
    });

    test('diploma 2021 batch is completed', () {
      final result = estimate('03', 2021);
      expect(result.semester, 6);
      expect(result.completed, isTrue);
      expect(result.label, 'Completed');
    });

    test('diploma 2025 batch is in semester 3', () {
      expect(estimate('03', 2025).semester, 3);
    });

    test('master 2025 batch is in semester 3', () {
      expect(estimate('07', 2025).semester, 3);
    });

    test('January is one term behind July', () {
      final january = estimateSemester(
        ProgramTypes.degree,
        2024,
        now: DateTime(2026, 1, 10),
      );
      expect(january.semester, 4);
    });

    test('future admission clamps to starting semester', () {
      final future =
          estimateSemester(ProgramTypes.degree, 2028, now: now);
      expect(future.semester, 1);
      expect(future.completed, isFalse);
    });

    test('estimate from enrollment uses decoded type', () {
      expect(
        estimateFromEnrollment(
          EnrollmentNumber.parse('216630316001'),
          now: now,
        )?.completed,
        isTrue,
      );
      expect(
        estimateFromEnrollment(
          EnrollmentNumber.parse('219969991234'),
          now: now,
        ),
        isNull,
      );
    });
  });

  group('GtuCatalog', () {
    test('bundles all three program tables', () {
      for (final type in ProgramTypes.all) {
        expect(GtuCatalog.institutes(type).isNotEmpty, isTrue);
        expect(GtuCatalog.branches(type).isNotEmpty, isTrue);
      }
    });

    test('resolves DI institute 663 with year-aware name', () {
      final in2021 = GtuCatalog.resolveInstitute(
        ProgramTypes.diploma,
        '663',
        admissionYear: 2021,
      );
      expect(in2021.name, contains('BALAJI'));
      expect(in2021.currentName, contains('NOBLE STAR'));
      expect(in2021.renamed, isTrue);

      final today = GtuCatalog.resolveInstitute(
        ProgramTypes.diploma,
        '663',
      );
      expect(today.name, contains('NOBLE STAR'));
      expect(today.renamed, isFalse);
    });

    test('branch codes are program-specific', () {
      expect(
        GtuCatalog.resolveBranch(ProgramTypes.master, '39').name,
        contains('ENERGY ENGINEERING'),
      );
      expect(
        GtuCatalog.resolveBranch(ProgramTypes.degree, '39').name,
        contains('NANO TECHNOLOGY'),
      );
      expect(
        GtuCatalog.resolveBranch(ProgramTypes.diploma, '16').name,
        'INFORMATION TECHNOLOGY',
      );
    });

    test('unknown codes are reported, not guessed', () {
      final unknown =
          GtuCatalog.resolveInstitute(ProgramTypes.diploma, 'ZZZ');
      expect(unknown.known, isFalse);
      expect(unknown.name, isNull);
    });
  });

  group('applyEnrollment', () {
    test('fills type-specific details', () {
      final profile = applyEnrollment(
        const EnrollmentProfile(),
        EnrollmentNumber.parse('216630316001'),
        now: now,
      );
      expect(profile.admissionYear, 2021);
      expect(profile.programTypeCode, '03');
      expect(profile.instituteName, contains('BALAJI'));
      expect(profile.branchName, 'INFORMATION TECHNOLOGY');
      expect(profile.semester, 6);
    });

    test('manual overrides win', () {
      final profile = applyEnrollment(
        const EnrollmentProfile(
          semester: 2,
          semesterOverridden: true,
          admissionYear: 2019,
          admissionYearOverridden: true,
        ),
        EnrollmentNumber.parse('216630316001'),
        now: now,
      );
      expect(profile.semester, 2);
      expect(profile.admissionYear, 2019);
    });

    test('unknown type does not invent college or branch', () {
      final profile = applyEnrollment(
        const EnrollmentProfile(),
        EnrollmentNumber.parse('219969991234'),
        now: now,
      );
      expect(profile.programTypeCode, isNull);
      expect(profile.instituteName, isNull);
      expect(profile.branchName, isNull);
      expect(profile.semester, isNull);
    });
  });

  test('suggestUsername strips spaces and keeps short names readable', () {
    expect(suggestUsername('Aarav Patel', '216630316001'), 'aaravpatel');
    expect(suggestUsername('A', '216630316001'), 'a001');
  });
}
