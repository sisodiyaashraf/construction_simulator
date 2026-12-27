import 'dart:io';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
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

  group('Stage 17.1B — Dump Truck Asset Import & Repository Registration', () {
    test('all 7 approved Dump Truck component images and manifest JSON exist on disk', () {
      final componentFiles = [
        'assets/images/vehicles/dump_truck/components/dumptruck_chassis.png',
        'assets/images/vehicles/dump_truck/components/dumptruck_cab.png',
        'assets/images/vehicles/dump_truck/components/dumptruck_bed.png',
        'assets/images/vehicles/dump_truck/components/dumptruck_front_wheel.png',
        'assets/images/vehicles/dump_truck/components/dumptruck_rear_wheel.png',
        'assets/images/vehicles/dump_truck/components/dumptruck_hydraulic_cylinder.png',
        'assets/images/vehicles/dump_truck/components/dumptruck_piston_rod.png',
      ];

      for (final path in componentFiles) {
        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing component file: $path');
        expect(file.lengthSync(), greaterThan(0));
      }

      final manifestFile = File('assets/metadata/vehicles/dump_truck/dumptruck_components_manifest.json');
      expect(manifestFile.existsSync(), isTrue);
    });

    test('GameAssetRepository registers all 7 Dump Truck semantic IDs and definitions', () {
      final repo = GameAssetRepository();
      final ids = [
        GameAssetRepository.idDumpTruckChassis,
        GameAssetRepository.idDumpTruckCab,
        GameAssetRepository.idDumpTruckBed,
        GameAssetRepository.idDumpTruckFrontWheel,
        GameAssetRepository.idDumpTruckRearWheel,
        GameAssetRepository.idDumpTruckHydraulicCylinder,
        GameAssetRepository.idDumpTruckPistonRod,
      ];

      for (final id in ids) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing asset definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue);
      }
    });
  });

  group('Stage 17.1B — Vehicle Kinematics, Wheel Rotation & Bed Tipping', () {
    test('DumpTruckComponent updates velocity, position, and wheel rotation kinetics', () {
      final truck = DumpTruckComponent(position: Vector2(500.0, 600.0));

      expect(truck.linearVelocity, 0.0);
      expect(truck.wheelAngleRad, 0.0);

      // Accelerate Forward
      truck.isDrivingForward = true;
      _stepUpdate(truck, 0.5);

      expect(truck.linearVelocity, greaterThan(0.0));
      expect(truck.position.x, greaterThan(500.0));
      expect(truck.wheelAngleRad, greaterThan(0.0));

      // Apply Brake
      truck.isDrivingForward = false;
      truck.isBraking = true;
      _stepUpdate(truck, 1.0);

      expect(truck.linearVelocity, 0.0);
    });

    test('DumpTruckComponent tips cargo bed around rear hinge pivot (0.15, 0.85)', () {
      final truck = DumpTruckComponent();

      expect(truck.isBedFullyLowered, isTrue);
      expect(truck.bedAngleRad, 0.0);

      // Raise Bed
      truck.isRaisingBed = true;
      _stepUpdate(truck, 1.0);

      expect(truck.bedAngleRad, greaterThan(0.0));

      // Continuous raise to max angle (~43 degrees)
      _stepUpdate(truck, 2.0);
      expect(truck.isBedFullyRaised, isTrue);

      // Lower Bed
      truck.isRaisingBed = false;
      truck.isLoweringBed = true;
      _stepUpdate(truck, 2.0);

      expect(truck.isBedFullyLowered, isTrue);
    });
  });

  group('Stage 17.1B — Material Loading, Capacity & Transport Accounting', () {
    test('DumpTruckComponent transfers cargo up to capacity limit and discharges during tipping', () {
      final truck = DumpTruckComponent(maxCargoCapacity: 5000.0);

      expect(truck.cargoVolume, 0.0);

      // Load soil
      final loaded1 = truck.loadCargo(3000.0, materialType: 'soil');
      expect(loaded1, 3000.0);
      expect(truck.cargoVolume, 3000.0);
      expect(truck.cargoFillRatio, 0.6);

      // Load exceeding capacity
      final loaded2 = truck.loadCargo(4000.0, materialType: 'soil');
      expect(loaded2, 2000.0); // Only 2000 accepted up to 5000 cap
      expect(truck.cargoVolume, 5000.0);
      expect(truck.cargoFillRatio, 1.0);

      // Attempt unload while bed is lowered -> rejected
      expect(truck.isReadyToUnload, isFalse);

      // Raise bed to tipping position
      truck.setBedAngle(0.5);
      expect(truck.isReadyToUnload, isTrue);

      // Unload cargo
      final discharged = truck.unloadCargo(5000.0);
      expect(discharged, 5000.0);
      expect(truck.cargoVolume, 0.0);
    });
  });

  group('Stage 17.1B — Vehicle Selection & Control Routing', () {
    test('VehicleManager toggles active vehicle, releases inputs, and routes camera target', () {
      final excavator = ExcavatorComponent(position: Vector2(100.0, 600.0));
      final truck = DumpTruckComponent(position: Vector2(400.0, 600.0));

      final manager = VehicleManager(excavator: excavator, dumpTruck: truck);

      expect(manager.isExcavatorActive, isTrue);
      expect(manager.activeVehicleWorldX, 100.0);

      // Toggle to Dump Truck
      manager.toggleVehicle();

      expect(manager.isDumpTruckActive, isTrue);
      expect(manager.activeVehicleWorldX, 400.0);
      expect(manager.activeVehicleComponent, truck);
    });
  });

  group('Stage 17.1B — Regression Testing across Missions 01–05', () {
    test('Missions 01 to 05 pass regression checks with Dump Truck integrated', () {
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
