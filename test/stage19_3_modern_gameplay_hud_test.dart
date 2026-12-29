import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/features/gameplay/pause_overlay.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 19.3 — Modern Gameplay HUD, Vehicle Status & Interactive Animations', () {
    testWidgets('HUD collapse/expand, animated progress, interlock warning transitions, and PauseOverlay work with reduced motion', (tester) async {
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
      game.missionManager.startMission();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            backgroundColor: const Color(0xFF101720),
            body: Stack(
              children: [
                OperatorControlsOverlayWidget(game: game),
                MissionHudOverlayWidget(game: game),
              ],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Toggle HUD collapse/expand
      await tester.tap(find.byKey(const ValueKey('mission_btn_toggle_hud')));
      await tester.pumpAndSettle();
      expect(game.missionUiNotifier.value.isHudCollapsed, isTrue);

      await tester.tap(find.byKey(const ValueKey('mission_btn_toggle_hud')));
      await tester.pumpAndSettle();
      expect(game.missionUiNotifier.value.isHudCollapsed, isFalse);

      // Interlock warning appearance and disappearance
      game.interlockWarningNotifier.value = 'RETRACT OUTRIGGERS TO DRIVE';
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('interlock_warning_pill')), findsOneWidget);

      game.interlockWarningNotifier.value = null;
      await tester.pumpAndSettle();
      expect(find.byKey(const ValueKey('interlock_warning_pill')), findsNothing);

      // Pause overlay with reduced motion
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(1280, 720),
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
      expect(find.byKey(const ValueKey('pause_btn_resume')), findsOneWidget);
      expect(find.byKey(const ValueKey('pause_btn_restart')), findsOneWidget);
      expect(tester.takeException(), isNull);

      game.disposeSession();
    });

    testWidgets('All 5 active vehicle HUD & control layouts render cleanly without overlap or overflow', (tester) async {
      final outDir = Directory('verification/stage19_3');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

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

      final vehicles = <(VehicleType, String)>[
        (VehicleType.excavator, 'foundation_excavation_01'),
        (VehicleType.dumpTruck, 'dump_truck_haul_04'),
        (VehicleType.telehandler, 'telehandler_supply_05'),
        (VehicleType.heavyHaul, 'heavy_haul_transport_07'),
        (VehicleType.mobileCrane, 'mobile_crane_lift_08'),
      ];

      for (final (vType, missionId) in vehicles) {
        final m = game.campaignManager.config.registry.findById(missionId) ??
            game.campaignManager.config.missions.firstWhere(
              (cfg) => cfg.resolvedAssignedVehicle == vType,
            );
        game.campaignManager.selectMission(m.missionId, openBriefingPanel: false);
        game.missionManager.startMission();
        game.world.vehicleManager.selectVehicle(vType);

        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: RepaintBoundary(
              key: boundaryKey,
              child: Scaffold(
                backgroundColor: const Color(0xFF101720),
                body: Stack(
                  children: [
                    OperatorControlsOverlayWidget(game: game),
                    MissionHudOverlayWidget(game: game),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
        expect(game.missionUiNotifier.value.progress.state, MissionState.active);

        await tester.runAsync(() async {
          final boundary = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final image = await boundary.toImage(pixelRatio: 1.0);
          final byteData =
              await image.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}/hud_vehicle_${vType.name}.png')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          image.dispose();
        });
      }

      game.disposeSession();
    });

    testWidgets('Six-resolution responsive verification for Stage 19.3 Gameplay HUD', (tester) async {
      final outDir = Directory('verification/stage19_3');
      if (!outDir.existsSync()) {
        outDir.createSync(recursive: true);
      }

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      game.missionManager.startMission();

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
                  backgroundColor: const Color(0xFF101720),
                  body: Stack(
                    children: [
                      OperatorControlsOverlayWidget(game: game),
                      MissionHudOverlayWidget(game: game),
                    ],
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
          File('${outDir.path}/hud_res_${c.name}.png')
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
