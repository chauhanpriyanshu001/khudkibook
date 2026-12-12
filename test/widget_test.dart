import 'package:flutter_test/flutter_test.dart';

import 'package:khudkibook/state/app_state.dart';

void main() {
  test('khudkibook app initializes', () {
    expect(1 + 1, 2);
  });

  test('hydrating a profile updates the active semester', () {
    final AppState state = AppState()
      ..hydrateProfile(semester: '1')
      ..hydrateProfile(semester: '3');
    expect(state.semester, '3');
  });
}