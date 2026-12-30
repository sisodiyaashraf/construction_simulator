import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/monetization/ad_config.dart';
import 'package:construction_simulator/core/monetization/ad_provider.dart';
import 'package:construction_simulator/core/monetization/consent_service.dart';
import 'package:construction_simulator/core/monetization/monetization_service.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/overlays/mission_completed_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void _completeMissionForTest(ConstructionGame game, MissionConfig m) {
  game.campaignManager.selectMission(m.missionId);
  game.missionManager.startMission();
  game.missionManager.restoreAttemptSnapshot(
    m,
    MissionSnapshot(
      missionId: m.missionId,
      worldGeneration: game.campaignManager.worldGeneration,
      state: MissionState.completed,
      missionStarted: true,
      maxDepthAchievedPx: m.requiredDepthPx,
      excavatedVolume: m.requiredVolume,
      disposedVolume: m.requiredVolume,
      creditedBucketSoilVolume: 0.0,
      rewardClaimed: true,
      coinsAwarded: m.rewardCoins,
    ),
    activeGeneration: game.campaignManager.worldGeneration,
  );
  game.missionManager.reopenCompletionModal();
  game.campaignManager.onMissionCompleted(m, game.missionManager.progress);
  game.missionManager.notifyUiChanged();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 19.5 — Modern Mission Completion, Rewards & Animations', () {
    testWidgets(
      'Displays mission info, vehicle, real stats, animated coin count, and reduced motion',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        final m1 = game.campaignManager.config.registry
            .findById('foundation_excavation_01')!;
        _completeMissionForTest(game, m1);

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(1280, 720),
                disableAnimations: true,
              ),
              child: Scaffold(
                body: MissionCompletedOverlayWidget(
                  game: game,
                  onReturnCampaign: () {},
                  onReturnHome: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('MISSION COMPLETED'), findsOneWidget);
        expect(find.text(m1.title), findsOneWidget);
        expect(find.text('HYDRAULIC EXCAVATOR'), findsOneWidget);
        expect(find.text('+500 COINS'), findsOneWidget);
        expect(find.text('500 COINS'), findsOneWidget);
        expect(tester.takeException(), isNull);
        game.disposeSession();
      },
    );

    testWidgets(
      'Rewarded ad bonus (+150), duplicate prevention, ad failure, replay, and navigation work',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        // 1) Dismissed / failed ad grants zero bonus
        final dismissedSdk = MockAdSdkGateway(
          rewardedShowResult: const RewardedAdResult(
            shown: true,
            rewardEarned: false,
            rewardAmount: 0,
          ),
        );
        final dismissedMonetization = MonetizationService(
          config: AdConfig.test(),
          consentGateway: MockAdConsentGateway(
            initialState: AdConsentState.accepted,
            allowAds: true,
          ),
          sdkGateway: dismissedSdk,
        );
        await dismissedMonetization.initialize();

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
          monetizationService: dismissedMonetization,
        );
        await game.world.onLoad();
        final m1 = game.campaignManager.config.registry
            .findById('foundation_excavation_01')!;
        _completeMissionForTest(game, m1);
        expect(game.campaignManager.walletBalance, 500);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MissionCompletedOverlayWidget(
                game: game,
                onReturnCampaign: () {},
                onReturnHome: () {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_watch_bonus_ad')),
        );
        await tester.tap(find.byKey(const ValueKey('mission_btn_watch_bonus_ad')));
        await tester.pumpAndSettle();
        expect(game.campaignManager.walletBalance, 500);
        expect(
          find.byKey(const ValueKey('rewarded_bonus_feedback')),
          findsOneWidget,
        );
        game.disposeSession();
        dismissedMonetization.dispose();

        // 2) Verified ad grants +150 once; replay does not duplicate normal reward; navigation works
        final earnedSdk = MockAdSdkGateway(
          rewardedShowResult: const RewardedAdResult(
            shown: true,
            rewardEarned: true,
            rewardAmount: MonetizationService.defaultRewardedBonusCoins,
          ),
        );
        final earnedMonetization = MonetizationService(
          config: AdConfig.test(),
          consentGateway: MockAdConsentGateway(
            initialState: AdConsentState.accepted,
            allowAds: true,
          ),
          sdkGateway: earnedSdk,
        );
        await earnedMonetization.initialize();

        final game2 = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
          monetizationService: earnedMonetization,
        );
        await game2.world.onLoad();
        _completeMissionForTest(game2, m1);
        expect(game2.campaignManager.walletBalance, 500);

        var campaignCalls = 0;
        var homeCalls = 0;

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: MissionCompletedOverlayWidget(
                game: game2,
                onReturnCampaign: () => campaignCalls++,
                onReturnHome: () => homeCalls++,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_watch_bonus_ad')),
        );
        await tester.tap(find.byKey(const ValueKey('mission_btn_watch_bonus_ad')));
        await tester.pumpAndSettle();
        expect(game2.campaignManager.walletBalance, 650);
        expect(find.text('CLAIMED'), findsOneWidget);

        // Navigation to Campaign and Home
        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_completed_select')),
        );
        await tester.tap(find.byKey(const ValueKey('mission_btn_completed_select')));
        await tester.pumpAndSettle();
        expect(campaignCalls, 1);

        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_completed_home')),
        );
        await tester.tap(find.byKey(const ValueKey('mission_btn_completed_home')));
        await tester.pumpAndSettle();
        expect(homeCalls, 1);

        // Replay does not grant duplicate normal reward
        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_replay')),
        );
        await tester.tap(find.byKey(const ValueKey('mission_btn_replay')));
        await tester.pumpAndSettle();
        expect(game2.missionManager.progress.state, MissionState.briefing);
        _completeMissionForTest(game2, m1);
        expect(game2.campaignManager.walletBalance, 650);

        expect(tester.takeException(), isNull);
        game2.disposeSession();
        earnedMonetization.dispose();
      },
    );

    testWidgets(
      'Six-resolution responsive previews for MissionCompletedOverlay',
      (tester) async {
        final outDir = Directory('verification/stage19_5');
        if (!outDir.existsSync()) {
          outDir.createSync(recursive: true);
        }

        final monetization = MonetizationService(
          config: AdConfig.test(),
          consentGateway: MockAdConsentGateway(
            initialState: AdConsentState.accepted,
            allowAds: true,
          ),
          sdkGateway: MockAdSdkGateway(),
        );
        await monetization.initialize();

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
          monetizationService: monetization,
        );
        await game.world.onLoad();
        final m1 = game.campaignManager.config.registry
            .findById('foundation_excavation_01')!;
        _completeMissionForTest(game, m1);

        final configs = <({String name, Size size, double textScale})>[
          (name: '797x360_150pct', size: const Size(797, 360), textScale: 1.5),
          (name: '800x400_135pct', size: const Size(800, 400), textScale: 1.35),
          (name: '1280x720', size: const Size(1280, 720), textScale: 1.0),
          (name: '1920x1080', size: const Size(1920, 1080), textScale: 1.0),
          (name: '2392x1080', size: const Size(2392, 1080), textScale: 1.0),
          (name: '2560x1600', size: const Size(2560, 1600), textScale: 1.0),
        ];

        for (final c in configs) {
          tester.view.physicalSize = c.size;
          tester.view.devicePixelRatio = 1.0;
          final key = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: c.size,
                  textScaler: TextScaler.linear(c.textScale),
                ),
                child: RepaintBoundary(
                  key: key,
                  child: Scaffold(
                    backgroundColor: const Color(0xFF10161E),
                    body: MissionCompletedOverlayWidget(
                      game: game,
                      onReturnCampaign: () {},
                      onReturnHome: () {},
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final bytes = await tester.runAsync(() async {
            final img = await boundary.toImage(pixelRatio: 1.0);
            final data = await img.toByteData(format: ui.ImageByteFormat.png);
            img.dispose();
            return data;
          });
          File('verification/stage19_5/completion_${c.name}.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
        monetization.dispose();
      },
    );
  });
}
