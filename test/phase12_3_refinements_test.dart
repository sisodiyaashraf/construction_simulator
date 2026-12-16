import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_parts.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_scale_config.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 12.3 — Dump Truck Final Position and Size Refinements', () {
    test('Preserves global scale & axle spacing while applying exact Phase 12.3 offsets', () {
      // Unchanged global scale & axles
      expect(DumpTruckGeometrySpec.worldScale, closeTo(0.172, 1e-9));
      expect(
        VehicleScaleConfig.dumpTruck.axleOffsetsX,
        orderedEquals(const [-127.108, -58.308, 125.388]),
      );

      // 1. Fuel tank enlarged ~5.77% from 0.52 -> 0.55 and centered under chassis rail
      expect(DumpTruckGeometrySpec.fuelTankMasterScale, closeTo(0.55, 1e-6));
      expect(
        DumpTruckGeometrySpec.fuelTankMasterScale / 0.52,
        inInclusiveRange(1.05, 1.07),
      );
      expect(
        DumpTruckGeometrySpec.fuelTankMasterX,
        closeTo(DumpTruckGeometrySpec.chassisMasterX + 996.85, 1e-6),
      );

      // 2. Exhaust moved +12 master px forward toward cabin (right) without clipping cabin
      expect(
        DumpTruckGeometrySpec.exhaustMasterScale,
        closeTo(0.82, 1e-6),
      );
      expect(
        DumpTruckGeometrySpec.exhaustMasterX,
        closeTo(DumpTruckGeometrySpec.cabinMasterX - 64.0, 1e-6),
      );
      const phase122ExhaustX = DumpTruckGeometrySpec.cabinMasterX - 76.0;
      expect(
        DumpTruckGeometrySpec.exhaustMasterX - phase122ExhaustX,
        inInclusiveRange(8.0, 15.0),
      );
      expect(DumpTruckGeometrySpec.exhaustMasterX, lessThan(DumpTruckGeometrySpec.cabinMasterX));

      // 3 & 4. Cargo bed moved +12 master px forward and +14 master px downward coherently
      expect(
        DumpTruckGeometrySpec.bedHingeMasterX,
        closeTo(DumpTruckGeometrySpec.chassisMasterX + 146.0, 1e-6),
      );
      expect(
        DumpTruckGeometrySpec.bedHingeMasterY,
        closeTo(DumpTruckGeometrySpec.chassisMasterY + 102.0, 1e-6),
      );
      expect(DumpTruckGeometrySpec.bedHingeNormX, closeTo(335.0 / 2450.0, 1e-9));
      expect(DumpTruckGeometrySpec.bedHingeNormY, closeTo(843.0 / 899.0, 1e-9));

      // Hoist upper bed pin shifted identically (+12 right, +14 down) so bed hinge & hoist stay coherent
      expect(
        DumpTruckGeometrySpec.hoistUpperBedPinMasterX,
        closeTo(DumpTruckGeometrySpec.chassisMasterX + 1242.0, 1e-6),
      );
      expect(
        DumpTruckGeometrySpec.hoistUpperBedPinMasterY,
        closeTo(DumpTruckGeometrySpec.chassisMasterY + 64.0, 1e-6),
      );
    });

    testWidgets(
      'Renders Phase 12.3 refinements in Level 4 gameplay and captures all 7 verification screenshots',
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

        // Verify runtime sprites remain exact Phase 12.2 / Phase 12 assets
        final exhaustChild = dt.detailsPart!.children
            .whereType<SpriteComponent>()
            .firstWhere((c) => c.sprite?.image.width == 187);
        final fuelChild = dt.detailsPart!.children
            .whereType<SpriteComponent>()
            .firstWhere((c) => c.sprite?.image.width == 543);

        const s = DumpTruckGeometrySpec.worldScale;
        expect(
          fuelChild.size.x,
          closeTo(543.0 * DumpTruckGeometrySpec.fuelTankMasterScale * s, 1e-4),
        );
        expect(
          fuelChild.size.y,
          closeTo(309.0 * DumpTruckGeometrySpec.fuelTankMasterScale * s, 1e-4),
        );
        expect(
          exhaustChild.position.x,
          closeTo(
            DumpTruckGeometrySpec.masterPoint(
              DumpTruckGeometrySpec.exhaustMasterX,
              DumpTruckGeometrySpec.exhaustMasterY,
            ).x,
            1e-4,
          ),
        );

        // Position truck on open flat road away from Level 4 sign props
        dt.position.x = 640.0;
        dt.position.y = game.world.terrain.getTrackSupportHeightAt(640.0);

        final outDir = Directory('verification/phase12_3/screenshots');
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

        // 1. Final rest full vehicle
        focusCamera(dx: -5.0, dy: -70.0, zoom: 1.65);
        await capture('01_final_rest.png');

        // 2. Enlarged fuel tank size & clearance closeup
        focusCamera(dx: 0.0, dy: -42.0, zoom: 3.3);
        await capture('02_fuel_tank_size.png');

        // 3. Exhaust moved forward closer to cabin
        focusCamera(dx: 102.0, dy: -98.0, zoom: 3.2);
        await capture('03_exhaust_forward_position.png');

        // 4. Cargo body forward position toward exhaust/cabin
        focusCamera(dx: 85.0, dy: -90.0, zoom: 3.0);
        await capture('04_cargo_body_forward_position.png');

        // 5. Cargo body lowered gap check along chassis support pads & rear hinge
        focusCamera(dx: -45.0, dy: -66.0, zoom: 3.1);
        await capture('05_cargo_body_lowered_gap_check.png');

        // Check hoist/bed hinge coherence at rest vs 43° raised (~0.75 rad)
        final bedPosRest = dt.dumpBedPart!.position.clone();
        final hoistRestTarget = dt.hoistPart!.upperTargetLocal.clone();

        dt.loadCargo(6500.0, materialType: 'soil');
        dt.setBedAngle(0.75);
        await tester.pump(const Duration(milliseconds: 16));

        expect(dt.dumpBedPart!.angle, closeTo(-0.75, 1e-6));
        expect(dt.dumpBedPart!.position.x, closeTo(bedPosRest.x, 1e-6));
        expect(dt.dumpBedPart!.position.y, closeTo(bedPosRest.y, 1e-6));
        expect(dt.hoistPart!.upperTargetLocal.y, lessThan(hoistRestTarget.y - 50.0));
        expect(dt.tailgatePart!.angle.abs(), greaterThan(0.1));
        expect(0.75 * 180.0 / math.pi, closeTo(42.97, 0.2));

        // 6. Raised bed 43° (~0.75 rad)
        focusCamera(dx: -15.0, dy: -105.0, zoom: 1.55);
        await capture('06_bed_raised_43deg.png');

        // Lower bed and drive forward to capture active movement
        dt.setBedAngle(0.0);
        final exhBefore = exhaustChild.position.clone();
        final fuelBefore = fuelChild.position.clone();
        final bedBefore = dt.dumpBedPart!.position.clone();

        dt.isDrivingForward = true;
        for (int i = 0; i < 40; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }
        dt.isDrivingForward = false;

        expect(dt.frontWheelAngleRad, greaterThan(1.0));
        expect(dt.rearFrontWheelAngleRad, greaterThan(1.0));
        expect(dt.rearBackWheelAngleRad, greaterThan(1.0));
        expect(exhaustChild.position.x, closeTo(exhBefore.x, 1e-6));
        expect(fuelChild.position.x, closeTo(fuelBefore.x, 1e-6));
        expect(dt.dumpBedPart!.position.x, closeTo(bedBefore.x, 1e-6));

        // 7. Full vehicle driving
        focusCamera(dx: -5.0, dy: -70.0, zoom: 1.65);
        await capture('07_full_vehicle_driving.png');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        game.onDispose();
      },
    );
  });
}
