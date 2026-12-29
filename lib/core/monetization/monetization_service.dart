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
    DateTime Function()? clock,
  })  : _consentGateway = consentGateway ?? UmpConsentGateway(),
        _sdkGateway = sdkGateway ?? GoogleMobileAdsGateway(),
        _clock = clock ?? DateTime.now;

  final AdConfig config;
  final AdConsentGateway _consentGateway;
  final AdSdkGateway _sdkGateway;
  final DateTime Function() _clock;

  final ValueNotifier<MonetizationSnapshot> stateNotifier =
      ValueNotifier<MonetizationSnapshot>(const MonetizationSnapshot());

  static const int defaultRewardedBonusCoins = 150;

  final Set<String> _processedRewardTransactions = <String>{};
  int _completedMissionsSinceLastInterstitial = 0;
  DateTime? _lastInterstitialShownAt;
  String? _lastCountedCompletionTxId;
  String? _lastDisplayedCompletionTxId;
  bool _disposed = false;
  bool _initializing = false;
  bool _rewardedFlowInProgress = false;
  bool _interstitialFlowInProgress = false;

  VoidCallback? onInterstitialStateChanged;

  int get completedMissionsSinceLastInterstitial =>
      _completedMissionsSinceLastInterstitial;
  DateTime? get lastInterstitialShownAt => _lastInterstitialShownAt;
  String? get lastCountedCompletionTxId => _lastCountedCompletionTxId;
  String? get lastDisplayedCompletionTxId => _lastDisplayedCompletionTxId;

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
    final privacyRequired = await _consentGateway.isPrivacyOptionsRequired();
    final canRequest = updated != AdConsentState.unknown &&
        updated != AdConsentState.pending &&
        updated != AdConsentState.denied &&
        await _consentGateway.canRequestAds();
    if (_disposed) return;

    var sdkOk = snapshot.sdkInitialized;
    String? err;
    if (canRequest && !sdkOk) {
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
        consentState: updated,
        privacyOptionsRequired: privacyRequired,
        rewardedState:
            (canRequest && sdkOk) ? AdLoadState.idle : AdLoadState.unavailable,
        interstitialState:
            (canRequest && sdkOk) ? AdLoadState.idle : AdLoadState.unavailable,
        lastError: err,
      ),
    );
  }

  /// Verifies and deduplicates a rewarded-ad callback transaction.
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

  /// Loads and displays a rewarded ad for a completed mission bonus.
  ///
  /// Never blocks gameplay, enforces consent gating, prevents duplicate concurrent
  /// requests, and invokes [onVerifiedReward] at most once per [transactionId]
  /// only after Google's verified reward callback fires.
  Future<RewardedAdResult> showRewardedBonusAd({
    required String transactionId,
    int bonusAmount = defaultRewardedBonusCoins,
    bool Function(String txId)? isAlreadyClaimed,
    bool Function(String txId, int amount)? onVerifiedReward,
  }) async {
    if (_disposed || _rewardedFlowInProgress || transactionId.isEmpty) {
      return const RewardedAdResult(
        shown: false,
        rewardEarned: false,
        errorMessage: 'Rewarded ad request ignored.',
      );
    }
    if (isAlreadyClaimed?.call(transactionId) == true ||
        _processedRewardTransactions.contains(transactionId)) {
      return RewardedAdResult(
        shown: false,
        rewardEarned: false,
        transactionId: transactionId,
        errorMessage: 'Bonus already claimed for this mission completion.',
      );
    }

    _rewardedFlowInProgress = true;
    try {
      if (!snapshot.sdkInitialized && !_initializing) {
        await initialize();
      }
      if (!await canRequestAdsNow()) {
        _emit(snapshot.copyWith(rewardedState: AdLoadState.unavailable));
        return RewardedAdResult(
          shown: false,
          rewardEarned: false,
          transactionId: transactionId,
          errorMessage: 'Rewarded ad unavailable.',
        );
      }

      _emit(snapshot.copyWith(rewardedState: AdLoadState.loading));
      final loaded = await _sdkGateway.preloadRewardedAd(
        config.rewardedAdUnitId,
        nonPersonalizedOnly: snapshot.nonPersonalizedOnly,
      );
      if (_disposed || !loaded) {
        _emit(
          snapshot.copyWith(
            rewardedState: AdLoadState.failed,
            lastError: 'Rewarded ad failed to load.',
          ),
        );
        return RewardedAdResult(
          shown: false,
          rewardEarned: false,
          transactionId: transactionId,
          errorMessage: 'Rewarded ad failed to load.',
        );
      }

      _emit(snapshot.copyWith(rewardedState: AdLoadState.showing));
      final result = await _sdkGateway.showRewardedAd(
        transactionId: transactionId,
        bonusAmount: bonusAmount,
      );

      if (_disposed) {
        return const RewardedAdResult(
          shown: false,
          rewardEarned: false,
          errorMessage: 'Monetization service disposed.',
        );
      }

      if (!result.shown) {
        _emit(
          snapshot.copyWith(
            rewardedState: AdLoadState.failed,
            lastError: result.errorMessage ?? 'Rewarded ad failed to display.',
          ),
        );
        return result;
      }

      if (result.rewardEarned &&
          claimRewardTransaction(transactionId, rewardEarned: true)) {
        final credited =
            onVerifiedReward?.call(transactionId, bonusAmount) ?? true;
        _emit(
          snapshot.copyWith(
            rewardedState: AdLoadState.idle,
            lastError: null,
          ),
        );
        return RewardedAdResult(
          shown: true,
          rewardEarned: credited,
          transactionId: transactionId,
          rewardAmount: credited ? bonusAmount : 0,
        );
      }

      _emit(snapshot.copyWith(rewardedState: AdLoadState.idle, lastError: null));
      return RewardedAdResult(
        shown: true,
        rewardEarned: false,
        transactionId: transactionId,
      );
    } catch (e) {
      _emit(
        snapshot.copyWith(
          rewardedState: AdLoadState.failed,
          lastError: e.toString(),
        ),
      );
      return RewardedAdResult(
        shown: false,
        rewardEarned: false,
        transactionId: transactionId,
        errorMessage: e.toString(),
      );
    } finally {
      _rewardedFlowInProgress = false;
    }
  }

  /// Exports persistent interstitial frequency-cap state for [CampaignSnapshot].
  Map<String, dynamic> exportInterstitialState() {
    return <String, dynamic>{
      'completed_missions': _completedMissionsSinceLastInterstitial,
      if (_lastInterstitialShownAt != null)
        'last_shown_epoch_ms':
            _lastInterstitialShownAt!.toUtc().millisecondsSinceEpoch,
      if (_lastCountedCompletionTxId != null)
        'last_counted_tx_id': _lastCountedCompletionTxId,
      if (_lastDisplayedCompletionTxId != null)
        'last_displayed_tx_id': _lastDisplayedCompletionTxId,
    };
  }

  /// Restores persistent interstitial frequency-cap state safely.
  void restoreInterstitialState(Map<String, dynamic>? raw) {
    if (_disposed || raw == null) return;
    final rawCount = raw['completed_missions'];
    _completedMissionsSinceLastInterstitial =
        (rawCount is int && rawCount >= 0) ? rawCount : 0;

    final rawEpoch = raw['last_shown_epoch_ms'];
    if (rawEpoch is int && rawEpoch > 0) {
      _lastInterstitialShownAt =
          DateTime.fromMillisecondsSinceEpoch(rawEpoch, isUtc: true);
    } else {
      _lastInterstitialShownAt = null;
    }

    final rawCounted = raw['last_counted_tx_id'];
    _lastCountedCompletionTxId =
        (rawCounted is String && rawCounted.trim().isNotEmpty)
            ? rawCounted.trim()
            : null;

    final rawDisplayed = raw['last_displayed_tx_id'];
    _lastDisplayedCompletionTxId =
        (rawDisplayed is String && rawDisplayed.trim().isNotEmpty)
            ? rawDisplayed.trim()
            : null;
  }

  /// Records one eligible completed mission toward the interstitial cap.
  ///
  /// Deduplicated by [completionInstanceId] so repeated callbacks cannot
  /// increment the counter twice.
  bool recordEligibleMissionCompleted(String completionInstanceId) {
    if (_disposed || completionInstanceId.trim().isEmpty) return false;
    if (_lastCountedCompletionTxId == completionInstanceId) return false;
    _lastCountedCompletionTxId = completionInstanceId;
    _completedMissionsSinceLastInterstitial++;
    onInterstitialStateChanged?.call();
    return true;
  }

  bool _isCooldownSatisfied(DateTime now) {
    final last = _lastInterstitialShownAt;
    if (last == null) return true;
    final elapsed = now.toUtc().difference(last.toUtc());
    // Clock rollback (negative elapsed) or elapsed < cooldown fails safely.
    if (elapsed.isNegative) return false;
    return elapsed >= config.interstitialCooldown;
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
    return _isCooldownSatisfied(now);
  }

  /// Safely attempts to show an interstitial at a natural post-completion break.
  ///
  /// Never blocks continuation, never runs during active gameplay or incomplete
  /// missions, never overlaps with a rewarded ad, and only consumes the mission
  /// allowance / starts cooldown when an interstitial is actually displayed.
  Future<InterstitialAdResult> maybeShowInterstitialAfterCompletion({
    required String completionInstanceId,
    required bool isMissionCompleted,
    required bool isInActiveGameplay,
    bool rewardedAdShownForCompletion = false,
  }) async {
    if (_disposed ||
        _interstitialFlowInProgress ||
        _rewardedFlowInProgress ||
        !isMissionCompleted ||
        isInActiveGameplay ||
        rewardedAdShownForCompletion ||
        completionInstanceId.trim().isEmpty) {
      return const InterstitialAdResult(shown: false);
    }

    if (_lastDisplayedCompletionTxId == completionInstanceId) {
      return const InterstitialAdResult(shown: false);
    }

    if (_completedMissionsSinceLastInterstitial <
        config.interstitialEveryNCompletedMissions) {
      return const InterstitialAdResult(shown: false);
    }

    final now = _clock();
    if (!_isCooldownSatisfied(now)) {
      return const InterstitialAdResult(shown: false);
    }

    _interstitialFlowInProgress = true;
    try {
      if (!snapshot.sdkInitialized && !_initializing) {
        await initialize();
      }
      if (!await canRequestAdsNow()) {
        _emit(snapshot.copyWith(interstitialState: AdLoadState.unavailable));
        return const InterstitialAdResult(
          shown: false,
          errorMessage: 'Interstitial ad unavailable.',
        );
      }

      _emit(snapshot.copyWith(interstitialState: AdLoadState.loading));
      final loaded = await _sdkGateway.preloadInterstitialAd(
        config.interstitialAdUnitId,
        nonPersonalizedOnly: snapshot.nonPersonalizedOnly,
      );
      if (_disposed || !loaded) {
        _emit(
          snapshot.copyWith(
            interstitialState: AdLoadState.failed,
            lastError: 'Interstitial ad failed to load.',
          ),
        );
        return const InterstitialAdResult(
          shown: false,
          errorMessage: 'Interstitial ad failed to load.',
        );
      }

      _emit(snapshot.copyWith(interstitialState: AdLoadState.showing));
      final result = await _sdkGateway.showInterstitialAd();
      if (_disposed) {
        return const InterstitialAdResult(
          shown: false,
          errorMessage: 'Monetization service disposed.',
        );
      }

      if (!result.shown) {
        _emit(
          snapshot.copyWith(
            interstitialState: AdLoadState.failed,
            lastError:
                result.errorMessage ?? 'Interstitial ad failed to display.',
          ),
        );
        return result;
      }

      _completedMissionsSinceLastInterstitial = 0;
      _lastInterstitialShownAt = _clock();
      _lastDisplayedCompletionTxId = completionInstanceId;
      onInterstitialStateChanged?.call();
      _emit(
        snapshot.copyWith(
          interstitialState: AdLoadState.idle,
          lastError: null,
        ),
      );
      return result;
    } catch (e) {
      _emit(
        snapshot.copyWith(
          interstitialState: AdLoadState.failed,
          lastError: e.toString(),
        ),
      );
      return InterstitialAdResult(
        shown: false,
        errorMessage: e.toString(),
      );
    } finally {
      _interstitialFlowInProgress = false;
    }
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
