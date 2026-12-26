import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_parts.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_scale_config.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 12 — Dump Truck Modular Sprites, Runtime Rig & Calibration', () {
    const approvedIds = <String>[
      GameAssetRepository.idDumpTruckChassis,
      GameAssetRepository.idDumpTruckCab,
      GameAssetRepository.idDumpTruckBed,
      GameAssetRepository.idDumpTruckFrontMudguard,
      GameAssetRepository.idDumpTruckRearMudguard,
      GameAssetRepository.idDumpTruckFrontWheel,
      GameAssetRepository.idDumpTruckRearWheel,
      GameAssetRepository.idDumpTruckHydraulicCylinder,
      GameAssetRepository.idDumpTruckTailgate,
      GameAssetRepository.idDumpTruckFuelTank,
      GameAssetRepository.idDumpTruckExhaustStack,
    ];

    test('All 11 approved Dump Truck assets exist, preload, and use only new Phase 12 folders', () async {
      final repo = GameAssetRepository();
      final images = Images();
      final loaded = await repo.preloadAssets(images);

      for (final id in approvedIds) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing definition for $id');
        expect(
          def!.targetAssetPath.contains('/components/'),
          isFalse,
          reason: '$id must not point to legacy components/ directory: ${def.targetAssetPath}',
        );
        expect(File(def.targetAssetPath).existsSync(), isTrue);
        expect(loaded.containsKey(id), isTrue, reason: 'Failed to preload $id');
      }

      // Rear bumper must remain excluded from approved Dump Truck manifest
      final allPaths = repo.getAllDefinitions().map((d) => d.targetAssetPath).toList();
      expect(
        allPaths.any((p) => p.contains('dump_truck') && p.contains('rear_bumper')),
        isFalse,
      );
    });

    test('DumpTruckComponent mounts modular Flame child components with exact pivots and Z-order', () async {
      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
      );
      await game.onLoad();
      await game.world.onLoad();

      game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);
      final dt = game.world.dumpTruck;
      expect(dt.hasModularRig, isTrue);

      expect(dt.chassisPart, isA<DumpTruckChassisComponent>());
      expect(dt.rearMudguardPart, isA<DumpTruckRearMudguardComponent>());
      expect(dt.hoistPart, isA<DumpTruckHoistComponent>());
      expect(dt.detailsPart, isA<DumpTruckDetailsComponent>());
      expect(dt.cabinPart, isA<DumpTruckCabinComponent>());
      expect(dt.dumpBedPart, isA<DumpTruckDumpBedComponent>());
      expect(dt.tailgatePart, isA<DumpTruckTailgateComponent>());
      expect(dt.frontWheelPart, isA<DumpTruckFrontWheelComponent>());
      expect(dt.rearFrontWheelPart, isA<DumpTruckRearWheelFrontPositionComponent>());
      expect(dt.rearBackWheelPart, isA<DumpTruckRearWheelBackPositionComponent>());
      expect(dt.calibrationOverlayPart, isA<DumpTruckCalibrationOverlayComponent>());

      // Phase 12.1: front mudguard is enabled behind cabin (`priority = 3 < cabin 6`)
      // completing the front wheel well cleanly without occluding cabin steps.
      expect(dt.showExteriorFrontMudguard, isTrue);
      expect(dt.frontMudguardPart?.isEnabled, isTrue);
      expect(dt.frontMudguardPart!.priority, lessThan(dt.cabinPart!.priority));

      // Verify Z-order layering
      expect(dt.chassisPart!.priority, lessThan(dt.cabinPart!.priority));
      expect(dt.cabinPart!.priority, lessThan(dt.dumpBedPart!.priority));
      expect(dt.dumpBedPart!.priority, lessThan(dt.frontWheelPart!.priority));
      expect(dt.rearMudguardPart!.priority, lessThan(dt.rearBackWheelPart!.priority));

      // Verify bed & tailgate hinge anchors match calibrated pinholes
      expect(
        dt.dumpBedPart!.anchor,
        const Anchor(
          DumpTruckGeometrySpec.bedHingeNormX,
          DumpTruckGeometrySpec.bedHingeNormY,
        ),
      );
      expect(
        dt.tailgatePart!.anchor,
        const Anchor(
          DumpTruckGeometrySpec.tailgateHingeNormX,
          DumpTruckGeometrySpec.tailgateHingeNormY,
        ),
      );
    });

    test('Three wheels remain circular, grounded at y = 0.0, separated, and rotate independently', () async {
      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
      );
      await game.onLoad();
      await game.world.onLoad();

      final dt = game.world.dumpTruck;
      final wheels = <DumpTruckWheelComponent>[
        dt.rearBackWheelPart!,
        dt.rearFrontWheelPart!,
        dt.frontWheelPart!,
      ];

      for (final w in wheels) {
        expect(w.anchor, Anchor.center);
        expect(w.size.x, closeTo(w.size.y, 1e-4)); // Circular, zero elliptical distortion
        expect(
          w.size.x,
          closeTo(VehicleScaleConfig.dumpTruck.frontWheelDiameterPx, 1e-2),
        );
        // Bottom edge of wheel (centerY + radius) sits strictly at vehicle-local y = 0.0
        expect(w.position.y + w.size.y * 0.5, closeTo(0.0, 1e-4));
      }

      // Rear tandem spacing exceeds tyre diameter cleanly
      final rearGap = (dt.rearFrontWheelPart!.position.x - dt.rearBackWheelPart!.position.x) -
          dt.rearBackWheelPart!.size.x;
      expect(rearGap, greaterThan(5.0));

      // Independent rotation tracking while rolling forward
      dt.isDrivingForward = true;
      dt.update(0.6);
      expect(dt.frontWheelAngleRad, greaterThan(0.0));
      expect(dt.rearFrontWheelAngleRad, closeTo(dt.frontWheelAngleRad, 1e-6));
      expect(dt.rearBackWheelAngleRad, closeTo(dt.frontWheelAngleRad, 1e-6));
      expect(dt.frontWheelPart!.angle, closeTo(dt.frontWheelAngleRad, 1e-6));
      expect(dt.rearFrontWheelPart!.angle, closeTo(dt.rearFrontWheelAngleRad, 1e-6));
      expect(dt.rearBackWheelPart!.angle, closeTo(dt.rearBackWheelAngleRad, 1e-6));
      expect(dt.position.y, GameConstants.groundSurfaceY);
    });

    test('Dump bed tipping synchronizes hydraulic hoist extension, tailgate swing, and renders cleanly', () async {
      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
      );
      await game.onLoad();
      await game.world.onLoad();

      final dt = game.world.dumpTruck;
      dt.loadCargo(6000.0, materialType: 'soil');
      final restHoistTarget = dt.hoistPart!.upperTargetLocal.clone();

      // Tip bed partially -> fully raised
      dt.setBedAngle(0.75);
      dt.update(0.016);
      expect(dt.dumpBedPart!.angle, closeTo(-0.75, 1e-6));
      expect(dt.tailgatePart!.angle, closeTo(0.75 * 1.12, 1e-6));
      expect(dt.hoistPart!.upperTargetLocal.y, lessThan(restHoistTarget.y - 50.0));

      // Render complete Flame tree in both normal and calibration debug modes
      dt.showCalibrationOverlay = true;
      dt.update(0.016);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      dt.renderTree(canvas);
      final pic = recorder.endRecording();
      expect(pic, isNotNull);
      pic.dispose();

      // Return bed to rest cleanly
      dt.setBedAngle(0.0);
      dt.update(0.016);
      expect(dt.dumpBedPart!.angle, closeTo(0.0, 1e-6));
      expect(dt.tailgatePart!.angle, closeTo(0.0, 1e-6));
    });
  });
}
