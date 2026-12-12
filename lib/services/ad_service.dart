import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

enum RewardedAdResult { earned, closedEarly, failed }

class AdService {
  static final AdService _instance = AdService._internal();
  factory AdService() => _instance;
  AdService._internal();

  bool _isInitialized = false;
  Future<void>? _initializing;
  bool _showingInterstitial = false;
  InterstitialAd? _interstitialAd;
  int _interstitialLoadCount = 0;
  int _interstitialActions = 0;
  int _interstitialShown = 0;
  DateTime? _lastInterstitialAt;
  RewardedAd? _rewardedAd;
  Future<RewardedAd?>? _rewardedLoad;
  int _rewardedLoadCount = 0;
  bool _showingRewarded = false;

  static const String _fallbackBannerAdUnitId =
      'ca-app-pub-4211827566541334/1732523720';
  static const String _fallbackInterstitialAdUnitId =
      'ca-app-pub-4211827566541334/5938496074';
  static const String _fallbackRewardedAdUnitId =
      'ca-app-pub-4211827566541334/7479084121';
  static const String _androidTestBannerAdUnitId =
      'ca-app-pub-3940256099942544/6300978111';
  static const String _iosTestBannerAdUnitId =
      'ca-app-pub-3940256099942544/2934735716';
  static const String _androidTestInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/1033173712';
  static const String _iosTestInterstitialAdUnitId =
      'ca-app-pub-3940256099942544/5678393325';
  static const String _androidTestRewardedAdUnitId =
      'ca-app-pub-3940256099942544/5224354917';
  static const String _iosTestRewardedAdUnitId =
      'ca-app-pub-3940256099942544/1712485313';

  static String get bannerAdUnitId {
    if (kDebugMode) {
      return defaultTargetPlatform == TargetPlatform.iOS
          ? _iosTestBannerAdUnitId
          : _androidTestBannerAdUnitId;
    }
    const String configured = String.fromEnvironment('ADMOB_BANNER_ID');
    return configured.isNotEmpty ? configured : _fallbackBannerAdUnitId;
  }

  static String get _interstitialAdUnitId {
    if (kDebugMode) {
      return defaultTargetPlatform == TargetPlatform.iOS
          ? _iosTestInterstitialAdUnitId
          : _androidTestInterstitialAdUnitId;
    }
    const String configured = String.fromEnvironment('ADMOB_INTERSTITIAL_ID');
    return configured.isNotEmpty ? configured : _fallbackInterstitialAdUnitId;
  }

  static String get _rewardedAdUnitId {
    if (kDebugMode) {
      return defaultTargetPlatform == TargetPlatform.iOS
          ? _iosTestRewardedAdUnitId
          : _androidTestRewardedAdUnitId;
    }
    const String configured = String.fromEnvironment('ADMOB_REWARDED_ID');
    return configured.isNotEmpty ? configured : _fallbackRewardedAdUnitId;
  }

  Future<void> initialize() async {
    if (_isInitialized) return;
    if (kIsWeb) return;
    final Future<void>? pending = _initializing;
    if (pending != null) return pending;
    final Future<void> initializing = _initializeOnce();
    _initializing = initializing;
    try {
      await initializing;
    } finally {
      _initializing = null;
    }
  }

  Future<void> _initializeOnce() async {
    try {
      await MobileAds.instance.initialize();
      _isInitialized = true;
      _loadInterstitialAd();
      _loadRewardedAd();
    } catch (e) {
      debugPrint('AdMob init error: $e');
    }
  }

  void _loadInterstitialAd() {
    InterstitialAd.load(
      adUnitId: _interstitialAdUnitId,
      request: const AdRequest(),
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (ad) {
          _interstitialAd = ad;
          _interstitialLoadCount = 0;
        },
        onAdFailedToLoad: (error) {
          _interstitialAd = null;
          _interstitialLoadCount++;
          if (_interstitialLoadCount < 3) {
            Future.delayed(const Duration(seconds: 30), _loadInterstitialAd);
          }
        },
      ),
    );
  }

  /// Shows the interstitial, if one is ready.
  ///
  /// The full screen ad is rendered through a platform view, so two of them
  /// must never be on screen at the same time. The ad is detached from the
  /// cache before it is shown, which makes a second call a no-op.
  Future<void> showInterstitialAd() async {
    if (kIsWeb) return;
    _interstitialActions++;
    if (_interstitialActions < 3 || _interstitialShown >= 2) return;
    final DateTime now = DateTime.now();
    final DateTime? last = _lastInterstitialAt;
    if (last != null && now.difference(last) < const Duration(minutes: 8)) {
      return;
    }
    final InterstitialAd? ad = _interstitialAd;
    if (ad == null || _showingInterstitial) return;
    _interstitialAd = null;
    _showingInterstitial = true;
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (Ad dismissed) {
        _showingInterstitial = false;
        dismissed.dispose();
        _loadInterstitialAd();
      },
      onAdFailedToShowFullScreenContent: (Ad failed, AdError error) {
        _showingInterstitial = false;
        failed.dispose();
        _loadInterstitialAd();
      },
    );
    try {
      await ad.show();
      _interstitialShown++;
      _lastInterstitialAt = now;
    } catch (e) {
      debugPrint('Interstitial show error: $e');
      _showingInterstitial = false;
      ad.dispose();
      _loadInterstitialAd();
    }
  }

  Future<RewardedAd?> _loadRewardedAd() async {
    if (kIsWeb || !_isInitialized) return null;
    final RewardedAd? cached = _rewardedAd;
    if (cached != null) return cached;
    final Future<RewardedAd?>? pending = _rewardedLoad;
    if (pending != null) return pending;

    final Completer<RewardedAd?> completer = Completer<RewardedAd?>();
    _rewardedLoad = completer.future;
    try {
      await RewardedAd.load(
        adUnitId: _rewardedAdUnitId,
        request: const AdRequest(),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (RewardedAd ad) {
            _rewardedAd = ad;
            _rewardedLoad = null;
            _rewardedLoadCount = 0;
            if (!completer.isCompleted) completer.complete(ad);
          },
          onAdFailedToLoad: (LoadAdError error) {
            debugPrint('Rewarded failed to load: ${error.message}');
            _rewardedLoad = null;
            _rewardedLoadCount++;
            if (!completer.isCompleted) completer.complete(null);
            if (_rewardedLoadCount < 3) {
              Future<void>.delayed(
                const Duration(seconds: 15),
                () => _loadRewardedAd(),
              );
            }
          },
        ),
      );
    } catch (e) {
      debugPrint('Rewarded load error: $e');
      _rewardedLoad = null;
      _rewardedLoadCount++;
      if (!completer.isCompleted) completer.complete(null);
    }
    return completer.future;
  }

  Future<RewardedAdResult> showRewardedAd() async {
    if (kIsWeb) return RewardedAdResult.failed;
    if (_showingRewarded) return RewardedAdResult.failed;
    _showingRewarded = true;
    try {
      return await _showRewardedAdOnce();
    } finally {
      _showingRewarded = false;
    }
  }

  Future<RewardedAdResult> _showRewardedAdOnce() async {
    if (!_isInitialized) await initialize();
    final RewardedAd? ad = await _loadRewardedAd();
    if (ad == null) return RewardedAdResult.failed;

    _rewardedAd = null;
    final Completer<RewardedAdResult> completer = Completer<RewardedAdResult>();
    bool earned = false;
    ad.fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdDismissedFullScreenContent: (RewardedAd dismissed) {
        dismissed.dispose();
        _loadRewardedAd();
        if (!completer.isCompleted) {
          completer.complete(
            earned ? RewardedAdResult.earned : RewardedAdResult.closedEarly,
          );
        }
      },
      onAdFailedToShowFullScreenContent: (RewardedAd failed, AdError error) {
        failed.dispose();
        _loadRewardedAd();
        if (!completer.isCompleted) completer.complete(RewardedAdResult.failed);
      },
    );
    try {
      await ad.show(onUserEarnedReward: (_, __) {
        earned = true;
      });
    } catch (e) {
      debugPrint('Rewarded show error: $e');
      ad.dispose();
      _loadRewardedAd();
      if (!completer.isCompleted) completer.complete(RewardedAdResult.failed);
    }
    return completer.future;
  }

  void dispose() {
    _interstitialAd?.dispose();
    _rewardedAd?.dispose();
  }
}

class AdBannerController {
  final ValueNotifier<BannerAd?> ad = ValueNotifier<BannerAd?>(null);
  BannerAd? _ad;
  bool _loading = false;
  bool _disposed = false;

  Future<void> load() async {
    if (kIsWeb || _disposed || _loading || _ad != null) return;
    _loading = true;
    try {
      await AdService().initialize();
      if (_disposed) return;
      final BannerAd next = BannerAd(
        adUnitId: AdService.bannerAdUnitId,
        size: AdSize.banner,
        request: const AdRequest(),
        listener: BannerAdListener(
          onAdLoaded: (Ad loaded) {
            _loading = false;
            if (_disposed ||
                loaded is! BannerAd ||
                !identical(loaded, _ad)) {
              return;
            }
            ad.value = loaded;
          },
          onAdFailedToLoad: (Ad failed, LoadAdError error) {
            _loading = false;
            debugPrint('Banner failed to load: ${error.message}');
            if (failed is BannerAd) failed.dispose();
            if (identical(failed, _ad)) {
              _ad = null;
              ad.value = null;
            }
          },
        ),
      );
      _ad = next;
      next.load();
    } catch (e) {
      _loading = false;
      debugPrint('Banner init error: $e');
    }
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _loading = false;
    final BannerAd? current = _ad;
    _ad = null;
    ad.value = null;
    ad.dispose();
    if (current == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      try {
        current.dispose();
      } catch (e) {
        debugPrint('Banner dispose error: $e');
      }
    });
  }
}
