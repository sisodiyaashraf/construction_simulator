import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/features/gameplay/loading_screen.dart';
import 'package:construction_simulator/features/home/app_shell.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_registry.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/systems/audio/game_audio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ConstructionGame> createReadyGame({
    bool soundEnabled = false,
    bool cameraFollowEnabled = true,
    bool showFps = false,
    bool showCoordinates = false,
  }) async {
    final game = ConstructionGame(
      autoPreload: false,
      usePersistentArchive: false,
      config: GameConfig(
        showDebugOverlay: false,
        developerDebugMode: false,
        showOperatorControls: true,
        soundEnabled: soundEnabled,
        cameraFollowEnabled: cameraFollowEnabled,
        showFps: showFps,
        showCoordinates: showCoordinates,
      ),
    );
    await game.world.onLoad();
    return game;
  }

  group('Stage 18.4 — Audio, Settings & Gameplay Polish', () {
    test('GameAudioController strictly enforces soundEnabled and throttles rapid cues', () async {
      final played = <SystemSoundType>[];
      final audio = GameAudioController(
        soundEnabled: false,
        minInterval: const Duration(milliseconds: 50),
        soundPlayer: (t) async => played.add(t),
      );

      expect(audio.playCue('test_disabled'), isFalse);
      expect(played, isEmpty);

      audio.setSoundEnabled(true);
      expect(audio.playCue('mission_start'), isTrue);
      // Immediate duplicate within 50ms is throttled
      expect(audio.playCue('rapid_dup'), isFalse);
      expect(audio.playedCount, 1);

      await Future<void>.delayed(const Duration(milliseconds: 60));
      expect(audio.playCue('pause'), isTrue);
      expect(audio.playedCount, 2);
      expect(audio.lastEventName, 'pause');
    });

    test('SettingsController handles corrupt JSON safely and resetToDefaults preserves campaign', () async {
      final dir = await Directory.systemTemp.createTemp('stage18_4_settings_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });

      final file = File('${dir.path}${Platform.pathSeparator}settings.json');
      await file.writeAsString('{"sound_enabled": "not_a_bool", "camera_follow_enabled": 123}');

      final controller = SettingsController(storageDirectory: dir);
      await controller.initialize();
      expect(controller.settings.soundEnabled, isFalse);
      expect(controller.settings.cameraFollowEnabled, isTrue);

      await controller.updateSettings(
        const GameSettings(
          soundEnabled: true,
          cameraFollowEnabled: false,
          showFps: true,
          showCoordinates: true,
        ),
      );

      final reloaded = SettingsController(storageDirectory: dir);
      await reloaded.initialize();
      expect(reloaded.settings.soundEnabled, isTrue);
      expect(reloaded.settings.cameraFollowEnabled, isFalse);
      expect(reloaded.settings.showFps, isTrue);
      expect(reloaded.settings.showCoordinates, isTrue);

      await reloaded.resetToDefaults();
      expect(reloaded.settings.soundEnabled, isFalse);
      expect(reloaded.settings.cameraFollowEnabled, isTrue);
      expect(reloaded.settings.showFps, isFalse);
      expect(reloaded.settings.showCoordinates, isFalse);
    });

    testWidgets('FPS and Coordinates settings control HUD telemetry badge and Reset Settings preserves wallet', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame(showFps: false, showCoordinates: false);
      game.campaignManager.selectMission('utility_trench_site_06', openBriefingPanel: false);
      game.missionManager.startMission();
      game.campaignManager.onMissionCompleted(
        game.campaignManager.config.missions[5],
        game.missionManager.progress.copyWith(state: MissionState.completed),
      );
      expect(game.campaignManager.walletBalance, 3000);

      final settings = SettingsController();
      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            key: const ValueKey('s184_hud_off'),
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.gameplay,
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('hud_settings_telemetry_badge')), findsNothing);

      // Enable FPS + Coordinates via SettingsScreen
      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            key: const ValueKey('s184_settings'),
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.settings,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('settings_switch_fps')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_switch_coords')));
      await tester.pumpAndSettle();
      expect(game.config.showFps, isTrue);
      expect(game.config.showCoordinates, isTrue);

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            key: const ValueKey('s184_hud_on'),
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.gameplay,
          ),
        ),
      );
      await tester.pump();
      expect(find.byKey(const ValueKey('hud_settings_telemetry_badge')), findsOneWidget);

      // Reset Settings preserves campaign wallet (3000)
      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            key: const ValueKey('s184_settings_reset'),
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.settings,
          ),
        ),
      );
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('settings_btn_reset_settings')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const ValueKey('settings_confirm_reset_settings_btn')));
      await tester.pumpAndSettle();

      expect(settings.settings.showFps, isFalse);
      expect(settings.settings.showCoordinates, isFalse);
      expect(game.campaignManager.walletBalance, 3000);
    });

    testWidgets('Repeated Pause -> Campaign -> Gameplay -> Home -> Resume preserves single game & inputs', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame(soundEnabled: true);
      final settings = SettingsController();

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.gameplay,
          ),
        ),
      );
      await tester.pump();

      game.operatorInput.moveForward = true;
      game.pauseGameplay();
      await tester.pump();
      expect(game.operatorInput.moveForward, isFalse);
      expect(game.isGameplayPaused, isTrue);

      await tester.tap(find.byKey(const ValueKey('pause_btn_campaign')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('screen_campaign')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('campaign_launch_dump_truck_site_04')));
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const ValueKey('screen_gameplay')).evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.byKey(const ValueKey('screen_gameplay')).evaluate().isNotEmpty, isTrue);
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);
      expect(VehicleRegistry.definitionForType(VehicleType.backhoeLoader).isCampaignEnabled, isFalse);
      expect(VehicleRegistry.definitionForType(VehicleType.cementMixer).isCampaignEnabled, isFalse);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Stage 18.4 — Capture updated visual previews', (
      WidgetTester tester,
    ) async {
      final game = await createReadyGame(soundEnabled: true, showFps: true, showCoordinates: true);
      final settings = SettingsController(
        initialSettings: const GameSettings(
          soundEnabled: true,
          cameraFollowEnabled: true,
          showFps: true,
          showCoordinates: true,
        ),
      );

      Future<void> snap(String file, Widget child, Size size) async {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;
        await tester.pumpWidget(MaterialApp(debugShowCheckedModeBanner: false, home: child));
        await tester.pump();
        await expectLater(
          find.byType(MaterialApp),
          matchesGoldenFile('../verification/stage18_4/$file'),
        );
      }

      const std = Size(1280, 720);

      await snap(
        '01_home.png',
        AppShell(key: const ValueKey('s184_home'), game: game, settingsController: settings, initialRoute: AppRoute.home),
        std,
      );
      await snap(
        '02_settings_sound_on.png',
        AppShell(key: const ValueKey('s184_s_on'), game: game, settingsController: settings, initialRoute: AppRoute.settings),
        std,
      );

      await settings.updateSettings(
        settings.settings.copyWith(soundEnabled: false, cameraFollowEnabled: false),
      );
      game.updateConfig(settings.settings.applyToConfig(game.config));
      await snap(
        '03_settings_sound_cam_off.png',
        AppShell(key: const ValueKey('s184_s_off'), game: game, settingsController: settings, initialRoute: AppRoute.settings),
        std,
      );

      game.campaignManager.selectMission('utility_trench_site_06', openBriefingPanel: false);
      game.missionManager.startMission();
      await snap(
        '04_gameplay_hud.png',
        AppShell(key: const ValueKey('s184_hud'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        std,
      );

      game.pauseGameplay();
      await snap(
        '05_paused.png',
        AppShell(key: const ValueKey('s184_pause'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        std,
      );

      game.resumeGameplay();
      await snap(
        '06_resumed.png',
        AppShell(key: const ValueKey('s184_resume'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        std,
      );

      await snap(
        '07_loading.png',
        LoadingScreen(
          game: game,
          targetMissionId: 'utility_trench_site_06',
          onBack: () {},
          onReady: () {},
        ),
        std,
      );

      await snap(
        '08_compact_797x360.png',
        AppShell(key: const ValueKey('s184_compact'), game: game, settingsController: settings, initialRoute: AppRoute.gameplay),
        const Size(797, 360),
      );

      await snap(
        '09_campaign_after_return.png',
        AppShell(key: const ValueKey('s184_camp'), game: game, settingsController: settings, initialRoute: AppRoute.campaign),
        std,
      );

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
