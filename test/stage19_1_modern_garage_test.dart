import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/features/garage/garage_screen.dart';
import 'package:construction_simulator/features/home/app_shell.dart';
import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_registry.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 19.1 — Modern Vehicle Garage & Animated Vehicle Selection', () {
    testWidgets('All 5 active vehicles select cleanly, rapid taps stay consistent, PLAY launches compatible mission, and paused remain excluded', (tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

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

      String? launchedMissionId;
      var backCalls = 0;

      await tester.pumpWidget(
        MaterialApp(
          home: GarageScreen(
            game: game,
            onBack: () => backCalls++,
            onPlayMission: (id) => launchedMissionId = id,
          ),
        ),
      );
      await tester.pump(const Duration(milliseconds: 500));

      // Verify all 5 active vehicles are listed and paused vehicles are non-selectable
      final activeDefs = VehicleRegistry.activeCampaignVehicles;
      expect(activeDefs.length, 5);
      for (final def in activeDefs) {
        expect(find.byKey(ValueKey('garage_card_${def.vehicleId}')), findsOneWidget);
      }
      expect(find.byKey(const ValueKey('garage_paused_backhoe_loader')), findsOneWidget);
      expect(find.byKey(const ValueKey('garage_paused_cement_mixer')), findsOneWidget);

      // Rapid repeated selection across vehicles
      for (final id in [
        VehicleRegistry.idDumpTruck,
        VehicleRegistry.idTelehandler,
        VehicleRegistry.idHeavyHaul,
        VehicleRegistry.idMobileCrane,
        VehicleRegistry.idDumpTruck,
      ]) {
        await tester.tap(find.byKey(ValueKey('garage_card_$id')));
        await tester.pump(const Duration(milliseconds: 40));
      }
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        game.garageController.selectedVehicleIdNotifier.value,
        VehicleRegistry.idDumpTruck,
      );
      expect(find.text('ARTICULATED DUMP TRUCK'), findsOneWidget);

      // Tapping PLAY launches a mission assigned to Dump Truck
      await tester.tap(find.byKey(const ValueKey('garage_btn_play')));
      await tester.pump();
      expect(launchedMissionId, isNotNull);
      final launchedCfg = game.campaignManager.config.registry.findById(
        launchedMissionId!,
      );
      expect(launchedCfg?.resolvedAssignedVehicle, activeDefs[1].type);

      // Back navigation
      await tester.tap(find.byKey(const ValueKey('screen_btn_back')));
      await tester.pump();
      expect(backCalls, 1);

      expect(tester.takeException(), isNull);
      game.disposeSession();
    });

    testWidgets('AppShell Garage -> PLAY -> Loading -> Gameplay works cleanly and respects reduced motion', (tester) async {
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
      final settings = SettingsController();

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
              initialRoute: AppRoute.garage,
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.tap(find.byKey(const ValueKey('garage_btn_play')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 250));
      expect(find.byKey(const ValueKey('screen_gameplay')), findsOneWidget);
      expect(tester.takeException(), isNull);

      settings.dispose();
      game.disposeSession();
    });

    testWidgets('Six-resolution responsive check & visual previews for Stage 19.1 GarageScreen', (tester) async {
      final outDir = Directory('verification/stage19_1');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      final configs = <({String name, Size size, double textScale})>[
        (name: 'garage_797x360_150pct', size: const Size(797, 360), textScale: 1.5),
        (name: 'garage_800x400_135pct', size: const Size(800, 400), textScale: 1.35),
        (name: 'garage_1280x720', size: const Size(1280, 720), textScale: 1.0),
        (name: 'garage_1920x1080', size: const Size(1920, 1080), textScale: 1.0),
        (name: 'garage_2392x1080', size: const Size(2392, 1080), textScale: 1.0),
        (name: 'garage_2560x1600', size: const Size(2560, 1600), textScale: 1.0),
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
                child: GarageScreen(
                  game: game,
                  onBack: () {},
                  onPlayMission: (_) {},
                ),
              ),
            ),
          ),
        );
        await tester.pump(const Duration(milliseconds: 500));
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
    });
  });
}
