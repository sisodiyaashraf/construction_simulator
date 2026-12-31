import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/features/campaign/campaign_screen.dart';
import 'package:construction_simulator/features/home/app_shell.dart';
import 'package:construction_simulator/features/home/home_screen.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_registry.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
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

  group('Stage 19.6 — Complete Game UI Integration & Final Polish', () {
    testWidgets(
      'All 10 AppShell navigation journeys, campaign/vehicle integrity, settings persistence, and reduced motion',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final tempDir = Directory.systemTemp.createTempSync('stage19_6_');
        addTearDown(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          try {
            if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
          } catch (_) {}
        });

        final settings = SettingsController(storageDirectory: tempDir);
        await tester.runAsync(() => settings.initialize());

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        // Verify 30 missions unlocked & 5 active / 2 paused vehicles
        expect(game.campaignManager.config.registry.count, 30);
        expect(
          game.campaignManager.uiNotifier.value.cards
              .every((c) => c.entry.unlocked),
          isTrue,
        );
        expect(
          VehicleRegistry.catalog
              .where((v) => v.isCampaignEnabled)
              .map((v) => v.type)
              .toSet(),
          const {
            VehicleType.excavator,
            VehicleType.dumpTruck,
            VehicleType.telehandler,
            VehicleType.heavyHaul,
            VehicleType.mobileCrane,
          },
        );
        expect(
          VehicleRegistry.catalog
              .where((v) => !v.isCampaignEnabled)
              .map((v) => v.type)
              .toSet(),
          const {
            VehicleType.backhoeLoader,
            VehicleType.cementMixer,
          },
        );

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(1280, 720),
                disableAnimations: true,
              ),
              child: AppShell(
                game: game,
                settingsController: settings,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Journey 10: Main Menu -> Settings -> Change Setting -> Leave -> Return -> Verify Persistence
        await tester.tap(find.byKey(const ValueKey('home_btn_settings')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('screen_settings')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('settings_switch_fps')));
        await tester.pumpAndSettle();
        expect(settings.settings.showFps, isTrue);

        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('screen_home')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('home_btn_settings')));
        await tester.pumpAndSettle();
        expect(settings.settings.showFps, isTrue);
        await tester.tap(find.byIcon(Icons.arrow_back));
        await tester.pumpAndSettle();

        // Journey 1: Main Menu -> Garage -> Select Vehicle (Dump Truck) -> Play -> Gameplay
        await tester.ensureVisible(find.byKey(const ValueKey('home_btn_garage')));
        await tester.tap(
          find.byKey(const ValueKey('home_btn_garage')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('screen_garage')), findsOneWidget);

        await tester.tap(find.byKey(const ValueKey('garage_card_dump_truck')));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('garage_btn_play')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const ValueKey('screen_gameplay')), findsOneWidget);
        expect(
          game.world.vehicleManager.activeVehicleType,
          VehicleType.dumpTruck,
        );

        // Journey 3: Gameplay -> Pause -> Resume
        game.pauseGameplay();
        await tester.pump(const Duration(milliseconds: 250));
        expect(find.byKey(const ValueKey('pause_btn_resume')), findsOneWidget);
        await tester.tap(find.byKey(const ValueKey('pause_btn_resume')));
        await tester.pump(const Duration(milliseconds: 100));
        expect(game.isGameplayPaused, isFalse);

        // Journey 4: Gameplay -> Pause -> Restart -> Same Mission
        final activeBeforeRestart = game.campaignManager.selectedMissionId;
        game.pauseGameplay();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const ValueKey('pause_btn_restart')));
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const ValueKey('pause_confirm_restart_btn')));
        await tester.pump(const Duration(milliseconds: 250));
        expect(game.campaignManager.selectedMissionId, activeBeforeRestart);
        expect(game.isGameplayPaused, isFalse);

        // Journey 5: Gameplay -> Pause -> Campaign
        game.pauseGameplay();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const ValueKey('pause_btn_campaign')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('screen_campaign')), findsOneWidget);

        // Journey 2: Campaign -> Select Mission 01 -> Briefing -> Play
        await tester.tap(
          find.byKey(const ValueKey('campaign_card_foundation_excavation_01')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('campaign_briefing_play_btn')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.byKey(const ValueKey('screen_gameplay')), findsOneWidget);
        expect(
          game.world.vehicleManager.activeVehicleType,
          VehicleType.excavator,
        );

        // Journey 6: Gameplay -> Pause -> Home
        game.pauseGameplay();
        await tester.pump(const Duration(milliseconds: 250));
        await tester.tap(find.byKey(const ValueKey('pause_btn_home')));
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('screen_home')), findsOneWidget);

        // Journeys 7, 8, 9: Mission Completion -> Replay / Missions / Home
        await tester.tap(
          find.byKey(const ValueKey('home_btn_play_campaign')),
          warnIfMissed: false,
        );
        await tester.pumpAndSettle();
        await tester.tap(
          find.byKey(const ValueKey('campaign_card_foundation_excavation_01')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('campaign_briefing_play_btn')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));

        final m1 = game.campaignManager.config.registry
            .findById('foundation_excavation_01')!;
        _completeMissionForTest(game, m1);
        await tester.pump(const Duration(milliseconds: 300));
        expect(find.text('MISSION COMPLETED'), findsOneWidget);
        expect(game.campaignManager.walletBalance, 500);

        // Journey 7: Mission Completion -> Replay -> Same Mission (no duplicate reward)
        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_replay')),
        );
        await tester.tap(find.byKey(const ValueKey('mission_btn_replay')));
        await tester.pump(const Duration(milliseconds: 300));
        expect(
          game.campaignManager.selectedMissionId,
          'foundation_excavation_01',
        );
        expect(game.missionManager.progress.state, MissionState.briefing);

        // Journey 8: Mission Completion -> Missions -> Campaign
        _completeMissionForTest(game, m1);
        await tester.pump(const Duration(milliseconds: 300));
        expect(game.campaignManager.walletBalance, 500);
        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_completed_select')),
        );
        await tester.tap(
          find.byKey(const ValueKey('mission_btn_completed_select')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('screen_campaign')), findsOneWidget);

        // Journey 9: Mission Completion -> Home
        await tester.tap(
          find.byKey(const ValueKey('campaign_card_foundation_excavation_01')),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const ValueKey('campaign_briefing_play_btn')));
        await tester.pump();
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
        await tester.pump(const Duration(milliseconds: 300));
        await tester.pump(const Duration(milliseconds: 300));
        _completeMissionForTest(game, m1);
        await tester.pump(const Duration(milliseconds: 300));
        await tester.ensureVisible(
          find.byKey(const ValueKey('mission_btn_completed_home')),
        );
        await tester.tap(
          find.byKey(const ValueKey('mission_btn_completed_home')),
        );
        await tester.pumpAndSettle();
        expect(find.byKey(const ValueKey('screen_home')), findsOneWidget);
        expect(game.campaignManager.walletBalance, 500);

        expect(tester.takeException(), isNull);
        settings.dispose();
        game.disposeSession();
      },
    );

    testWidgets(
      'Six-resolution responsive integration previews for Home and Campaign',
      (tester) async {
        final outDir = Directory('verification/stage19_6');
        if (!outDir.existsSync()) {
          outDir.createSync(recursive: true);
        }

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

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

          final homeKey = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: c.size,
                  textScaler: TextScaler.linear(c.textScale),
                  disableAnimations: true,
                ),
                child: RepaintBoundary(
                  key: homeKey,
                  child: HomeScreen(
                    game: game,
                    onOpenCampaign: () {},
                    onOpenGarage: () {},
                    onOpenSettings: () {},
                    onResumeGame: () {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final homeBoundary =
              homeKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final homeBytes = await tester.runAsync(() async {
            final img = await homeBoundary.toImage(pixelRatio: 1.0);
            final data = await img.toByteData(format: ui.ImageByteFormat.png);
            img.dispose();
            return data;
          });
          File('verification/stage19_6/home_${c.name}.png')
              .writeAsBytesSync(homeBytes!.buffer.asUint8List());

          final campKey = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: c.size,
                  textScaler: TextScaler.linear(c.textScale),
                  disableAnimations: true,
                ),
                child: RepaintBoundary(
                  key: campKey,
                  child: CampaignScreen(
                    game: game,
                    onBack: () {},
                    onLaunchMission: (_) {},
                  ),
                ),
              ),
            ),
          );
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);

          final campBoundary =
              campKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final campBytes = await tester.runAsync(() async {
            final img = await campBoundary.toImage(pixelRatio: 1.0);
            final data = await img.toByteData(format: ui.ImageByteFormat.png);
            img.dispose();
            return data;
          });
          File('verification/stage19_6/campaign_${c.name}.png')
              .writeAsBytesSync(campBytes!.buffer.asUint8List());
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
      },
    );
  });
}
