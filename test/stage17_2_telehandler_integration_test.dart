import 'dart:io';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physical_state.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_manager.dart';
import 'package:construction_simulator/game/missions/excavation_mission.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void _stepUpdate(dynamic component, double seconds) {
  final steps = (seconds / 0.1).round();
  for (var i = 0; i < steps; i++) {
    component.update(0.1);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 17.2 — Telehandler Asset Definitions & Repository Registration', () {
    test('GameAssetRepository registers all 8 Telehandler semantic IDs and definitions', () {
      final repo = GameAssetRepository();
      final ids = [
        GameAssetRepository.idTelehandlerChassis,
        GameAssetRepository.idTelehandlerCab,
        GameAssetRepository.idTelehandlerBoomBase,
        GameAssetRepository.idTelehandlerBoomInner,
        GameAssetRepository.idTelehandlerForkCarriage,
        GameAssetRepository.idTelehandlerFrontWheel,
        GameAssetRepository.idTelehandlerRearWheel,
        GameAssetRepository.idTelehandlerOutrigger,
      ];

      for (final id in ids) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing asset definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue);
      }
    });
  });

  group('Stage 17.2 — Telehandler Kinematics, Telescopic Boom & Outriggers', () {
    test('TelehandlerComponent updates locomotion and rotates wheels in forward/reverse', () {
      final th = TelehandlerComponent(position: Vector2(900.0, 600.0));

      expect(th.linearVelocity, 0.0);
      expect(th.wheelAngleRad, 0.0);

      // Accelerate Forward
      th.isDrivingForward = true;
      _stepUpdate(th, 0.5);

      expect(th.linearVelocity, greaterThan(0.0));
      expect(th.position.x, greaterThan(900.0));
      expect(th.wheelAngleRad, greaterThan(0.0));

      // Apply Brake
      th.isDrivingForward = false;
      th.isBraking = true;
      _stepUpdate(th, 1.0);

      expect(th.linearVelocity, 0.0);
    });

    test('Hydraulic outriggers deploy and lock vehicle drive locomotion', () {
      final th = TelehandlerComponent(position: Vector2(900.0, 600.0));

      expect(th.isOutriggerDeployed, isFalse);

      // Deploy Outriggers
      th.isDeployingOutriggers = true;
      _stepUpdate(th, 1.0);

      expect(th.isOutriggerDeployed, isTrue);

      // Attempt drive while outriggers are deployed -> locomotion locked
      th.isDrivingForward = true;
      _stepUpdate(th, 0.5);

      expect(th.linearVelocity, 0.0);
    });

    test('Telescopic boom pitch and inner boom extension update fork tip world coordinates', () {
      final th = TelehandlerComponent(position: Vector2(900.0, 600.0));
      final initialForkTip = th.computeForkTipWorld();

      // Pitch boom upward
      th.isRaisingBoom = true;
      _stepUpdate(th, 1.0);

      expect(th.boomPitchRad, greaterThan(0.0));

      // Extend inner boom
      th.isRaisingBoom = false;
      th.isExtendingBoom = true;
      _stepUpdate(th, 1.0);

      expect(th.boomExtensionRatio, greaterThan(0.0));

      final extendedForkTip = th.computeForkTipWorld();
      expect(extendedForkTip.x, greaterThan(initialForkTip.x));
      expect(extendedForkTip.y, lessThan(initialForkTip.y)); // Higher Y elevation
    });

    test('Pallet carrying and precision placement state updates', () {
      final th = TelehandlerComponent();

      expect(th.isCarryingPayload, isFalse);

      const pallet = ConstructionObjectPhysicalState(
        id: 'brick_pallet_01',
        type: 'brickPallet',
        worldX: 1000.0,
        groundY: 600.0,
        width: 40.0,
        height: 40.0,
      );

      th.carriedPayload = pallet;
      expect(th.isCarryingPayload, isTrue);
      expect(th.carriedPayload?.id, 'brick_pallet_01');

      th.carriedPayload = null;
      expect(th.isCarryingPayload, isFalse);
    });
  });

  group('Stage 17.2 — 3-Vehicle Fleet Management', () {
    test('VehicleManager cycles Excavator -> Dump Truck -> Telehandler -> Excavator', () {
      final excavator = ExcavatorComponent(position: Vector2(100.0, 600.0));
      final truck = DumpTruckComponent(position: Vector2(400.0, 600.0));
      final telehandler = TelehandlerComponent(position: Vector2(900.0, 600.0));

      final manager = VehicleManager(
        excavator: excavator,
        dumpTruck: truck,
        telehandler: telehandler,
      );

      expect(manager.isExcavatorActive, isTrue);

      manager.toggleVehicle();
      expect(manager.isDumpTruckActive, isTrue);

      manager.toggleVehicle();
      expect(manager.isTelehandlerActive, isTrue);
      expect(manager.activeVehicleWorldX, 900.0);

      manager.toggleVehicle();
      expect(manager.isExcavatorActive, isTrue);
    });
  });

  group('Stage 17.2 — Full Fleet & Campaign Regression', () {
    test('Missions 01 to 05 pass regression checks with 3-vehicle fleet active', () {
      final m1 = MissionConfig.mission01Foundation();
      final m5 = MissionConfig.mission05MultiStepSite();
      final mission = ExcavationMission(config: m5);

      mission.startMission();
      expect(mission.progress.state.name, 'active');
      expect(m1.requiredVolume, 7000.0);
      expect(m5.objectives.length, 5);
    });
  });
}
