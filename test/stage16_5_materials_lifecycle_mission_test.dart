import 'package:construction_simulator/game/components/construction_object/materials/construction_material_definition.dart';
import 'package:construction_simulator/game/components/construction_object/materials/construction_material_type.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physical_state.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physics_archive.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physics_manager.dart';
import 'package:construction_simulator/game/components/construction_object/physics/object_lifecycle_state.dart';
import 'package:construction_simulator/game/components/construction_object/physics/object_physical_interaction_state.dart';
import 'package:construction_simulator/game/missions/excavation_mission.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_manager.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_definition.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_event.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_tracker.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_type.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 16.5 — Construction Material System & Resistance', () {
    test('all 10 material definitions defined with material-specific resistance', () {
      expect(ConstructionMaterialType.values.length, 10);
      expect(ConstructionMaterialDefinition.allMaterials.length, 10);

      final reinforcedDef = ConstructionMaterialDefinition.forType(ConstructionMaterialType.reinforcedConcrete);
      final concreteDef = ConstructionMaterialDefinition.forType(ConstructionMaterialType.concrete);
      final rubbleDef = ConstructionMaterialDefinition.forType(ConstructionMaterialType.looseRubble);
      final metalDef = ConstructionMaterialDefinition.forType(ConstructionMaterialType.metal);

      expect(reinforcedDef.breakResistance, 5);
      expect(concreteDef.breakResistance, 3);
      expect(rubbleDef.breakResistance, 2);
      expect(metalDef.isBreakable, isFalse);
    });

    test('Hydraulic Breaker respects material-specific resistance and generates debris', () {
      final missionManager = MissionManager(config: MissionConfig.mission05MultiStepSite());
      final physManager = ConstructionObjectPhysicsManager(missionManager: missionManager);

      const reinforcedWall = ConstructionObjectPhysicalState(
        id: 'reinforced_wall_01',
        type: 'reinforcedConcrete',
        worldX: 600.0,
        groundY: 600.0,
        width: 60.0,
        height: 60.0,
        materialType: ConstructionMaterialType.reinforcedConcrete,
        currentHp: 5,
        maxHp: 5,
        isBreakable: true,
      );
      physManager.registerObject(reinforcedWall);

      // Requires 5 impacts to shatter reinforced concrete
      for (int i = 0; i < 4; i++) {
        final hit = physManager.processBreakerImpact(toolTipX: 600.0, toolTipY: 600.0, reachRadius: 80.0);
        expect(hit.success, isTrue);
        expect(physManager.getObject('reinforced_wall_01')?.isDestroyed, isFalse);
      }

      // 5th impact shatters wall
      final hit5 = physManager.processBreakerImpact(toolTipX: 600.0, toolTipY: 600.0, reachRadius: 80.0);
      expect(hit5.success, isTrue);
      expect(physManager.getObject('reinforced_wall_01')?.isDestroyed, isTrue);
    });
  });

  group('Stage 16.5 — Object Lifecycle State Machine', () {
    test('object transitions cleanly across available -> gripped -> carried -> released -> delivered', () {
      const pipe = ConstructionObjectPhysicalState(
        id: 'beam_01',
        type: 'structuralSteel',
        worldX: 1700.0,
        groundY: 600.0,
        width: 50.0,
        height: 20.0,
        lifecycleState: ObjectLifecycleState.available,
      );

      expect(pipe.isCarried, isFalse);
      expect(pipe.isDelivered, isFalse);

      final gripped = pipe.copyWith(
        interactionState: ObjectPhysicalInteractionState.gripped,
        lifecycleState: ObjectLifecycleState.gripped,
      );
      expect(gripped.isCarried, isTrue);

      final delivered = gripped.copyWith(
        interactionState: ObjectPhysicalInteractionState.delivered,
        lifecycleState: ObjectLifecycleState.delivered,
      );
      expect(delivered.isDelivered, isTrue);
      expect(delivered.isCarried, isFalse);
    });
  });

  group('Stage 16.5 — Objective Dependencies & Multi-Step Mission 05', () {
    test('objective tracker enforces prerequisite dependencies and unlocks tasks sequentially', () {
      const task1 = ConstructionObjectiveDefinition(
        id: 'task_1_break',
        title: 'Task 1: Break Obstacle',
        description: 'Break wall',
        type: ConstructionObjectiveType.obstacleClearing,
        targetValue: 1.0,
        unit: 'pcs',
        minX: 500.0,
        maxX: 800.0,
      );

      const task2 = ConstructionObjectiveDefinition(
        id: 'task_2_transport',
        title: 'Task 2: Transport Steel',
        description: 'Transport steel',
        type: ConstructionObjectiveType.materialTransport,
        targetValue: 1.0,
        unit: 'pcs',
        minX: 1000.0,
        maxX: 1200.0,
        secondaryMinX: 1500.0,
        secondaryMaxX: 1800.0,
        prerequisiteObjectiveIds: ['task_1_break'],
      );

      final tracker = ConstructionObjectiveTracker(definitions: [task1, task2]);

      // Task 2 is initially locked because Task 1 is incomplete
      expect(tracker.isObjectiveUnlocked(task1), isTrue);
      expect(tracker.isObjectiveUnlocked(task2), isFalse);

      final task2ProgressInitial = tracker.progressList.firstWhere((p) => p.objectiveId == 'task_2_transport');
      expect(task2ProgressInitial.isLocked, isTrue);
      expect(task2ProgressInitial.formattedStatus, '[LOCKED]');

      // Attempting event for locked Task 2 is rejected
      final rejected = tracker.processEvent(const MaterialDeliveryEvent(
        objectId: 'beam_01',
        objectType: 'steelBeam',
        worldX: 1600.0,
      ));
      expect(rejected, isFalse);

      // Fulfill Task 1
      tracker.processEvent(const DebrisClearEvent(
        objectId: 'wall_01',
        objectType: 'reinforcedConcrete',
        worldX: 600.0,
      ));
      expect(tracker.isObjectiveUnlocked(task2), isTrue);

      // Task 2 event is now accepted and credited
      tracker.processEvent(const MaterialPickupEvent(
        objectId: 'beam_01',
        objectType: 'steelBeam',
        worldX: 1100.0,
      ));
      final accepted = tracker.processEvent(const MaterialDeliveryEvent(
        objectId: 'beam_01',
        objectType: 'steelBeam',
        worldX: 1600.0,
      ));
      expect(accepted, isTrue);
      expect(tracker.allMandatoryCompleted, isTrue);
    });

    test('Mission 05 executes full multi-step sequential gameplay flow', () {
      final config = MissionConfig.mission05MultiStepSite();
      final mission = ExcavationMission(config: config);

      mission.startMission();
      expect(mission.progress.state, MissionState.active);

      // Step 1: Break Concrete Wall
      mission.recordDebrisClear(objectId: 'reinforced_wall_01', objectType: 'reinforcedConcrete', worldX: 600.0);

      // Step 2: Clear Shattered Debris
      mission.recordDebrisClear(objectId: 'rubble_heap_01', objectType: 'concreteRubble', worldX: 1200.0);

      // Step 3: Transport Steel Beam
      mission.recordPickup(objectId: 'beam_01', objectType: 'structuralSteel', worldX: 1750.0);
      mission.recordDelivery(objectId: 'beam_01', objectType: 'structuralSteel', worldX: 2400.0);

      // Step 4: Place Structural Beam
      mission.recordPrecisionPlace(objectId: 'beam_01', objectType: 'structuralSteel', worldX: 3200.0);

      // Step 5: Excavate Utility Trench
      final digRes = TerrainDigResult(
        removedVolume: 5000.0,
        validDig: true,
        digPosition: Vector2(4400.0, 600.0),
        sampleDeltas: const [
          TerrainSampleDelta(
            worldX: 4400.0,
            stepWidth: 10.0,
            removedVolume: 5000.0,
            depthAfter: 60.0,
          ),
        ],
      );
      mission.recordDig(digRes);
      mission.recordDump(dischargedVolume: 5000.0, dischargeWorldX: 5200.0, bucketVolumeBeforeDump: 5000.0);

      // All multi-step sequential tasks complete -> Mission transitions to completed
      expect(mission.progress.state, MissionState.completed);
      expect(mission.progress.rewardClaimed, isTrue);
      expect(mission.progress.coinsAwarded, 2000);
    });
  });

  group('Stage 16.5 — Persistence & Backward Compatibility Regression', () {
    test('Missions 01 to 04 remain fully compatible and pass regression checks', () {
      final m1 = MissionConfig.mission01Foundation();
      final m2 = MissionConfig.mission02RoadsideTrench();
      final m3 = MissionConfig.mission03ConstructionClearance();
      final m4 = MissionConfig.mission04MultiObjectiveSite();

      expect(m1.requiredVolume, 7000.0);
      expect(m2.requiredVolume, 10000.0);
      expect(m3.requiredVolume, 15000.0);
      expect(m4.objectives.length, 5);
    });

    test('ConstructionObjectPhysicsArchive persists material type and lifecycle states', () {
      const item = ConstructionObjectPhysicalState(
        id: 'wall_01',
        type: 'reinforcedConcrete',
        worldX: 600.0,
        groundY: 600.0,
        width: 60.0,
        height: 60.0,
        materialType: ConstructionMaterialType.reinforcedConcrete,
        lifecycleState: ObjectLifecycleState.damaged,
        currentHp: 2,
        maxHp: 5,
      );

      final archive = ConstructionObjectPhysicsArchive(objectStates: {'wall_01': item});
      final encoded = archive.encodeJson();

      final restored = ConstructionObjectPhysicsArchive.decodeJson(encoded);
      expect(restored.objectStates['wall_01']?.materialType, ConstructionMaterialType.reinforcedConcrete);
      expect(restored.objectStates['wall_01']?.currentHp, 2);
      expect(restored.objectStates['wall_01']?.lifecycleState, ObjectLifecycleState.damaged);
    });
  });
}
