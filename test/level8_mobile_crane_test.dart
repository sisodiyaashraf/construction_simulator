import 'dart:io';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physical_state.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_manager.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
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

  group('Level 8 — Mobile Crane Asset Discovery & Metadata Verification', () {
    test('Mobile Crane V5 component directory and manifest exist in Flutter asset bundle', () {
      final compDir = Directory('assets/images/vehicles/mobile_crane_v5/components');
      final metaFile = File('assets/images/vehicles/mobile_crane_v5/manifests/v5_assembly_and_cable_manifest.json');

      expect(compDir.existsSync(), isTrue);
      expect(metaFile.existsSync(), isTrue);
      expect(compDir.listSync().length, 38);
    });

    test('GameAssetRepository registers all 8 Mobile Crane asset definitions', () {
      final repo = GameAssetRepository();
      final ids = [
        GameAssetRepository.idCraneChassis,
        GameAssetRepository.idCraneCab,
        GameAssetRepository.idCraneSuperstructure,
        GameAssetRepository.idCraneBoomBase,
        GameAssetRepository.idCraneBoomInner,
        GameAssetRepository.idCraneHookBlock,
        GameAssetRepository.idCraneWheel,
        GameAssetRepository.idCraneOutrigger,
      ];

      for (final id in ids) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue);
      }
    });
  });

  group('Level 8 — Slewing Superstructure, Telescopic Boom & Winch Cable Kinematics', () {
    test('Upper superstructure slews independently while truck chassis remains stationary', () {
      final crane = MobileCraneComponent(position: Vector2(1000.0, 600.0));

      expect(crane.superstructureRotationRad, 0.0);
      final initialChassisX = crane.position.x;

      // Rotate Left
      crane.input.rotateLeft = true;
      _stepUpdate(crane, 1.0);
      expect(crane.superstructureRotationRad, lessThan(0.0));
      expect(crane.position.x, equals(initialChassisX)); // Chassis does NOT move during slew

      // Rotate Right
      crane.input.rotateLeft = false;
      crane.input.rotateRight = true;
      _stepUpdate(crane, 2.0);
      expect(crane.superstructureRotationRad, greaterThan(0.0));
    });

    test('Boom pitch and telescopic extension expand reach and update hook tip coordinates', () {
      final crane = MobileCraneComponent(position: Vector2(1000.0, 600.0));

      final tipRetracted = crane.computeHookTipWorld();

      // Raise & Extend Boom
      crane.input.raiseBoom = true;
      crane.input.extendBoom = true;
      _stepUpdate(crane, 2.0);

      expect(crane.boomPitchRad, closeTo(1.10, 1e-3));
      expect(crane.boomExtensionRatio, 1.0);

      final tipExtended = crane.computeHookTipWorld();
      expect(tipExtended.y, lessThan(tipRetracted.y)); // Elevated higher off ground
    });

    test('Winch cable extends and lowers hook block tip vertically', () {
      final crane = MobileCraneComponent(position: Vector2(1000.0, 600.0));

      final initialHookY = crane.computeHookTipWorld().y;

      // Lower Cable
      crane.input.lowerHook = true;
      _stepUpdate(crane, 2.0);

      final loweredHookY = crane.computeHookTipWorld().y;
      expect(loweredHookY, greaterThan(initialHookY + 80.0));
    });

    test('Outrigger deployment locks drive locomotion when deployed > 50%', () {
      final crane = MobileCraneComponent(position: Vector2(1000.0, 600.0));

      crane.input.moveForward = true;
      _stepUpdate(crane, 0.5);
      expect(crane.linearVelocity, greaterThan(0.0));

      // Deploy Outriggers (decelerates smoothly to rest before deploying)
      crane.input.deployOutriggers = true;
      _stepUpdate(crane, 1.2);
      expect(crane.isOutriggerDeployed, isTrue);

      // Drive locomotion locked for lifting safety
      expect(crane.linearVelocity, 0.0);
    });
  });

  group('Level 8 — Cargo Attachment & Vehicle Stability System', () {
    test('Suspended cargo follows hook tip and triggers stability warning when overloaded', () {
      final crane = MobileCraneComponent(position: Vector2(1000.0, 600.0));

      expect(crane.isCarryingCargo, isFalse);
      expect(crane.isStabilityWarningActive, isFalse);

      // Attach heavy concrete beam payload and extend boom fully at steep angle without outriggers
      crane.suspendedCargo = const ConstructionObjectPhysicalState(
        id: 'concrete_beam_01',
        type: 'structural',
        worldX: 1000.0,
        groundY: 600.0,
        width: 100.0,
        height: 40.0,
      );
      crane.restoreKinematicState(pitchRad: 0.6, extensionRatio: 0.8, outriggerRatio: 0.0);

      expect(crane.isCarryingCargo, isTrue);
      expect(crane.isStabilityWarningActive, isTrue);
    });
  });

  group('Level 8 — Fleet Manager & 8-Level Campaign Catalog Integration', () {
    test('VehicleManager manages Mobile Crane as 6th selectable vehicle in fleet', () {
      final crane = MobileCraneComponent();
      final manager = VehicleManager(
        excavator: ExcavatorComponent(),
        dumpTruck: DumpTruckComponent(),
        mobileCrane: crane,
      );

      expect(manager.isMobileCraneActive, isFalse);
      manager.selectVehicle(VehicleType.mobileCrane);
      expect(manager.isMobileCraneActive, isTrue);
      expect(manager.activeVehicleComponent, crane);
    });

    test('Level 8 — Mobile Crane defines dedicated Level 8 environment and configuration', () {
      final m8 = MissionConfig.mission08MobileCraneSite();

      expect(m8.missionNumber, 8);
      expect(m8.missionId, 'mobile_crane_site_08');
      expect(m8.title, contains('LEVEL 8'));

      final mission = ExcavationMission(config: m8);
      mission.startMission();
      expect(mission.progress.state.name, 'active');
    });

    test('8-Level Campaign catalog terminates cleanly at Level 8 Mobile Crane', () {
      final registry = MissionRegistry(missions: MissionRegistry.eightLevelCampaignMissions());

      expect(registry.count, 8);
      expect(registry.missions[7].missionNumber, 8);
      expect(registry.missions[7].missionId, 'mobile_crane_site_08');
      expect(registry.missions[7].shortTitle, contains('MOBILE CRANE'));
    });
  });
}
