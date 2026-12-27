import 'dart:io';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/backhoe_loader/backhoe_loader_component.dart';
import 'package:construction_simulator/game/missions/excavation_mission.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Level 6 — Backhoe Loader Asset Discovery & Metadata Verification', () {
    test('Backhoe Loader component directory and metadata manifest exist in Flutter asset bundle', () {
      final compDir = Directory('assets/images/vehicles/backhoe_loader/components');
      final metaFile = File('assets/metadata/vehicles/backhoe_loader/backhoe_loader_manifest.json');

      expect(compDir.existsSync(), isTrue);
      expect(metaFile.existsSync(), isTrue);
      expect(compDir.listSync().length, greaterThanOrEqualTo(10));
    });

    test('GameAssetRepository registers all 29 Backhoe Loader component definitions', () {
      final repo = GameAssetRepository();
      final ids = [
        GameAssetRepository.idBackhoeChassis,
        GameAssetRepository.idBackhoeCounterweight,
        GameAssetRepository.idBackhoeCab,
        GameAssetRepository.idBackhoeFrontMudguard,
        GameAssetRepository.idBackhoeRearMudguard,
        GameAssetRepository.idBackhoeFrontArm,
        GameAssetRepository.idBackhoeFrontBucket,
        GameAssetRepository.idBackhoeRearBoom,
        GameAssetRepository.idBackhoeRearDipper,
        GameAssetRepository.idBackhoeRearBucket,
        GameAssetRepository.idBackhoeStabilizerLeg,
        GameAssetRepository.idBackhoeHeadlights,
        GameAssetRepository.idBackhoeRearLights,
        GameAssetRepository.idBackhoeRoofBeacon,
        GameAssetRepository.idBackhoeExhaustPipe,
        GameAssetRepository.idBackhoeFrontLiftCylinder,
        GameAssetRepository.idBackhoeFrontLiftPiston,
        GameAssetRepository.idBackhoeFrontBucketCylinder,
        GameAssetRepository.idBackhoeFrontBucketPiston,
        GameAssetRepository.idBackhoeRearBoomCylinder,
        GameAssetRepository.idBackhoeRearBoomPiston,
        GameAssetRepository.idBackhoeRearDipperCylinder,
        GameAssetRepository.idBackhoeRearDipperPiston,
        GameAssetRepository.idBackhoeRearBucketCylinder,
        GameAssetRepository.idBackhoeRearBucketPiston,
        GameAssetRepository.idBackhoeStabilizerCylinder,
        GameAssetRepository.idBackhoeStabilizerPiston,
        GameAssetRepository.idBackhoeFrontWheel,
        GameAssetRepository.idBackhoeRearWheel,
      ];

      expect(ids.length, 29);

      for (final id in ids) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue, reason: 'Missing file: ${def.targetAssetPath}');
      }
    });
  });

  group('Level 6 — Front Loader & Rear Excavator Kinematics & Independence', () {
    test('Front loader operates arms up to 0.70 rad and bucket curl/dump independently', () {
      final backhoe = BackhoeLoaderComponent(position: Vector2(1000.0, 600.0));

      expect(backhoe.frontArmAngleRad, 0.0);
      expect(backhoe.frontBucketAngleRad, 0.0);

      // Raise Front Arm
      backhoe.input.frontArmUp = true;
      backhoe.update(2.0);
      expect(backhoe.frontArmAngleRad, closeTo(0.70, 1e-3));

      // Dump Front Bucket
      backhoe.input.frontArmUp = false;
      backhoe.input.frontBucketDump = true;
      backhoe.update(1.0);
      expect(backhoe.frontBucketAngleRad, closeTo(0.50, 1e-3));

      // Rear Excavator angles remain untouched (Front & Rear Independence)
      expect(backhoe.rearBoomAngleRad, 0.0);
      expect(backhoe.rearBucketAngleRad, 0.0);
    });

    test('Rear excavator operates boom, dipper, and bucket independently from front equipment', () {
      final backhoe = BackhoeLoaderComponent(position: Vector2(1000.0, 600.0));

      // Operate Rear Boom & Dipper
      backhoe.input.rearBoomUp = true;
      backhoe.input.rearDipperExtend = true;
      backhoe.update(2.0);

      expect(backhoe.rearBoomAngleRad, closeTo(0.60, 1e-3));
      expect(backhoe.rearDipperAngleRad, closeTo(1.20, 1e-3));

      // Front Loader angles remain untouched
      expect(backhoe.frontArmAngleRad, 0.0);
      expect(backhoe.frontBucketAngleRad, 0.0);
    });

    test('Computes valid forward kinematics world tip positions for front and rear buckets', () {
      final backhoe = BackhoeLoaderComponent(position: Vector2(1000.0, 600.0), groundY: 600.0);

      final rearTipNeutral = backhoe.computeRearBucketTipWorld();
      expect(rearTipNeutral.x.isFinite, isTrue);
      expect(rearTipNeutral.y.isFinite, isTrue);

      final frontTipNeutral = backhoe.computeFrontBucketTipWorld();
      expect(frontTipNeutral.x.isFinite, isTrue);
      expect(frontTipNeutral.y.isFinite, isTrue);

      // Lower rear boom into digging position and verify tip lowers into ground
      backhoe.input.rearBoomUp = true;
      backhoe.input.rearDipperExtend = true;
      backhoe.update(2.0);

      final rearTipDigging = backhoe.computeRearBucketTipWorld();
      expect(rearTipDigging.y, greaterThan(rearTipNeutral.y));

      final rearBounds = backhoe.computeRearBucketCollisionBoundsWorld();
      expect(rearBounds.width, 32.0);
      expect(rearBounds.height, 32.0);

      final frontBounds = backhoe.computeFrontBucketCollisionBoundsWorld();
      expect(frontBounds.width, 36.0);
      expect(frontBounds.height, 36.0);
    });

    test('Stabilizer deployment locks drive locomotion when deployed > 50%', () {
      final backhoe = BackhoeLoaderComponent(position: Vector2(1000.0, 600.0));

      backhoe.input.moveForward = true;
      backhoe.update(0.5);
      expect(backhoe.linearVelocity, greaterThan(0.0));

      // Deploy Stabilizers
      backhoe.input.deployStabilizers = true;
      backhoe.update(1.0);
      expect(backhoe.isStabilizerDeployed, isTrue);

      // Drive locomotion locked for excavation stability
      expect(backhoe.linearVelocity, 0.0);
    });
  });

  group('Level 6 — Front & Rear Soil Capacity, Loading & Unloading Mechanics', () {
    test('Front bucket loads 4,000 units capacity and discharges when dumped', () {
      final backhoe = BackhoeLoaderComponent();

      expect(backhoe.frontSoilVolume, 0.0);

      final loaded = backhoe.loadFrontSoil(3000.0);
      expect(loaded, 3000.0);
      expect(backhoe.frontSoilVolume, 3000.0);

      // Unload requires dump angle > 0.20 rad
      backhoe.input.frontBucketDump = true;
      backhoe.update(1.0);

      final unloaded = backhoe.unloadFrontSoil(3000.0);
      expect(unloaded, 3000.0);
      expect(backhoe.frontSoilVolume, 0.0);
    });

    test('Rear bucket loads 3,500 units capacity and discharges when dumped', () {
      final backhoe = BackhoeLoaderComponent();

      expect(backhoe.rearSoilVolume, 0.0);

      final loaded = backhoe.loadRearSoil(2500.0);
      expect(loaded, 2500.0);
      expect(backhoe.rearSoilVolume, 2500.0);

      // Unload requires dump angle > 0.20 rad
      backhoe.input.rearBucketDump = true;
      backhoe.update(1.0);

      final unloaded = backhoe.unloadRearSoil(2500.0);
      expect(unloaded, 2500.0);
      expect(backhoe.rearSoilVolume, 0.0);
    });
  });

  group('Level 6 — Dedicated Level & 8-Level Campaign Architecture', () {
    test('Level 6 — Backhoe Loader defines dedicated Level 6 environment and configuration', () {
      final m6 = MissionConfig.mission06BackhoeLoaderSite();

      expect(m6.missionNumber, 6);
      expect(m6.missionId, 'backhoe_site_06');
      expect(m6.title, contains('LEVEL 6'));

      final mission = ExcavationMission(config: m6);
      mission.startMission();
      expect(mission.progress.state.name, 'active');
    });

    test('8-Level Campaign catalog preserves Level 6 slot with reassigned Excavator mission', () {
      final registry = MissionRegistry(missions: MissionRegistry.eightLevelCampaignMissions());

      expect(registry.count, 8);
      expect(registry.missions[5].missionNumber, 6);
      expect(registry.missions[5].missionId, 'utility_trench_site_06');
      expect(registry.missions[5].shortTitle, contains('UTILITY TRENCH'));
    });
  });
}
