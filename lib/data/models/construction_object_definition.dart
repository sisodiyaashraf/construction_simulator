import 'construction_object_type.dart';

/// Definition of a construction object that can be placed in the world.
/// Separate from instances so the same definition can be reused across
/// multiple environments and missions without duplication.
class ConstructionObjectDefinition {
  const ConstructionObjectDefinition({
    required this.type,
    required this.category,
    required this.width,
    required this.height,
    required this.groundY,
    required this.interaction,
  });

  /// The type of object (cones, barriers, pipes, etc.).
  final ConstructionObjectType type;

  /// Classification: decorative, static obstacle, or interactive.
  final ObjectCategory category;

  /// Bounding box width in world units (centered on worldX).
  final double width;

  /// Bounding box height in world units (extends upward from groundY).
  final double height;

  /// World Y coordinate of the ground anchor point.
  final double groundY;

  /// How this object should respond to gameplay input.
  final ObjectInteraction interaction;

  @override
  bool operator ==(Object other) =>
      other is ConstructionObjectDefinition &&
      other.type == type &&
      other.category == category &&
      other.width == width &&
      other.height == height &&
      other.groundY == groundY &&
      other.interaction == interaction;

  @override
  int get hashCode => Object.hash(type, category, width, height, groundY, interaction);
}