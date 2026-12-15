import 'construction_objective_type.dart';

/// Base class for gameplay domain events passed to objective trackers.
abstract class ConstructionObjectiveEvent {
  const ConstructionObjectiveEvent({
    required this.targetType,
    required this.worldX,
    this.targetObjectiveId,
  });

  final ConstructionObjectiveType targetType;
  final double worldX;
  final String? targetObjectiveId;
}

/// Dig event emitted during terrain excavation.
class ExcavationDigEvent extends ConstructionObjectiveEvent {
  const ExcavationDigEvent({
    required this.removedVolume,
    required this.maxDepthPx,
    required super.worldX,
    super.targetObjectiveId,
  }) : super(
          targetType: ConstructionObjectiveType.excavation,
        );

  final double removedVolume;
  final double maxDepthPx;
}

/// Dump event emitted when soil is discharged into disposal zone.
class ExcavationDumpEvent extends ConstructionObjectiveEvent {
  const ExcavationDumpEvent({
    required this.dischargedVolume,
    required super.worldX,
    super.targetObjectiveId,
  }) : super(
          targetType: ConstructionObjectiveType.excavation,
        );

  final double dischargedVolume;
}

/// Material pickup event.
class MaterialPickupEvent extends ConstructionObjectiveEvent {
  const MaterialPickupEvent({
    required this.objectId,
    required this.objectType,
    required super.worldX,
    this.amount = 1.0,
    super.targetObjectiveId,
  }) : super(
          targetType: ConstructionObjectiveType.materialTransport,
        );

  final String objectId;
  final String objectType;
  final double amount;
}

/// Material delivery event.
class MaterialDeliveryEvent extends ConstructionObjectiveEvent {
  const MaterialDeliveryEvent({
    required this.objectId,
    required this.objectType,
    required super.worldX,
    this.amount = 1.0,
    super.targetObjectiveId,
  }) : super(
          targetType: ConstructionObjectiveType.materialTransport,
        );

  final String objectId;
  final String objectType;
  final double amount;
}

/// Debris clear event.
class DebrisClearEvent extends ConstructionObjectiveEvent {
  const DebrisClearEvent({
    required this.objectId,
    required this.objectType,
    required super.worldX,
    super.targetObjectiveId,
  }) : super(
          targetType: ConstructionObjectiveType.obstacleClearing,
        );

  final String objectId;
  final String objectType;
}

/// Roadbed subgrade preparation event.
class RoadbedPrepEvent extends ConstructionObjectiveEvent {
  const RoadbedPrepEvent({
    required this.effortAmount,
    required super.worldX,
    super.targetObjectiveId,
  }) : super(
          targetType: ConstructionObjectiveType.roadbedPreparation,
        );

  final double effortAmount;
}

/// Precision placement event.
class PrecisionPlaceEvent extends ConstructionObjectiveEvent {
  const PrecisionPlaceEvent({
    required this.objectId,
    required this.objectType,
    required super.worldX,
    super.targetObjectiveId,
  }) : super(
          targetType: ConstructionObjectiveType.precisionPlacement,
        );

  final String objectId;
  final String objectType;
}
