import 'dart:async';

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

/// Outcome model for interstitial ad display attempts.
class InterstitialAdResult {
  const InterstitialAdResult({
    required this.shown,
    this.dismissed = false,
    this.errorMessage,
  });

  final bool shown;
  final bool dismissed;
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
  Future<RewardedAdResult> showRewardedAd({
    required String transactionId,
    required int bonusAmount,
  });
  Future<InterstitialAdResult> showInterstitialAd();
  void dispose();
}

/// Production Google Mobile Ads SDK wrapper.
class GoogleMobileAdsGateway implements AdSdkGateway {
  bool _disposed = false;
  RewardedAd? _rewardedAd;
  InterstitialAd? _interstitialAd;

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
    if (_disposed) return false;
    _rewardedAd?.dispose();
    _rewardedAd = null;
    final completer = Completer<bool>();
    try {
      await RewardedAd.load(
        adUnitId: adUnitId,
        request: AdRequest(nonPersonalizedAds: nonPersonalizedOnly),
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (ad) {
            if (_disposed) {
              ad.dispose();
              if (!completer.isCompleted) completer.complete(false);
              return;
            }
            _rewardedAd = ad;
            if (!completer.isCompleted) completer.complete(true);
          },
          onAdFailedToLoad: (error) {
            if (!completer.isCompleted) completer.complete(false);
          },
        ),
      );
      return await completer.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<RewardedAdResult> showRewardedAd({
    required String transactionId,
    required int bonusAmount,
  }) async {
    final ad = _rewardedAd;
    _rewardedAd = null;
    if (_disposed || ad == null) {
      ad?.dispose();
      return const RewardedAdResult(
        shown: false,
        rewardEarned: false,
        errorMessage: 'Rewarded ad is not loaded.',
      );
    }

    final completer = Completer<RewardedAdResult>();
    var earned = false;

    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (dismissedAd) {
        dismissedAd.dispose();
        if (!completer.isCompleted) {
          completer.complete(
            RewardedAdResult(
              shown: true,
              rewardEarned: earned,
              transactionId: transactionId,
              rewardAmount: earned ? bonusAmount : 0,
            ),
          );
        }
      },
      onAdFailedToShowFullScreenContent: (failedAd, error) {
        failedAd.dispose();
        if (!completer.isCompleted) {
          completer.complete(
            RewardedAdResult(
              shown: false,
              rewardEarned: false,
              transactionId: transactionId,
              errorMessage: error.message,
            ),
          );
        }
      },
    );

    try {
      await ad.show(
        onUserEarnedReward: (_, reward) {
          earned = true;
        },
      );
    } catch (e) {
      ad.dispose();
      if (!completer.isCompleted) {
        completer.complete(
          RewardedAdResult(
            shown: false,
            rewardEarned: false,
            transactionId: transactionId,
            errorMessage: e.toString(),
          ),
        );
      }
    }
    return completer.future;
  }

  @override
  Future<bool> preloadInterstitialAd(
    String adUnitId, {
    required bool nonPersonalizedOnly,
  }) async {
    if (_disposed) return false;
    _interstitialAd?.dispose();
    _interstitialAd = null;
    final completer = Completer<bool>();
    try {
      await InterstitialAd.load(
        adUnitId: adUnitId,
        request: AdRequest(nonPersonalizedAds: nonPersonalizedOnly),
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (ad) {
            if (_disposed) {
              ad.dispose();
              if (!completer.isCompleted) completer.complete(false);
              return;
            }
            _interstitialAd = ad;
            if (!completer.isCompleted) completer.complete(true);
          },
          onAdFailedToLoad: (error) {
            if (!completer.isCompleted) completer.complete(false);
          },
        ),
      );
      return await completer.future.timeout(
        const Duration(seconds: 15),
        onTimeout: () => false,
      );
    } catch (_) {
      return false;
    }
  }

  @override
  Future<InterstitialAdResult> showInterstitialAd() async {
    final ad = _interstitialAd;
    _interstitialAd = null;
    if (_disposed || ad == null) {
      ad?.dispose();
      return const InterstitialAdResult(
        shown: false,
        errorMessage: 'Interstitial ad is not loaded.',
      );
    }

    final completer = Completer<InterstitialAdResult>();
    ad.fullScreenContentCallback = FullScreenContentCallback(
      onAdDismissedFullScreenContent: (dismissedAd) {
        dismissedAd.dispose();
        if (!completer.isCompleted) {
          completer.complete(
            const InterstitialAdResult(
              shown: true,
              dismissed: true,
            ),
          );
        }
      },
      onAdFailedToShowFullScreenContent: (failedAd, error) {
        failedAd.dispose();
        if (!completer.isCompleted) {
          completer.complete(
            InterstitialAdResult(
              shown: false,
              errorMessage: error.message,
            ),
          );
        }
      },
    );

    try {
      await ad.show();
    } catch (e) {
      ad.dispose();
      if (!completer.isCompleted) {
        completer.complete(
          InterstitialAdResult(
            shown: false,
            errorMessage: e.toString(),
          ),
        );
      }
    }
    return completer.future;
  }

  @override
  void dispose() {
    _disposed = true;
    _rewardedAd?.dispose();
    _rewardedAd = null;
    _interstitialAd?.dispose();
    _interstitialAd = null;
  }
}

/// Deterministic mock SDK gateway for unit tests (never makes live network calls).
class MockAdSdkGateway implements AdSdkGateway {
  MockAdSdkGateway({
    this.initSuccess = true,
    this.rewardedAvailable = true,
    this.interstitialAvailable = true,
    this.shouldThrowOnInit = false,
    this.rewardedShowResult,
    this.onShowRewarded,
    this.interstitialShowResult,
    this.onShowInterstitial,
  });

  bool initSuccess;
  bool rewardedAvailable;
  bool interstitialAvailable;
  bool shouldThrowOnInit;
  RewardedAdResult? rewardedShowResult;
  Future<RewardedAdResult> Function(String transactionId, int bonusAmount)?
      onShowRewarded;
  InterstitialAdResult? interstitialShowResult;
  Future<InterstitialAdResult> Function()? onShowInterstitial;

  int initializeCalls = 0;
  int rewardedPreloadCalls = 0;
  int rewardedShowCalls = 0;
  int interstitialPreloadCalls = 0;
  int interstitialShowCalls = 0;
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
  Future<RewardedAdResult> showRewardedAd({
    required String transactionId,
    required int bonusAmount,
  }) async {
    rewardedShowCalls++;
    if (onShowRewarded != null) {
      return onShowRewarded!(transactionId, bonusAmount);
    }
    return rewardedShowResult ??
        RewardedAdResult(
          shown: true,
          rewardEarned: true,
          transactionId: transactionId,
          rewardAmount: bonusAmount,
        );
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
  Future<InterstitialAdResult> showInterstitialAd() async {
    interstitialShowCalls++;
    if (onShowInterstitial != null) {
      return onShowInterstitial!();
    }
    return interstitialShowResult ??
        const InterstitialAdResult(
          shown: true,
          dismissed: true,
        );
  }

  @override
  void dispose() {
    isDisposed = true;
  }
}
