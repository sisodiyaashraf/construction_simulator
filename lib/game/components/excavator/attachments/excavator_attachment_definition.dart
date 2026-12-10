import 'package:flame/extensions.dart';
import 'excavator_attachment_type.dart';

/// Immutable definition specifying pivot metadata, reach geometry, and features of an attachment.
class ExcavatorAttachmentDefinition {
  const ExcavatorAttachmentDefinition({
    required this.type,
    required this.id,
    required this.name,
    required this.description,
    required this.isPlayable,
    required this.toolLength,
    required this.tipOffset,
    required this.wristPivotOffset,
    this.iconName = 'construction',
  });

  final ExcavatorAttachmentType type;
  final String id;
  final String name;
  final String description;
  final bool isPlayable;

  /// Effective length (in logical px) from stick wrist pin to active tool tip.
  final double toolLength;

  /// Local offset vector from attachment origin to tool tip.
  final Vector2 tipOffset;

  /// Local offset vector for stick wrist pin alignment.
  final Vector2 wristPivotOffset;

  final String iconName;

  /// Standard digging bucket definition.
  static final ExcavatorAttachmentDefinition standardBucketDef =
      ExcavatorAttachmentDefinition(
    type: ExcavatorAttachmentType.standardBucket,
    id: 'att_standard_bucket',
    name: 'Standard Digging Bucket',
    description: 'Heavy-duty tooth bucket for soil excavation, collection, and dumping.',
    isPlayable: true,
    toolLength: 40.0,
    tipOffset: Vector2(35.0, 25.0),
    wristPivotOffset: Vector2(5.0, 5.0),
    iconName: 'hardware',
  );

  /// Hydraulic breaker definition.
  static final ExcavatorAttachmentDefinition hydraulicBreakerDef =
      ExcavatorAttachmentDefinition(
    type: ExcavatorAttachmentType.hydraulicBreaker,
    id: 'att_breaker_hb1',
    name: 'Hydraulic Breaker',
    description: 'Percussive chisel attachment for breaking concrete rubble and rock obstacles.',
    isPlayable: true,
    toolLength: 52.0,
    tipOffset: Vector2(48.0, 12.0),
    wristPivotOffset: Vector2(6.0, 6.0),
    iconName: 'gavel',
  );

  /// Dual-jaw grapple definition.
  static final ExcavatorAttachmentDefinition grappleDef =
      ExcavatorAttachmentDefinition(
    type: ExcavatorAttachmentType.grapple,
    id: 'att_grapple_g1',
    name: 'Dual-Jaw Grapple',
    description: 'Articulated dual jaws for grabbing, carrying, and placing construction materials.',
    isPlayable: true,
    toolLength: 46.0,
    tipOffset: Vector2(40.0, 20.0),
    wristPivotOffset: Vector2(5.0, 5.0),
    iconName: 'pan_tool',
  );

  /// Grading bucket definition (prototype).
  static final ExcavatorAttachmentDefinition gradingBucketDef =
      ExcavatorAttachmentDefinition(
    type: ExcavatorAttachmentType.gradingBucket,
    id: 'att_grading_bucket',
    name: 'Grading Bucket',
    description: 'Wide smooth-edge bucket for ditch cleaning and surface grading. (Prototype)',
    isPlayable: false,
    toolLength: 35.0,
    tipOffset: Vector2(30.0, 20.0),
    wristPivotOffset: Vector2(5.0, 5.0),
    iconName: 'square_foot',
  );

  /// Earth auger definition (prototype).
  static final ExcavatorAttachmentDefinition augerDef =
      ExcavatorAttachmentDefinition(
    type: ExcavatorAttachmentType.auger,
    id: 'att_auger_dr1',
    name: 'Earth Auger',
    description: 'Rotary spiral drill for foundation post hole boring. (Prototype)',
    isPlayable: false,
    toolLength: 60.0,
    tipOffset: Vector2(55.0, 10.0),
    wristPivotOffset: Vector2(5.0, 5.0),
    iconName: 'build',
  );

  static final List<ExcavatorAttachmentDefinition> allDefinitions = [
    standardBucketDef,
    hydraulicBreakerDef,
    grappleDef,
    gradingBucketDef,
    augerDef,
  ];

  static ExcavatorAttachmentDefinition forType(ExcavatorAttachmentType type) {
    switch (type) {
      case ExcavatorAttachmentType.standardBucket:
        return standardBucketDef;
      case ExcavatorAttachmentType.hydraulicBreaker:
        return hydraulicBreakerDef;
      case ExcavatorAttachmentType.grapple:
        return grappleDef;
      case ExcavatorAttachmentType.gradingBucket:
        return gradingBucketDef;
      case ExcavatorAttachmentType.auger:
        return augerDef;
    }
  }
}
