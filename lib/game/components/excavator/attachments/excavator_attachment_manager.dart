import 'package:flame/components.dart';

import '../excavator_component.dart';
import 'excavator_attachment.dart';
import 'excavator_attachment_definition.dart';
import 'excavator_attachment_type.dart';
import 'grapple_attachment.dart';

/// Controller managing active attachment selection, mount switching,
/// and complete soil inventory preservation across attachment changes.
class ExcavatorAttachmentManager {
  ExcavatorAttachmentManager({
    required this.excavator,
  }) : activeType = ExcavatorAttachmentType.standardBucket;

  final ExcavatorComponent excavator;

  ExcavatorAttachmentType activeType;
  double preservedBucketSoilVolume = 0.0;
  String? preservedCarriedObjectId;
  String? preservedCarriedObjectType;

  ExcavatorAttachment? activeAttachmentComponent;

  /// Smooth coupler seat/lock progress (`0.0` = approaching coupler, `1.0` = locked).
  double couplerLockProgress = 1.0;

  void stepCouplerTransition(double dt) {
    if (couplerLockProgress >= 1.0 || dt <= 0.0) return;
    couplerLockProgress = (couplerLockProgress + dt / 0.25).clamp(0.0, 1.0);
  }

  ExcavatorAttachmentDefinition get activeDefinition =>
      ExcavatorAttachmentDefinition.forType(activeType);

  bool get isBucketActive => activeType == ExcavatorAttachmentType.standardBucket;
  bool get isBreakerActive => activeType == ExcavatorAttachmentType.hydraulicBreaker;
  bool get isGrappleActive => activeType == ExcavatorAttachmentType.grapple;

  /// Equips [targetType], preserving bucket soil and updating end-effector mounts cleanly.
  /// Returns `true` if switching succeeded or was already active.
  bool equipAttachment(ExcavatorAttachmentType targetType) {
    final def = ExcavatorAttachmentDefinition.forType(targetType);
    if (!def.isPlayable && targetType != activeType) {
      return false;
    }

    if (targetType == activeType) return true;

    // 1. Soil Preservation Rule: preserve bucket soil when dismounting bucket
    if (activeType == ExcavatorAttachmentType.standardBucket) {
      preservedBucketSoilVolume = excavator.bucketSoil.currentVolume;
      excavator.bucketSoil.clear();
    }

    // 2. Update active type and start smooth coupler lock transition
    activeType = targetType;
    couplerLockProgress = 0.0;

    // 3. Soil Restoration Rule: restore stored soil when remounting bucket
    if (activeType == ExcavatorAttachmentType.standardBucket) {
      if (preservedBucketSoilVolume > 0.0) {
        excavator.bucketSoil.collect(preservedBucketSoilVolume);
        preservedBucketSoilVolume = 0.0;
      }
    }

    // 4. Update carried payload reference
    if (activeType == ExcavatorAttachmentType.grapple && activeAttachmentComponent is GrappleAttachment) {
      final g = activeAttachmentComponent as GrappleAttachment;
      g.carriedObjectId = preservedCarriedObjectId;
      g.carriedObjectType = preservedCarriedObjectType;
    }

    return true;
  }

  /// Calculates the world-space tip location of the active attachment tool.
  Vector2 getActiveToolTipWorldPosition() {
    final bucketTip = excavator.computeBucketTipWorld();
    final def = activeDefinition;
    if (def.type == ExcavatorAttachmentType.standardBucket) {
      return bucketTip;
    }
    final offset = def.tipOffset - ExcavatorAttachmentDefinition.standardBucketDef.tipOffset;
    return bucketTip + offset;
  }

  void resetToDefault() {
    activeType = ExcavatorAttachmentType.standardBucket;
    couplerLockProgress = 1.0;
    preservedBucketSoilVolume = 0.0;
    preservedCarriedObjectId = null;
    preservedCarriedObjectType = null;
    excavator.carriedMaterialType = null;
  }
}
