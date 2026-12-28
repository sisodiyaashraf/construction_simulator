import 'package:flutter/foundation.dart';

import 'ad_config.dart';
import 'ad_provider.dart';
import 'consent_service.dart';

/// Immutable snapshot of monetization, consent, and ad-readiness states.
class MonetizationSnapshot {
  const MonetizationSnapshot({
    this.sdkInitialized = false,
    this.consentState = AdConsentState.unknown,
    this.privacyOptionsRequired = false,
    this.rewardedState = AdLoadState.idle,
    this.interstitialState = AdLoadState.idle,
    this.lastError,
  });

  final bool sdkInitialized;
  final AdConsentState consentState;
  final bool privacyOptionsRequired;
  final AdLoadState rewardedState;
  final AdLoadState interstitialState;
  final String? lastError;

  bool get isRewardedReady => rewardedState == AdLoadState.ready;
  bool get isInterstitialReady => interstitialState == AdLoadState.ready;
  bool get nonPersonalizedOnly => consentState != AdConsentState.accepted;

  MonetizationSnapshot copyWith({
    bool? sdkInitialized,
    AdConsentState? consentState,
    bool? privacyOptionsRequired,
    AdLoadState? rewardedState,
    AdLoadState? interstitialState,
    String? lastError,
  }) {
    return MonetizationSnapshot(
      sdkInitialized: sdkInitialized ?? this.sdkInitialized,
      consentState: consentState ?? this.consentState,
      privacyOptionsRequired:
          privacyOptionsRequired ?? this.privacyOptionsRequired,
      rewardedState: rewardedState ?? this.rewardedState,
      interstitialState: interstitialState ?? this.interstitialState,
      lastError: lastError,
    );
  }
}

/// Central, gameplay-isolated monetization service (Stage 18.7.0 foundation).
class MonetizationService {
  MonetizationService({
    required this.config,
    AdConsentGateway? consentGateway,
    AdSdkGateway? sdkGateway,
  })  : _consentGateway = consentGateway ?? UmpConsentGateway(),
        _sdkGateway = sdkGateway ?? GoogleMobileAdsGateway();

  final AdConfig config;
  final AdConsentGateway _consentGateway;
  final AdSdkGateway _sdkGateway;

  final ValueNotifier<MonetizationSnapshot> stateNotifier =
      ValueNotifier<MonetizationSnapshot>(const MonetizationSnapshot());

  final Set<String> _processedRewardTransactions = <String>{};
  DateTime? _lastInterstitialShownAt;
  bool _disposed = false;
  bool _initializing = false;

  MonetizationSnapshot get snapshot => stateNotifier.value;

  void _emit(MonetizationSnapshot next) {
    if (_disposed) return;
    stateNotifier.value = next;
  }

  /// Initializes consent and AdMob SDK safely without ever blocking gameplay.
  Future<void> initialize() async {
    if (_disposed || _initializing || !config.adsEnabled) return;
    _initializing = true;
    try {
      if (!config.isTestMode && !config.hasValidProductionIds) {
        _emit(
          snapshot.copyWith(
            sdkInitialized: false,
            rewardedState: AdLoadState.unavailable,
            interstitialState: AdLoadState.unavailable,
            lastError:
                'Missing or test AdMob IDs in production configuration; ad SDK disabled.',
          ),
        );
        return;
      }

      AdConsentState consent;
      try {
        consent = await _consentGateway.requestConsentUpdate();
      } catch (e) {
        consent = AdConsentState.unavailable;
      }

      if (_disposed) return;
      final privacyRequired = await _consentGateway.isPrivacyOptionsRequired();
      final canRequest =
          consent != AdConsentState.unknown &&
          consent != AdConsentState.pending &&
          consent != AdConsentState.denied &&
          await _consentGateway.canRequestAds();
      if (_disposed) return;

      if (!canRequest) {
        _emit(
          snapshot.copyWith(
            sdkInitialized: false,
            consentState: consent,
            privacyOptionsRequired: privacyRequired,
            rewardedState: AdLoadState.unavailable,
            interstitialState: AdLoadState.unavailable,
          ),
        );
        return;
      }

      bool sdkOk = snapshot.sdkInitialized;
      String? err;
      if (!sdkOk) {
        try {
          sdkOk = await _sdkGateway.initializeSdk();
          if (!sdkOk) err = 'Ad SDK initialization returned false';
        } catch (e) {
          sdkOk = false;
          err = e.toString();
        }
      }

      if (_disposed) return;
      _emit(
        snapshot.copyWith(
          sdkInitialized: sdkOk,
          consentState: consent,
          privacyOptionsRequired: privacyRequired,
          rewardedState: sdkOk ? AdLoadState.idle : AdLoadState.failed,
          interstitialState: sdkOk ? AdLoadState.idle : AdLoadState.failed,
          lastError: err,
        ),
      );
    } finally {
      _initializing = false;
    }
  }

  /// Consent-gated pre-check before any future ad load/request.
  Future<bool> canRequestAdsNow() async {
    if (_disposed || !config.adsEnabled) return false;
    if (!config.isTestMode && !config.hasValidProductionIds) return false;
    if (!snapshot.sdkInitialized) return false;
    if (snapshot.consentState == AdConsentState.unknown ||
        snapshot.consentState == AdConsentState.pending ||
        snapshot.consentState == AdConsentState.denied) {
      return false;
    }
    return await _consentGateway.canRequestAds();
  }

  /// Allows users to review or update privacy choices when required.
  Future<void> reviewPrivacyChoices() async {
    if (_disposed) return;
    final updated = await _consentGateway.showPrivacyOptionsForm();
    if (_disposed) return;
    _emit(snapshot.copyWith(consentState: updated));
  }

  /// Verifies and deduplicates a future rewarded-ad callback transaction.
  ///
  /// Returns `true` only if the ad actually earned a reward and [transactionId]
  /// has not already been claimed.
  bool claimRewardTransaction(
    String transactionId, {
    required bool rewardEarned,
  }) {
    if (_disposed || !rewardEarned || transactionId.isEmpty) return false;
    return _processedRewardTransactions.add(transactionId);
  }

  /// Evaluates planned interstitial pacing (1 per 3 completed missions, 3-min cooldown).
  bool canOfferInterstitialBreak({
    required int completedMissionsInSession,
    required DateTime now,
    required bool isInActiveGameplay,
  }) {
    if (_disposed || !config.adsEnabled || isInActiveGameplay) return false;
    if (!snapshot.sdkInitialized) return false;
    if (completedMissionsInSession <= 0 ||
        completedMissionsInSession %
                config.interstitialEveryNCompletedMissions !=
            0) {
      return false;
    }
    if (_lastInterstitialShownAt != null &&
        now.difference(_lastInterstitialShownAt!) <
            config.interstitialCooldown) {
      return false;
    }
    return true;
  }

  void recordInterstitialBreakShown(DateTime now) {
    if (_disposed) return;
    _lastInterstitialShownAt = now;
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _sdkGateway.dispose();
    stateNotifier.dispose();
  }
}
