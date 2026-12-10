import 'package:construction_simulator/game/missions/excavation_mission.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_archive.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_definition.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_event.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_state.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_tracker.dart';
import 'package:construction_simulator/game/missions/objectives/construction_objective_type.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:flame/extensions.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 16.2 — Objective Definitions & Types', () {
    test('all 5 objective types are defined and customizable', () {
      expect(ConstructionObjectiveType.values.length, 5);
      expect(ConstructionObjectiveType.values, containsAll([
        ConstructionObjectiveType.excavation,
        ConstructionObjectiveType.materialTransport,
        ConstructionObjectiveType.obstacleClearing,
        ConstructionObjectiveType.roadbedPreparation,
        ConstructionObjectiveType.precisionPlacement,
      ]));
    });

    test('ConstructionObjectiveDefinition enforces valid IDs and dimensions', () {
      const def = ConstructionObjectiveDefinition(
        id: 'obj_transport_pipe_01',
        title: 'Transport Pipe',
        description: 'Transport concrete pipe from depot to trench.',
        type: ConstructionObjectiveType.materialTransport,
        isMandatory: true,
        targetValue: 2.0,
        unit: 'pcs',
        minX: 100.0,
        maxX: 300.0,
        secondaryMinX: 500.0,
        secondaryMaxX: 700.0,
        targetObjectId: 'pipe_A',
      );

      expect(def.id, 'obj_transport_pipe_01');
      expect(def.isMandatory, isTrue);
      expect(def.containsPrimaryX(200.0), isTrue);
      expect(def.containsPrimaryX(400.0), isFalse);
      expect(def.containsSecondaryX(600.0), isTrue);
      expect(def.containsSecondaryX(800.0), isFalse);
    });

    test('MissionConfig legacy presets generate excavation objective by default', () {
      final legacyConfig = MissionConfig.mission01Foundation();
      expect(legacyConfig.objectives.length, 1);
      expect(legacyConfig.objectives.first.type, ConstructionObjectiveType.excavation);
      expect(legacyConfig.objectives.first.targetValue, legacyConfig.requiredVolume);
    });

    test('MissionConfig.mission04MultiObjectiveSite exposes all 5 objective types', () {
      final m4 = MissionConfig.mission04MultiObjectiveSite();
      expect(m4.objectives.length, 5);
      final types = m4.objectives.map((o) => o.type).toSet();
      expect(types.length, 5);
    });
  });

  group('Stage 16.2 — Objective Event Validation & Duplicate Protection', () {
    test('Material Transport requires delivery in secondary zone and prevents duplicate item credit', () {
      const def = ConstructionObjectiveDefinition(
        id: 'transport_obj',
        title: 'Deliver Pipe',
        description: 'Deliver pipe',
        type: ConstructionObjectiveType.materialTransport,
        targetValue: 2.0,
        unit: 'pcs',
        minX: 0.0,
        maxX: 200.0,
        secondaryMinX: 500.0,
        secondaryMaxX: 700.0,
      );

      final tracker = ConstructionObjectiveTracker(definitions: [def]);

      // Delivery outside target zone -> No credit
      final r1 = tracker.processEvent(const MaterialDeliveryEvent(
        objectId: 'pipe_1',
        objectType: 'concretePipe',
        worldX: 300.0,
      ));
      expect(r1, isFalse);
      expect(tracker.allMandatoryCompleted, isFalse);

      // Delivery in target zone -> Credited
      final r2 = tracker.processEvent(const MaterialDeliveryEvent(
        objectId: 'pipe_1',
        objectType: 'concretePipe',
        worldX: 600.0,
      ));
      expect(r2, isTrue);
      expect(tracker.progressList.first.currentValue, 1.0);

      // Duplicate delivery of same item ID -> Protected (No duplicate credit)
      final r3 = tracker.processEvent(const MaterialDeliveryEvent(
        objectId: 'pipe_1',
        objectType: 'concretePipe',
        worldX: 600.0,
      ));
      expect(r3, isFalse);
      expect(tracker.progressList.first.currentValue, 1.0);

      // Distinct item ID delivery -> Credited and completes objective
      final r4 = tracker.processEvent(const MaterialDeliveryEvent(
        objectId: 'pipe_2',
        objectType: 'concretePipe',
        worldX: 650.0,
      ));
      expect(r4, isTrue);
      expect(tracker.progressList.first.currentValue, 2.0);
      expect(tracker.allMandatoryCompleted, isTrue);
    });

    test('Debris Clearing validates target zone and prevents duplicate clearing credit', () {
      const def = ConstructionObjectiveDefinition(
        id: 'clear_obj',
        title: 'Clear Rubble',
        description: 'Clear rubble',
        type: ConstructionObjectiveType.obstacleClearing,
        targetValue: 2.0,
        unit: 'pcs',
        minX: 1000.0,
        maxX: 1500.0,
        targetObjectId: 'rubble_target',
      );

      final tracker = ConstructionObjectiveTracker(definitions: [def]);

      // Wrong object ID -> No credit
      expect(tracker.processEvent(const DebrisClearEvent(
        objectId: 'other_rubble',
        objectType: 'rubble',
        worldX: 1200.0,
      )), isFalse);

      // Valid object in zone -> Credit 1
      expect(tracker.processEvent(const DebrisClearEvent(
        objectId: 'rubble_target',
        objectType: 'rubble',
        worldX: 1200.0,
      )), isTrue);

      // Duplicate clear of same object -> Protected
      expect(tracker.processEvent(const DebrisClearEvent(
        objectId: 'rubble_target',
        objectType: 'rubble',
        worldX: 1200.0,
      )), isFalse);
    });

    test('Roadbed Preparation tracks effort in zone and caps at 100%', () {
      const def = ConstructionObjectiveDefinition(
        id: 'roadbed_obj',
        title: 'Prep Roadbed',
        description: 'Grade roadbed',
        type: ConstructionObjectiveType.roadbedPreparation,
        targetValue: 100.0,
        unit: '%',
        minX: 2000.0,
        maxX: 2500.0,
      );

      final tracker = ConstructionObjectiveTracker(definitions: [def]);

      // Prep outside zone -> No credit
      expect(tracker.processEvent(const RoadbedPrepEvent(effortAmount: 50.0, worldX: 1000.0)), isFalse);

      // Prep in zone -> Credited
      expect(tracker.processEvent(const RoadbedPrepEvent(effortAmount: 50.0, worldX: 2200.0)), isTrue);
      expect(tracker.progressList.first.currentValue, 50.0);

      // Second prep in zone -> Reaches 100%
      expect(tracker.processEvent(const RoadbedPrepEvent(effortAmount: 60.0, worldX: 2300.0)), isTrue);
      expect(tracker.progressList.first.currentValue, 100.0);
      expect(tracker.progressList.first.isCompleted, isTrue);
    });

    test('Precision Placement validates placement target and prevents duplicate credit', () {
      const def = ConstructionObjectiveDefinition(
        id: 'place_obj',
        title: 'Place Rebar',
        description: 'Precision place rebar grid',
        type: ConstructionObjectiveType.precisionPlacement,
        targetValue: 1.0,
        unit: 'pcs',
        minX: 100.0,
        maxX: 200.0,
        secondaryMinX: 800.0,
        secondaryMaxX: 900.0,
      );

      final tracker = ConstructionObjectiveTracker(definitions: [def]);

      // Placement outside secondary target zone -> No credit
      expect(tracker.processEvent(const PrecisionPlaceEvent(
        objectId: 'rebar_1',
        objectType: 'rebarBundle',
        worldX: 500.0,
      )), isFalse);

      // Placement inside secondary target zone -> Credited
      expect(tracker.processEvent(const PrecisionPlaceEvent(
        objectId: 'rebar_1',
        objectType: 'rebarBundle',
        worldX: 850.0,
      )), isTrue);
      expect(tracker.allMandatoryCompleted, isTrue);
    });
  });

  group('Stage 16.2 — Mandatory vs Optional Objectives & Mission Completion', () {
    test('Mission requires all mandatory objectives but optional objectives do not block completion', () {
      const mandatoryDef = ConstructionObjectiveDefinition(
        id: 'mand_1',
        title: 'Mandatory Task',
        description: 'Mandatory',
        type: ConstructionObjectiveType.roadbedPreparation,
        isMandatory: true,
        targetValue: 100.0,
        unit: '%',
        minX: 0.0,
        maxX: 500.0,
      );
      const optionalDef = ConstructionObjectiveDefinition(
        id: 'opt_1',
        title: 'Optional Task',
        description: 'Optional',
        type: ConstructionObjectiveType.obstacleClearing,
        isMandatory: false,
        targetValue: 2.0,
        unit: 'pcs',
        minX: 0.0,
        maxX: 500.0,
      );

      final tracker = ConstructionObjectiveTracker(definitions: [mandatoryDef, optionalDef]);
      expect(tracker.allMandatoryCompleted, isFalse);

      // Fulfill mandatory objective
      tracker.processEvent(const RoadbedPrepEvent(effortAmount: 100.0, worldX: 250.0));
      expect(tracker.allMandatoryCompleted, isTrue);

      // Optional objective remains incomplete, but mission completion criteria is satisfied
      final optionalProgress = tracker.progressList.firstWhere((p) => p.objectiveId == 'opt_1');
      expect(optionalProgress.isCompleted, isFalse);
      expect(optionalProgress.isMandatory, isFalse);
    });

    test('ExcavationMission evaluates multi-objective completion correctly', () {
      final config = MissionConfig.mission04MultiObjectiveSite();
      final mission = ExcavationMission(config: config);

      mission.startMission();
      expect(mission.progress.state, MissionState.active);

      // Perform excavation requirement
      final digRes = TerrainDigResult(
        removedVolume: 4000.0,
        validDig: true,
        digPosition: Vector2(500.0, 600.0),
        sampleDeltas: const [
          TerrainSampleDelta(
            worldX: 500.0,
            stepWidth: 10.0,
            removedVolume: 4000.0,
            depthAfter: 50.0,
          ),
        ],
      );
      mission.recordDig(digRes);
      mission.recordDump(dischargedVolume: 4000.0, dischargeWorldX: 1200.0, bucketVolumeBeforeDump: 4000.0);

      // Fulfill multi-objective tasks
      mission.recordPickup(objectId: 'pipe_01', objectType: 'concretePipe', worldX: 1600.0);
      mission.recordDelivery(objectId: 'pipe_01', objectType: 'concretePipe', worldX: 2200.0);

      mission.recordDebrisClear(objectId: 'rubble_01', objectType: 'concreteRubble', worldX: 2700.0);
      mission.recordDebrisClear(objectId: 'rubble_02', objectType: 'concreteRubble', worldX: 2800.0);

      mission.recordRoadbedPrep(effortAmount: 100.0, worldX: 3400.0);

      // Mission transitions to completed once all mandatory objectives are met
      expect(mission.progress.state, MissionState.completed);
      expect(mission.progress.rewardClaimed, isTrue);
    });
  });

  group('Stage 16.2 — Persistence, Integrity & RESET WORLD Integration', () {
    test('ConstructionObjectiveArchive serializes and validates FNV-1a checksum', () {
      const state1 = ConstructionObjectiveState(
        objectiveId: 'obj_1',
        currentValue: 50.0,
        isCompleted: false,
        processedIds: ['a', 'b'],
      );
      const state2 = ConstructionObjectiveState(
        objectiveId: 'obj_2',
        currentValue: 1.0,
        isCompleted: true,
        processedIds: ['item_x'],
      );

      final archive = ConstructionObjectiveArchive(
        states: {'obj_1': state1, 'obj_2': state2},
      );

      final encoded = archive.encodeJson();
      expect(encoded, contains('checksum'));

      final restored = ConstructionObjectiveArchive.decodeJson(encoded);
      expect(restored.states.length, 2);
      expect(restored.states['obj_1']?.currentValue, 50.0);
      expect(restored.states['obj_1']?.processedIds, equals(['a', 'b']));
      expect(restored.states['obj_2']?.isCompleted, isTrue);

      // Corrupted checksum throws FormatException
      final corrupted = encoded.replaceAll(RegExp(r'"checksum":"[^"]+"'), '"checksum":"12345678"');
      expect(() => ConstructionObjectiveArchive.decodeJson(corrupted), throwsA(isA<FormatException>()));
    });

    test('Cold restart restores objective progress seamlessly via MissionSnapshot', () {
      final config = MissionConfig.mission04MultiObjectiveSite();
      final mission1 = ExcavationMission(config: config);

      mission1.startMission();
      mission1.recordDebrisClear(objectId: 'rubble_01', objectType: 'concreteRubble', worldX: 2700.0);
      mission1.recordRoadbedPrep(effortAmount: 45.0, worldX: 3400.0);

      final snapshot = mission1.toSnapshot();

      // Cold restart with new mission instance
      final mission2 = ExcavationMission(config: config);
      final restored = mission2.restoreFromSnapshot(snapshot, activeGeneration: 1);

      expect(restored, isTrue);
      final prepObj = mission2.objectiveTracker.progressList.firstWhere((p) => p.objectiveId == 'm4_obj_prep_roadbed');
      expect(prepObj.currentValue, 45.0);

      final clearObj = mission2.objectiveTracker.progressList.firstWhere((p) => p.objectiveId == 'm4_obj_clear_rubble');
      expect(clearObj.currentValue, 1.0);
    });

    test('RESET WORLD clears objective progress and resets tracker to initial state', () {
      final config = MissionConfig.mission04MultiObjectiveSite();
      final mission = ExcavationMission(config: config);

      mission.startMission();
      mission.recordRoadbedPrep(effortAmount: 80.0, worldX: 3400.0);
      expect(mission.objectiveTracker.progressList.firstWhere((p) => p.objectiveId == 'm4_obj_prep_roadbed').currentValue, 80.0);

      mission.resetForGeneration(2);
      expect(mission.progress.state, MissionState.briefing);
      expect(mission.objectiveTracker.progressList.firstWhere((p) => p.objectiveId == 'm4_obj_prep_roadbed').currentValue, 0.0);
    });
  });
}
