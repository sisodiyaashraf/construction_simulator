import 'dart:math' as math;
import 'package:flame/components.dart';
import 'excavator_pivot_config.dart';

/// Configurable joint angles for excavator rigging inspection and future animation.
class ExcavatorRigPose {
  const ExcavatorRigPose({
    this.cabinAngleDeg = 0.0,
    this.boomAngleDeg = -35.0,
    this.stickAngleDeg = 60.0,
    this.bucketAngleDeg = 30.0,
  });

  /// Default parked excavator pose.
  const ExcavatorRigPose.defaultPose()
      : cabinAngleDeg = 0.0,
        boomAngleDeg = -35.0,
        stickAngleDeg = 60.0,
        bucketAngleDeg = 30.0;

  final double cabinAngleDeg;
  final double boomAngleDeg;
  final double stickAngleDeg;
  final double bucketAngleDeg;

  static const double minCabinDeg = -15.0;
  static const double maxCabinDeg = 15.0;
  static const double minBoomDeg = -75.0;
  static const double maxBoomDeg = 15.0;
  static const double minStickDeg = 10.0;
  static const double maxStickDeg = 145.0;
  static const double minBucketDeg = -60.0;
  static const double maxBucketDeg = 120.0;

  double get cabinAngleRad => cabinAngleDeg * math.pi / 180.0;
  double get boomAngleRad => boomAngleDeg * math.pi / 180.0;
  double get stickAngleRad => stickAngleDeg * math.pi / 180.0;
  double get bucketAngleRad => bucketAngleDeg * math.pi / 180.0;

  /// Returns a pose clamped within mechanical joint limits.
  ExcavatorRigPose clamped() {
    return ExcavatorRigPose(
      cabinAngleDeg: cabinAngleDeg.clamp(minCabinDeg, maxCabinDeg),
      boomAngleDeg: boomAngleDeg.clamp(minBoomDeg, maxBoomDeg),
      stickAngleDeg: stickAngleDeg.clamp(minStickDeg, maxStickDeg),
      bucketAngleDeg: bucketAngleDeg.clamp(minBucketDeg, maxBucketDeg),
    );
  }

  ExcavatorRigPose copyWith({
    double? cabinAngleDeg,
    double? boomAngleDeg,
    double? stickAngleDeg,
    double? bucketAngleDeg,
  }) {
    return ExcavatorRigPose(
      cabinAngleDeg: cabinAngleDeg ?? this.cabinAngleDeg,
      boomAngleDeg: boomAngleDeg ?? this.boomAngleDeg,
      stickAngleDeg: stickAngleDeg ?? this.stickAngleDeg,
      bucketAngleDeg: bucketAngleDeg ?? this.bucketAngleDeg,
    ).clamped();
  }

  @override
  bool operator ==(Object other) {
    if (identical(this, other)) return true;
    return other is ExcavatorRigPose &&
        other.cabinAngleDeg == cabinAngleDeg &&
        other.boomAngleDeg == boomAngleDeg &&
        other.stickAngleDeg == stickAngleDeg &&
        other.bucketAngleDeg == bucketAngleDeg;
  }

  @override
  int get hashCode =>
      Object.hash(cabinAngleDeg, boomAngleDeg, stickAngleDeg, bucketAngleDeg);
}

/// Result of forward kinematics calculation in ExcavatorComponent local space.
class ExcavatorRigTransforms {
  const ExcavatorRigTransforms({
    required this.undercarriageOrigin,
    required this.chassisOrigin,
    required this.boomJoint,
    required this.stickJoint,
    required this.bucketJoint,
    required this.boomWorldAngleRad,
    required this.stickWorldAngleRad,
    required this.bucketWorldAngleRad,
    required this.cylinderAnchor,
    required this.cylinderTarget,
    required this.cylinderLength,
    required this.cylinderAngleRad,
  });

  final Vector2 undercarriageOrigin;
  final Vector2 chassisOrigin;
  final Vector2 boomJoint;
  final Vector2 stickJoint;
  final Vector2 bucketJoint;
  final double boomWorldAngleRad;
  final double stickWorldAngleRad;
  final double bucketWorldAngleRad;
  final Vector2 cylinderAnchor;
  final Vector2 cylinderTarget;
  final double cylinderLength;
  final double cylinderAngleRad;
}

/// Forward kinematics solver for parent-child excavator rigging.
class ExcavatorForwardKinematics {
  ExcavatorForwardKinematics._();

  static const double defaultBoomLength = 95.0;
  static const double defaultStickLength = 85.0;

  /// Computes parent-child joint positions and world-space angles using
  /// normalized pivot points and active joint angles.
  static ExcavatorRigTransforms compute({
    required Vector2 rootSize,
    required ExcavatorPivotConfig pivots,
    required ExcavatorRigPose pose,
    double boomLength = defaultBoomLength,
    double stickLength = defaultStickLength,
  }) {
    final clampedPose = pose.clamped();
    final undercarriageOrigin =
        pivots.toLocalPixel(pivots.undercarriageCenter, rootSize);
    final chassisOrigin = pivots.toLocalPixel(pivots.cabinPivot, rootSize);
    final boomJoint = pivots.toLocalPixel(pivots.boomBaseJoint, rootSize);

    final boomWorldAngle =
        clampedPose.cabinAngleRad + clampedPose.boomAngleRad;
    final stickJoint = Vector2(
      boomJoint.x + boomLength * math.cos(boomWorldAngle),
      boomJoint.y + boomLength * math.sin(boomWorldAngle),
    );

    final stickWorldAngle = boomWorldAngle + clampedPose.stickAngleRad;
    final bucketJoint = Vector2(
      stickJoint.x + stickLength * math.cos(stickWorldAngle),
      stickJoint.y + stickLength * math.sin(stickWorldAngle),
    );

    final bucketWorldAngle = stickWorldAngle + clampedPose.bucketAngleRad;

    // Hydraulic boom cylinder spans from superstructure mount to mid-boom lug
    final cylinderAnchor =
        pivots.toLocalPixel(pivots.hydraulicBoomCylinder, rootSize);
    final cylinderTarget = Vector2(
      boomJoint.x + (boomLength * 0.45) * math.cos(boomWorldAngle),
      boomJoint.y + (boomLength * 0.45) * math.sin(boomWorldAngle),
    );
    final cylDx = cylinderTarget.x - cylinderAnchor.x;
    final cylDy = cylinderTarget.y - cylinderAnchor.y;
    final cylinderLength = math.sqrt(cylDx * cylDx + cylDy * cylDy);
    final cylinderAngle = math.atan2(cylDy, cylDx);

    return ExcavatorRigTransforms(
      undercarriageOrigin: undercarriageOrigin,
      chassisOrigin: chassisOrigin,
      boomJoint: boomJoint,
      stickJoint: stickJoint,
      bucketJoint: bucketJoint,
      boomWorldAngleRad: boomWorldAngle,
      stickWorldAngleRad: stickWorldAngle,
      bucketWorldAngleRad: bucketWorldAngle,
      cylinderAnchor: cylinderAnchor,
      cylinderTarget: cylinderTarget,
      cylinderLength: cylinderLength,
      cylinderAngleRad: cylinderAngle,
    );
  }
}
