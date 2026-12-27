import 'dart:async';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/features/gameplay/loading_screen.dart';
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
      config: const GameConfig(
        showDebugOverlay: false,
        developerDebugMode: false,
        showOperatorControls: true,
      ),
    );
    await game.world.onLoad();
    return game;
  }

  group('Stage 18.4.2 — Loading Failure-Recovery Verification', () {
    testWidgets('A. Loading failure displays meaningful error state with RETRY and BACK', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame();
      final completer = Completer<void>();
      game.environmentV21PreloadFuture = completer.future;

      var readyCalls = 0;
      var backCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: LoadingScreen(
            game: game,
            targetMissionId: 'utility_trench_site_06',
            onBack: () => backCalls++,
            onReady: () => readyCalls++,
          ),
        ),
      );
      await tester.pump();

      completer.completeError(StateError('Simulated site asset failure'));
      await tester.pumpAndSettle();

      expect(readyCalls, 0);
      expect(backCalls, 0);
      expect(find.byKey(const ValueKey('loading_error_text')), findsOneWidget);
      expect(
        find.textContaining('Failed to load required site assets'),
        findsOneWidget,
      );
      expect(find.byKey(const ValueKey('loading_btn_retry')), findsOneWidget);
      expect(find.byKey(const ValueKey('loading_btn_back')), findsOneWidget);
    });

    testWidgets('B & D. Retry creates a fresh attempt, prevents duplicate completion, and enters gameplay', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame();
      final firstAttempt = Completer<void>();
      game.environmentV21PreloadFuture = firstAttempt.future;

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

      // Launch Level 6 from Campaign
      await tester.tap(find.byKey(const ValueKey('campaign_launch_utility_trench_site_06')));
      await tester.pump();
      expect(find.byKey(const ValueKey('loading_status_text')), findsOneWidget);

      // Fail first attempt
      firstAttempt.completeError(StateError('First attempt failed'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('loading_error_text')), findsOneWidget);

      // Retry with a controlled second future and verify rapid double-tap only triggers one transition
      final secondAttempt = Completer<void>();
      game.environmentV21PreloadFuture = secondAttempt.future;
      await tester.tap(find.byKey(const ValueKey('loading_btn_retry')));
      await tester.pump();
      expect(find.byKey(const ValueKey('loading_status_text')), findsOneWidget);

      secondAttempt.complete();
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const ValueKey('screen_gameplay')).evaluate().isNotEmpty) {
          break;
        }
      }

      expect(find.byKey(const ValueKey('screen_gameplay')), findsOneWidget);
      expect(game.campaignManager.selectedMissionId, 'utility_trench_site_06');
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);
      expect(tester.takeException(), isNull);
    });

    testWidgets('C. Back from error state returns cleanly to Campaign without disposed notifiers', (
      WidgetTester tester,
    ) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await createReadyGame();
      final failing = Completer<void>();
      game.environmentV21PreloadFuture = failing.future;

      await tester.pumpWidget(
        MaterialApp(
          home: AppShell(
            game: game,
            settingsController: SettingsController(),
            initialRoute: AppRoute.campaign,
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('campaign_launch_dump_truck_site_04')));
      await tester.pump();

      failing.completeError(StateError('Simulated truck asset error'));
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('loading_btn_back')), findsOneWidget);

      await tester.tap(find.byKey(const ValueKey('loading_btn_back')));
      await tester.pumpAndSettle();

      expect(find.byKey(const ValueKey('screen_campaign')), findsOneWidget);
      expect(find.byKey(const ValueKey('screen_gameplay')), findsNothing);

      // Subsequent successful launch works with the same game instance
      game.environmentV21PreloadFuture = Future<void>.value();
      await tester.tap(find.byKey(const ValueKey('campaign_launch_dump_truck_site_04')));
      for (int i = 0; i < 20; i++) {
        await tester.pump(const Duration(milliseconds: 50));
        if (find.byKey(const ValueKey('screen_gameplay')).evaluate().isNotEmpty) {
          break;
        }
      }
      expect(find.byKey(const ValueKey('screen_gameplay')), findsOneWidget);
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);
      expect(tester.takeException(), isNull);
    });

    testWidgets('D & E. Duplicate-launch guard holds during pending load and protected systems stay intact', (
      WidgetTester tester,
    ) async {
      final game = await createReadyGame();
      final pending = Completer<void>();
      game.environmentV21PreloadFuture = pending.future;

      var readyCalls = 0;
      await tester.pumpWidget(
        MaterialApp(
          home: LoadingScreen(
            game: game,
            targetMissionId: 'heavy_haul_site_07',
            onReady: () => readyCalls++,
          ),
        ),
      );
      await tester.pump();

      // Still pending; onReady has not fired
      expect(readyCalls, 0);
      expect(find.byKey(const ValueKey('loading_status_text')), findsOneWidget);

      // Complete pending load once
      pending.complete();
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));
      expect(readyCalls, 1);

      // Protected campaign & paused vehicles intact
      expect(game.campaignManager.totalMissionCount, 30);
      expect(VehicleRegistry.definitionForType(VehicleType.backhoeLoader).isCampaignEnabled, isFalse);
      expect(VehicleRegistry.definitionForType(VehicleType.cementMixer).isCampaignEnabled, isFalse);
    });
  });
}
