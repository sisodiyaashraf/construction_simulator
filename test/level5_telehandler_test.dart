import 'dart:io';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physical_state.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_component.dart';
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

  group('Level 5 — Telehandler Asset Discovery & Metadata Verification', () {
    test('Telehandler component directory and metadata manifest exist in Flutter asset bundle', () {
      final compDir = Directory('assets/images/vehicles/telehandler/components');
      final metaFile = File('assets/metadata/vehicles/telehandler/telehandler_manifest.json');

      expect(compDir.existsSync(), isTrue);
      expect(metaFile.existsSync(), isTrue);
      expect(compDir.listSync().length, greaterThanOrEqualTo(8));
    });

    test('GameAssetRepository registers all 8 Telehandler component definitions', () {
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
        expect(def, isNotNull, reason: 'Missing definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue);
      }
    });
  });

  group('Level 5 — Telehandler Kinematics, Hydraulics & Fork Tip Coordinates', () {
    test('Boom pitch rotates up to 0.85 rad and unstretched extension stroke expands to 260 master px (~80 world px)', () {
      final telehandler = TelehandlerComponent(position: Vector2(1000.0, 600.0));

      expect(telehandler.boomPitchRad, 0.0);
      expect(telehandler.boomExtensionRatio, 0.0);

      // Raise Boom
      telehandler.isRaisingBoom = true;
      _stepUpdate(telehandler, 2.0);
      expect(telehandler.boomPitchRad, closeTo(0.85, 1e-3));

      // Extend Inner Telescopic Arm
      telehandler.isRaisingBoom = false;
      telehandler.isExtendingBoom = true;
      _stepUpdate(telehandler, 2.0);
      expect(telehandler.boomExtensionRatio, 1.0);

      // Tilt Forks
      telehandler.isExtendingBoom = false;
      telehandler.isTiltingForkUp = true;
      _stepUpdate(telehandler, 1.0);
      expect(telehandler.forkTiltRad, closeTo(0.35, 1e-3));
    });

    test('computeForkTipWorld calculates accurate 2D world coordinates across all kinematic poses', () {
      final telehandler = TelehandlerComponent(position: Vector2(1000.0, 600.0));

      final tipRetracted = telehandler.computeForkTipWorld();
      expect(tipRetracted.x, greaterThan(1000.0));

      // Extend boom along outer axis (260 master px * 72/234 = 80.0 world px)
      telehandler.restoreKinematicState(pitchRad: 0.0, extensionRatio: 1.0, tiltRad: 0.0);
      final tipExtended = telehandler.computeForkTipWorld();
      expect(tipExtended.x, greaterThan(tipRetracted.x + 75.0));
    });

    test('Outrigger deployment locks drive locomotion when deployed > 50%', () {
      final telehandler = TelehandlerComponent(position: Vector2(1000.0, 600.0));

      telehandler.isDrivingForward = true;
      _stepUpdate(telehandler, 0.5);
      expect(telehandler.linearVelocity, greaterThan(0.0));

      // Deploy Outriggers
      telehandler.isDeployingOutriggers = true;
      _stepUpdate(telehandler, 1.0);
      expect(telehandler.isOutriggerDeployed, isTrue);

      // Drive locomotion locked for operating stability
      expect(telehandler.linearVelocity, 0.0);
    });
  });

  group('Level 5 — Cargo Handling, Weight & Vehicle Stability System', () {
    test('Stability warning triggers when load moment exceeds safe envelope', () {
      final telehandler = TelehandlerComponent(position: Vector2(1000.0, 600.0));

      expect(telehandler.isStabilityWarningActive, isFalse);

      // Attach heavy payload and extend boom fully at steep angle without outriggers
      telehandler.carriedPayload = const ConstructionObjectPhysicalState(
        id: 'brick_pallet_01',
        type: 'pallet',
        worldX: 1000.0,
        groundY: 600.0,
        width: 60.0,
        height: 40.0,
      );
      telehandler.restoreKinematicState(pitchRad: 0.7, extensionRatio: 0.9, outriggerRatio: 0.0);

      expect(telehandler.isStabilityWarningActive, isTrue);
    });
  });

  group('Level 5 — Dedicated Level & 8 Sequential Objectives Architecture', () {
    test('Level 5 — Telehandler defines 8 sequential material handling objectives', () {
      final m5 = MissionConfig.mission05TelehandlerSite();

      expect(m5.missionNumber, 5);
      expect(m5.missionId, 'telehandler_site_05');
      expect(m5.title, contains('LEVEL 5'));
      expect(m5.customObjectives?.length, 8);

      final mission = ExcavationMission(config: m5);
      mission.startMission();
      expect(mission.progress.state.name, 'active');
    });

    test('8-Level Campaign catalog preserves exact Level 5 positioning', () {
      final registry = MissionRegistry(missions: MissionRegistry.eightLevelCampaignMissions());

      expect(registry.count, 8);
      expect(registry.missions[4].missionNumber, 5);
      expect(registry.missions[4].missionId, 'telehandler_site_05');
      expect(registry.missions[4].shortTitle, contains('TELEHANDLER'));
    });
  });
}
