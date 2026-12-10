import 'dart:math' as math;

import '../../../missions/mission_manager.dart';
import '../../../missions/objectives/construction_objective_type.dart';
import 'construction_object_physical_state.dart';
import 'object_physical_interaction_state.dart';
import 'object_weight_category.dart';

/// Controller managing physical construction object interaction rules,
/// damage progression, grapple gripping/releasing, and objective dispatching.
class ConstructionObjectPhysicsManager {
  ConstructionObjectPhysicsManager({
    required this.missionManager,
  });

  final MissionManager missionManager;
  final Map<String, ConstructionObjectPhysicalState> _objects = {};

  Map<String, ConstructionObjectPhysicalState> get objects =>
      Map.unmodifiable(_objects);

  void registerObject(ConstructionObjectPhysicalState object) {
    if (!_objects.containsKey(object.id)) {
      _objects[object.id] = object;
    }
  }

  ConstructionObjectPhysicalState? getObject(String id) => _objects[id];

  /// Finds target physical object in reach of tool tip [toolTipX, toolTipY].
  ConstructionObjectPhysicalState? findCandidateObjectInReach({
    required double toolTipX,
    required double toolTipY,
    required double reachRadius,
    bool requireBreakable = false,
    bool requireGrippable = false,
  }) {
    ConstructionObjectPhysicalState? best;
    double minDistance = reachRadius;

    for (final obj in _objects.values) {
      if (!obj.isTargetable || obj.isDestroyed || obj.isDelivered || obj.isPlaced) {
        continue;
      }
      if (requireBreakable && !obj.isBreakable) continue;
      if (requireGrippable && !obj.isGrippable) continue;

      final dist = (obj.worldX - toolTipX).abs();
      if (dist <= minDistance) {
        minDistance = dist;
        best = obj;
      }
    }
    return best;
  }

  /// Executes percussive breaker impact on candidate target object.
  /// Returns a record with result status, hit object, and status message.
  ({bool success, ConstructionObjectPhysicalState? hitObject, String message}) processBreakerImpact({
    required double toolTipX,
    required double toolTipY,
    double reachRadius = 80.0,
  }) {
    final candidate = findCandidateObjectInReach(
      toolTipX: toolTipX,
      toolTipY: toolTipY,
      reachRadius: reachRadius,
      requireBreakable: true,
    );

    if (candidate == null) {
      return (success: false, hitObject: null, message: 'No breakable object in reach');
    }

    if (candidate.isDestroyed) {
      return (success: false, hitObject: candidate, message: 'Object already destroyed');
    }

    final nextHp = math.max(0, candidate.currentHp - 1);
    final isNowDestroyed = nextHp <= 0;

    final updated = candidate.copyWith(
      currentHp: nextHp,
      interactionState: isNowDestroyed
          ? ObjectPhysicalInteractionState.destroyed
          : ObjectPhysicalInteractionState.damaged,
    );

    _objects[candidate.id] = updated;

    if (isNowDestroyed) {
      missionManager.recordDebrisClear(
        objectId: candidate.id,
        objectType: candidate.type,
        worldX: candidate.worldX,
      );
      return (success: true, hitObject: updated, message: 'Obstacle destroyed and cleared!');
    }

    return (success: true, hitObject: updated, message: 'Damaged obstacle ($nextHp/${candidate.maxHp} HP)');
  }

  /// Executes grapple grab on candidate target object.
  ({bool success, ConstructionObjectPhysicalState? grippedObject, String message}) processGrappleGrab({
    required double toolTipX,
    required double toolTipY,
    double reachRadius = 80.0,
  }) {
    final candidate = findCandidateObjectInReach(
      toolTipX: toolTipX,
      toolTipY: toolTipY,
      reachRadius: reachRadius,
      requireGrippable: true,
    );

    if (candidate == null) {
      return (success: false, grippedObject: null, message: 'No grippable object in reach');
    }

    if (candidate.weightCategory == ObjectWeightCategory.heavy) {
      return (success: false, grippedObject: candidate, message: 'Object is too heavy for grapple');
    }

    final updated = candidate.copyWith(
      interactionState: ObjectPhysicalInteractionState.gripped,
    );
    _objects[candidate.id] = updated;

    missionManager.recordPickup(
      objectId: candidate.id,
      objectType: candidate.type,
      worldX: candidate.worldX,
    );

    return (success: true, grippedObject: updated, message: 'Gripped ${candidate.id}');
  }

  /// Executes grapple release at current world position [worldX, groundY].
  ({bool success, ConstructionObjectPhysicalState? releasedObject, String message}) processGrappleRelease({
    required String objectId,
    required double worldX,
    required double groundY,
  }) {
    final existing = _objects[objectId];
    if (existing == null) {
      return (success: false, releasedObject: null, message: 'Object not found');
    }

    bool credited = false;
    ObjectPhysicalInteractionState nextState = ObjectPhysicalInteractionState.released;

    // Check delivery & precision placement zones
    for (final obj in missionManager.config.objectives) {
      if (obj.type == ConstructionObjectiveType.materialTransport && obj.containsSecondaryX(worldX)) {
        credited = missionManager.recordDelivery(
          objectId: objectId,
          objectType: existing.type,
          worldX: worldX,
        );
        if (credited) {
          nextState = ObjectPhysicalInteractionState.delivered;
          break;
        }
      } else if (obj.type == ConstructionObjectiveType.precisionPlacement && obj.containsSecondaryX(worldX)) {
        credited = missionManager.recordPrecisionPlace(
          objectId: objectId,
          objectType: existing.type,
          worldX: worldX,
        );
        if (credited) {
          nextState = ObjectPhysicalInteractionState.placed;
          break;
        }
      }
    }

    final updated = existing.copyWith(
      worldX: worldX,
      groundY: groundY,
      interactionState: nextState,
    );
    _objects[objectId] = updated;

    final msg = credited
        ? (nextState == ObjectPhysicalInteractionState.delivered ? 'Successfully delivered!' : 'Precision placed!')
        : 'Released on site';

    return (success: true, releasedObject: updated, message: msg);
  }

  Map<String, ConstructionObjectPhysicalState> exportStates() =>
      Map<String, ConstructionObjectPhysicalState>.unmodifiable(_objects);

  void restoreStates(Map<String, ConstructionObjectPhysicalState> states) {
    for (final entry in states.entries) {
      _objects[entry.key] = entry.value;
    }
  }

  void clearAll() {
    _objects.clear();
  }
}
