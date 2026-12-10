import 'package:construction_simulator/game/components/excavator/attachments/attachment_interaction_controller.dart';
import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_archive.dart';
import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_definition.dart';
import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_manager.dart';
import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_type.dart';
import 'package:construction_simulator/game/components/excavator/attachments/grapple_attachment.dart';
import 'package:construction_simulator/game/components/excavator/attachments/hydraulic_breaker_attachment.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 16.3 — Attachment Architecture & Definitions', () {
    test('all 5 attachment types defined with accurate playable metadata', () {
      expect(ExcavatorAttachmentType.values.length, 5);
      expect(ExcavatorAttachmentDefinition.allDefinitions.length, 5);

      final bucketDef = ExcavatorAttachmentDefinition.forType(ExcavatorAttachmentType.standardBucket);
      final breakerDef = ExcavatorAttachmentDefinition.forType(ExcavatorAttachmentType.hydraulicBreaker);
      final grappleDef = ExcavatorAttachmentDefinition.forType(ExcavatorAttachmentType.grapple);
      final gradingDef = ExcavatorAttachmentDefinition.forType(ExcavatorAttachmentType.gradingBucket);
      final augerDef = ExcavatorAttachmentDefinition.forType(ExcavatorAttachmentType.auger);

      expect(bucketDef.isPlayable, isTrue);
      expect(breakerDef.isPlayable, isTrue);
      expect(grappleDef.isPlayable, isTrue);
      expect(gradingDef.isPlayable, isFalse);
      expect(augerDef.isPlayable, isFalse);

      expect(breakerDef.toolLength, greaterThan(bucketDef.toolLength));
    });

    test('ExcavatorAttachmentManager enforces single active attachment and blocks non-playable switching', () {
      final excavator = ExcavatorComponent();
      final manager = ExcavatorAttachmentManager(excavator: excavator);

      expect(manager.activeType, ExcavatorAttachmentType.standardBucket);
      expect(manager.isBucketActive, isTrue);

      // Switching to playable breaker succeeds
      final okBreaker = manager.equipAttachment(ExcavatorAttachmentType.hydraulicBreaker);
      expect(okBreaker, isTrue);
      expect(manager.activeType, ExcavatorAttachmentType.hydraulicBreaker);
      expect(manager.isBreakerActive, isTrue);
      expect(manager.isBucketActive, isFalse);

      // Switching to unplayable grading bucket fails cleanly
      final okGrading = manager.equipAttachment(ExcavatorAttachmentType.gradingBucket);
      expect(okGrading, isFalse);
      expect(manager.activeType, ExcavatorAttachmentType.hydraulicBreaker);
    });
  });

  group('Stage 16.3 — Bucket Soil Inventory Preservation Rule', () {
    test('soil inventory is preserved when switching away from bucket and restored when re-equipping', () {
      final excavator = ExcavatorComponent();
      final manager = ExcavatorAttachmentManager(excavator: excavator);

      // 1. Collect soil into bucket
      excavator.bucketSoil.collect(1500.0);
      expect(excavator.bucketSoil.currentVolume, 1500.0);

      // 2. Equip hydraulic breaker -> Bucket soil is preserved in manager, active bucket soil cleared
      manager.equipAttachment(ExcavatorAttachmentType.hydraulicBreaker);
      expect(excavator.bucketSoil.currentVolume, 0.0);
      expect(manager.preservedBucketSoilVolume, 1500.0);

      // 3. Equip grapple -> Preserved soil remains intact
      manager.equipAttachment(ExcavatorAttachmentType.grapple);
      expect(manager.preservedBucketSoilVolume, 1500.0);

      // 4. Re-equip standard bucket -> Preserved soil volume is restored exactly
      manager.equipAttachment(ExcavatorAttachmentType.standardBucket);
      expect(excavator.bucketSoil.currentVolume, 1500.0);
      expect(manager.preservedBucketSoilVolume, 0.0);
    });
  });

  group('Stage 16.3 — Hydraulic Breaker & Grapple Action Mechanics', () {
    test('Hydraulic Breaker action breaks obstacle debris inside clearing zone', () {
      final excavator = ExcavatorComponent();
      final manager = ExcavatorAttachmentManager(excavator: excavator);
      final missionManager = MissionManager(config: MissionConfig.mission04MultiObjectiveSite());
      final controller = AttachmentInteractionController(
        excavator: excavator,
        attachmentManager: manager,
        missionManager: missionManager,
      );

      missionManager.startMission();
      manager.equipAttachment(ExcavatorAttachmentType.hydraulicBreaker);

      final breakerComponent = HydraulicBreakerAttachment();

      // Breaker action outside clearing zone -> No credit
      final ok1 = controller.performBreakerAction(
        worldX: 100.0,
        reachRadius: 80.0,
        breakerComponent: breakerComponent,
      );
      expect(ok1, isFalse);

      // Breaker action inside clearing zone (X = 2700.0) -> Clears rubble debris
      final ok2 = controller.performBreakerAction(
        worldX: 2700.0,
        reachRadius: 80.0,
        breakerComponent: breakerComponent,
      );
      expect(ok2, isTrue);

      final progress = missionManager.mission.objectiveTracker.progressList
          .firstWhere((p) => p.objectiveId == 'm4_obj_clear_rubble');
      expect(progress.currentValue, 1.0);
    });

    test('Grapple grabs material in pickup zone, carries item, and delivers to target delivery zone', () {
      final excavator = ExcavatorComponent();
      final manager = ExcavatorAttachmentManager(excavator: excavator);
      final missionManager = MissionManager(config: MissionConfig.mission04MultiObjectiveSite());
      final controller = AttachmentInteractionController(
        excavator: excavator,
        attachmentManager: manager,
        missionManager: missionManager,
      );

      missionManager.startMission();
      manager.equipAttachment(ExcavatorAttachmentType.grapple);

      final grappleComponent = GrappleAttachment();
      manager.activeAttachmentComponent = grappleComponent;

      expect(manager.preservedCarriedObjectId, isNull);
      expect(grappleComponent.carriedObjectId, isNull);
      expect(excavator.carriedMaterialType, isNull);

      // 1. Grab in pickup zone (X = 1600.0)
      final okGrab = controller.performGrappleAction(
        worldX: 1600.0,
        grappleComponent: grappleComponent,
      );
      expect(okGrab, isTrue);
      expect(grappleComponent.carriedObjectId, 'pipe_01');
      expect(excavator.carriedMaterialType, 'concretePipe');

      // 2. Release inside delivery zone (X = 2200.0) -> Delivered and credited
      final okRelease = controller.performGrappleAction(
        worldX: 2200.0,
        grappleComponent: grappleComponent,
      );
      expect(okRelease, isTrue);
      expect(grappleComponent.carriedObjectId, isNull);
      expect(excavator.carriedMaterialType, isNull);

      final progress = missionManager.mission.objectiveTracker.progressList
          .firstWhere((p) => p.objectiveId == 'm4_obj_transport_pipe');
      expect(progress.currentValue, 1.0);
      expect(progress.isCompleted, isTrue);
    });
  });

  group('Stage 16.3 — Persistence & RESET WORLD Integration', () {
    test('ExcavatorAttachmentState encodes and validates FNV-1a checksum', () {
      const state = ExcavatorAttachmentState(
        activeType: ExcavatorAttachmentType.hydraulicBreaker,
        preservedBucketSoilVolume: 1250.0,
        carriedObjectId: 'pipe_01',
        carriedObjectType: 'concretePipe',
      );

      final encoded = state.encodeJson();
      expect(encoded, contains('checksum'));

      final restored = ExcavatorAttachmentState.decodeJson(encoded);
      expect(restored.activeType, ExcavatorAttachmentType.hydraulicBreaker);
      expect(restored.preservedBucketSoilVolume, 1250.0);
      expect(restored.carriedObjectId, 'pipe_01');
    });

    test('RESET WORLD resets attachment manager to standard bucket and clears state', () {
      final excavator = ExcavatorComponent();
      final manager = ExcavatorAttachmentManager(excavator: excavator);

      manager.equipAttachment(ExcavatorAttachmentType.grapple);
      manager.preservedBucketSoilVolume = 800.0;
      excavator.carriedMaterialType = 'concretePipe';

      manager.resetToDefault();

      expect(manager.activeType, ExcavatorAttachmentType.standardBucket);
      expect(manager.preservedBucketSoilVolume, 0.0);
      expect(excavator.carriedMaterialType, isNull);
    });
  });
}
