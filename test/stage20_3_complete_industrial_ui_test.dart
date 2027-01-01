import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/features/campaign/campaign_screen.dart';
import 'package:construction_simulator/features/gameplay/loading_screen.dart';
import 'package:construction_simulator/features/gameplay/pause_overlay.dart';
import 'package:construction_simulator/features/garage/garage_screen.dart';
import 'package:construction_simulator/features/home/home_screen.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/features/settings/settings_screen.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/overlays/mission_completed_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.3 — Complete Industrial UI Redesign', () {
    testWidgets(
      'Garage PLAY & Pause buttons fit without clipping at RMX5110 797x360 dp',
      (tester) async {
        tester.view.physicalSize = const Size(2392, 1080);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        // Garage PLAY button visible inside 360 dp viewport without scrolling
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(2392 / 3.0, 1080 / 3.0),
                devicePixelRatio: 3.0,
                disableAnimations: true,
              ),
              child: GarageScreen(
                game: game,
                onBack: () {},
                onPlayMission: (_) {},
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final playRect = tester.getRect(
          find.byKey(const ValueKey('garage_btn_play')),
        );
        expect(playRect.bottom, lessThanOrEqualTo(360.0));
        expect(playRect.top, greaterThanOrEqualTo(0.0));

        // PauseOverlay fits inside 360 dp viewport without clipping
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(2392 / 3.0, 1080 / 3.0),
                devicePixelRatio: 3.0,
                disableAnimations: true,
              ),
              child: Scaffold(
                body: PauseOverlayWidget(
                  game: game,
                  onOpenCampaign: () {},
                  onOpenHome: () {},
                  onOpenSettings: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        for (final k in const [
          'pause_btn_resume',
          'pause_btn_restart',
          'pause_btn_settings',
          'pause_btn_campaign',
          'pause_btn_home',
        ]) {
          final r = tester.getRect(find.byKey(ValueKey(k)));
          expect(r.bottom, lessThanOrEqualTo(360.0), reason: '$k clipped');
          expect(r.top, greaterThanOrEqualTo(0.0), reason: '$k clipped');
        }

        expect(tester.takeException(), isNull);
        game.disposeSession();
      },
    );

    testWidgets(
      'SettingsScreen persists joystickSensitivity slider and toggles cleanly',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final tempDir = Directory.systemTemp.createTempSync('stage20_3_set_');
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

        await tester.pumpWidget(
          MaterialApp(
            home: SettingsScreen(
              game: game,
              settingsController: settings,
              onBack: () {},
            ),
          ),
        );
        await tester.pumpAndSettle();

        final sliderFinder = find.byKey(
          const ValueKey('settings_slider_sensitivity'),
        );
        expect(sliderFinder, findsOneWidget);
        await tester.tapAt(
          tester.getCenter(sliderFinder) + const Offset(300, 0),
        );
        await tester.pumpAndSettle();
        expect(settings.settings.joystickSensitivity, greaterThan(1.0));

        final reloaded = SettingsController(storageDirectory: tempDir);
        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 50));
          await settings.updateSettings(settings.settings);
          await reloaded.initialize();
        });
        expect(
          reloaded.settings.joystickSensitivity,
          settings.settings.joystickSensitivity,
        );

        reloaded.dispose();
        settings.dispose();
        game.disposeSession();
      },
    );

    testWidgets(
      'Six-resolution previews across Home, Garage, Campaign, Loading, Pause, Settings, Completion',
      (tester) async {
        final outDir = Directory('verification/stage20_3');
        if (!outDir.existsSync()) {
          outDir.createSync(recursive: true);
        }

        final settings = SettingsController();
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();
        final m1 = game.campaignManager.config.registry
            .findById('foundation_excavation_01')!;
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

        const configs = <(String, Size, double)>[
          ('rmx5110_2392x1080', Size(2392 / 3.0, 1080 / 3.0), 3.0),
          ('797x360', Size(797, 360), 1.0),
          ('800x400', Size(800, 400), 1.0),
          ('1280x720', Size(1280, 720), 1.0),
          ('1920x1080', Size(1920, 1080), 1.0),
          ('2560x1600', Size(2560, 1600), 1.0),
        ];

        Future<void> snap(
          String name,
          Size logicalSize,
          double dpr,
          Widget widget, {
          bool save = false,
        }) async {
          tester.view.physicalSize = logicalSize * dpr;
          tester.view.devicePixelRatio = dpr;
          final key = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: logicalSize,
                  devicePixelRatio: dpr,
                  disableAnimations: true,
                ),
                child: RepaintBoundary(key: key, child: widget),
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull, reason: name);

          if (save) {
            final boundary = key.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final bytes = await tester.runAsync(() async {
              final img = await boundary.toImage(pixelRatio: 1.0);
              final data = await img.toByteData(format: ui.ImageByteFormat.png);
              img.dispose();
              return data;
            });
            File('verification/stage20_3/$name.png')
                .writeAsBytesSync(bytes!.buffer.asUint8List());
          }
        }

        for (final (cName, sz, dpr) in configs) {
          final save = cName == 'rmx5110_2392x1080' || cName == '1280x720';
          await snap(
            'home_$cName',
            sz,
            dpr,
            HomeScreen(
              game: game,
              onOpenCampaign: () {},
              onOpenGarage: () {},
              onOpenSettings: () {},
              onResumeGame: () {},
            ),
            save: save,
          );
          await snap(
            'garage_$cName',
            sz,
            dpr,
            GarageScreen(game: game, onBack: () {}, onPlayMission: (_) {}),
            save: save,
          );
          await snap(
            'campaign_$cName',
            sz,
            dpr,
            CampaignScreen(
              game: game,
              onBack: () {},
              onLaunchMission: (_) {},
            ),
            save: save,
          );
          await snap(
            'loading_$cName',
            sz,
            dpr,
            LoadingScreen(game: game, onReady: () {}, onBack: () {}),
            save: save,
          );
          await snap(
            'pause_$cName',
            sz,
            dpr,
            Scaffold(
              body: PauseOverlayWidget(
                game: game,
                onOpenCampaign: () {},
                onOpenHome: () {},
                onOpenSettings: () {},
              ),
            ),
            save: save,
          );
          await snap(
            'settings_$cName',
            sz,
            dpr,
            SettingsScreen(
              game: game,
              settingsController: settings,
              onBack: () {},
            ),
            save: save,
          );
          await snap(
            'completion_$cName',
            sz,
            dpr,
            Scaffold(
              body: MissionCompletedOverlayWidget(
                game: game,
                onReturnCampaign: () {},
                onReturnHome: () {},
              ),
            ),
            save: save,
          );
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        settings.dispose();
        game.disposeSession();
      },
    );
  });
}
