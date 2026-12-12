import 'dart:io';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physical_state.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/heavy_haul/heavy_haul_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_manager.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/missions/excavation_mission.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Level 7 — Heavy Haul Truck + Lowboy Trailer Asset Discovery', () {
    test('Lowboy Trailer component directory and manifest exist in Flutter asset bundle', () {
      final compDir = Directory('assets/images/vehicles/lowboy_trailer/components');
      final metaFile = File('assets/metadata/vehicles/lowboy_trailer/lowboy_trailer_manifest.json');

      expect(compDir.existsSync(), isTrue);
      expect(metaFile.existsSync(), isTrue);
      expect(compDir.listSync().length, greaterThanOrEqualTo(7));
    });

    test('GameAssetRepository registers all 7 Heavy Haul & Lowboy asset definitions', () {
      final repo = GameAssetRepository();
      final ids = [
        GameAssetRepository.idHeavyHaulChassis,
        GameAssetRepository.idHeavyHaulCab,
        GameAssetRepository.idHeavyHaulWheel,
        GameAssetRepository.idLowboyDeck,
        GameAssetRepository.idLowboyGooseneck,
        GameAssetRepository.idLowboyRamp,
        GameAssetRepository.idLowboyWheel,
      ];

      for (final id in ids) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue);
      }
    });
  });

  group('Level 7 — Articulated Kinematics, Ramp Deployment & Cargo Mechanics', () {
    test('Fifth-wheel articulation angle rotates smoothly within bounds [-0.45, +0.45 rad]', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      expect(heavyHaul.articulationAngleRad, 0.0);

      // Steer Left
      heavyHaul.input.steerLeft = true;
      heavyHaul.update(1.0);
      expect(heavyHaul.articulationAngleRad, greaterThan(0.0));

      heavyHaul.update(2.0);
      expect(heavyHaul.articulationAngleRad, closeTo(0.45, 1e-3));

      // Steer Right
      heavyHaul.input.steerLeft = false;
      heavyHaul.input.steerRight = true;
      heavyHaul.update(3.0);
      expect(heavyHaul.articulationAngleRad, closeTo(-0.45, 1e-3));
    });

    test('Hydraulic loading ramps deploy down to ground plane and govern drive speed', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      expect(heavyHaul.rampDeployRatio, 0.0);
      expect(heavyHaul.isRampFullyDeployed, isFalse);

      // Deploy Ramps
      heavyHaul.input.deployRamps = true;
      heavyHaul.update(1.0);
      expect(heavyHaul.isRampFullyDeployed, isTrue);

      // Drive locomotion speed cap applied while ramps are deployed
      heavyHaul.input.moveForward = true;
      heavyHaul.update(0.5);
      expect(heavyHaul.linearVelocity, closeTo(heavyHaul.maxSpeed * 0.2, 1.0));
    });

    test('Equipment cargo loads onto deck and secures with tie-down restraints', () {
      final heavyHaul = HeavyHaulComponent(position: Vector2(1200.0, 600.0));

      const equipment = ConstructionObjectPhysicalState(
        id: 'bulldozer_01',
        type: 'machinery',
        worldX: 1200.0,
        groundY: 600.0,
        width: 80.0,
        height: 50.0,
      );

      // Deploy ramps to enable loading
      heavyHaul.input.deployRamps = true;
      heavyHaul.update(1.0);

      final loaded = heavyHaul.loadEquipmentCargo(equipment);
      expect(loaded, isTrue);
      expect(heavyHaul.isCargoLoaded, isTrue);
      expect(heavyHaul.isCargoSecured, isFalse);

      // Secure cargo
      final secured = heavyHaul.toggleCargoSecuring(true);
      expect(secured, isTrue);
      expect(heavyHaul.isCargoSecured, isTrue);
    });
  });

  group('Level 7 — Fleet Manager Integration & Campaign Architecture', () {
    test('VehicleManager handles Heavy Haul combination as one connected vehicle option', () {
      final dumpTruck = DumpTruckComponent();
      final heavyHaul = HeavyHaulComponent();
      final manager = VehicleManager(
        excavator: ExcavatorComponent(),
        dumpTruck: dumpTruck,
        heavyHaul: heavyHaul,
      );

      expect(manager.isHeavyHaulActive, isFalse);
      manager.selectVehicle(VehicleType.heavyHaul);
      expect(manager.isHeavyHaulActive, isTrue);
      expect(manager.activeVehicleComponent, heavyHaul);
    });

    test('Level 7 — Heavy Haul Truck + Lowboy Trailer defines dedicated Level 7 environment', () {
      final m7 = MissionConfig.mission07HeavyHaulLowboySite();

      expect(m7.missionNumber, 7);
      expect(m7.missionId, 'heavy_haul_site_07');
      expect(m7.title, contains('LEVEL 7'));

      final mission = ExcavationMission(config: m7);
      mission.startMission();
      expect(mission.progress.state.name, 'active');
    });

    test('8-Level Campaign catalog preserves exact Level 7 positioning', () {
      final registry = MissionRegistry(missions: MissionRegistry.eightLevelCampaignMissions());

      expect(registry.count, 8);
      expect(registry.missions[6].missionNumber, 7);
      expect(registry.missions[6].missionId, 'heavy_haul_site_07');
      expect(registry.missions[6].shortTitle, contains('HEAVY HAUL'));
    });
  });
}
