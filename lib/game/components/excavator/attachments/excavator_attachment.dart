import 'package:flame/components.dart';
import 'excavator_attachment_definition.dart';
import 'excavator_attachment_type.dart';

/// Base Flame component for articulated excavator end-effector attachments.
abstract class ExcavatorAttachment extends PositionComponent {
  ExcavatorAttachment({
    required this.definition,
    super.position,
    super.size,
    super.anchor,
    super.priority = 7,
  });

  final ExcavatorAttachmentDefinition definition;

  ExcavatorAttachmentType get type => definition.type;
  String get id => definition.id;
  bool get isPlayable => definition.isPlayable;

  /// Calculated tool tip local position relative to wrist pin origin.
  Vector2 get localTipPosition => definition.tipOffset;

  /// Triggered during active gameplay actions (e.g. breaker impact stroke, grapple jaw movement).
  void onActionStarted() {}
  void onActionStopped() {}
}
