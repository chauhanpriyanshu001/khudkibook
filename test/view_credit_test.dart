import 'package:flutter_test/flutter_test.dart';
import 'package:khudkibook/state/app_state.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('one ad grants three unlocks and each material consumes one', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState();
    await state.load();

    expect(state.rewardViewsRemaining, 0);
    await state.grantRewardViews();
    expect(state.rewardViewsRemaining, AppState.rewardViewsPerAd);

    for (int i = 0; i < AppState.rewardViewsPerAd; i++) {
      expect(await state.consumeRewardView(), isTrue);
    }
    expect(state.rewardViewsRemaining, 0);
    expect(await state.consumeRewardView(), isFalse);
  });

  test('remaining unlocks survive a reload', () async {
    SharedPreferences.setMockInitialValues(<String, Object>{});
    final AppState state = AppState();
    await state.load();
    await state.grantRewardViews();
    await state.consumeRewardView();

    final AppState reloaded = AppState();
    await reloaded.load();
    expect(reloaded.rewardViewsRemaining, 2);
  });
}
