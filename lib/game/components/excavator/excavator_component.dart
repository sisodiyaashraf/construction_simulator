import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';
import '../../../data/models/excavator_component_metadata.dart';
import '../../../data/repositories/game_asset_repository.dart';
import '../../../systems/input/excavator_operator_input.dart';
import 'excavator_bucket_soil.dart';
import 'excavator_parts.dart';
import 'excavator_pivot_config.dart';
import 'excavator_rig_pose.dart';

/// Main visual excavator assembly component.
///
/// Renders the Stage 14.1 articulated excavator assembled from the eight approved
/// transparent component sprites and their verified metadata pivots when available,
/// with Stage 14.2 delta-time horizontal locomotion, joint operator controls,
/// bucket-tip world tracking, configurable collision bounds, and reach envelope.
/// Falls back cleanly to [realVisualSprite] (`excavator_custom_manual_name.png`)
/// or procedural modular scaffolding when component artwork is absent or requested.
///
/// Track animation limitation: `excavator_undercarriage.png` is a single static
/// complete track image, so locomotion translates the intact undercarriage without
/// fabricating belt distortion; spritesheet frame animation can plug in later.
class ExcavatorComponent extends PositionComponent {
  ExcavatorComponent({
    Vector2? position,
    Vector2? size,
    super.priority = 5,
    this.realVisualSprite,
    this.componentSprites,
    this.manifest,
    this.pivotConfig = const ExcavatorPivotConfig(),
    this.rigPose = const ExcavatorRigPose.defaultPose(),
    this.useModularPartsOnly = false,
    this.useCompleteFallback = false,
    this.showGroundContactLine = false,
    this.showHydraulicMarkers = false,
    this.showBucketTipMarker = false,
    this.showBucketCollisionBounds = false,
    this.showReachEnvelope = false,
    this.showDeformationRadius = false,
    this.deformationRadius = 26.0,
    this.showRiggingDebugInfo = false,
    ExcavatorOperatorInput? operatorInput,
    this.moveSpeed = GameConstants.defaultMoveSpeed,
    this.acceleration = GameConstants.moveAcceleration,
    this.deceleration = GameConstants.moveDeceleration,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.bucketCollisionRadius = GameConstants.defaultBucketCollisionRadius,
    double bucketCapacity = GameConstants.defaultBucketCapacity,
    ExcavatorBucketSoil? bucketSoil,
    this.onPoseChanged,
  })  : operatorInput = operatorInput ?? ExcavatorOperatorInput(),
        bucketSoil =
            bucketSoil ?? ExcavatorBucketSoil(maxCapacity: bucketCapacity),
        super(
          position: position ?? Vector2(0, GameConstants.groundSurfaceY),
          size: size ?? Vector2(400, 218),
          anchor: Anchor.bottomCenter,
        );

  /// Uniform world scale matching 1398x410 undercarriage / 1066x723 cabin to logical viewport.
  static const double realSpriteWorldScale = 0.185;
  static const double chassisProportionScale = 0.78;
  static const double hydraulicProportionScale = 0.54;
  static const double _bucketRestOffsetRad = 115.0 * math.pi / 180.0;

  /// Fallback complete vehicle illustration sprite (`excavator_custom_manual_name.png`).
  final Sprite? realVisualSprite;

  /// Preloaded modular component sprites (8 Stage 13.3 assets).
  final ExcavatorSpriteSet? componentSprites;

  /// Verified Stage 13.3 component metadata & pivot coordinates.
  final ExcavatorComponentsManifest? manifest;

  /// Kinematic pivot configuration for joint markers and scaffolding FK.
  final ExcavatorPivotConfig pivotConfig;

  /// Active mechanical pose used for articulated rigging and FK inspection.
  ExcavatorRigPose rigPose;

  /// Held operator input state driving continuous locomotion and joints.
  final ExcavatorOperatorInput operatorInput;

  /// Bounded soil load currently carried in the bucket.
  final ExcavatorBucketSoil bucketSoil;

  /// Locomotion tuning & bounds.
  double moveSpeed;
  double acceleration;
  double deceleration;
  double minWorldX;
  double maxWorldX;
  double groundY;

  /// Half-extent radius (in world px) around bucket scoop center/tip region.
  double bucketCollisionRadius;

  /// Optional callback invoked when operator controls alter [rigPose].
  void Function(ExcavatorRigPose pose)? onPoseChanged;

  /// Forces procedural modular scaffolding mode when component sprites are omitted.
  final bool useModularPartsOnly;

  /// Explicitly renders the preserved complete excavator illustration fallback.
  final bool useCompleteFallback;

  /// Debug visualization flags.
  final bool showGroundContactLine;
  final bool showHydraulicMarkers;
  final bool showBucketTipMarker;
  final bool showBucketCollisionBounds;
  final bool showReachEnvelope;
  final bool showDeformationRadius;
  final double deformationRadius;
  final bool showRiggingDebugInfo;

  late final ExcavatorUndercarriage undercarriage;
  late final ExcavatorChassis chassis;
  late final ExcavatorCabin cabin;
  late final ExcavatorBoom boom;
  late final ExcavatorHydraulicCylinder hydraulicCylinder;
  late final ExcavatorStick stick;
  late final ExcavatorBucket bucket;

  bool _childrenInitialized = false;
  double _naturalBoomAngleRad = -0.3997;
  double _naturalStickAngleRad = 2.9210;
  Vector2 _boomMidBossRelToRoot = Vector2(52.3, -47.9);
  Vector2 _boomStickPinRelToRoot = Vector2(162.6, -68.7);
  Vector2 _stickBucketPinRelToBoomPin = Vector2(-125.6, 28.2);
  Vector2 _bucketTipRelToWristPin = Vector2(-50.0, 49.9);
  Vector2 _bucketDischargeRelToWristPin = Vector2(-23.0, 27.8);
  double _currentHydLengthPx = 0.0;
  double _velocityX = 0.0;

  // Cached reach envelope path built lazily when geometry changes (not per frame).
  Path? _cachedReachPath;
  double _cachedReachOriginX = double.nan;
  double _cachedReachOriginY = double.nan;
  double _cachedReachCabinRad = double.nan;

  /// True when the eight real modular sprites are actively driving the articulated rig.
  bool get isUsingRealComponents =>
      componentSprites != null &&
      componentSprites!.hasCoreArticulatedParts &&
      !useModularPartsOnly &&
      !useCompleteFallback;

  /// True when either the articulated real components or the fallback complete illustration is active.
  bool get isUsingRealVisual =>
      isUsingRealComponents || (realVisualSprite != null && !useModularPartsOnly);

  double get currentHydraulicLengthPx => _currentHydLengthPx;
  double get currentVelocityX => _velocityX;
  bool get isMoving => _velocityX.abs() > 0.01;

  @override
  Future<void> onLoad() async {
    await super.onLoad();

    if (isUsingRealComponents) {
      await _buildRealArticulatedHierarchy();
    } else {
      await _buildProceduralHierarchy();
    }

    _childrenInitialized = true;
    _applyPoseToModularHierarchy();
  }

  Future<void> _buildProceduralHierarchy() async {
    undercarriage = ExcavatorUndercarriage(
      position: Vector2(size.x * 0.36, size.y),
      size: Vector2(180, 44),
    );
    await add(undercarriage);

    chassis = ExcavatorChassis(
      position: Vector2(undercarriage.size.x * 0.5, 4),
      size: Vector2(138, 14),
    );
    await undercarriage.add(chassis);

    cabin = ExcavatorCabin(
      position: Vector2(chassis.size.x * 0.5, 2),
      size: Vector2(138, 72),
    );
    await chassis.add(cabin);

    boom = ExcavatorBoom(
      position: Vector2(chassis.size.x * 0.85, -34),
      size: Vector2(ExcavatorForwardKinematics.defaultBoomLength, 20),
    );
    await chassis.add(boom);

    hydraulicCylinder = ExcavatorHydraulicCylinder(
      position: Vector2(chassis.size.x * 0.65, -12),
      size: Vector2(55, 11),
    );
    await chassis.add(hydraulicCylinder);

    stick = ExcavatorStick(
      position: Vector2(boom.size.x - 6, boom.size.y * 0.5),
      size: Vector2(ExcavatorForwardKinematics.defaultStickLength, 16),
    );
    await boom.add(stick);

    bucket = ExcavatorBucket(
      position: Vector2(stick.size.x - 5, stick.size.y * 0.5),
      size: Vector2(40, 35),
      soilStorage: bucketSoil,
    );
    await stick.add(bucket);
    _bucketTipRelToWristPin = Vector2(-8.0, 28.0);
    _bucketDischargeRelToWristPin = Vector2(12.0, 18.0);
  }

  Future<void> _buildRealArticulatedHierarchy() async {
    final sprites = componentSprites!;
    const s = realSpriteWorldScale;

    Vector2 sizeFor(String key, Sprite spr, double scale) {
      final meta = manifest?[key];
      if (meta != null) return meta.scaledSize(scale);
      return Vector2(spr.srcSize.x * scale, spr.srcSize.y * scale);
    }

    Vector2 pivotFor(String key, Vector2 renderSize, double defX, double defY) {
      final meta = manifest?[key];
      if (meta != null) return meta.primaryPivot.toRenderPixel(renderSize);
      return Vector2(defX * renderSize.x, defY * renderSize.y);
    }

    Vector2 secFor(
        String key, String secKey, Vector2 renderSize, double defX, double defY) {
      final pt = manifest?[key]?.secondaryLocalPixel(secKey, renderSize);
      return pt ?? Vector2(defX * renderSize.x, defY * renderSize.y);
    }

    // 1. Undercarriage (ground-contact pivot at (size.x * 0.36, size.y))
    final ucSprite = sprites.undercarriage!;
    final ucSize = sizeFor('undercarriage', ucSprite, s);
    final ucPivot = pivotFor('undercarriage', ucSize, 0.5000, 0.9800);
    final ucSlewTop = secFor('undercarriage', 'slew_top', ucSize, 0.5000, 0.0450);

    undercarriage = ExcavatorUndercarriage(
      position: Vector2(size.x * 0.36, size.y),
      size: ucSize,
      sprite: ucSprite,
      anchor: Anchor(ucPivot.x / ucSize.x, ucPivot.y / ucSize.y),
    );
    await add(undercarriage);

    // 2. Chassis (rotates at undercarriage slew top; carries cabin, boom, hydraulic)
    final chSprite = sprites.chassis!;
    final chSize = sizeFor('chassis', chSprite, s * chassisProportionScale);
    final chPivot = pivotFor('chassis', chSize, 0.6200, 0.8600);

    chassis = ExcavatorChassis(
      position: ucSlewTop,
      size: chSize,
      sprite: chSprite,
      anchor: Anchor(chPivot.x / chSize.x, chPivot.y / chSize.y),
    );
    await undercarriage.add(chassis);

    // 3. Cabin & Engine Body aligned onto chassis slew center
    final cabSprite = sprites.cabin!;
    final cabSize = sizeFor('cabin', cabSprite, s);
    final cabPivot = pivotFor('cabin', cabSize, 0.6950, 0.9600);
    final cabBoomMount = secFor('cabin', 'boom_mount', cabSize, 0.8650, 0.7200);
    final cabHydMount =
        secFor('cabin', 'boom_cyl_mount', cabSize, 0.9050, 0.8650);

    cabin = ExcavatorCabin(
      position: chPivot,
      size: cabSize,
      sprite: cabSprite,
      anchor: Anchor(cabPivot.x / cabSize.x, cabPivot.y / cabSize.y),
    );
    await chassis.add(cabin);

    final boomMountInChassis = chPivot + (cabBoomMount - cabPivot);
    final hydMountInChassis = chPivot + (cabHydMount - cabPivot);

    // 4. Main Boom mounted at cabin boom_mount pivot
    final boomSprite = sprites.boom!;
    final boomSize = sizeFor('boom', boomSprite, s);
    final boomBasePivot = pivotFor('boom', boomSize, 0.0541, 0.9038);
    final boomStickJoint =
        secFor('boom', 'stick_joint', boomSize, 0.9484, 0.1785);
    final boomMidBoss = secFor('boom', 'mid_boss', boomSize, 0.3417, 0.3980);

    _boomStickPinRelToRoot = boomStickJoint - boomBasePivot;
    _boomMidBossRelToRoot = boomMidBoss - boomBasePivot;
    _naturalBoomAngleRad =
        math.atan2(_boomStickPinRelToRoot.y, _boomStickPinRelToRoot.x);

    boom = ExcavatorBoom(
      position: boomMountInChassis,
      size: boomSize,
      sprite: boomSprite,
      anchor: Anchor(
        boomBasePivot.x / boomSize.x,
        boomBasePivot.y / boomSize.y,
      ),
    );
    await chassis.add(boom);

    // 5. Hydraulic Cylinder Barrel & Chrome Piston Rod mounted between cabin & boom mid-boss
    final barrelSprite = sprites.cylinderBarrel;
    final rodSprite = sprites.pistonRod;
    final barrelSize = barrelSprite != null
        ? sizeFor('hydraulic_cylinder', barrelSprite, s * hydraulicProportionScale)
        : Vector2(62, 14);
    final rodSize = rodSprite != null
        ? sizeFor('hydraulic_rod', rodSprite, s * hydraulicProportionScale)
        : Vector2(55, 7);

    final barrelMeta = manifest?['hydraulic_cylinder'];
    final rodMeta = manifest?['hydraulic_rod'];

    hydraulicCylinder = ExcavatorHydraulicCylinder(
      position: hydMountInChassis,
      size: Vector2(barrelSize.x, barrelSize.y),
      barrelSprite: barrelSprite,
      pistonRodSprite: rodSprite,
      barrelRenderSize: barrelSize,
      rodRenderSize: rodSize,
      barrelBasePivotNormX: barrelMeta?.primaryPivot.normalizedX ?? 0.0720,
      barrelBasePivotNormY: barrelMeta?.primaryPivot.normalizedY ?? 0.5450,
      rodTipPivotNormX: rodMeta?.primaryPivot.normalizedX ?? 0.9460,
      rodTipPivotNormY: rodMeta?.primaryPivot.normalizedY ?? 0.5000,
    );
    await chassis.add(hydraulicCylinder);

    // 6. Stick / Dipper Arm mounted onto Boom's distal stick_joint
    final stickSprite = sprites.stick!;
    final stickSize = sizeFor('stick', stickSprite, s);
    final stickBoomPivot = pivotFor('stick', stickSize, 0.9460, 0.2600);
    final stickBucketJoint =
        secFor('stick', 'bucket_joint', stickSize, 0.0620, 0.6750);

    _stickBucketPinRelToBoomPin = stickBucketJoint - stickBoomPivot;
    _naturalStickAngleRad =
        math.atan2(_stickBucketPinRelToBoomPin.y, _stickBucketPinRelToBoomPin.x);

    stick = ExcavatorStick(
      position: boomStickJoint,
      size: stickSize,
      sprite: stickSprite,
      anchor: Anchor(
        stickBoomPivot.x / stickSize.x,
        stickBoomPivot.y / stickSize.y,
      ),
    );
    await boom.add(stick);

    // 7. Bucket mounted onto Stick's distal bucket_joint
    final bktSprite = sprites.bucket!;
    final bktSize = sizeFor('bucket', bktSprite, s);
    final bktPivot = pivotFor('bucket', bktSize, 0.6384, 0.1157);
    final bktToothTip = secFor('bucket', 'tooth_tip', bktSize, 0.0350, 0.8750);
    _bucketTipRelToWristPin = bktToothTip - bktPivot;
    _bucketDischargeRelToWristPin =
        Vector2(bktSize.x * 0.36, bktSize.y * 0.54) - bktPivot;

    bucket = ExcavatorBucket(
      position: stickBucketJoint,
      size: bktSize,
      sprite: bktSprite,
      anchor: Anchor(bktPivot.x / bktSize.x, bktPivot.y / bktSize.y),
      soilStorage: bucketSoil,
    );
    await stick.add(bucket);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final safeDt = dt.clamp(0.0, 0.1);
    if (safeDt <= 0.0) return;

    _updateLocomotion(safeDt);
    _updateJointControls(safeDt);
  }

  void _updateLocomotion(double dt) {
    final driveAxis = operatorInput.driveAxis;
    if (driveAxis != 0.0) {
      final targetVel = driveAxis * moveSpeed;
      final step = acceleration * dt;
      if (_velocityX < targetVel) {
        _velocityX = math.min(targetVel, _velocityX + step);
      } else if (_velocityX > targetVel) {
        _velocityX = math.max(targetVel, _velocityX - step);
      }
    } else if (_velocityX != 0.0) {
      final step = deceleration * dt;
      if (_velocityX.abs() <= step) {
        _velocityX = 0.0;
      } else {
        _velocityX -= _velocityX.sign * step;
      }
    }

    if (_velocityX != 0.0) {
      final nextX = position.x + _velocityX * dt;
      if (nextX <= minWorldX) {
        position.x = minWorldX;
        if (_velocityX < 0) _velocityX = 0.0;
      } else if (nextX >= maxWorldX) {
        position.x = maxWorldX;
        if (_velocityX > 0) _velocityX = 0.0;
      } else {
        position.x = nextX;
      }
    }

    // Strictly lock tracks flush onto ground elevation with zero vertical drift.
    if (position.y != groundY) {
      position.y = groundY;
    }
  }

  void _updateJointControls(double dt) {
    final cAxis = operatorInput.cabinAxis;
    final bAxis = operatorInput.boomAxis;
    final sAxis = operatorInput.stickAxis;
    final kAxis = operatorInput.bucketAxis;

    if (cAxis == 0.0 && bAxis == 0.0 && sAxis == 0.0 && kAxis == 0.0) {
      return;
    }

    final updated = rigPose.copyWith(
      cabinAngleDeg:
          rigPose.cabinAngleDeg + cAxis * GameConstants.cabinRotationSpeedDeg * dt,
      boomAngleDeg:
          rigPose.boomAngleDeg + bAxis * GameConstants.boomRotationSpeedDeg * dt,
      stickAngleDeg:
          rigPose.stickAngleDeg + sAxis * GameConstants.stickRotationSpeedDeg * dt,
      bucketAngleDeg:
          rigPose.bucketAngleDeg + kAxis * GameConstants.bucketRotationSpeedDeg * dt,
    );

    if (updated != rigPose) {
      updatePose(updated);
      onPoseChanged?.call(rigPose);
    }
  }

  /// Stops active velocity and clears held operator inputs immediately.
  void stopMovementAndClearInput() {
    operatorInput.resetAll();
    _velocityX = 0.0;
  }

  /// Updates the modular rig pose and refreshes parent-child joint angles.
  ///
  /// Does NOT deform or fake-articulate the flat complete illustration sprite.
  void updatePose(ExcavatorRigPose newPose) {
    rigPose = newPose.clamped();
    if (_childrenInitialized) {
      _applyPoseToModularHierarchy();
    }
  }

  void _applyPoseToModularHierarchy() {
    chassis.angle = rigPose.cabinAngleRad;

    if (isUsingRealComponents) {
      final boomDelta = rigPose.boomAngleRad - _naturalBoomAngleRad;
      boom.angle = boomDelta;
      stick.angle =
          _naturalBoomAngleRad + rigPose.stickAngleRad - _naturalStickAngleRad;
      bucket.angle =
          _naturalStickAngleRad + rigPose.bucketAngleRad - _bucketRestOffsetRad;

      // Exact mid-boom hydraulic lug coordinate inside Chassis local space
      final cosB = math.cos(boomDelta);
      final sinB = math.sin(boomDelta);
      final targetX = boom.position.x +
          _boomMidBossRelToRoot.x * cosB -
          _boomMidBossRelToRoot.y * sinB;
      final targetY = boom.position.y +
          _boomMidBossRelToRoot.x * sinB +
          _boomMidBossRelToRoot.y * cosB;

      final dx = targetX - hydraulicCylinder.position.x;
      final dy = targetY - hydraulicCylinder.position.y;
      _currentHydLengthPx = math.sqrt(dx * dx + dy * dy);
      hydraulicCylinder.angle = math.atan2(dy, dx);
      hydraulicCylinder.extensionLength = _currentHydLengthPx;
      return;
    }

    boom.angle = rigPose.boomAngleRad;
    stick.angle = rigPose.stickAngleRad;
    bucket.angle = rigPose.bucketAngleRad;

    // Align procedural hydraulic boom cylinder toward mid-boom attachment pin
    final fk = ExcavatorForwardKinematics.compute(
      rootSize: size,
      pivots: pivotConfig,
      pose: rigPose,
    );
    _currentHydLengthPx = fk.cylinderLength.clamp(30.0, 90.0);
    hydraulicCylinder.angle = fk.cylinderAngleRad - rigPose.cabinAngleRad;
    hydraulicCylinder.size.x = _currentHydLengthPx;
    hydraulicCylinder.extensionLength = _currentHydLengthPx;
  }

  /// Computes exact live joint positions in ExcavatorComponent local space.
  Map<String, Vector2> computeArticulatedJointPoints() {
    if (!isUsingRealComponents || !_childrenInitialized) {
      return {
        'ground': pivotConfig.toLocalPixel(pivotConfig.undercarriageCenter, size),
        'slew': pivotConfig.toLocalPixel(pivotConfig.cabinPivot, size),
        'boomBase': pivotConfig.toLocalPixel(pivotConfig.boomBaseJoint, size),
        'stickPin': pivotConfig.toLocalPixel(pivotConfig.boomToStickJoint, size),
        'bucketPin':
            pivotConfig.toLocalPixel(pivotConfig.stickToBucketJoint, size),
        'hydBase':
            pivotConfig.toLocalPixel(pivotConfig.hydraulicBoomCylinder, size),
        'hydBoomLug':
            pivotConfig.toLocalPixel(pivotConfig.hydraulicStickCylinder, size),
      };
    }

    final ucAnchor = undercarriage.anchor.toVector2();
    final ucPivotPx = Vector2(
      undercarriage.size.x * ucAnchor.x,
      undercarriage.size.y * ucAnchor.y,
    );
    final groundPt = undercarriage.position.clone();
    final slewPt = groundPt + (chassis.position - ucPivotPx);

    Vector2 chassisToRoot(Vector2 pt) {
      final chAnchor = chassis.anchor.toVector2();
      final chOriginPx = Vector2(
        chassis.size.x * chAnchor.x,
        chassis.size.y * chAnchor.y,
      );
      final rel = pt - chOriginPx;
      final cosC = math.cos(chassis.angle);
      final sinC = math.sin(chassis.angle);
      return slewPt + Vector2(rel.x * cosC - rel.y * sinC, rel.x * sinC + rel.y * cosC);
    }

    final boomBasePt = chassisToRoot(boom.position);
    final hydBasePt = chassisToRoot(hydraulicCylinder.position);

    final boomWorldAngle = chassis.angle + boom.angle;
    final cosB = math.cos(boomWorldAngle);
    final sinB = math.sin(boomWorldAngle);
    final stickPinPt = boomBasePt +
        Vector2(
          _boomStickPinRelToRoot.x * cosB - _boomStickPinRelToRoot.y * sinB,
          _boomStickPinRelToRoot.x * sinB + _boomStickPinRelToRoot.y * cosB,
        );
    final hydBoomLugPt = boomBasePt +
        Vector2(
          _boomMidBossRelToRoot.x * cosB - _boomMidBossRelToRoot.y * sinB,
          _boomMidBossRelToRoot.x * sinB + _boomMidBossRelToRoot.y * cosB,
        );

    final stickWorldAngle = boomWorldAngle + stick.angle;
    final cosS = math.cos(stickWorldAngle);
    final sinS = math.sin(stickWorldAngle);
    final bucketPinPt = stickPinPt +
        Vector2(
          _stickBucketPinRelToBoomPin.x * cosS -
              _stickBucketPinRelToBoomPin.y * sinS,
          _stickBucketPinRelToBoomPin.x * sinS +
              _stickBucketPinRelToBoomPin.y * cosS,
        );

    final bucketWorldAngle = stickWorldAngle + bucket.angle;
    final cosBk = math.cos(bucketWorldAngle);
    final sinBk = math.sin(bucketWorldAngle);
    final bucketTipPt = bucketPinPt +
        Vector2(
          _bucketTipRelToWristPin.x * cosBk -
              _bucketTipRelToWristPin.y * sinBk,
          _bucketTipRelToWristPin.x * sinBk +
              _bucketTipRelToWristPin.y * cosBk,
        );

    return {
      'ground': groundPt,
      'slew': slewPt,
      'boomBase': boomBasePt,
      'stickPin': stickPinPt,
      'bucketPin': bucketPinPt,
      'bucketTip': bucketTipPt,
      'hydBase': hydBasePt,
      'hydBoomLug': hydBoomLugPt,
    };
  }

  ({Vector2 wristPinLocal, double bucketWorldAngleRad})
      _computeBucketWristTransformLocal() {
    if (!isUsingRealComponents || !_childrenInitialized) {
      final fk = ExcavatorForwardKinematics.compute(
        rootSize: size,
        pivots: pivotConfig,
        pose: rigPose,
      );
      return (
        wristPinLocal: fk.bucketJoint,
        bucketWorldAngleRad: fk.bucketWorldAngleRad,
      );
    }

    final ucAnchor = undercarriage.anchor.toVector2();
    final ucPivotPx = Vector2(
      undercarriage.size.x * ucAnchor.x,
      undercarriage.size.y * ucAnchor.y,
    );
    final slewPt = undercarriage.position + (chassis.position - ucPivotPx);
    final chAnchor = chassis.anchor.toVector2();
    final chOriginPx = Vector2(
      chassis.size.x * chAnchor.x,
      chassis.size.y * chAnchor.y,
    );
    final boomRel = boom.position - chOriginPx;
    final cosC = math.cos(chassis.angle);
    final sinC = math.sin(chassis.angle);
    final boomBasePt = slewPt +
        Vector2(
          boomRel.x * cosC - boomRel.y * sinC,
          boomRel.x * sinC + boomRel.y * cosC,
        );

    final boomWorldAngle = chassis.angle + boom.angle;
    final cosB = math.cos(boomWorldAngle);
    final sinB = math.sin(boomWorldAngle);
    final stickPinPt = boomBasePt +
        Vector2(
          _boomStickPinRelToRoot.x * cosB - _boomStickPinRelToRoot.y * sinB,
          _boomStickPinRelToRoot.x * sinB + _boomStickPinRelToRoot.y * cosB,
        );

    final stickWorldAngle = boomWorldAngle + stick.angle;
    final cosS = math.cos(stickWorldAngle);
    final sinS = math.sin(stickWorldAngle);
    final bucketPinPt = stickPinPt +
        Vector2(
          _stickBucketPinRelToBoomPin.x * cosS -
              _stickBucketPinRelToBoomPin.y * sinS,
          _stickBucketPinRelToBoomPin.x * sinS +
              _stickBucketPinRelToBoomPin.y * cosS,
        );

    return (
      wristPinLocal: bucketPinPt,
      bucketWorldAngleRad: stickWorldAngle + bucket.angle,
    );
  }

  Vector2 _rotateWristOffset(Vector2 offset, double angleRad) {
    final c = math.cos(angleRad);
    final s = math.sin(angleRad);
    return Vector2(offset.x * c - offset.y * s, offset.x * s + offset.y * c);
  }

  /// Computes current bucket tooth tip in ExcavatorComponent local space.
  Vector2 computeBucketTipLocal() {
    final wrist = _computeBucketWristTransformLocal();
    return wrist.wristPinLocal +
        _rotateWristOffset(_bucketTipRelToWristPin, wrist.bucketWorldAngleRad);
  }

  /// Computes current bucket discharge mouth center in ExcavatorComponent local space.
  Vector2 computeBucketDischargeLocal() {
    final wrist = _computeBucketWristTransformLocal();
    return wrist.wristPinLocal +
        _rotateWristOffset(
            _bucketDischargeRelToWristPin, wrist.bucketWorldAngleRad);
  }

  /// Current bucket mouth discharge position in world coordinates.
  Vector2 computeBucketDischargeWorld() =>
      localToWorldCoords(computeBucketDischargeLocal());

  /// Total world-space rotation angle of the bucket component (radians).
  double computeBucketWorldSpriteAngleRad() =>
      _computeBucketWristTransformLocal().bucketWorldAngleRad;

  /// Outward mouth normal angle in world coordinates (radians, +Y downward).
  double computeBucketMouthWorldAngleRad() {
    final spriteAngle = computeBucketWorldSpriteAngleRad();
    final mouthLocalOffset = isUsingRealComponents
        ? -3.0 * math.pi / 4.0
        : -70.0 * math.pi / 180.0;
    return spriteAngle + mouthLocalOffset;
  }

  /// Downward alignment factor of bucket mouth in `[-1.0, 1.0]` (`+1.0` = straight down).
  double computeBucketDumpOrientationFactor() =>
      math.sin(computeBucketMouthWorldAngleRad());

  /// True when the bucket is tilted sufficiently downward to dump carried soil.
  bool get isBucketOrientedForDumping =>
      computeBucketDumpOrientationFactor() >= GameConstants.minDumpDownwardDot;

  /// Transforms a point from [ExcavatorBucket] local space into world coordinates.
  Vector2 bucketLocalToWorldCoords(Vector2 bucketLocalPt) {
    final wrist = _computeBucketWristTransformLocal();
    final anchorPx = _childrenInitialized
        ? Vector2(
            bucket.size.x * bucket.anchor.x,
            bucket.size.y * bucket.anchor.y,
          )
        : Vector2.zero();
    final rel = bucketLocalPt - anchorPx;
    final localPt = wrist.wristPinLocal +
        _rotateWristOffset(rel, wrist.bucketWorldAngleRad);
    return localToWorldCoords(localPt);
  }

  /// Converts a local ExcavatorComponent coordinate to ConstructionWorld space.
  Vector2 localToWorldCoords(Vector2 localPt) {
    return Vector2(
      position.x - size.x * 0.5 + localPt.x,
      position.y - size.y + localPt.y,
    );
  }

  /// Current bucket tooth tip position in world coordinates.
  Vector2 computeBucketTipWorld() =>
      localToWorldCoords(computeBucketTipLocal());

  /// Configurable AABB collision boundary centered around bucket tip in world coordinates.
  Rect computeBucketCollisionBoundsWorld() {
    final tipW = computeBucketTipWorld();
    return Rect.fromCenter(
      center: Offset(tipW.x, tipW.y),
      width: bucketCollisionRadius * 2,
      height: bucketCollisionRadius * 2,
    );
  }

  /// Configurable AABB collision boundary in local ExcavatorComponent render space.
  Rect computeBucketCollisionBoundsLocal() {
    final tipL = computeBucketTipLocal();
    return Rect.fromCenter(
      center: Offset(tipL.x, tipL.y),
      width: bucketCollisionRadius * 2,
      height: bucketCollisionRadius * 2,
    );
  }

  /// Approximate kinematic reach boundary points in world space built from real joint limits.
  List<Vector2> computeReachEnvelopeWorldPoints() {
    return computeReachEnvelopeLocalPoints()
        .map(localToWorldCoords)
        .toList();
  }

  /// Approximate kinematic reach boundary points in ExcavatorComponent local space.
  List<Vector2> computeReachEnvelopeLocalPoints() {
    final Vector2 origin;
    final double boomLen;
    final double stickLen;
    final double bucketExtra = _bucketTipRelToWristPin.length;

    if (isUsingRealComponents && _childrenInitialized) {
      final ucAnchor = undercarriage.anchor.toVector2();
      final ucPivotPx = Vector2(
        undercarriage.size.x * ucAnchor.x,
        undercarriage.size.y * ucAnchor.y,
      );
      final slewPt = undercarriage.position + (chassis.position - ucPivotPx);
      final chAnchor = chassis.anchor.toVector2();
      final chOriginPx = Vector2(
        chassis.size.x * chAnchor.x,
        chassis.size.y * chAnchor.y,
      );
      final boomRel = boom.position - chOriginPx;
      final cosC = math.cos(chassis.angle);
      final sinC = math.sin(chassis.angle);
      origin = slewPt +
          Vector2(
            boomRel.x * cosC - boomRel.y * sinC,
            boomRel.x * sinC + boomRel.y * cosC,
          );
      boomLen = _boomStickPinRelToRoot.length;
      stickLen = _stickBucketPinRelToBoomPin.length;
    } else {
      origin = pivotConfig.toLocalPixel(pivotConfig.boomBaseJoint, size);
      boomLen = ExcavatorForwardKinematics.defaultBoomLength;
      stickLen = ExcavatorForwardKinematics.defaultStickLength;
    }

    Vector2 wristAt(double boomDeg, double stickDeg) {
      final bRad = rigPose.cabinAngleRad + boomDeg * math.pi / 180.0;
      final sRad = bRad + stickDeg * math.pi / 180.0;
      return origin +
          Vector2(
            boomLen * math.cos(bRad) +
                (stickLen + bucketExtra * 0.5) * math.cos(sRad),
            boomLen * math.sin(bRad) +
                (stickLen + bucketExtra * 0.5) * math.sin(sRad),
          );
    }

    const steps = 10;
    final pts = <Vector2>[];
    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final b = ExcavatorRigPose.minBoomDeg +
          t * (ExcavatorRigPose.maxBoomDeg - ExcavatorRigPose.minBoomDeg);
      pts.add(wristAt(b, ExcavatorRigPose.minStickDeg));
    }
    for (int i = 1; i <= steps; i++) {
      final t = i / steps;
      final s = ExcavatorRigPose.minStickDeg +
          t * (ExcavatorRigPose.maxStickDeg - ExcavatorRigPose.minStickDeg);
      pts.add(wristAt(ExcavatorRigPose.maxBoomDeg, s));
    }
    for (int i = 1; i <= steps; i++) {
      final t = i / steps;
      final b = ExcavatorRigPose.maxBoomDeg -
          t * (ExcavatorRigPose.maxBoomDeg - ExcavatorRigPose.minBoomDeg);
      pts.add(wristAt(b, ExcavatorRigPose.maxStickDeg));
    }
    for (int i = 1; i < steps; i++) {
      final t = i / steps;
      final s = ExcavatorRigPose.maxStickDeg -
          t * (ExcavatorRigPose.maxStickDeg - ExcavatorRigPose.minStickDeg);
      pts.add(wristAt(ExcavatorRigPose.minBoomDeg, s));
    }
    return pts;
  }

  @override
  void renderTree(Canvas canvas) {
    final bool useFlatFallback =
        isUsingRealVisual && !isUsingRealComponents && !useModularPartsOnly;

    if (useFlatFallback) {
      decorator.applyChain((c) {
        _renderRealVehicleSprite(c);
        _renderOverlays(c);
      }, canvas);
      return;
    }

    super.renderTree(canvas);
    if (pivotConfig.showDebugPivots ||
        showGroundContactLine ||
        showHydraulicMarkers ||
        showBucketTipMarker ||
        showBucketCollisionBounds ||
        showReachEnvelope ||
        showDeformationRadius ||
        showRiggingDebugInfo) {
      decorator.applyChain(_renderOverlays, canvas);
    }
  }

  void _renderOverlays(Canvas canvas) {
    if (debugMode) {
      renderDebugMode(canvas);
    }
    if (showReachEnvelope) {
      _renderReachEnvelope(canvas);
    }
    if (pivotConfig.showDebugPivots) {
      _renderDebugPivots(canvas);
    }
    if (showHydraulicMarkers) {
      _renderHydraulicMarkers(canvas);
    }
    if (showBucketCollisionBounds) {
      _renderBucketCollisionBounds(canvas);
    }
    if (showDeformationRadius) {
      _renderDeformationRadius(canvas);
    }
    if (showBucketTipMarker) {
      _renderBucketTipMarker(canvas);
    }
    if (showGroundContactLine) {
      _renderGroundContactIndicator(canvas);
    }
    if (showRiggingDebugInfo) {
      _renderRiggingDebugBadge(canvas);
    }
  }

  void _renderRealVehicleSprite(Canvas canvas) {
    final spriteSize = realVisualSprite!.srcSize;
    final aspect = spriteSize.x / spriteSize.y;

    final targetHeight = size.y;
    final targetWidth = targetHeight * aspect;

    // Align track bottom edge flush with component bottom (Y = size.y)
    final destRect = Rect.fromLTWH(
      (size.x - targetWidth) / 2,
      size.y - targetHeight,
      targetWidth,
      targetHeight,
    );

    realVisualSprite!.renderRect(canvas, destRect);
  }

  void _renderGroundContactIndicator(Canvas canvas) {
    final linePaint = Paint()
      ..color = Colors.greenAccent
      ..strokeWidth = 2.0;
    canvas.drawLine(
      Offset(-40, size.y),
      Offset(size.x + 40, size.y),
      linePaint,
    );
  }

  void _renderDebugPivots(Canvas canvas) {
    final joints = computeArticulatedJointPoints();

    ExcavatorPivotConfig.drawPivotMarker(
      canvas,
      joints['ground']!,
      'Ground Contact',
      color: Colors.greenAccent,
    );
    ExcavatorPivotConfig.drawPivotMarker(
      canvas,
      joints['slew']!,
      'Cabin Slew',
      color: Colors.blueAccent,
    );
    ExcavatorPivotConfig.drawPivotMarker(
      canvas,
      joints['boomBase']!,
      'Boom Base',
      color: Colors.amberAccent,
    );
    ExcavatorPivotConfig.drawPivotMarker(
      canvas,
      joints['stickPin']!,
      'Stick Pin',
      color: Colors.orangeAccent,
    );
    ExcavatorPivotConfig.drawPivotMarker(
      canvas,
      joints['bucketPin']!,
      'Bucket Pin',
      color: Colors.redAccent,
    );
  }

  void _renderHydraulicMarkers(Canvas canvas) {
    final joints = computeArticulatedJointPoints();
    final basePt = joints['hydBase']!;
    final lugPt = joints['hydBoomLug']!;

    final linePaint = Paint()
      ..color = Colors.cyanAccent.withAlpha(200)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;
    canvas.drawLine(
      Offset(basePt.x, basePt.y),
      Offset(lugPt.x, lugPt.y),
      linePaint,
    );
    ExcavatorPivotConfig.drawPivotMarker(
      canvas,
      basePt,
      'Hyd Base',
      color: Colors.cyanAccent,
    );
    ExcavatorPivotConfig.drawPivotMarker(
      canvas,
      lugPt,
      'Hyd Lug',
      color: Colors.purpleAccent,
    );
  }

  void _renderReachEnvelope(Canvas canvas) {
    final boomAnchor = isUsingRealComponents && _childrenInitialized
        ? boom.position
        : pivotConfig.toLocalPixel(pivotConfig.boomBaseJoint, size);
    if (_cachedReachPath == null ||
        _cachedReachOriginX != boomAnchor.x ||
        _cachedReachOriginY != boomAnchor.y ||
        _cachedReachCabinRad != rigPose.cabinAngleRad) {
      final pts = computeReachEnvelopeLocalPoints();
      final path = Path();
      if (pts.isNotEmpty) {
        path.moveTo(pts.first.x, pts.first.y);
        for (int i = 1; i < pts.length; i++) {
          path.lineTo(pts[i].x, pts[i].y);
        }
        path.close();
      }
      _cachedReachPath = path;
      _cachedReachOriginX = boomAnchor.x;
      _cachedReachOriginY = boomAnchor.y;
      _cachedReachCabinRad = rigPose.cabinAngleRad;
    }

    final fillPaint = Paint()
      ..color = Colors.cyanAccent.withAlpha(24)
      ..style = PaintingStyle.fill;
    final strokePaint = Paint()
      ..color = Colors.cyanAccent.withAlpha(150)
      ..strokeWidth = 1.5
      ..style = PaintingStyle.stroke;

    canvas.drawPath(_cachedReachPath!, fillPaint);
    canvas.drawPath(_cachedReachPath!, strokePaint);
  }

  void _renderBucketCollisionBounds(Canvas canvas) {
    final bounds = computeBucketCollisionBoundsLocal();
    final fill = Paint()
      ..color = Colors.limeAccent.withAlpha(32)
      ..style = PaintingStyle.fill;
    final border = Paint()
      ..color = Colors.limeAccent
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;
    canvas.drawRect(bounds, fill);
    canvas.drawRect(bounds, border);
  }

  void _renderDeformationRadius(Canvas canvas) {
    final tipLocal = computeBucketTipLocal();
    final center = Offset(tipLocal.x, tipLocal.y);
    final fill = Paint()
      ..color = Colors.deepOrangeAccent.withAlpha(28)
      ..style = PaintingStyle.fill;
    final stroke = Paint()
      ..color = Colors.deepOrangeAccent
      ..strokeWidth = 1.6
      ..style = PaintingStyle.stroke;
    canvas.drawCircle(center, deformationRadius, fill);
    canvas.drawCircle(center, deformationRadius, stroke);
  }

  void _renderBucketTipMarker(Canvas canvas) {
    final tipLocal = computeBucketTipLocal();
    final tipWorld = localToWorldCoords(tipLocal);
    ExcavatorPivotConfig.drawPivotMarker(
      canvas,
      tipLocal,
      'Tip (${tipWorld.x.toStringAsFixed(0)}, ${tipWorld.y.toStringAsFixed(0)})',
      color: Colors.pinkAccent,
    );
  }

  void _renderRiggingDebugBadge(Canvas canvas) {
    final modeLabel = isUsingRealComponents
        ? 'Real Components (8)'
        : (isUsingRealVisual ? 'Complete Fallback' : 'Procedural Scaffolding');
    final tip = computeBucketTipWorld();
    final info =
        '$modeLabel | Pos:(${position.x.toStringAsFixed(0)},${position.y.toStringAsFixed(0)}) '
        'Vel:${_velocityX.toStringAsFixed(0)} | '
        'C:${rigPose.cabinAngleDeg.toStringAsFixed(0)}° '
        'B:${rigPose.boomAngleDeg.toStringAsFixed(0)}° '
        'S:${rigPose.stickAngleDeg.toStringAsFixed(0)}° '
        'Bk:${rigPose.bucketAngleDeg.toStringAsFixed(0)}° | '
        'Tip:(${tip.x.toStringAsFixed(0)},${tip.y.toStringAsFixed(0)}) '
        'Hyd:${_currentHydLengthPx.toStringAsFixed(1)}px';

    final tp = TextPainter(
      text: TextSpan(
        text: info,
        style: const TextStyle(
          color: Colors.cyanAccent,
          fontSize: 10,
          fontFamily: 'monospace',
          fontWeight: FontWeight.bold,
          backgroundColor: Color(0xCC000000),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(10, size.y + 10));
  }
}
