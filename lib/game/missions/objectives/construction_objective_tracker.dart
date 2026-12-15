import 'dart:math' as math;

import 'construction_objective_definition.dart';
import 'construction_objective_event.dart';
import 'construction_objective_progress.dart';
import 'construction_objective_state.dart';
import 'construction_objective_type.dart';

/// Domain controller managing objective evaluation, prerequisite dependency enforcement,
/// duplicate event prevention, and live progress tracking across multiple construction task objectives.
class ConstructionObjectiveTracker {
  ConstructionObjectiveTracker({
    List<ConstructionObjectiveDefinition>? definitions,
    Map<String, ConstructionObjectiveState>? initialStates,
  }) : definitions = List.unmodifiable(definitions ?? const []),
       _states = <String, ConstructionObjectiveState>{} {
    for (final def in this.definitions) {
      final existing = initialStates?[def.id];
      _states[def.id] = existing ?? ConstructionObjectiveState.initial(def.id);
    }
  }

  final List<ConstructionObjectiveDefinition> definitions;
  final Map<String, ConstructionObjectiveState> _states;

  bool get isEmpty => definitions.isEmpty;
  bool get isNotEmpty => definitions.isNotEmpty;

  /// Checks if all prerequisite objectives for [def] are completed.
  bool isObjectiveUnlocked(ConstructionObjectiveDefinition def) {
    if (def.prerequisiteObjectiveIds.isEmpty) return true;
    for (final prereqId in def.prerequisiteObjectiveIds) {
      final state = _states[prereqId];
      final prereqDef = definitions.firstWhere((d) => d.id == prereqId, orElse: () => def);
      final isDone = state != null &&
          (state.isCompleted || state.currentValue >= prereqDef.targetValue - 1e-3);
      if (!isDone) return false;
    }
    return true;
  }

  List<ConstructionObjectiveProgress> get progressList => definitions
      .map((def) => ConstructionObjectiveProgress(
            definition: def,
            state: _states[def.id] ?? ConstructionObjectiveState.initial(def.id),
            isLocked: !isObjectiveUnlocked(def),
          ))
      .toList();

  bool get allMandatoryCompleted {
    if (definitions.isEmpty) return true;
    for (final def in definitions) {
      if (def.isMandatory) {
        final state = _states[def.id];
        final isDone = state != null &&
            (state.isCompleted || state.currentValue >= def.targetValue - 1e-3);
        if (!isDone) return false;
      }
    }
    return true;
  }

  double get overallProgressRatio {
    if (definitions.isEmpty) return 1.0;
    final mandatory = definitions.where((d) => d.isMandatory).toList();
    final targets = mandatory.isNotEmpty ? mandatory : definitions;

    double totalRatio = 0.0;
    for (final def in targets) {
      final state = _states[def.id] ?? ConstructionObjectiveState.initial(def.id);
      final ratio = (state.currentValue / math.max(1e-3, def.targetValue)).clamp(0.0, 1.0);
      totalRatio += (state.isCompleted ? 1.0 : ratio);
    }
    return (totalRatio / targets.length).clamp(0.0, 1.0);
  }

  ConstructionObjectiveProgress? progressFor(String objectiveId) {
    for (final def in definitions) {
      if (def.id == objectiveId) {
        return ConstructionObjectiveProgress(
          definition: def,
          state: _states[def.id] ?? ConstructionObjectiveState.initial(def.id),
          isLocked: !isObjectiveUnlocked(def),
        );
      }
    }
    return null;
  }

  bool isObjectiveCompleted(String objectiveId) =>
      progressFor(objectiveId)?.isCompleted ?? false;

  /// Processes a gameplay event and updates affected unlocked objectives.
  /// Returns `true` if any objective progress was mutated.
  bool processEvent(ConstructionObjectiveEvent event) {
    bool mutated = false;

    for (final def in definitions) {
      if (event.targetObjectiveId != null &&
          event.targetObjectiveId != def.id) {
        continue;
      }

      final matchesPickupOnPlacement = event is MaterialPickupEvent &&
          def.type == ConstructionObjectiveType.precisionPlacement;
      if (def.type != event.targetType && !matchesPickupOnPlacement) continue;

      // Enforce prerequisite dependency unlock check
      if (!isObjectiveUnlocked(def)) continue;

      final currentState = _states[def.id] ?? ConstructionObjectiveState.initial(def.id);
      if (currentState.isCompleted) continue;

      switch (event) {
        case ExcavationDigEvent e:
          if (def.type == ConstructionObjectiveType.excavation) {
            if (def.containsPrimaryX(e.worldX)) {
              final nextVal = currentState.currentValue + e.removedVolume;
              final nextDepth = math.max(currentState.depthAchievedPx, e.maxDepthPx);
              final isDone = nextVal >= def.targetValue - 1e-3 &&
                  (def.targetDepthPx == null || nextDepth >= def.targetDepthPx! - 1e-3);
              _states[def.id] = currentState.copyWith(
                currentValue: nextVal,
                depthAchievedPx: nextDepth,
                isCompleted: isDone,
              );
              mutated = true;
            }
          }

        case ExcavationDumpEvent e:
          if (def.type == ConstructionObjectiveType.excavation) {
            if (def.containsSecondaryX(e.worldX)) {
              final nextVal = currentState.currentValue + e.dischargedVolume;
              final isDone = nextVal >= def.targetValue - 1e-3;
              _states[def.id] = currentState.copyWith(
                currentValue: nextVal,
                isCompleted: isDone,
              );
              mutated = true;
            }
          }

        case MaterialPickupEvent e:
          if ((def.type == ConstructionObjectiveType.materialTransport ||
                  def.type == ConstructionObjectiveType.precisionPlacement) &&
              e.amount > 0.0) {
            if (def.containsPrimaryX(e.worldX)) {
              if (def.targetObjectId == null || def.targetObjectId == e.objectId) {
                final hasSeparateDeliveryZone =
                    def.secondaryMinX != null && def.secondaryMaxX != null;
                if (hasSeparateDeliveryZone) {
                  // Two-stage pickup -> deliver/place objective advances halfway
                  // on valid pickup; delivery/placement completes it.
                  final nextVal = math.max(currentState.currentValue, 0.5);
                  if (nextVal > currentState.currentValue + 1e-6) {
                    _states[def.id] = currentState.copyWith(
                      currentValue: nextVal,
                    );
                    mutated = true;
                  }
                } else if (!currentState.processedIds.contains(e.objectId)) {
                  // Single-zone pickup / staging / cargo-receive objective
                  // credits full event amount (1.0 or transferred volume) and
                  // records objectId to prevent duplicate counting.
                  final nextProcessed = List<String>.from(currentState.processedIds)
                    ..add(e.objectId);
                  final increment = e.amount;
                  final nextVal = math.min(
                    def.targetValue,
                    currentState.currentValue + increment,
                  );
                  final isDone = nextVal >= def.targetValue - 1e-3;
                  _states[def.id] = currentState.copyWith(
                    currentValue: nextVal,
                    processedIds: nextProcessed,
                    isCompleted: isDone,
                  );
                  mutated = true;
                }
              }
            }
          }

        case MaterialDeliveryEvent e:
          if (def.type == ConstructionObjectiveType.materialTransport &&
              e.amount > 0.0) {
            if (def.containsSecondaryX(e.worldX)) {
              if (def.targetObjectId == null || def.targetObjectId == e.objectId) {
                if (!currentState.processedIds.contains(e.objectId)) {
                  final nextProcessed = List<String>.from(currentState.processedIds)
                    ..add(e.objectId);
                  final double rawNext;
                  if (def.unit == 'vol') {
                    rawNext = currentState.currentValue + e.amount;
                  } else {
                    rawNext = (currentState.currentValue >= 0.5 &&
                            currentState.currentValue < 1.0)
                        ? 1.0
                        : currentState.currentValue + e.amount;
                  }
                  final nextVal = math.min(def.targetValue, rawNext);
                  final isDone = nextVal >= def.targetValue - 1e-3;
                  _states[def.id] = currentState.copyWith(
                    currentValue: nextVal,
                    processedIds: nextProcessed,
                    isCompleted: isDone,
                  );
                  mutated = true;
                }
              }
            }
          }

        case DebrisClearEvent e:
          if (def.type == ConstructionObjectiveType.obstacleClearing) {
            if (def.containsPrimaryX(e.worldX)) {
              if (def.targetObjectId == null || def.targetObjectId == e.objectId) {
                if (!currentState.processedIds.contains(e.objectId)) {
                  final nextProcessed = List<String>.from(currentState.processedIds)..add(e.objectId);
                  final nextVal = currentState.currentValue + 1.0;
                  final isDone = nextVal >= def.targetValue - 1e-3;
                  _states[def.id] = currentState.copyWith(
                    currentValue: nextVal,
                    processedIds: nextProcessed,
                    isCompleted: isDone,
                  );
                  mutated = true;
                }
              }
            }
          }

        case RoadbedPrepEvent e:
          if (def.type == ConstructionObjectiveType.roadbedPreparation) {
            if (def.containsPrimaryX(e.worldX)) {
              final nextVal = math.min(def.targetValue, currentState.currentValue + e.effortAmount);
              final isDone = nextVal >= def.targetValue - 1e-3;
              _states[def.id] = currentState.copyWith(
                currentValue: nextVal,
                isCompleted: isDone,
              );
              mutated = true;
            }
          }

        case PrecisionPlaceEvent e:
          if (def.type == ConstructionObjectiveType.precisionPlacement) {
            final hasSecondary =
                def.secondaryMinX != null && def.secondaryMaxX != null;
            final inValidZone = hasSecondary
                ? def.containsSecondaryX(e.worldX)
                : def.containsPrimaryX(e.worldX);
            if (inValidZone) {
              if (def.targetObjectId == null || def.targetObjectId == e.objectId) {
                if (!currentState.processedIds.contains(e.objectId)) {
                  final nextProcessed = List<String>.from(currentState.processedIds)..add(e.objectId);
                  final nextVal = math.min(
                    def.targetValue,
                    currentState.currentValue + 1.0,
                  );
                  final isDone = nextVal >= def.targetValue - 1e-3;
                  _states[def.id] = currentState.copyWith(
                    currentValue: nextVal,
                    processedIds: nextProcessed,
                    isCompleted: isDone,
                  );
                  mutated = true;
                }
              }
            }
          }
      }
    }

    return mutated;
  }

  Map<String, ConstructionObjectiveState> exportStates() =>
      Map<String, ConstructionObjectiveState>.unmodifiable(_states);

  void restoreStates(Map<String, ConstructionObjectiveState> states) {
    for (final entry in states.entries) {
      if (_states.containsKey(entry.key)) {
        _states[entry.key] = entry.value;
      }
    }
  }

  void resetAll() {
    for (final def in definitions) {
      _states[def.id] = ConstructionObjectiveState.initial(def.id);
    }
  }
}
