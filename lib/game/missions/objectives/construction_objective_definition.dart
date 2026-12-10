import 'construction_objective_type.dart';

/// Immutable specification for a single task within a construction mission.
class ConstructionObjectiveDefinition {
  const ConstructionObjectiveDefinition({
    required this.id,
    required this.title,
    required this.description,
    required this.type,
    this.isMandatory = true,
    required this.targetValue,
    this.unit = 'units',
    this.minX,
    this.maxX,
    this.secondaryMinX,
    this.secondaryMaxX,
    this.targetDepthPx,
    this.targetObjectId,
    this.targetObjectType,
    this.prerequisiteObjectiveIds = const <String>[],
  })  : assert(id.length > 0),
        assert(targetValue > 0.0);

  /// Unique stable identifier for state tracking & persistence (e.g. 'obj_excavate_foundation').
  final String id;

  /// Short display title for HUD (e.g. 'Excavate Foundation Pit').
  final String title;

  /// Detailed objective summary description.
  final String description;

  /// Task classification.
  final ConstructionObjectiveType type;

  /// Whether completing this task is required for overall mission completion.
  final bool isMandatory;

  /// Target quantitative requirement (e.g. volume in units, count of items, depth in px, or percentage).
  final double targetValue;

  /// Unit string for HUD display (e.g. 'vol', 'px', 'pcs', '%', 'items').
  final String unit;

  /// Primary target zone minimum X coordinate (excavation, clearing, prep, or pickup zone).
  final double? minX;

  /// Primary target zone maximum X coordinate.
  final double? maxX;

  /// Secondary target zone minimum X coordinate (disposal, delivery, or placement target zone).
  final double? secondaryMinX;

  /// Secondary target zone maximum X coordinate.
  final double? secondaryMaxX;

  /// Required excavation depth (only for [ConstructionObjectiveType.excavation]).
  final double? targetDepthPx;

  /// Target object ID for specific material/debris interactions.
  final String? targetObjectId;

  /// Target object type identifier.
  final String? targetObjectType;

  /// Prerequisite objective IDs that must be completed before this objective unlocks.
  final List<String> prerequisiteObjectiveIds;

  bool get hasPrerequisites => prerequisiteObjectiveIds.isNotEmpty;

  /// Whether world coordinate X falls within primary zone [minX, maxX].
  bool containsPrimaryX(double worldX) {
    if (minX == null || maxX == null) return true;
    return worldX >= minX! && worldX <= maxX!;
  }

  /// Whether world coordinate X falls within secondary zone [secondaryMinX, secondaryMaxX].
  bool containsSecondaryX(double worldX) {
    if (secondaryMinX == null || secondaryMaxX == null) return true;
    return worldX >= secondaryMinX! && worldX <= secondaryMaxX!;
  }

  @override
  bool operator ==(Object other) =>
      other is ConstructionObjectiveDefinition &&
      other.id == id &&
      other.title == title &&
      other.type == type &&
      other.isMandatory == isMandatory &&
      other.targetValue == targetValue &&
      other.unit == unit &&
      other.minX == minX &&
      other.maxX == maxX &&
      other.secondaryMinX == secondaryMinX &&
      other.secondaryMaxX == secondaryMaxX &&
      other.targetDepthPx == targetDepthPx &&
      other.targetObjectId == targetObjectId &&
      other.targetObjectType == targetObjectType;

  @override
  int get hashCode => Object.hash(
        id,
        title,
        type,
        isMandatory,
        targetValue,
        unit,
        minX,
        maxX,
        secondaryMinX,
        secondaryMaxX,
        targetDepthPx,
        targetObjectId,
        targetObjectType,
      );
}
