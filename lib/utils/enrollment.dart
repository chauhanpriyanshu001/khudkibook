import 'gtu_catalog_data.dart';

class ProgramType {
  const ProgramType({
    required this.code,
    required this.label,
    required this.catalogKey,
    required this.durationSemesters,
    required this.startSemester,
  });

  final String code;
  final String label;
  final String catalogKey;
  final int durationSemesters;
  final int startSemester;

  List<int> get semesterOptions => List.generate(
        durationSemesters - startSemester + 1,
        (index) => startSemester + index,
      );
}

class ProgramTypes {
  static const degree = ProgramType(
    code: '01',
    label: 'Degree (BE / B.Tech)',
    catalogKey: 'BE',
    durationSemesters: 8,
    startSemester: 1,
  );

  static const d2d = ProgramType(
    code: '31',
    label: 'D2D (Lateral Entry)',
    catalogKey: 'BE',
    durationSemesters: 8,
    startSemester: 3,
  );

  static const diploma = ProgramType(
    code: '03',
    label: 'Diploma',
    catalogKey: 'DI',
    durationSemesters: 6,
    startSemester: 1,
  );

  static const master = ProgramType(
    code: '07',
    label: 'Master (ME / M.Tech)',
    catalogKey: 'ME',
    durationSemesters: 4,
    startSemester: 1,
  );

  static const all = <ProgramType>[degree, d2d, diploma, master];

  static ProgramType? byCode(String code) {
    for (final type in all) {
      if (type.code == code) return type;
    }
    return null;
  }
}

class EnrollmentNumber {
  EnrollmentNumber._({
    required this.raw,
    required this.admissionYear,
    required this.instituteCode,
    required this.typeCode,
    required this.branchCode,
    required this.serial,
  });

  final String raw;
  final int admissionYear;
  final String instituteCode;
  final String typeCode;
  final String branchCode;
  final String serial;

  static String normalize(String input) =>
      input.replaceAll(RegExp(r'\D'), '');

  static bool isValid(String input) => normalize(input).length == 12;

  factory EnrollmentNumber.parse(String input) {
    final digits = normalize(input);
    if (digits.length != 12) {
      throw FormatException(
        'Enrollment number must have 12 digits (got ${digits.length}).',
      );
    }
    return EnrollmentNumber._(
      raw: digits,
      admissionYear: 2000 + int.parse(digits.substring(0, 2)),
      instituteCode: digits.substring(2, 5),
      typeCode: digits.substring(5, 7),
      branchCode: digits.substring(7, 9),
      serial: digits.substring(9, 12),
    );
  }

  static EnrollmentNumber? tryParse(String input) {
    try {
      return EnrollmentNumber.parse(input);
    } on FormatException {
      return null;
    }
  }

  ProgramType? get programType => ProgramTypes.byCode(typeCode);

  bool get hasKnownType => programType != null;

  String get formatted =>
      '${(admissionYear % 100).toString().padLeft(2, '0')}-$instituteCode-'
      '$typeCode-$branchCode-$serial';

  @override
  String toString() => formatted;
}

class SemesterEstimate {
  const SemesterEstimate({
    required this.semester,
    required this.completed,
    required this.asOf,
  });

  final int semester;
  final bool completed;
  final DateTime asOf;

  String get label => completed ? 'Completed' : 'Semester $semester';
}

SemesterEstimate estimateSemester(
  ProgramType type,
  int admissionYear, {
  DateTime? now,
}) {
  final today = now ?? DateTime.now();
  final years = today.year - admissionYear;
  final elapsed = years * 2 - (today.month < 7 ? 1 : 0);
  final completed = elapsed > type.durationSemesters - type.startSemester;
  final semester = (type.startSemester + elapsed)
      .clamp(type.startSemester, type.durationSemesters)
      .toInt();

  return SemesterEstimate(
    semester: semester,
    completed: completed,
    asOf: today,
  );
}

SemesterEstimate? estimateFromEnrollment(
  EnrollmentNumber enrollment, {
  DateTime? now,
}) {
  final type = enrollment.programType;
  if (type == null) return null;
  return estimateSemester(type, enrollment.admissionYear, now: now);
}

class CatalogResolution {
  const CatalogResolution({
    required this.code,
    required this.name,
    required this.currentName,
  });

  final String code;
  final String? name;
  final String? currentName;

  bool get known => name != null;

  bool get renamed =>
      name != null && currentName != null && name != currentName;
}

class GtuCatalog {
  static const Map<int, Map<String, String>> historicalInstitutes =
      <int, Map<String, String>>{
    2021: <String, String>{
      '663': 'BALAJI INSTITUTE OF ENGINEERING & TECHNOLOGY, JUNAGADH',
    },
  };

  static Map<String, String> institutes(ProgramType type) {
    switch (type.catalogKey) {
      case 'BE':
        return kBeInstitutes;
      case 'DI':
        return kDiInstitutes;
      case 'ME':
        return kMeInstitutes;
      default:
        return const <String, String>{};
    }
  }

  static Map<String, String> branches(ProgramType type) {
    switch (type.catalogKey) {
      case 'BE':
        return kBeBranches;
      case 'DI':
        return kDiBranches;
      case 'ME':
        return kMeBranches;
      default:
        return const <String, String>{};
    }
  }

  static CatalogResolution resolveInstitute(
    ProgramType type,
    String code, {
    int? admissionYear,
  }) {
    final currentName = institutes(type)[code];
    final historicalName =
        admissionYear == null ? null : historicalInstitutes[admissionYear]?[code];
    return CatalogResolution(
      code: code,
      name: historicalName ?? currentName,
      currentName: currentName,
    );
  }

  static CatalogResolution resolveBranch(ProgramType type, String code) {
    final name = branches(type)[code];
    return CatalogResolution(code: code, name: name, currentName: name);
  }

  static List<MapEntry<String, String>> instituteOptions(ProgramType type) {
    final entries = institutes(type).entries.toList();
    entries.sort((a, b) => a.value.compareTo(b.value));
    return entries;
  }

  static List<MapEntry<String, String>> branchOptions(ProgramType type) {
    final entries = branches(type).entries.toList();
    entries.sort((a, b) => a.value.compareTo(b.value));
    return entries;
  }
}

const Map<String, String> _courseIdsByCatalogKey = <String, String>{
  'BE': 'be',
  'DI': 'diploma',
  'ME': 'me',
};

String courseIdForProgramType(ProgramType type) =>
    _courseIdsByCatalogKey[type.catalogKey] ?? '';

class EnrollmentProfile {
  const EnrollmentProfile({
    this.enrollmentNumber = '',
    this.admissionYear,
    this.programTypeCode,
    this.instituteCode,
    this.instituteName,
    this.branchCode,
    this.branchName,
    this.semester,
    this.semesterOverridden = false,
    this.admissionYearOverridden = false,
  });

  final String enrollmentNumber;
  final int? admissionYear;
  final String? programTypeCode;
  final String? instituteCode;
  final String? instituteName;
  final String? branchCode;
  final String? branchName;
  final int? semester;
  final bool semesterOverridden;
  final bool admissionYearOverridden;

  bool get hasEnrollment => enrollmentNumber.trim().isNotEmpty;

  ProgramType? get programType =>
      programTypeCode == null ? null : ProgramTypes.byCode(programTypeCode!);
}

EnrollmentProfile applyEnrollment(
  EnrollmentProfile profile,
  EnrollmentNumber enrollment, {
  DateTime? now,
}) {
  final type = enrollment.programType;
  final institute = type == null
      ? null
      : GtuCatalog.resolveInstitute(
          type,
          enrollment.instituteCode,
          admissionYear: enrollment.admissionYear,
        );
  final branch =
      type == null ? null : GtuCatalog.resolveBranch(type, enrollment.branchCode);
  final estimate = type == null
      ? null
      : estimateSemester(type, enrollment.admissionYear, now: now);

  return EnrollmentProfile(
    enrollmentNumber: enrollment.raw,
    admissionYear: profile.admissionYearOverridden
        ? profile.admissionYear
        : enrollment.admissionYear,
    programTypeCode: type?.code ?? profile.programTypeCode,
    instituteCode: enrollment.instituteCode,
    instituteName: institute?.name ?? profile.instituteName,
    branchCode: enrollment.branchCode,
    branchName: branch?.name ?? profile.branchName,
    semester:
        profile.semesterOverridden ? profile.semester : estimate?.semester,
  );
}

String suggestUsername(String displayName, String enrollmentNumber) {
  final base = displayName
      .toLowerCase()
      .replaceAll(RegExp(r'[^a-z0-9]+'), '')
      .replaceAll(RegExp(r'^0+'), '');
  final suffix = enrollmentNumber.length >= 3
      ? enrollmentNumber.substring(enrollmentNumber.length - 3)
      : '000';
  if (base.isEmpty) return 'student$suffix';
  if (base.length <= 4) return '$base$suffix';
  return base.length > 12 ? base.substring(0, 12) : base;
}
