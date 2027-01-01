import 'package:flame/components.dart';

import '../excavator_component.dart';
import 'excavator_attachment.dart';
import 'excavator_attachment_definition.dart';
import 'excavator_attachment_type.dart';
import 'grapple_attachment.dart';

/// Coupler engagement phase for visual approach, alignment, lock, and release.
enum ExcavatorCouplerPhase {
  locked,
  unlocking,
  approaching,
  detached,
}

/// World-space record of a detached excavator attachment resting on the ground.
class DetachedAttachmentWorldRecord {
  const DetachedAttachmentWorldRecord({
    required this.type,
    required this.worldX,
    required this.groundY,
  });

  final ExcavatorAttachmentType type;
  final double worldX;
  final double groundY;
}

/// Controller managing active attachment selection, mount switching,
/// coupler lock/unlock lifecycle, detached world placement, and soil preservation.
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

  /// Smooth coupler seat/lock progress (`0.0` = released/approaching, `1.0` = firmly locked).
  double couplerLockProgress = 1.0;

  /// Current coupler lifecycle phase.
  ExcavatorCouplerPhase couplerPhase = ExcavatorCouplerPhase.locked;

  /// Detached attachments resting at their actual world positions.
  final Map<ExcavatorAttachmentType, DetachedAttachmentWorldRecord>
      detachedAttachments = <ExcavatorAttachmentType, DetachedAttachmentWorldRecord>{};

  void stepCouplerTransition(double dt) {
    if (dt <= 0.0) return;
    if (couplerPhase == ExcavatorCouplerPhase.approaching) {
      couplerLockProgress = (couplerLockProgress + dt / 0.25).clamp(0.0, 1.0);
      if (couplerLockProgress >= 1.0) {
        couplerPhase = ExcavatorCouplerPhase.locked;
      }
    } else if (couplerPhase == ExcavatorCouplerPhase.unlocking) {
      couplerLockProgress = (couplerLockProgress - dt / 0.22).clamp(0.0, 1.0);
      if (couplerLockProgress <= 0.0) {
        couplerPhase = ExcavatorCouplerPhase.detached;
      }
    }
  }

  /// Unlocks and detaches the current attachment, leaving it at the stick tip's
  /// actual world position.
  bool unlockAndDetachCurrent({double? groundY}) {
    if (couplerPhase == ExcavatorCouplerPhase.detached) return false;
    final tip = excavator.computeBucketTipWorld();
    detachedAttachments[activeType] = DetachedAttachmentWorldRecord(
      type: activeType,
      worldX: tip.x,
      groundY: groundY ?? excavator.position.y,
    );
    couplerPhase = ExcavatorCouplerPhase.unlocking;
    if (couplerLockProgress <= 0.0) {
      couplerPhase = ExcavatorCouplerPhase.detached;
    }
    return true;
  }

  ExcavatorAttachmentDefinition get activeDefinition =>
      ExcavatorAttachmentDefinition.forType(activeType);

  bool get isBucketActive => activeType == ExcavatorAttachmentType.standardBucket;
  bool get isBreakerActive => activeType == ExcavatorAttachmentType.hydraulicBreaker;
  bool get isGrappleActive => activeType == ExcavatorAttachmentType.grapple;

  /// Equips [targetType], preserving bucket soil and updating end-effector mounts cleanly.
  /// Returns `true` if switching succeeded or was already active.
  bool equipAttachment(ExcavatorAttachmentType targetType, {double? groundY}) {
    final def = ExcavatorAttachmentDefinition.forType(targetType);
    if (!def.isPlayable && targetType != activeType) {
      return false;
    }

    if (targetType == activeType &&
        couplerPhase == ExcavatorCouplerPhase.locked) {
      return true;
    }

    // 1. Soil Preservation Rule: preserve bucket soil when dismounting bucket
    if (activeType == ExcavatorAttachmentType.standardBucket &&
        targetType != activeType) {
      preservedBucketSoilVolume = excavator.bucketSoil.currentVolume;
      excavator.bucketSoil.clear();
    }

    // Leave previous attachment at its actual world position if switching types
    if (targetType != activeType) {
      final tip = excavator.computeBucketTipWorld();
      detachedAttachments[activeType] = DetachedAttachmentWorldRecord(
        type: activeType,
        worldX: tip.x,
        groundY: groundY ?? excavator.position.y,
      );
    }

    // 2. Remove target from detached world map and start smooth approach -> lock
    detachedAttachments.remove(targetType);
    activeType = targetType;
    couplerLockProgress = 0.0;
    couplerPhase = ExcavatorCouplerPhase.approaching;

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
    couplerPhase = ExcavatorCouplerPhase.locked;
    detachedAttachments.clear();
    preservedBucketSoilVolume = 0.0;
    preservedCarriedObjectId = null;
    preservedCarriedObjectType = null;
    excavator.carriedMaterialType = null;
  }
}
