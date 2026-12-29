import 'dart:async';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/monetization/ad_config.dart';
import 'package:construction_simulator/core/monetization/ad_provider.dart';
import 'package:construction_simulator/core/monetization/consent_service.dart';
import 'package:construction_simulator/core/monetization/monetization_service.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/campaign_archive.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/missions/player_wallet.dart';
import 'package:construction_simulator/game/overlays/mission_completed_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.7.2 — Limited Interstitial Ads & Safe Placement', () {
    test('1, 2, 3, 4. First 2 completions do not trigger; 3rd triggers; 3-min cooldown blocks then allows after expiry', () async {
      var now = DateTime.utc(2026, 6, 1, 12, 0, 0);
      final sdk = MockAdSdkGateway();
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: sdk,
        clock: () => now,
      );
      await service.initialize();

      // 1. First two completed missions do not trigger interstitial
      expect(service.recordEligibleMissionCompleted('c1'), isTrue);
      final r1 = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'c1',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(r1.shown, isFalse);
      expect(sdk.interstitialPreloadCalls, 0);

      expect(service.recordEligibleMissionCompleted('c2'), isTrue);
      final r2 = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'c2',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(r2.shown, isFalse);
      expect(sdk.interstitialPreloadCalls, 0);

      // 2. Third eligible completed mission offers interstitial
      expect(service.recordEligibleMissionCompleted('c3'), isTrue);
      final r3 = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'c3',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(r3.shown, isTrue);
      expect(sdk.interstitialPreloadCalls, 1);
      expect(sdk.interstitialShowCalls, 1);
      expect(service.completedMissionsSinceLastInterstitial, 0);

      // 3. Three more completions within 3 minutes are blocked by cooldown
      now = now.add(const Duration(minutes: 2, seconds: 30));
      service.recordEligibleMissionCompleted('c4');
      service.recordEligibleMissionCompleted('c5');
      service.recordEligibleMissionCompleted('c6');
      final rCooldown = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'c6',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(rCooldown.shown, isFalse);
      expect(sdk.interstitialShowCalls, 1);

      // 4. Cooldown expiry (3+ minutes) allows next eligible display
      now = now.add(const Duration(minutes: 1));
      final rExpired = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'c6',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(rExpired.shown, isTrue);
      expect(sdk.interstitialShowCalls, 2);
      expect(service.completedMissionsSinceLastInterstitial, 0);

      service.dispose();
    });

    test('5, 6, 7, 8, 10. Failed missions, duplicate callbacks, load/show failures, and clock rollback fail safely', () async {
      var now = DateTime.utc(2026, 6, 1, 14, 0, 0);
      final sdk = MockAdSdkGateway(interstitialAvailable: false);
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: sdk,
        clock: () => now,
      );
      await service.initialize();

      // 5. Failed/incomplete mission cannot trigger or count
      final rIncomplete = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'inc1',
        isMissionCompleted: false,
        isInActiveGameplay: false,
      );
      expect(rIncomplete.shown, isFalse);
      expect(service.completedMissionsSinceLastInterstitial, 0);

      // 6. Duplicate completion callbacks do not count twice
      expect(service.recordEligibleMissionCompleted('dup1'), isTrue);
      expect(service.recordEligibleMissionCompleted('dup1'), isFalse);
      expect(service.completedMissionsSinceLastInterstitial, 1);

      service.recordEligibleMissionCompleted('m2');
      service.recordEligibleMissionCompleted('m3');
      expect(service.completedMissionsSinceLastInterstitial, 3);

      // 7. Loading failure does not consume display allowance or start cooldown
      final rLoadFail = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'm3',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(rLoadFail.shown, isFalse);
      expect(service.completedMissionsSinceLastInterstitial, 3);
      expect(service.lastInterstitialShownAt, isNull);

      // 8. Display failure does not falsely record a successful display
      sdk.interstitialAvailable = true;
      sdk.interstitialShowResult = const InterstitialAdResult(
        shown: false,
        errorMessage: 'Display failed',
      );
      final rShowFail = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'm3',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(rShowFail.shown, isFalse);
      expect(service.completedMissionsSinceLastInterstitial, 3);
      expect(service.lastInterstitialShownAt, isNull);

      // Successful display records timestamp & resets count
      sdk.interstitialShowResult = null;
      final rShown = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'm3',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(rShown.shown, isTrue);
      expect(service.completedMissionsSinceLastInterstitial, 0);
      expect(service.lastInterstitialShownAt, now);

      // 10. Clock rollback fails safely (blocks display)
      service.recordEligibleMissionCompleted('m4');
      service.recordEligibleMissionCompleted('m5');
      service.recordEligibleMissionCompleted('m6');
      now = now.subtract(const Duration(minutes: 10));
      final rRollback = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'm6',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(rRollback.shown, isFalse);
      expect(sdk.interstitialShowCalls, 2);

      service.dispose();
    });

    test('9. App restart via CampaignArchive preserves interstitial frequency caps & cooldown', () async {
      final archive = MemoryCampaignArchive();
      var now = DateTime.utc(2026, 6, 1, 16, 0, 0);

      final sdk1 = MockAdSdkGateway();
      final service1 = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: sdk1,
        clock: () => now,
      );
      await service1.initialize();

      final game1 = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        campaignArchiveBackend: archive,
        monetizationService: service1,
      );
      await game1.world.onLoad();

      final m1 = game1.campaignManager.config.missions[0];
      final m2 = game1.campaignManager.config.missions[1];

      // Complete 2 missions
      game1.campaignManager.selectMission(m1.missionId);
      game1.missionManager.startMission();
      game1.campaignManager.onMissionCompleted(
        m1,
        game1.missionManager.progress.copyWith(state: MissionState.completed),
      );
      game1.campaignManager.selectMission(m2.missionId);
      game1.missionManager.startMission();
      game1.campaignManager.onMissionCompleted(
        m2,
        game1.missionManager.progress.copyWith(state: MissionState.completed),
      );
      expect(service1.completedMissionsSinceLastInterstitial, 2);

      // Simulate restart using same persisted archive
      game1.disposeSession();
      service1.dispose();

      final sdk2 = MockAdSdkGateway();
      final service2 = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: sdk2,
        clock: () => now,
      );
      await service2.initialize();

      final game2 = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        campaignArchiveBackend: archive,
        monetizationService: service2,
      );
      await game2.world.onLoad();

      // Count of 2 survived restart
      expect(service2.completedMissionsSinceLastInterstitial, 2);

      // Completing 3rd mission after restart triggers interstitial
      final m3 = game2.campaignManager.config.missions[2];
      game2.campaignManager.selectMission(m3.missionId);
      game2.missionManager.startMission();
      game2.campaignManager.onMissionCompleted(
        m3,
        game2.missionManager.progress.copyWith(state: MissionState.completed),
      );
      expect(service2.completedMissionsSinceLastInterstitial, 3);

      final res = await service2.maybeShowInterstitialAfterCompletion(
        completionInstanceId:
            game2.campaignManager.completionInstanceIdFor(m3.missionId),
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(res.shown, isTrue);
      expect(sdk2.interstitialShowCalls, 1);

      game2.disposeSession();
      service2.dispose();
    });

    test('11, 12, 13, 14, 15, 17. Consent denied, active gameplay/pause/loading guards, normal & rewarded coins, all 30 unlocked', () async {
      // 11. Consent denied prevents ad requests
      final deniedSdk = MockAdSdkGateway();
      final deniedService = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(
          initialState: AdConsentState.denied,
          allowAds: false,
        ),
        sdkGateway: deniedSdk,
      );
      await deniedService.initialize();
      deniedService.recordEligibleMissionCompleted('c1');
      deniedService.recordEligibleMissionCompleted('c2');
      deniedService.recordEligibleMissionCompleted('c3');
      final resDenied = await deniedService.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'c3',
        isMissionCompleted: true,
        isInActiveGameplay: false,
      );
      expect(resDenied.shown, isFalse);
      expect(deniedSdk.interstitialPreloadCalls, 0);
      deniedService.dispose();

      // 12 & 13. Active gameplay / non-completed (pause/loading/briefing) blocked
      final sdk = MockAdSdkGateway();
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: sdk,
      );
      await service.initialize();
      service.recordEligibleMissionCompleted('c1');
      service.recordEligibleMissionCompleted('c2');
      service.recordEligibleMissionCompleted('c3');

      final resGameplay = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'c3',
        isMissionCompleted: true,
        isInActiveGameplay: true,
      );
      expect(resGameplay.shown, isFalse);
      expect(sdk.interstitialPreloadCalls, 0);

      // Rewarded coexistence: if rewarded ad already shown for completion, skip interstitial
      final resConsecutive = await service.maybeShowInterstitialAfterCompletion(
        completionInstanceId: 'c3',
        isMissionCompleted: true,
        isInActiveGameplay: false,
        rewardedAdShownForCompletion: true,
      );
      expect(resConsecutive.shown, isFalse);
      expect(sdk.interstitialPreloadCalls, 0);

      // 14, 15, 17. Normal rewards + exactly-once rewarded bonus + all 30 unlocked
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        monetizationService: service,
      );
      await game.world.onLoad();
      final m1 = game.campaignManager.config.registry.findById('foundation_excavation_01')!;
      game.campaignManager.selectMission(m1.missionId);
      game.missionManager.startMission();
      game.campaignManager.onMissionCompleted(
        m1,
        game.missionManager.progress.copyWith(state: MissionState.completed),
      );
      expect(game.campaignManager.walletBalance, m1.rewardCoins);

      final txId = PlayerWallet.rewardedAdBonusTransactionId(
        m1.missionId,
        game.campaignManager.worldGeneration,
      );
      final rewardRes1 = await service.showRewardedBonusAd(
        transactionId: txId,
        isAlreadyClaimed: game.campaignManager.hasClaimedRewardedAdBonus,
        onVerifiedReward: (id, amount) => game.campaignManager.grantRewardedAdBonus(
          missionId: m1.missionId,
          transactionId: id,
          amount: amount,
        ),
      );
      final rewardRes2 = await service.showRewardedBonusAd(
        transactionId: txId,
        isAlreadyClaimed: game.campaignManager.hasClaimedRewardedAdBonus,
        onVerifiedReward: (id, amount) => game.campaignManager.grantRewardedAdBonus(
          missionId: m1.missionId,
          transactionId: id,
          amount: amount,
        ),
      );
      expect(rewardRes1.rewardEarned, isTrue);
      expect(rewardRes2.rewardEarned, isFalse);
      expect(
        game.campaignManager.walletBalance,
        m1.rewardCoins + MonetizationService.defaultRewardedBonusCoins,
      );
      expect(game.campaignManager.config.registry.count, 30);
      expect(
        game.campaignManager.uiNotifier.value.cards.every((c) => c.entry.unlocked),
        isTrue,
      );

      game.disposeSession();
      service.dispose();
    });

    testWidgets('16. Rapid navigation taps cannot trigger duplicate interstitials & navigation recovers cleanly', (tester) async {
      final adCompleter = Completer<InterstitialAdResult>();
      final sdk = MockAdSdkGateway(
        onShowInterstitial: () => adCompleter.future,
      );
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: sdk,
      );
      await service.initialize();

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        monetizationService: service,
      );
      await game.world.onLoad();

      // Complete 3 missions so the 3rd completion is eligible
      final missions = game.campaignManager.config.missions;
      for (final cfg in missions.take(3)) {
        game.campaignManager.selectMission(cfg.missionId);
        game.missionManager.startMission();
        game.missionManager.restoreAttemptSnapshot(
          cfg,
          MissionSnapshot(
            missionId: cfg.missionId,
            worldGeneration: game.campaignManager.worldGeneration,
            state: MissionState.completed,
            missionStarted: true,
            maxDepthAchievedPx: cfg.requiredDepthPx,
            excavatedVolume: cfg.requiredVolume,
            disposedVolume: cfg.requiredVolume,
            creditedBucketSoilVolume: 0.0,
            rewardClaimed: true,
            coinsAwarded: cfg.rewardCoins,
          ),
          activeGeneration: game.campaignManager.worldGeneration,
        );
        game.campaignManager.onMissionCompleted(
          cfg,
          game.missionManager.progress,
        );
      }
      game.missionManager.reopenCompletionModal();
      game.missionManager.notifyUiChanged();
      expect(service.completedMissionsSinceLastInterstitial, 3);

      var campaignNavCount = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MissionCompletedOverlayWidget(
              game: game,
              onReturnCampaign: () => campaignNavCount++,
            ),
          ),
        ),
      );
      await tester.pump();

      // Tap MISSIONS rapidly twice while interstitial is showing
      final btn = find.byKey(const ValueKey('mission_btn_completed_select'));
      await tester.tap(btn);
      await tester.pump(const Duration(milliseconds: 10));
      await tester.tap(btn);
      await tester.pump(const Duration(milliseconds: 10));

      expect(sdk.interstitialShowCalls, 1);
      expect(campaignNavCount, 0);

      // Dismiss interstitial -> navigation completes once
      adCompleter.complete(const InterstitialAdResult(shown: true, dismissed: true));
      await tester.pumpAndSettle();

      expect(sdk.interstitialShowCalls, 1);
      expect(campaignNavCount, 1);
      expect(service.completedMissionsSinceLastInterstitial, 0);

      game.disposeSession();
      service.dispose();
    });

    testWidgets('Responsive matrix: MissionCompletedOverlay at 797x360, 800x400, 1280x720, 1920x1080, 2392x1080, 2560x1600', (tester) async {
      final outDir = Directory('verification/stage18_7_2');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(),
      );
      await service.initialize();

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        monetizationService: service,
      );
      await game.world.onLoad();
      final m1 = game.campaignManager.config.registry.findById('foundation_excavation_01')!;
      game.campaignManager.selectMission(m1.missionId);
      game.missionManager.startMission();
      game.campaignManager.onMissionCompleted(
        m1,
        game.missionManager.progress.copyWith(state: MissionState.completed),
      );

      final configs = <({String name, Size size, double textScale})>[
        (name: 'interstitial_flow_797x360_150pct', size: const Size(797, 360), textScale: 1.5),
        (name: 'interstitial_flow_800x400_135pct', size: const Size(800, 400), textScale: 1.35),
        (name: 'interstitial_flow_1280x720', size: const Size(1280, 720), textScale: 1.0),
        (name: 'interstitial_flow_1920x1080', size: const Size(1920, 1080), textScale: 1.0),
        (name: 'interstitial_flow_2392x1080', size: const Size(2392, 1080), textScale: 1.0),
        (name: 'interstitial_flow_2560x1600', size: const Size(2560, 1600), textScale: 1.0),
      ];

      for (final c in configs) {
        tester.view.physicalSize = c.size;
        tester.view.devicePixelRatio = 1.0;
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: c.size,
                textScaler: TextScaler.linear(c.textScale),
              ),
              child: RepaintBoundary(
                key: boundaryKey,
                child: Scaffold(
                  backgroundColor: Colors.black,
                  body: SafeArea(
                    child: MissionCompletedOverlayWidget(
                      game: game,
                      onReturnCampaign: () {},
                      onReturnHome: () {},
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}/${c.name}.png')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          image.dispose();
        });
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
      game.disposeSession();
      service.dispose();
    });

    test('Protected systems: Backhoe Loader & Cement Mixer remain disabled and unassigned', () {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      final missions = game.campaignManager.config.missions;
      for (final m in missions) {
        expect(m.assignedVehicle, isNot(VehicleType.backhoeLoader));
        expect(m.assignedVehicle, isNot(VehicleType.cementMixer));
        expect(m.companionVehicles, isNot(contains(VehicleType.backhoeLoader)));
        expect(m.companionVehicles, isNot(contains(VehicleType.cementMixer)));
      }
      game.disposeSession();
    });
  });
}
