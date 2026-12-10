import 'dart:math' as math;

import 'construction_objective_definition.dart';
import 'construction_objective_state.dart';
import 'construction_objective_type.dart';

/// Immutable HUD-ready projection of an objective's live status.
class ConstructionObjectiveProgress {
  const ConstructionObjectiveProgress({
    required this.definition,
    required this.state,
    this.isLocked = false,
  });

  final ConstructionObjectiveDefinition definition;
  final ConstructionObjectiveState state;
  final bool isLocked;

  String get objectiveId => definition.id;
  String get title => definition.title;
  String get description => definition.description;
  ConstructionObjectiveType get type => definition.type;
  bool get isMandatory => definition.isMandatory;
  double get currentValue => state.currentValue;
  double get targetValue => definition.targetValue;
  String get unit => definition.unit;
  bool get isCompleted => state.isCompleted || currentValue >= targetValue - 1e-3;

  double get progressRatio =>
      (currentValue / math.max(1e-3, targetValue)).clamp(0.0, 1.0);

  int get progressPercent => (progressRatio * 100.0).round().clamp(0, 100);

  /// Formatted progress string for HUD display (e.g. "7000/7000 vol", "2/3 items", "65%").
  String get formattedStatus {
    if (isLocked) {
      return '[LOCKED]';
    }
    if (unit == '%') {
      return '$progressPercent%';
    }
    if (unit == 'pcs' || unit == 'items' || unit == 'count') {
      return '${currentValue.round()}/${targetValue.round()} $unit';
    }
    return '${currentValue.toStringAsFixed(0)}/${targetValue.toStringAsFixed(0)} $unit';
  }
}
