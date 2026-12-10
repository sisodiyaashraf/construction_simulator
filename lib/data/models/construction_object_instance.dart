import 'construction_object_definition.dart';

/// An instantiated construction object at a specific world position.
/// Instances are derived from definitions and placed deterministically;
/// they do not duplicate when the camera moves.
class ConstructionObjectInstance {
  /// The object definition (type, category, dimensions).
  final ConstructionObjectDefinition definition;

  /// World X coordinate (center of the bounding box).
  final double worldX;

  /// World Y coordinate of the ground anchor point.
  final double groundY;

  /// Optional variant drives deterministic internal variation (e.g. pile arrangement).
  final int variant;

  /// Optional seed decorrelates RNG from other instances.
  final int seed;

  ConstructionObjectInstance({
    required this.definition,
    required this.worldX,
    required this.groundY,
    this.variant = 0,
    this.seed = 0,
  }) {
    assert(definition.width > 0);
    assert(definition.height > 0);
  }

  /// Left bound of the bounding box.
  double get leftX => worldX - definition.width / 2;

  /// Right bound of the bounding box.
  double get rightX => worldX + definition.width / 2;

  /// Top bound of the bounding box (groundY - height).
  double get topY => groundY - definition.height;

  /// Bottom bound of the bounding box (groundY).
  double get bottomY => groundY;

  /// Whether this instance intersects the view [viewLeft, viewRight].
  bool intersectsView(double viewLeft, double viewRight) =>
      rightX >= viewLeft && leftX <= viewRight;

  /// Whether this instance falls within clear spans (excavation/disposal zones).
  bool isInClearSpan(
    List<({double minX, double maxX})> clearSpans, {
    double tolerance = 24.0,
  }) {
    for (final span in clearSpans) {
      final overlapLeft =
          leftX > span.minX + tolerance ? leftX : span.minX + tolerance;
      final overlapRight =
          rightX < span.maxX - tolerance ? rightX : span.maxX - tolerance;
      if (overlapRight > overlapLeft) return true;
    }
    return false;
  }

  @override
  bool operator ==(Object other) =>
      other is ConstructionObjectInstance &&
      other.definition == definition &&
      other.worldX == worldX &&
      other.groundY == groundY &&
      other.variant == variant &&
      other.seed == seed;

  @override
  int get hashCode =>
      Object.hash(definition, worldX, groundY, variant, seed);
}