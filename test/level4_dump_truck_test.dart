import 'dart:io';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/missions/campaign_config.dart';
import 'package:construction_simulator/game/missions/excavation_mission.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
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

  group('Level 4 — Dump Truck Asset Discovery & Metadata Verification', () {
    test('Dump Truck master and component directories exist in Flutter asset bundle', () {
      final masterDir = Directory('assets/images/vehicles/dump_truck/masters');
      final compDir = Directory('assets/images/vehicles/dump_truck/components');
      final metaFile = File('assets/metadata/vehicles/dump_truck/dumptruck_components_manifest.json');

      expect(masterDir.existsSync(), isTrue);
      expect(compDir.existsSync(), isTrue);
      expect(metaFile.existsSync(), isTrue);
      expect(compDir.listSync().length, greaterThanOrEqualTo(7));
    });

    test('GameAssetRepository registers all 7 Dump Truck component definitions', () {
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
        expect(def, isNotNull, reason: 'Missing definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue);
      }
    });
  });

  group('Level 4 — Dump Truck Mechanical Body, Hoist & Tailgate Kinematics', () {
    test('Dump body rotates around rear hinge pivot (0.15, 0.85) up to 0.75 rad', () {
      final truck = DumpTruckComponent();

      expect(truck.isBedFullyLowered, isTrue);
      expect(truck.bedAngleRad, 0.0);

      // Raise Dump Body
      truck.isRaisingBed = true;
      _stepUpdate(truck, 1.0);
      expect(truck.bedAngleRad, greaterThan(0.0));

      _stepUpdate(truck, 2.0);
      expect(truck.isBedFullyRaised, isTrue);
      expect(truck.bedAngleRad, closeTo(0.75, 1e-3));

      // Lower Dump Body
      truck.isRaisingBed = false;
      truck.isLoweringBed = true;
      _stepUpdate(truck, 2.0);

      expect(truck.isBedFullyLowered, isTrue);
    });

    test('Locomotion safety rule locks drive movement when dump body is raised > 0.30 rad', () {
      final truck = DumpTruckComponent(position: Vector2(500.0, 600.0));

      // Drive forward while bed is lowered -> valid movement
      truck.isDrivingForward = true;
      _stepUpdate(truck, 0.5);
      expect(truck.linearVelocity, greaterThan(0.0));

      // Raise bed to tipping angle
      truck.setBedAngle(0.5);
      _stepUpdate(truck, 0.5);

      // Drive locomotion locked for operating safety
      expect(truck.linearVelocity, 0.0);
    });
  });

  group('Level 4 — Cargo Accumulation, Capacity & Dumping Mechanics', () {
    test('Cargo loads up to 10,000 units capacity and discharges when bed tips', () {
      final truck = DumpTruckComponent(maxCargoCapacity: 10000.0);

      expect(truck.cargoVolume, 0.0);

      // Load soil
      final loaded = truck.loadCargo(6000.0, materialType: 'soil');
      expect(loaded, 6000.0);
      expect(truck.cargoVolume, 6000.0);
      expect(truck.cargoFillRatio, 0.6);

      // Attempt unload while lowered -> rejected
      expect(truck.isReadyToUnload, isFalse);

      // Raise bed angle > 0.35 rad
      truck.setBedAngle(0.5);
      expect(truck.isReadyToUnload, isTrue);

      // Unload cargo
      final discharged = truck.unloadCargo(6000.0);
      expect(discharged, 6000.0);
      expect(truck.cargoVolume, 0.0);
    });
  });

  group('Level 4 — Dedicated Level & 8-Level Campaign Architecture', () {
    test('Level 4 — Dump Truck defines dedicated Level 4 environment and 4-step mission sequence', () {
      final m4 = MissionConfig.mission04DumpTruckSite();

      expect(m4.missionNumber, 4);
      expect(m4.missionId, 'dump_truck_site_04');
      expect(m4.title, contains('LEVEL 4'));
      expect(m4.customObjectives?.length, 4);

      final mission = ExcavationMission(config: m4);
      mission.startMission();
      expect(mission.progress.state.name, 'active');
    });

    test('MissionRegistry contains all 8 levels in exact required order', () {
      final registry = MissionRegistry(missions: MissionRegistry.eightLevelCampaignMissions());

      expect(registry.count, 8);
      expect(registry.missions[0].missionNumber, 1); // Level 1: Excavator
      expect(registry.missions[1].missionNumber, 2); // Level 2: Excavator
      expect(registry.missions[2].missionNumber, 3); // Level 3: Excavator
      expect(registry.missions[3].missionNumber, 4); // Level 4: Dump Truck
      expect(registry.missions[4].missionNumber, 5); // Level 5: Telehandler
      expect(registry.missions[5].missionNumber, 6); // Level 6: Backhoe Loader
      expect(registry.missions[6].missionNumber, 7); // Level 7: Heavy Haul
      expect(registry.missions[7].missionNumber, 8); // Level 8: Mobile Crane

      expect(registry.missions[3].missionId, 'dump_truck_site_04');
    });

    test('CampaignConfig.eightLevels() initializes 8-level campaign registry', () {
      final campaign = CampaignConfig.eightLevels();
      expect(campaign.totalMissions, 8);
    });
  });
}
