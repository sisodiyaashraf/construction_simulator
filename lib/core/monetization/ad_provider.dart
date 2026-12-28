import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Lifecycle & availability states for ad placements.
enum AdLoadState {
  idle,
  loading,
  ready,
  showing,
  failed,
  unavailable,
}

/// Outcome model for future rewarded ad verification callbacks.
class RewardedAdResult {
  const RewardedAdResult({
    required this.shown,
    required this.rewardEarned,
    this.transactionId,
    this.rewardType = 'coins',
    this.rewardAmount = 0,
    this.errorMessage,
  });

  final bool shown;
  final bool rewardEarned;
  final String? transactionId;
  final String rewardType;
  final int rewardAmount;
  final String? errorMessage;
}

/// Abstract SDK gateway isolating Google Mobile Ads from game/UI/test code.
abstract class AdSdkGateway {
  Future<bool> initializeSdk();
  Future<bool> preloadRewardedAd(
    String adUnitId, {
    required bool nonPersonalizedOnly,
  });
  Future<bool> preloadInterstitialAd(
    String adUnitId, {
    required bool nonPersonalizedOnly,
  });
  void dispose();
}

/// Production Google Mobile Ads SDK wrapper (foundation only in Stage 18.7.0).
class GoogleMobileAdsGateway implements AdSdkGateway {
  bool _disposed = false;

  @override
  Future<bool> initializeSdk() async {
    if (_disposed) return false;
    try {
      await MobileAds.instance.initialize();
      return true;
    } catch (_) {
      return false;
    }
  }

  @override
  Future<bool> preloadRewardedAd(
    String adUnitId, {
    required bool nonPersonalizedOnly,
  }) async {
    // Stage 18.7.0 foundation: ad loading/display wired in Stage 18.7.1+.
    return false;
  }

  @override
  Future<bool> preloadInterstitialAd(
    String adUnitId, {
    required bool nonPersonalizedOnly,
  }) async {
    // Stage 18.7.0 foundation: ad loading/display wired in Stage 18.7.2+.
    return false;
  }

  @override
  void dispose() {
    _disposed = true;
  }
}

/// Deterministic mock SDK gateway for unit tests (never makes live network calls).
class MockAdSdkGateway implements AdSdkGateway {
  MockAdSdkGateway({
    this.initSuccess = true,
    this.rewardedAvailable = true,
    this.interstitialAvailable = true,
    this.shouldThrowOnInit = false,
  });

  bool initSuccess;
  bool rewardedAvailable;
  bool interstitialAvailable;
  bool shouldThrowOnInit;

  int initializeCalls = 0;
  int rewardedPreloadCalls = 0;
  int interstitialPreloadCalls = 0;
  bool? lastNonPersonalizedOnly;
  bool isDisposed = false;

  @override
  Future<bool> initializeSdk() async {
    initializeCalls++;
    if (shouldThrowOnInit) {
      throw StateError('Simulated AdMob SDK init failure');
    }
    return initSuccess;
  }

  @override
  Future<bool> preloadRewardedAd(
    String adUnitId, {
    required bool nonPersonalizedOnly,
  }) async {
    rewardedPreloadCalls++;
    lastNonPersonalizedOnly = nonPersonalizedOnly;
    return rewardedAvailable;
  }

  @override
  Future<bool> preloadInterstitialAd(
    String adUnitId, {
    required bool nonPersonalizedOnly,
  }) async {
    interstitialPreloadCalls++;
    lastNonPersonalizedOnly = nonPersonalizedOnly;
    return interstitialAvailable;
  }

  @override
  void dispose() {
    isDisposed = true;
  }
}
