import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
// ignore: implementation_imports
import 'package:google_mobile_ads/src/ad_instance_manager.dart' as ads_impl;
import 'package:khudkibook/services/ad_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('each banner host loads a distinct ad without publishing early', () async {
    final List<MethodCall> calls = <MethodCall>[];
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(ads_impl.instanceManager.channel, (
      MethodCall call,
    ) async {
      calls.add(call);
      if (call.method == 'MobileAds#initialize') {
        return InitializationStatus(<String, AdapterStatus>{});
      }
      return null;
    });

    await AdService().initialize();

    final AdBannerController first = AdBannerController();
    final AdBannerController second = AdBannerController();
    await first.load();
    await second.load();
    await Future<void>.delayed(Duration.zero);

    final List<MethodCall> loadCalls = calls
        .where((MethodCall call) => call.method == 'loadBannerAd')
        .toList();
    expect(loadCalls, hasLength(2));
    final Set<Object?> adIds = loadCalls
        .map((MethodCall call) => (call.arguments as Map)['adId'])
        .toSet();
    expect(adIds, hasLength(2));
    expect(first.ad.value, isNull);
    expect(second.ad.value, isNull);

    first.dispose();
    second.dispose();
    await Future<void>.delayed(Duration.zero);
    expect(first.ad.value, isNull);
    expect(second.ad.value, isNull);
  });
}
