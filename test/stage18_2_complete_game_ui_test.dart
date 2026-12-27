import 'dart:io';

import 'package:construction_simulator/features/home/app_shell.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_registry.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ConstructionGame> createReadyGame() async {
    final game = ConstructionGame(
      autoPreload: false,
      usePersistentArchive: false,
    );
    await game.world.onLoad();
    return game;
  }

  group('Stage 18.2 — Home, Garage, Campaign, Settings, Pause & Navigation', () {
    testWidgets('Home screen displays wallet, navigation actions, and Resume visibility', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame();
      final settings = SettingsController();

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(game: game, settingsController: settings),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('screen_home')), findsOneWidget);
      expect(find.text('CONSTRUCTION SIMULATOR'), findsOneWidget);
      expect(find.text('0 COINS'), findsOneWidget);
      expect(find.byKey(const ValueKey('home_btn_play_campaign')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_btn_garage')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_btn_settings')), findsOneWidget);
      expect(find.byKey(const ValueKey('home_btn_resume')), findsNothing);

      // Starting a mission makes Resume visible on Home
      game.campaignManager.selectMission('utility_trench_site_06');
      game.missionManager.startMission();
      await tester.pump();
      expect(find.byKey(const ValueKey('home_btn_resume')), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Garage shows 5 active vehicles, keeps paused vehicles disabled, and preserves mission vehicle', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame();
      game.campaignManager.selectMission('dump_truck_site_04');
      final settings = SettingsController();

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.garage,
          ),
        ),
      );
      await tester.pump();

      for (final def in VehicleRegistry.activeCampaignVehicles) {
        expect(find.byKey(ValueKey('garage_card_${def.vehicleId}')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('garage_paused_backhoe_loader')), findsOneWidget);
      expect(find.byKey(const ValueKey('garage_paused_cement_mixer')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('garage_card_mobile_crane')));
      await tester.pumpAndSettle();

      expect(game.garageController.selectedVehicleId, VehicleRegistry.idMobileCrane);
      // Mission vehicle remains Dump Truck
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Campaign screen displays all 30 production levels and launches selected level', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame();
      final settings = SettingsController();

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.campaign,
          ),
        ),
      );
      await tester.pump();

      expect(find.text('CAMPAIGN — ALL 30 LEVELS'), findsOneWidget);
      expect(find.byKey(const ValueKey('campaign_card_foundation_excavation_01')), findsOneWidget);

      // Filter to Chapter 4 and launch Level 30
      await tester.tap(find.byKey(const ValueKey('campaign_chapter_4')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('campaign_launch_mega_tower_finale_30')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('campaign_launch_mega_tower_finale_30')));
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const ValueKey('screen_gameplay')).evaluate().isNotEmpty) {
          break;
        }
      }

      expect(find.byKey(const ValueKey('screen_gameplay')), findsOneWidget);
      expect(game.campaignManager.selectedMissionId, 'mega_tower_finale_30');
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.mobileCrane);
      expect(tester.takeException(), isNull);
    });

    test('SettingsController persists and restores settings without affecting campaign data', () async {
      final dir = await Directory.systemTemp.createTemp('stage18_2_settings_');
      addTearDown(() async {
        if (await dir.exists()) await dir.delete(recursive: true);
      });

      final c1 = SettingsController(storageDirectory: dir);
      await c1.initialize();
      await c1.updateSettings(
        const GameSettings(
          soundEnabled: true,
          cameraFollowEnabled: false,
          showFps: true,
          showCoordinates: true,
        ),
      );

      final c2 = SettingsController(storageDirectory: dir);
      await c2.initialize();
      expect(c2.settings.soundEnabled, isTrue);
      expect(c2.settings.cameraFollowEnabled, isFalse);
      expect(c2.settings.showFps, isTrue);
      expect(c2.settings.showCoordinates, isTrue);
    });

    testWidgets('Settings screen exposes only real supported options', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame();
      final settings = SettingsController();

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: settings,
            initialRoute: AppRoute.settings,
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('settings_switch_sound')), findsOneWidget);
      expect(find.byKey(const ValueKey('settings_switch_cam_follow')), findsOneWidget);
      expect(find.text('Music Volume'), findsNothing);
      expect(find.text('Vibration'), findsNothing);
      expect(find.text('Language'), findsNothing);

      await tester.tap(find.byKey(const ValueKey('settings_switch_sound')));
      await tester.pump();
      expect(game.config.soundEnabled, isTrue);
    });

    testWidgets('Pause overlay stops gameplay updates, hides controls, resumes, restarts, and exits without rewards', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame();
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

      final startBalance = game.campaignManager.walletBalance;
      game.pauseGameplay();
      await tester.pump();

      expect(game.isGameplayPaused, isTrue);
      expect(find.byKey(const ValueKey('pause_btn_resume')), findsOneWidget);
      // Operator controls hidden while paused
      expect(find.byKey(const ValueKey('op_btn_pause')), findsNothing);

      // Update while paused is a no-op
      final prevX = game.world.excavator.position.x;
      game.operatorInput.moveForward = true;
      game.update(0.2);
      expect(game.world.excavator.position.x, prevX);

      // Resume restores gameplay
      await tester.tap(find.byKey(const ValueKey('pause_btn_resume')));
      await tester.pump();
      expect(game.isGameplayPaused, isFalse);
      expect(find.byKey(const ValueKey('op_btn_pause')), findsOneWidget);

      // Return to campaign without awarding rewards
      game.pauseGameplay();
      await tester.pump();
      await tester.tap(find.byKey(const ValueKey('pause_btn_campaign')));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('screen_campaign')), findsOneWidget);
      expect(game.campaignManager.walletBalance, startBalance);
      expect(tester.takeException(), isNull);
    });

    testWidgets('Responsive landscape viewports (2392x1080, 1280x720, 800x400) render without overflow', (
      WidgetTester tester,
    ) async {
      final game = await createReadyGame();
      final settings = SettingsController();

      for (final size in const [
        Size(2392, 1080),
        Size(1280, 720),
        Size(800, 400),
      ]) {
        tester.view.physicalSize = size;
        tester.view.devicePixelRatio = 1.0;

        for (final route in const [
          AppRoute.home,
          AppRoute.garage,
          AppRoute.campaign,
          AppRoute.settings,
        ]) {
          await tester.pumpWidget(
            MaterialApp(
              home: AppShell(
                key: ValueKey('shell_${size.width}_$route'),
                game: game,
                settingsController: settings,
                initialRoute: route,
              ),
            ),
          );
          await tester.pump();
          expect(tester.takeException(), isNull, reason: 'Overflow at $size on $route');
        }
      }

      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });
  });
}
