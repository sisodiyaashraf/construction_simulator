import 'package:construction_simulator/core/monetization/ad_config.dart';
import 'package:construction_simulator/core/monetization/ad_provider.dart';
import 'package:construction_simulator/core/monetization/consent_service.dart';
import 'package:construction_simulator/core/monetization/monetization_service.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.7.0 — Monetization Architecture & AdMob Foundation', () {
    test('Test vs production AdConfig separation & safe defaults', () {
      final testCfg = AdConfig.test();
      expect(testCfg.isTestMode, isTrue);
      expect(testCfg.androidAppId, AdConfig.testAndroidAppId);
      expect(testCfg.rewardedAdUnitId, AdConfig.testAndroidRewardedAdUnitId);
      expect(
        testCfg.interstitialAdUnitId,
        AdConfig.testAndroidInterstitialAdUnitId,
      );
      expect(testCfg.hasValidProductionIds, isFalse);

      // Default fromEnvironment() in tests uses test mode (never live production ads)
      final envCfg = AdConfig.fromEnvironment();
      expect(envCfg.isTestMode, isTrue);

      const prodCfg = AdConfig(
        environment: AdEnvironment.production,
        androidAppId: 'ca-app-pub-1111111111111111~2222222222',
        rewardedAdUnitId: 'ca-app-pub-1111111111111111/3333333333',
        interstitialAdUnitId: 'ca-app-pub-1111111111111111/4444444444',
      );
      expect(prodCfg.isTestMode, isFalse);
      expect(prodCfg.hasValidProductionIds, isTrue);
    });

    test('Monetization initialization succeeds with mock consent & mock SDK (no live requests)', () async {
      final consent = MockAdConsentGateway(
        initialState: AdConsentState.accepted,
        privacyOptionsRequired: true,
      );
      final sdk = MockAdSdkGateway(initSuccess: true);
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: consent,
        sdkGateway: sdk,
      );

      await service.initialize();
      expect(consent.requestCount, 1);
      expect(sdk.initializeCalls, 1);
      expect(service.snapshot.sdkInitialized, isTrue);
      expect(service.snapshot.consentState, AdConsentState.accepted);
      expect(service.snapshot.privacyOptionsRequired, isTrue);
      expect(service.snapshot.nonPersonalizedOnly, isFalse);
      expect(service.snapshot.rewardedState, AdLoadState.idle);

      service.dispose();
      expect(sdk.isDisposed, isTrue);
    });

    test('Initialization failure & consent failure degrade safely without throwing', () async {
      // 1. Consent throws
      final failingConsent = MockAdConsentGateway(shouldThrow: true);
      final sdk1 = MockAdSdkGateway();
      final s1 = MonetizationService(
        config: AdConfig.test(),
        consentGateway: failingConsent,
        sdkGateway: sdk1,
      );
      await s1.initialize();
      expect(s1.snapshot.consentState, AdConsentState.unavailable);
      expect(s1.snapshot.sdkInitialized, isFalse);
      expect(sdk1.initializeCalls, 0);
      s1.dispose();

      // 2. SDK throws on init
      final okConsent = MockAdConsentGateway(initialState: AdConsentState.accepted);
      final failingSdk = MockAdSdkGateway(shouldThrowOnInit: true);
      final s2 = MonetizationService(
        config: AdConfig.test(),
        consentGateway: okConsent,
        sdkGateway: failingSdk,
      );
      await s2.initialize();
      expect(s2.snapshot.sdkInitialized, isFalse);
      expect(s2.snapshot.rewardedState, AdLoadState.failed);
      expect(s2.snapshot.lastError, isNotNull);
      s2.dispose();
    });

    test('Consent denied/pending blocks SDK init and enforces nonPersonalizedOnly', () async {
      for (final state in [AdConsentState.denied, AdConsentState.pending]) {
        final consent = MockAdConsentGateway(initialState: state, allowAds: false);
        final sdk = MockAdSdkGateway();
        final service = MonetizationService(
          config: AdConfig.test(),
          consentGateway: consent,
          sdkGateway: sdk,
        );

        await service.initialize();
        expect(sdk.initializeCalls, 0);
        expect(service.snapshot.sdkInitialized, isFalse);
        expect(service.snapshot.nonPersonalizedOnly, isTrue);
        expect(service.snapshot.rewardedState, AdLoadState.unavailable);
        service.dispose();
      }
    });

    test('Duplicate reward callback protection & no reward without rewardEarned', () async {
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(),
      );
      await service.initialize();

      // Opening/dismissing without earning reward -> false
      expect(service.claimRewardTransaction('tx_001', rewardEarned: false), isFalse);
      // Empty transaction ID -> false
      expect(service.claimRewardTransaction('', rewardEarned: true), isFalse);
      // First valid earned callback -> true
      expect(service.claimRewardTransaction('tx_001', rewardEarned: true), isTrue);
      // Duplicate callback -> rejected
      expect(service.claimRewardTransaction('tx_001', rewardEarned: true), isFalse);

      service.dispose();
      // Post-dispose callback -> safely rejected
      expect(service.claimRewardTransaction('tx_002', rewardEarned: true), isFalse);
    });

    test('Interstitial pacing policy enforces 1-per-3-missions, 3-min cooldown, and no active gameplay', () async {
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(),
      );
      await service.initialize();

      final t0 = DateTime(2026, 1, 1, 12, 0, 0);
      expect(
        service.canOfferInterstitialBreak(
          completedMissionsInSession: 2,
          now: t0,
          isInActiveGameplay: false,
        ),
        isFalse,
      );
      expect(
        service.canOfferInterstitialBreak(
          completedMissionsInSession: 3,
          now: t0,
          isInActiveGameplay: true,
        ),
        isFalse,
      );
      expect(
        service.canOfferInterstitialBreak(
          completedMissionsInSession: 3,
          now: t0,
          isInActiveGameplay: false,
        ),
        isTrue,
      );

      service.recordInterstitialBreakShown(t0);
      expect(
        service.canOfferInterstitialBreak(
          completedMissionsInSession: 6,
          now: t0.add(const Duration(minutes: 2)),
          isInActiveGameplay: false,
        ),
        isFalse,
      );
      expect(
        service.canOfferInterstitialBreak(
          completedMissionsInSession: 6,
          now: t0.add(const Duration(minutes: 3)),
          isInActiveGameplay: false,
        ),
        isTrue,
      );

      service.dispose();
    });

    test('Protected campaign & paused vehicles remain untouched by monetization layer', () {
      final missions = MissionRegistry.thirtyLevelCampaignMissions();
      expect(missions.length, 30);
      expect(missions[5].missionId, 'utility_trench_site_06');
      expect(missions[5].assignedVehicle, VehicleType.excavator);
      expect(
        missions.any((m) =>
            m.assignedVehicle == VehicleType.backhoeLoader ||
            m.assignedVehicle == VehicleType.cementMixer),
        isFalse,
      );
    });
  });
}
