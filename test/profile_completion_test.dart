import 'package:flutter_test/flutter_test.dart';
import 'package:khudkibook/models/user_model.dart';

void main() {
  UserProfile profile({
    String branch = 'Information Technology',
    String semester = '1',
    String enrollmentNumber = '',
  }) {
    return UserProfile(
      uid: 'uid-1',
      username: 'Student',
      email: 'student@example.com',
      branch: branch,
      semester: semester,
      enrollmentNumber: enrollmentNumber,
    );
  }

  test('decoded profile needs no completion', () {
    final UserProfile value = profile(enrollmentNumber: '216630316001');
    expect(value.hasAcademicProfile, isTrue);
    expect(value.hasEnrollmentNumber, isTrue);
    expect(value.needsCompletion, isFalse);
  });

  test('old account with academics but no enrollment needs completion', () {
    final UserProfile value = profile();
    expect(value.hasAcademicProfile, isTrue);
    expect(value.hasEnrollmentNumber, isFalse);
    expect(value.needsCompletion, isTrue);
  });

  test('missing branch or semester needs completion', () {
    expect(profile(branch: '').needsCompletion, isTrue);
    expect(profile(semester: '').needsCompletion, isTrue);
  });

  test('blank enrollment number does not count', () {
    final UserProfile value = profile(enrollmentNumber: '   ');
    expect(value.hasEnrollmentNumber, isFalse);
    expect(value.needsCompletion, isTrue);
  });
}
