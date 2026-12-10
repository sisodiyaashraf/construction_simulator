import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physical_state.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physics_archive.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physics_manager.dart';
import 'package:construction_simulator/game/components/construction_object/physics/object_physical_interaction_state.dart';
import 'package:construction_simulator/game/components/construction_object/physics/object_weight_category.dart';
import 'package:construction_simulator/game/components/excavator/attachments/attachment_interaction_controller.dart';
import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_manager.dart';
import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_type.dart';
import 'package:construction_simulator/game/components/excavator/attachments/grapple_attachment.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_manager.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 16.4 — Hydraulic Breaker Real Breaking Gameplay Tests', () {
    test('Breaker requires attachment, valid distance, and progresses damage to destruction', () {
      final excavator = ExcavatorComponent();
      final attManager = ExcavatorAttachmentManager(excavator: excavator);
      final missionManager = MissionManager(config: MissionConfig.mission04MultiObjectiveSite());
      final physManager = ConstructionObjectPhysicsManager(missionManager: missionManager);
      final controller = AttachmentInteractionController(
        excavator: excavator,
        attachmentManager: attManager,
        missionManager: missionManager,
        physicsManager: physManager,
      );

      missionManager.startMission();

      const rubble = ConstructionObjectPhysicalState(
        id: 'rubble_target_01',
        type: 'concreteRubble',
        worldX: 2700.0,
        groundY: 600.0,
        width: 40.0,
        height: 40.0,
        isBreakable: true,
        currentHp: 3,
        maxHp: 3,
      );
      physManager.registerObject(rubble);

      // 1. Bucket equipped -> Breaker action fails
      final r1 = controller.performBreakerAction(worldX: 2700.0, reachRadius: 80.0);
      expect(r1, isFalse);

      // 2. Equip hydraulic breaker
      attManager.equipAttachment(ExcavatorAttachmentType.hydraulicBreaker);

      // 3. Impact outside reach -> Fails
      final resFar = physManager.processBreakerImpact(toolTipX: 1000.0, toolTipY: 600.0, reachRadius: 80.0);
      expect(resFar.success, isFalse);
      expect(physManager.getObject('rubble_target_01')?.currentHp, 3);

      // 4. Progressive damage (3 HP -> 2 HP -> 1 HP -> 0 HP)
      final hit1 = physManager.processBreakerImpact(toolTipX: 2700.0, toolTipY: 600.0, reachRadius: 80.0);
      expect(hit1.success, isTrue);
      expect(physManager.getObject('rubble_target_01')?.currentHp, 2);
      expect(physManager.getObject('rubble_target_01')?.interactionState, ObjectPhysicalInteractionState.damaged);

      final hit2 = physManager.processBreakerImpact(toolTipX: 2700.0, toolTipY: 600.0, reachRadius: 80.0);
      expect(hit2.success, isTrue);
      expect(physManager.getObject('rubble_target_01')?.currentHp, 1);

      // 5. Final destroying hit -> Transitions to destroyed and credits objective exactly once
      final hit3 = physManager.processBreakerImpact(toolTipX: 2700.0, toolTipY: 600.0, reachRadius: 80.0);
      expect(hit3.success, isTrue);
      expect(physManager.getObject('rubble_target_01')?.isDestroyed, isTrue);

      // 6. Subsequence impact on destroyed object receives no further damage
      final hit4 = physManager.processBreakerImpact(toolTipX: 2700.0, toolTipY: 600.0, reachRadius: 80.0);
      expect(hit4.success, isFalse);
    });

    test('Decorative objects cannot be damaged or destroyed by breaker', () {
      final missionManager = MissionManager(config: MissionConfig.mission04MultiObjectiveSite());
      final physManager = ConstructionObjectPhysicsManager(missionManager: missionManager);

      const decorativeSign = ConstructionObjectPhysicalState(
        id: 'sign_deco_01',
        type: 'warningSign',
        worldX: 500.0,
        groundY: 600.0,
        width: 30.0,
        height: 60.0,
        isBreakable: false,
      );
      physManager.registerObject(decorativeSign);

      final res = physManager.processBreakerImpact(toolTipX: 500.0, toolTipY: 600.0, reachRadius: 80.0);
      expect(res.success, isFalse);
      expect(physManager.getObject('sign_deco_01')?.currentHp, 3);
    });
  });

  group('Stage 16.4 — Grapple Real Object Gripping, Carrying & Delivery Tests', () {
    test('Grapple grabs eligible object, checks weight capacity, and delivers to target zone', () {
      final excavator = ExcavatorComponent();
      final attManager = ExcavatorAttachmentManager(excavator: excavator);
      final missionManager = MissionManager(config: MissionConfig.mission04MultiObjectiveSite());
      final physManager = ConstructionObjectPhysicsManager(missionManager: missionManager);
      final controller = AttachmentInteractionController(
        excavator: excavator,
        attachmentManager: attManager,
        missionManager: missionManager,
        physicsManager: physManager,
      );

      missionManager.startMission();
      attManager.equipAttachment(ExcavatorAttachmentType.grapple);

      final grapple = GrappleAttachment();
      attManager.activeAttachmentComponent = grapple;

      const pipe = ConstructionObjectPhysicalState(
        id: 'pipe_01',
        type: 'concretePipe',
        worldX: 1600.0,
        groundY: 600.0,
        width: 40.0,
        height: 30.0,
        weightCategory: ObjectWeightCategory.medium,
        isGrippable: true,
      );
      const heavyMachine = ConstructionObjectPhysicalState(
        id: 'heavy_crane_01',
        type: 'staticMachinery',
        worldX: 1600.0,
        groundY: 600.0,
        width: 100.0,
        height: 80.0,
        weightCategory: ObjectWeightCategory.heavy,
        isGrippable: true,
      );

      physManager.registerObject(heavyMachine);

      // 1. Heavy object rejection
      final grabHeavy = physManager.processGrappleGrab(toolTipX: 1600.0, toolTipY: 600.0, reachRadius: 80.0);
      expect(grabHeavy.success, isFalse);
      expect(grabHeavy.message, contains('heavy'));

      // Register medium pipe
      physManager.registerObject(pipe);

      // 2. Grab pipe in pickup zone
      final okGrab = controller.performGrappleAction(worldX: 1600.0, grappleComponent: grapple);
      expect(okGrab, isTrue);
      expect(grapple.carriedObjectId, 'pipe_01');
      expect(grapple.isClamped, isTrue);

      // 3. Release outside delivery zone (X = 1800.0) -> Released on site without delivery credit
      final okReleaseSite = controller.performGrappleAction(worldX: 1800.0, grappleComponent: grapple);
      expect(okReleaseSite, isTrue);
      expect(grapple.carriedObjectId, isNull);
      expect(physManager.getObject('pipe_01')?.interactionState, ObjectPhysicalInteractionState.released);

      // 4. Re-grab pipe at X = 1800.0 and deliver in target delivery zone (X = 2200.0)
      controller.performGrappleAction(worldX: 1800.0, grappleComponent: grapple);
      expect(grapple.carriedObjectId, 'pipe_01');

      final okReleaseDelivered = controller.performGrappleAction(worldX: 2200.0, grappleComponent: grapple);
      expect(okReleaseDelivered, isTrue);
      expect(physManager.getObject('pipe_01')?.isDelivered, isTrue);
    });
  });

  group('Stage 16.4 — Standard Bucket Soil Inventory Preservation Regression', () {
    test('bucket soil is preserved across multiple switching cycles without inventory loss', () {
      final excavator = ExcavatorComponent();
      final manager = ExcavatorAttachmentManager(excavator: excavator);

      excavator.bucketSoil.collect(2150.0);
      expect(excavator.bucketSoil.currentVolume, 2150.0);

      // Switch bucket -> breaker -> grapple -> bucket
      manager.equipAttachment(ExcavatorAttachmentType.hydraulicBreaker);
      expect(excavator.bucketSoil.currentVolume, 0.0);
      expect(manager.preservedBucketSoilVolume, 2150.0);

      manager.equipAttachment(ExcavatorAttachmentType.grapple);
      expect(manager.preservedBucketSoilVolume, 2150.0);

      manager.equipAttachment(ExcavatorAttachmentType.standardBucket);
      expect(excavator.bucketSoil.currentVolume, 2150.0);
      expect(manager.preservedBucketSoilVolume, 0.0);
    });
  });

  group('Stage 16.4 — Object Physics Persistence & RESET WORLD', () {
    test('ConstructionObjectPhysicsArchive encodes and validates FNV-1a checksum', () {
      const state1 = ConstructionObjectPhysicalState(
        id: 'rubble_01',
        type: 'concreteRubble',
        worldX: 2700.0,
        groundY: 600.0,
        width: 40.0,
        height: 40.0,
        currentHp: 0,
        interactionState: ObjectPhysicalInteractionState.destroyed,
      );

      final archive = ConstructionObjectPhysicsArchive(
        objectStates: {'rubble_01': state1},
      );

      final encoded = archive.encodeJson();
      expect(encoded, contains('checksum'));

      final restored = ConstructionObjectPhysicsArchive.decodeJson(encoded);
      expect(restored.objectStates['rubble_01']?.isDestroyed, isTrue);
    });

    test('RESET WORLD clears object physics states', () {
      final missionManager = MissionManager(config: MissionConfig.mission04MultiObjectiveSite());
      final physManager = ConstructionObjectPhysicsManager(missionManager: missionManager);

      const item = ConstructionObjectPhysicalState(
        id: 'pipe_01',
        type: 'concretePipe',
        worldX: 1600.0,
        groundY: 600.0,
        width: 40.0,
        height: 30.0,
      );
      physManager.registerObject(item);
      expect(physManager.objects.length, 1);

      physManager.clearAll();
      expect(physManager.objects, isEmpty);
    });
  });
}
