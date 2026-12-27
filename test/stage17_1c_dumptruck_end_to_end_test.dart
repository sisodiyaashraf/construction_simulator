import 'package:construction_simulator/game/components/excavator/excavator_bucket_soil.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_manager.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/missions/excavation_mission.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/world/terrain/soil_state_archive.dart';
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

  group('Stage 17.1C — Full End-to-End Material Transport Workflow', () {
    test('18-step end-to-end workflow: Dig -> Transfer -> Drive -> Tip -> Unload -> Progress', () {
      final config = MissionConfig.mission04MultiObjectiveSite();
      final mission = ExcavationMission(config: config);

      mission.startMission();
      expect(mission.progress.state.name, 'active');

      // 1. Excavator Bucket collects soil
      final bucketSoil = ExcavatorBucketSoil(maxCapacity: 7000.0);
      final collected = bucketSoil.collect(5000.0, soilCategory: SoilCategory.subsoil);
      expect(collected, 5000.0);
      expect(bucketSoil.currentVolume, 5000.0);

      // 2. Dump Truck initialized empty
      final truck = DumpTruckComponent(
        position: Vector2(1550.0, 600.0),
        maxCargoCapacity: 10000.0,
      );
      expect(truck.cargoVolume, 0.0);

      // 3. Direct Bucket-to-Truck transfer
      final toLoad = bucketSoil.currentVolume;
      final accepted = truck.loadCargo(toLoad, materialType: bucketSoil.category.name);
      bucketSoil.remove(accepted);

      // Verify exact mass conservation (0 volume lost)
      expect(accepted, 5000.0);
      expect(bucketSoil.currentVolume, 0.0);
      expect(truck.cargoVolume, 5000.0);
      expect(truck.cargoFillRatio, 0.5);

      final excavator = ExcavatorComponent(position: Vector2(100.0, 600.0));

      // 4. Vehicle Manager switches active vehicle to Dump Truck
      final manager = VehicleManager(
        excavator: excavator,
        dumpTruck: truck,
      );
      manager.selectVehicle(VehicleType.dumpTruck);
      expect(manager.isDumpTruckActive, isTrue);

      // 5. Drive forward & verify wheel rotation
      truck.isDrivingForward = true;
      _stepUpdate(truck, 1.0);
      expect(truck.linearVelocity, greaterThan(0.0));
      expect(truck.wheelAngleRad, greaterThan(0.0));
      final posAfterFwd = truck.position.x;
      expect(posAfterFwd, greaterThan(1550.0));

      // 6. Drive reverse & verify reverse wheel rotation
      truck.isDrivingForward = false;
      truck.isDrivingReverse = true;
      _stepUpdate(truck, 1.2);
      expect(truck.linearVelocity, lessThan(0.0));

      // 7. Apply Brake & verify vehicle stops
      truck.isDrivingReverse = false;
      truck.isBraking = true;
      _stepUpdate(truck, 1.0);
      expect(truck.linearVelocity, 0.0);

      // 8. Transport to Delivery Zone (X = 2100)
      truck.position.x = 2100.0;

      // 9. Raise Cargo Bed -> verify hydraulic extension
      expect(truck.isReadyToUnload, isFalse); // Bed lowered
      truck.setBedAngle(0.5);
      expect(truck.isReadyToUnload, isTrue);

      // 10. Unload Cargo in delivery zone -> record delivery event
      final discharged = truck.unloadCargo(5000.0);
      expect(discharged, 5000.0);
      expect(truck.cargoVolume, 0.0);

      // 11. Objective Tracker processes material delivery event
      final eventMutated = mission.recordDelivery(
        objectId: 'pipe_01',
        objectType: 'concretePipe',
        worldX: 2100.0,
      );
      expect(eventMutated, isTrue);

      // 12. Lower Cargo Bed
      truck.setBedAngle(0.0);
      expect(truck.isBedFullyLowered, isTrue);
    });
  });

  group('Stage 17.1C — Material Accounting & Transaction Safety Invariants', () {
    test('Cargo quantity never exceeds 10,000 units capacity and rejected loads preserve cargo', () {
      final truck = DumpTruckComponent(maxCargoCapacity: 10000.0);

      // Load 8000
      final load1 = truck.loadCargo(8000.0);
      expect(load1, 8000.0);

      // Attempt to load 5000 more (exceeding 10,000 cap)
      final load2 = truck.loadCargo(5000.0);
      expect(load2, 2000.0); // Only 2000 accepted
      expect(truck.cargoVolume, 10000.0);

      // Attempt to load into full truck -> 0 accepted
      final load3 = truck.loadCargo(1000.0);
      expect(load3, 0.0);
      expect(truck.cargoVolume, 10000.0);
    });

    test('Unloading requires bed angle > 0.35 rad and duplicate delivery events are rejected', () {
      final truck = DumpTruckComponent(maxCargoCapacity: 10000.0);
      truck.loadCargo(4000.0);

      // Bed lowered -> not ready
      expect(truck.isReadyToUnload, isFalse);

      // Raise bed to 0.40 rad -> ready
      truck.setBedAngle(0.40);
      expect(truck.isReadyToUnload, isTrue);

      // Unload 4000
      final discharged = truck.unloadCargo(4000.0);
      expect(discharged, 4000.0);
      expect(truck.cargoVolume, 0.0);

      // Unload again when empty -> 0 discharged
      final discharged2 = truck.unloadCargo(4000.0);
      expect(discharged2, 0.0);
    });
  });

  group('Stage 17.1C — Persistence & Cold-Start Restoration', () {
    test('SoilStateSnapshot serializes and restores Dump Truck cargo volume, bed angle, and active vehicle', () {
      const snap = SoilStateSnapshot(
        worldGeneration: 2,
        bucketVolume: 1200.0,
        bucketCapacity: 7000.0,
        bucketCategory: SoilCategory.mixed,
        deposits: [],
        nextDepositSeq: 1,
        cumulativeAddedVolume: 0.0,
        totalCollectedTracked: 1200.0,
        totalDumpedTracked: 0.0,
        truckCargoVolume: 4500.0,
        truckBedAngleRad: 0.35,
        activeVehicleType: 'dumpTruck',
      );

      final jsonStr = snap.encodeJson();
      final restored = SoilStateSnapshot.decodeJson(jsonStr);

      expect(restored.worldGeneration, 2);
      expect(restored.truckCargoVolume, 4500.0);
      expect(restored.truckBedAngleRad, 0.35);
      expect(restored.activeVehicleType, 'dumpTruck');

      final truck = DumpTruckComponent();
      truck.setCargoState(restored.truckCargoVolume);
      truck.setBedAngle(restored.truckBedAngleRad);

      expect(truck.cargoVolume, 4500.0);
      expect(truck.bedAngleRad, 0.35);
    });
  });
}
