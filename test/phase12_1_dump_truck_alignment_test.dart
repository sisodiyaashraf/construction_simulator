import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_parts.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 12.1 — Dump Truck Visual Assembly Alignment & In-Game Validation', () {
    testWidgets(
        'Aligns front wheel, cabin, chassis, front/rear mudguards, and captures 7 real-game screenshots',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final boundaryKey = GlobalKey();
      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
        missionConfig: MissionConfig.mission04MultiObjectiveSite(),
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: true,
          cameraFollowEnabled: false,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: RepaintBoundary(
              key: boundaryKey,
              child: GameWidget<ConstructionGame>(
                game: game,
                overlayBuilderMap: {
                  GameConstants.operatorOverlayKey: (context, g) =>
                      OperatorControlsOverlayWidget(game: g),
                },
                initialActiveOverlays: const [GameConstants.operatorOverlayKey],
              ),
            ),
          ),
        ),
      );

      for (int i = 0; i < 300 && !game.world.isReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.world.isReady, isTrue);

      game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);
      final dt = game.world.dumpTruck;
      expect(dt.hasModularRig, isTrue);

      // 1. Verify exact rigid-chassis hub-to-wheel center alignment
      final chOrigin = dt.chassisPart!.position;
      final frontHubWorldX =
          chOrigin.x + 1803.0 * DumpTruckGeometrySpec.chassisMasterScale * DumpTruckGeometrySpec.worldScale;
      final rearFwdHubWorldX =
          chOrigin.x + 735.0 * DumpTruckGeometrySpec.chassisMasterScale * DumpTruckGeometrySpec.worldScale;
      final rearAftHubWorldX =
          chOrigin.x + 335.0 * DumpTruckGeometrySpec.chassisMasterScale * DumpTruckGeometrySpec.worldScale;

      expect(dt.frontWheelPart!.position.x, closeTo(frontHubWorldX, 1e-3));
      expect(dt.rearFrontWheelPart!.position.x, closeTo(rearFwdHubWorldX, 1e-3));
      expect(dt.rearBackWheelPart!.position.x, closeTo(rearAftHubWorldX, 1e-3));

      // 2. Verify cabin arch center matches front wheel horizontally & rests closely above tyre
      final cabOrigin = dt.cabinPart!.position;
      final cabArchCenterX =
          cabOrigin.x + 294.0 * DumpTruckGeometrySpec.cabinMasterScale * DumpTruckGeometrySpec.worldScale;
      final cabArchCenterY =
          cabOrigin.y + 1690.0 * DumpTruckGeometrySpec.cabinMasterScale * DumpTruckGeometrySpec.worldScale;
      expect(cabArchCenterX, closeTo(dt.frontWheelPart!.position.x, 1e-3));
      expect(
        (cabArchCenterY - dt.frontWheelPart!.position.y).abs(),
        lessThan(2.0),
      );

      // 3. Verify front mudguard enabled, behind cabin, and concentrically centered around front wheel
      expect(dt.showExteriorFrontMudguard, isTrue);
      expect(dt.frontMudguardPart!.isEnabled, isTrue);
      expect(dt.frontMudguardPart!.priority, lessThan(dt.cabinPart!.priority));
      final fmOrigin = dt.frontMudguardPart!.position;
      final fmArchX =
          fmOrigin.x + 266.0 * DumpTruckGeometrySpec.frontMudguardMasterScale * DumpTruckGeometrySpec.worldScale;
      expect((fmArchX - dt.frontWheelPart!.position.x).abs(), lessThan(1.0));

      // 4. Verify rear tandem mudguard arch spacing matches chassis tandem hubs
      final rmLeftX =
          dt.rearMudguardPart!.position.x + 242.0 * DumpTruckGeometrySpec.rearMudguardMasterScale * DumpTruckGeometrySpec.worldScale;
      final rmRightX =
          dt.rearMudguardPart!.position.x + 652.0 * DumpTruckGeometrySpec.rearMudguardMasterScale * DumpTruckGeometrySpec.worldScale;
      expect((rmLeftX - dt.rearBackWheelPart!.position.x).abs(), lessThan(1.5));
      expect((rmRightX - dt.rearFrontWheelPart!.position.x).abs(), lessThan(1.5));

      final outDir = Directory('verification/phase12_1/screenshots');
      outDir.createSync(recursive: true);

      Future<void> capture(String filename) async {
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(() async {
          final ro = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final img = await ro.toImage(pixelRatio: 1.0);
          final byteData =
              await img.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}${Platform.pathSeparator}$filename')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          img.dispose();
        });
      }

      void focusCamera({required double dx, required double dy, required double zoom}) {
        game.camera.viewfinder.zoom = zoom;
        game.camera.viewfinder.position = Vector2(
          dt.position.x + dx,
          dt.position.y + dy,
        );
      }

      // Position truck on open flat road away from Level 4 loading-zone sign props for unobstructed inspection
      dt.position.x = 640.0;
      dt.position.y = game.world.terrain.getTrackSupportHeightAt(640.0);

      // 1. Full vehicle in normal resting position
      focusCamera(dx: 0.0, dy: -75.0, zoom: 1.0);
      await capture('07_full_vehicle.png');

      // 2. Normal resting alignment (framed nicely around truck)
      focusCamera(dx: -5.0, dy: -70.0, zoom: 1.75);
      await capture('01_rest_alignment.png');

      // 3. Close-up of front tyre, cabin arch, steps, and front mudguard
      focusCamera(dx: 112.0, dy: -62.0, zoom: 3.3);
      await capture('02_front_wheel_cabin.png');

      // 4. Close-up of tandem rear tyres and rear mudguards
      focusCamera(dx: -92.0, dy: -36.0, zoom: 3.4);
      await capture('03_rear_mudguards.png');

      // 5. Close-up of chassis connections (fuel tank, cab mounts, exhaust, hoist mount)
      focusCamera(dx: 28.0, dy: -55.0, zoom: 2.6);
      await capture('04_chassis_connections.png');

      // 6. Driving forward — verify cabin/chassis stay anchored while all 3 wheels rotate cleanly
      final cabLocalBefore = dt.cabinPart!.position.clone();
      final chLocalBefore = dt.chassisPart!.position.clone();
      final startX = dt.position.x;
      dt.isDrivingForward = true;
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 25));
      }
      dt.isDrivingForward = false;
      expect(dt.position.x, greaterThan(startX + 35.0));
      expect(dt.frontWheelAngleRad, greaterThan(1.0));
      expect(dt.cabinPart!.position.x, closeTo(cabLocalBefore.x, 1e-6));
      expect(dt.chassisPart!.position.x, closeTo(chLocalBefore.x, 1e-6));
      expect(dt.position.y, closeTo(game.world.terrain.getTrackSupportHeightAt(dt.position.x), 1e-2));

      focusCamera(dx: -5.0, dy: -70.0, zoom: 1.75);
      await capture('05_driving_alignment.png');

      // 7. Loaded cargo & dump bed raised — verify hoist, hinge, and tailgate alignment
      dt.loadCargo(6500.0, materialType: 'soil');
      dt.setBedAngle(0.75);
      await tester.pump(const Duration(milliseconds: 16));
      expect(dt.dumpBedPart!.angle, closeTo(-0.75, 1e-6));
      expect(dt.tailgatePart!.angle, closeTo(math.min(0.75 * 1.12, 1.0), 1e-6));

      focusCamera(dx: -15.0, dy: -105.0, zoom: 1.55);
      await capture('06_bed_raised_alignment.png');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      game.onDispose();
    });
  });
}
