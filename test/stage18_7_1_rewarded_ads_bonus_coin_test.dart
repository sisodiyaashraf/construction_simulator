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
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/missions/player_wallet.dart';
import 'package:construction_simulator/game/overlays/mission_completed_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.7.1 — Rewarded Ads & Exactly-Once Bonus Coin System', () {
    test('1, 2, 14, 15. Normal mission reward works without ad, all 30 unlocked, rewards unchanged', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      final m1 = game.campaignManager.config.registry.findById('foundation_excavation_01')!;
      final baseReward = m1.rewardCoins;
      expect(baseReward, 500);

      game.campaignManager.selectMission(m1.missionId);
      game.missionManager.startMission();
      game.campaignManager.onMissionCompleted(
        m1,
        game.missionManager.progress.copyWith(state: MissionState.completed),
      );

      expect(game.campaignManager.walletBalance, baseReward);
      expect(game.campaignManager.config.registry.count, 30);
      expect(
        game.campaignManager.uiNotifier.value.cards.every((c) => c.entry.unlocked),
        isTrue,
      );
      game.disposeSession();
    });

    test('3, 4, 5, 6. Unavailable, load failure, display failure, and dismiss-without-earn credit zero bonus', () async {
      // 3. Unavailable (consent denied)
      final deniedService = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(
          initialState: AdConsentState.denied,
          allowAds: false,
        ),
        sdkGateway: MockAdSdkGateway(),
      );
      var credits = 0;
      final resDenied = await deniedService.showRewardedBonusAd(
        transactionId: 'tx_denied',
        onVerifiedReward: (_, _) {
          credits++;
          return true;
        },
      );
      expect(resDenied.rewardEarned, isFalse);
      expect(credits, 0);
      deniedService.dispose();

      // 4. Load failure
      final loadFailService = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(rewardedAvailable: false),
      );
      final resLoadFail = await loadFailService.showRewardedBonusAd(
        transactionId: 'tx_load_fail',
        onVerifiedReward: (_, _) {
          credits++;
          return true;
        },
      );
      expect(resLoadFail.rewardEarned, isFalse);
      expect(credits, 0);
      loadFailService.dispose();

      // 5. Display failure
      final showFailService = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(
          rewardedShowResult: const RewardedAdResult(
            shown: false,
            rewardEarned: false,
            errorMessage: 'Display failed',
          ),
        ),
      );
      final resShowFail = await showFailService.showRewardedBonusAd(
        transactionId: 'tx_show_fail',
        onVerifiedReward: (_, _) {
          credits++;
          return true;
        },
      );
      expect(resShowFail.rewardEarned, isFalse);
      expect(credits, 0);
      showFailService.dispose();

      // 6. Dismissed without earning reward
      final dismissService = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(
          rewardedShowResult: const RewardedAdResult(
            shown: true,
            rewardEarned: false,
          ),
        ),
      );
      final resDismiss = await dismissService.showRewardedBonusAd(
        transactionId: 'tx_dismiss',
        onVerifiedReward: (_, _) {
          credits++;
          return true;
        },
      );
      expect(resDismiss.shown, isTrue);
      expect(resDismiss.rewardEarned, isFalse);
      expect(credits, 0);
      dismissService.dispose();
    });

    test('7, 8, 9, 10, 11. Verified reward credits once, rejects duplicates/concurrent taps, persists across restart', () async {
      final backend = MemoryCampaignArchive();
      final sdk = MockAdSdkGateway();
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: sdk,
      );

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: true,
        campaignArchiveBackend: backend,
        monetizationService: service,
      );
      await game.world.onLoad();

      final m1 = MissionRegistry.thirtyLevelCampaignMissions().first;
      game.campaignManager.onMissionCompleted(m1, game.missionManager.mission.progress);
      expect(game.campaignManager.walletBalance, 500);

      final txId = PlayerWallet.rewardedAdBonusTransactionId(
        m1.missionId,
        game.campaignManager.worldGeneration,
      );

      // 9. Concurrent / repeated taps cannot initiate duplicate transactions
      final showCompleter = Completer<RewardedAdResult>();
      sdk.onShowRewarded = (_, _) => showCompleter.future;

      final f1 = service.showRewardedBonusAd(
        transactionId: txId,
        isAlreadyClaimed: game.campaignManager.hasClaimedRewardedAdBonus,
        onVerifiedReward: (id, amt) => game.campaignManager.grantRewardedAdBonus(
          missionId: m1.missionId,
          transactionId: id,
          amount: amt,
        ),
      );
      final f2 = service.showRewardedBonusAd(
        transactionId: txId,
        isAlreadyClaimed: game.campaignManager.hasClaimedRewardedAdBonus,
        onVerifiedReward: (id, amt) => game.campaignManager.grantRewardedAdBonus(
          missionId: m1.missionId,
          transactionId: id,
          amount: amt,
        ),
      );

      showCompleter.complete(
        RewardedAdResult(
          shown: true,
          rewardEarned: true,
          transactionId: txId,
          rewardAmount: MonetizationService.defaultRewardedBonusCoins,
        ),
      );

      final r1 = await f1;
      final r2 = await f2;
      expect(r1.rewardEarned, isTrue);
      expect(r2.rewardEarned, isFalse);
      expect(game.campaignManager.walletBalance, 650);

      // 8. Duplicate callback / retry for same mission instance is rejected
      expect(
        game.campaignManager.grantRewardedAdBonus(
          missionId: m1.missionId,
          transactionId: txId,
          amount: 150,
        ),
        isFalse,
      );
      expect(game.campaignManager.walletBalance, 650);

      // 11. Persist & restore in a fresh ConstructionGame
      await game.campaignManager.flushPending();
      game.disposeSession();
      service.dispose();

      final service2 = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(),
      );
      final game2 = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: true,
        campaignArchiveBackend: backend,
        monetizationService: service2,
      );
      await game2.world.onLoad();
      expect(game2.campaignManager.walletBalance, 650);
      expect(game2.campaignManager.hasClaimedRewardedAdBonus(txId), isTrue);

      final rRetryAfterRestart = await service2.showRewardedBonusAd(
        transactionId: txId,
        isAlreadyClaimed: game2.campaignManager.hasClaimedRewardedAdBonus,
        onVerifiedReward: (id, amt) => game2.campaignManager.grantRewardedAdBonus(
          missionId: m1.missionId,
          transactionId: id,
          amount: amt,
        ),
      );
      expect(rRetryAfterRestart.rewardEarned, isFalse);
      expect(game2.campaignManager.walletBalance, 650);

      game2.disposeSession();
      service2.dispose();
    });

    testWidgets(
      'UI & Responsive Matrix: MissionCompletedOverlay bonus action across 797x360, 800x400, 1280x720, 1920x1080, 2392x1080, 2560x1600',
      (tester) async {
        final service = MonetizationService(
          config: AdConfig.test(),
          consentGateway: MockAdConsentGateway(),
          sdkGateway: MockAdSdkGateway(),
        );
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
          monetizationService: service,
        );
        await game.world.onLoad();
        final m1 = game.campaignManager.config.registry.findById('foundation_excavation_01')!;
        game.campaignManager.selectMission(m1.missionId);
        game.missionManager.startMission();
        game.missionManager.restoreAttemptSnapshot(
          m1,
          MissionSnapshot(
            missionId: m1.missionId,
            worldGeneration: game.campaignManager.worldGeneration,
            state: MissionState.completed,
            missionStarted: true,
            maxDepthAchievedPx: m1.requiredDepthPx,
            excavatedVolume: m1.requiredVolume,
            disposedVolume: m1.requiredVolume,
            creditedBucketSoilVolume: 0.0,
            rewardClaimed: true,
            coinsAwarded: m1.rewardCoins,
          ),
          activeGeneration: game.campaignManager.worldGeneration,
        );
        game.missionManager.reopenCompletionModal();
        game.campaignManager.onMissionCompleted(m1, game.missionManager.progress);
        game.missionManager.notifyUiChanged();

        const viewports = <(Size, double, double, String)>[
          (Size(797, 360), 3.0, 1.5, 'completion_bonus_797x360_150pct.png'),
          (Size(800, 400), 2.0, 1.35, 'completion_bonus_800x400_135pct.png'),
          (Size(1280, 720), 1.5, 1.0, 'completion_bonus_1280x720.png'),
          (Size(1920, 1080), 2.0, 1.0, 'completion_bonus_1920x1080.png'),
          (Size(2392, 1080), 1.0, 1.0, 'completion_bonus_2392x1080.png'),
          (Size(2560, 1600), 2.0, 1.35, 'completion_bonus_2560x1600.png'),
        ];

        for (final (size, dpr, scale, slug) in viewports) {
          tester.view.physicalSize = size * dpr;
          tester.view.devicePixelRatio = dpr;
          final key = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: size,
                  devicePixelRatio: dpr,
                  textScaler: TextScaler.linear(scale),
                ),
                child: Scaffold(
                  body: RepaintBoundary(
                    key: key,
                    child: MissionCompletedOverlayWidget(game: game),
                  ),
                ),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull);
          expect(find.byKey(const ValueKey('rewarded_bonus_card')), findsOneWidget);
          expect(find.byKey(const ValueKey('mission_btn_watch_bonus_ad')), findsOneWidget);

          final boundary = key.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final bytes = await tester.runAsync(() async {
            final img = await boundary.toImage(pixelRatio: 1.0);
            return img.toByteData(format: ui.ImageByteFormat.png);
          });
          final file = File('verification/stage18_7_1/$slug');
          file.parent.createSync(recursive: true);
          file.writeAsBytesSync(bytes!.buffer.asUint8List());
        }

        // Tap Watch Ad for Bonus Coins once -> credits +150 coins (total 650) and locks button
        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_watch_bonus_ad')),
        );
        await tester.tap(find.byKey(const ValueKey('mission_btn_watch_bonus_ad')));
        await tester.pumpAndSettle();
        expect(game.campaignManager.walletBalance, 650);
        expect(find.text('CLAIMED'), findsOneWidget);

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
        service.dispose();
      },
    );

    testWidgets('Incomplete mission cannot show or claim rewarded bonus', (tester) async {
      final service = MonetizationService(
        config: AdConfig.test(),
        consentGateway: MockAdConsentGateway(),
        sdkGateway: MockAdSdkGateway(),
      );
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        monetizationService: service,
      );
      await game.world.onLoad();
      game.campaignManager.selectMission('foundation_excavation_01');
      game.missionManager.startMission(); // active, NOT completed

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: MissionCompletedOverlayWidget(game: game),
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('rewarded_bonus_card')), findsNothing);
      expect(find.byKey(const ValueKey('mission_btn_watch_bonus_ad')), findsNothing);

      game.disposeSession();
      service.dispose();
    });

    test('Protected systems: Backhoe Loader & Cement Mixer remain disabled and unassigned', () {
      final missions = MissionRegistry.thirtyLevelCampaignMissions();
      expect(missions.length, 30);
      expect(
        missions.any((m) =>
            m.assignedVehicle == VehicleType.backhoeLoader ||
            m.assignedVehicle == VehicleType.cementMixer),
        isFalse,
      );
    });
  });
}
