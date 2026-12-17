import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../../../data/repositories/game_asset_repository.dart';
import '../vehicle_scale_config.dart';
import 'backhoe_loader_operator_input.dart';

/// Modular Backhoe Loader vehicle component featuring dual independent working equipment systems:
/// Front Loader (arms & bucket) and Rear Excavator (boom, dipper & bucket), hydraulic stabilizers,
/// wheel kinetics, and 100% soil volume conservation.
class BackhoeLoaderComponent extends PositionComponent {
  BackhoeLoaderComponent({
    Vector2? position,
    super.priority = 4,
    Map<String, Sprite>? componentSprites,
    this.maxSpeed = 140.0,
    this.acceleration = 180.0,
    this.deceleration = 260.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.showDebugOverlay = false,
  })  : _componentSprites = componentSprites,
        _linearVelocity = 0.0,
        _wheelAngleRad = 0.0,
        _frontArmAngleRad = 0.0,
        _frontBucketAngleRad = 0.0,
        _rearBoomAngleRad = 0.0,
        _rearDipperAngleRad = 0.50,
        _rearBucketAngleRad = 0.0,
        _stabilizerDeployRatio = 0.0,
        _frontSoilVolume = 0.0,
        _rearSoilVolume = 0.0,
        super(
          position: position ?? Vector2(1000.0, GameConstants.groundSurfaceY),
          size: Vector2(
            VehicleScaleConfig.backhoeLoader.componentWidth,
            VehicleScaleConfig.backhoeLoader.componentHeight,
          ),
          anchor: Anchor.bottomCenter,
        );

  Map<String, Sprite>? _componentSprites;
  Map<String, Sprite>? get componentSprites => _componentSprites;

  void applyResolvedSprites(Map<String, Sprite> sprites) {
    _componentSprites = sprites;
  }

  final double maxSpeed;
  final double acceleration;
  final double deceleration;
  final double minWorldX;
  final double maxWorldX;
  final double groundY;
  bool showDebugOverlay;
  bool isVisible = true;

  @override
  void renderTree(Canvas canvas) {
    if (!isVisible) return;
    super.renderTree(canvas);
  }

  // Kinematic & Physical States
  double _linearVelocity;
  double _wheelAngleRad;

  // Front Loader Kinematics
  double _frontArmAngleRad; // 0.0 (ground) to 0.70 rad (raised)
  double _frontBucketAngleRad; // -0.40 rad (curled) to +0.50 rad (dumped)
  double _frontSoilVolume;
  static const double maxFrontSoilCapacity = 4000.0;

  // Rear Excavator Kinematics
  double _rearBoomAngleRad; // -0.50 rad (lowered/digging) to +0.60 rad (raised)
  double _rearDipperAngleRad; // 0.20 rad (retracted) to 1.20 rad (extended)
  double _rearBucketAngleRad; // -0.60 rad (curled) to +0.70 rad (dumped)
  double _rearSoilVolume;
  static const double maxRearSoilCapacity = 3500.0;

  // Stabilizer State
  double _stabilizerDeployRatio; // 0.0 (raised) to 1.0 (deployed)

  // Input States
  BackhoeLoaderOperatorInput input = BackhoeLoaderOperatorInput();

  static double get wheelRadiusPx =>
      VehicleScaleConfig.backhoeLoader.rearWheelRadiusPx;
  static const double frontArmSpeedRadPerSec = 0.50;
  static const double rearBoomSpeedRadPerSec = 0.50;
  static const double dipperSpeedRadPerSec = 0.60;
  static const double bucketSpeedRadPerSec = 0.70;

  double get linearVelocity => _linearVelocity;
  double get wheelAngleRad => _wheelAngleRad;

  double get frontArmAngleRad => _frontArmAngleRad;
  double get frontBucketAngleRad => _frontBucketAngleRad;
  double get frontSoilVolume => _frontSoilVolume;
  double get frontFillRatio => (_frontSoilVolume / maxFrontSoilCapacity).clamp(0.0, 1.0);

  double get rearBoomAngleRad => _rearBoomAngleRad;
  double get rearDipperAngleRad => _rearDipperAngleRad;
  double get rearBucketAngleRad => _rearBucketAngleRad;
  double get rearSoilVolume => _rearSoilVolume;
  double get rearFillRatio => (_rearSoilVolume / maxRearSoilCapacity).clamp(0.0, 1.0);
  double get frontRemainingCapacity => math.max(0.0, maxFrontSoilCapacity - _frontSoilVolume);
  double get rearRemainingCapacity => math.max(0.0, maxRearSoilCapacity - _rearSoilVolume);
  bool get isFrontBucketFull => frontRemainingCapacity <= 1e-6;
  bool get isRearBucketFull => rearRemainingCapacity <= 1e-6;

  double get stabilizerDeployRatio => _stabilizerDeployRatio;
  bool get isStabilizerDeployed => _stabilizerDeployRatio > 0.8;

  static const double masterScale = 0.20;
  static const double masterCenterX = 1310.0;
  static const double masterGroundY = 1090.0;
  static const double rearBoomBaseOffsetRad = -1.35;

  /// Computes exact world coordinates of the rear excavator bucket cutting edge
  /// matching the rendered boom -> dipper -> bucket transform hierarchy.
  Vector2 computeRearBucketTipWorld() {
    const s = masterScale;
    const bx = (654.0 - masterCenterX) * s;
    const by = (878.0 - masterGroundY) * s;
    final boomWorld = position + Vector2(bx, by);

    final thetaBoom = rearBoomBaseOffsetRad - _rearBoomAngleRad;
    const dxLocal = -206.0 * s;
    const dyLocal = -444.0 * s;
    final cosB = math.cos(thetaBoom);
    final sinB = math.sin(thetaBoom);
    final dipperWorld = boomWorld + Vector2(
      dxLocal * cosB - dyLocal * sinB,
      dxLocal * sinB + dyLocal * cosB,
    );

    final thetaDipper = thetaBoom + (_rearDipperAngleRad - 0.50);
    const kxLocal = -134.0 * s;
    const kyLocal = 350.0 * s;
    final cosD = math.cos(thetaDipper);
    final sinD = math.sin(thetaDipper);
    final bucketWorld = dipperWorld + Vector2(
      kxLocal * cosD - kyLocal * sinD,
      kxLocal * sinD + kyLocal * cosD,
    );

    final thetaBucket = thetaDipper + _rearBucketAngleRad;
    const txLocal = 112.0 * s;
    const tyLocal = 42.0 * s;
    final cosK = math.cos(thetaBucket);
    final sinK = math.sin(thetaBucket);

    return bucketWorld + Vector2(
      txLocal * cosK - tyLocal * sinK,
      txLocal * sinK + tyLocal * cosK,
    );
  }

  Rect computeRearBucketCollisionBoundsWorld() {
    final tip = computeRearBucketTipWorld();
    return Rect.fromCenter(center: Offset(tip.x, tip.y), width: 32.0, height: 32.0);
  }

  /// Computes exact world coordinates of the front loader bucket cutting lip.
  Vector2 computeFrontBucketTipWorld() {
    const s = masterScale;
    const ax = (1412.0 - masterCenterX) * s;
    const ay = (682.0 - masterGroundY) * s;
    final armWorld = position + Vector2(ax, ay);

    final thetaArm = -_frontArmAngleRad;
    const bxLocal = 556.0 * s;
    const byLocal = 300.0 * s;
    final cosA = math.cos(thetaArm);
    final sinA = math.sin(thetaArm);
    final bucketWorld = armWorld + Vector2(
      bxLocal * cosA - byLocal * sinA,
      bxLocal * sinA + byLocal * cosA,
    );

    final thetaBucket = thetaArm + _frontBucketAngleRad;
    const txLocal = 320.0 * s;
    const tyLocal = 60.0 * s;
    final cosB = math.cos(thetaBucket);
    final sinB = math.sin(thetaBucket);

    return bucketWorld + Vector2(
      txLocal * cosB - tyLocal * sinB,
      txLocal * sinB + tyLocal * cosB,
    );
  }

  Rect computeFrontBucketCollisionBoundsWorld() {
    final tip = computeFrontBucketTipWorld();
    return Rect.fromCenter(center: Offset(tip.x, tip.y), width: 36.0, height: 36.0);
  }

  /// Loads soil into front loader bucket.
  double loadFrontSoil(double volume) {
    final space = maxFrontSoilCapacity - _frontSoilVolume;
    final accepted = math.min(space, volume);
    _frontSoilVolume += accepted;
    return accepted;
  }

  /// Unloads soil from front loader bucket.
  double unloadFrontSoil(double requested) {
    if (_frontBucketAngleRad < 0.20) return 0.0; // Must be tilted for dumping
    final released = math.min(_frontSoilVolume, requested);
    _frontSoilVolume -= released;
    return released;
  }

  /// Loads soil into rear excavator bucket.
  double loadRearSoil(double volume) {
    final space = maxRearSoilCapacity - _rearSoilVolume;
    final accepted = math.min(space, volume);
    _rearSoilVolume += accepted;
    return accepted;
  }

  /// Unloads soil from rear excavator bucket.
  double unloadRearSoil(double requested) {
    if (_rearBucketAngleRad < 0.20) return 0.0; // Must be uncurled for dumping
    final released = math.min(_rearSoilVolume, requested);
    _rearSoilVolume -= released;
    return released;
  }

  /// Restores kinematic states for persistence.
  void restoreKinematicState({
    double frontArmRad = 0.0,
    double frontBucketRad = 0.0,
    double rearBoomRad = 0.0,
    double rearDipperRad = 0.50,
    double rearBucketRad = 0.0,
    double stabilizerRatio = 0.0,
  }) {
    _frontArmAngleRad = frontArmRad.clamp(0.0, 0.70);
    _frontBucketAngleRad = frontBucketRad.clamp(-0.40, 0.50);
    _rearBoomAngleRad = rearBoomRad.clamp(-0.50, 0.60);
    _rearDipperAngleRad = rearDipperRad.clamp(0.20, 1.20);
    _rearBucketAngleRad = rearBucketRad.clamp(-0.60, 0.70);
    _stabilizerDeployRatio = stabilizerRatio.clamp(0.0, 1.0);
  }

  /// Restores front and rear bucket soil volumes safely from persistence.
  void restoreSoilVolumes({double front = 0.0, double rear = 0.0}) {
    _frontSoilVolume = front.clamp(0.0, maxFrontSoilCapacity);
    _rearSoilVolume = rear.clamp(0.0, maxRearSoilCapacity);
  }

  /// Clears carried soil, stops motion, releases inputs, and restores default pose.
  void resetForWorldReset() {
    input.releaseAll();
    _linearVelocity = 0.0;
    _frontSoilVolume = 0.0;
    _rearSoilVolume = 0.0;
    restoreKinematicState();
  }

  @override
  void update(double dt) {
    super.update(dt);

    // 1. Stabilizer Deployment Physics
    if (input.deployStabilizers) {
      _stabilizerDeployRatio = math.min(1.0, _stabilizerDeployRatio + 1.2 * dt);
    } else if (input.retractStabilizers) {
      _stabilizerDeployRatio = math.max(0.0, _stabilizerDeployRatio - 1.2 * dt);
    }

    // 2. Locomotion Physics (Drive locomotion is locked when stabilizers are deployed > 50%)
    if (_stabilizerDeployRatio > 0.5) {
      _linearVelocity = 0.0;
    } else {
      double targetVel = 0.0;
      if (input.moveForward && !input.brake) {
        targetVel = maxSpeed;
      } else if (input.moveReverse && !input.brake) {
        targetVel = -maxSpeed;
      }

      if (input.brake) {
        targetVel = 0.0;
        if (_linearVelocity > 0) {
          _linearVelocity = math.max(0.0, _linearVelocity - deceleration * dt);
        } else if (_linearVelocity < 0) {
          _linearVelocity = math.min(0.0, _linearVelocity + deceleration * dt);
        }
      } else {
        if (_linearVelocity < targetVel) {
          _linearVelocity = math.min(targetVel, _linearVelocity + acceleration * dt);
        } else if (_linearVelocity > targetVel) {
          _linearVelocity = math.max(targetVel, _linearVelocity - acceleration * dt);
        }
      }

      position.x = (position.x + _linearVelocity * dt).clamp(minWorldX, maxWorldX);
      position.y = groundY;

      if (_linearVelocity.abs() > 0.1) {
        _wheelAngleRad += (_linearVelocity / wheelRadiusPx) * dt;
      }
    }

    // 3. Front Loader System Physics
    if (input.frontArmUp) {
      _frontArmAngleRad = math.min(0.70, _frontArmAngleRad + frontArmSpeedRadPerSec * dt);
    } else if (input.frontArmDown) {
      _frontArmAngleRad = math.max(0.0, _frontArmAngleRad - frontArmSpeedRadPerSec * dt);
    }

    if (input.frontBucketCurl) {
      _frontBucketAngleRad = math.max(-0.40, _frontBucketAngleRad - bucketSpeedRadPerSec * dt);
    } else if (input.frontBucketDump) {
      _frontBucketAngleRad = math.min(0.50, _frontBucketAngleRad + bucketSpeedRadPerSec * dt);
    }

    // 4. Rear Excavator System Physics
    if (input.rearBoomUp) {
      _rearBoomAngleRad = math.min(0.60, _rearBoomAngleRad + rearBoomSpeedRadPerSec * dt);
    } else if (input.rearBoomDown) {
      _rearBoomAngleRad = math.max(-0.50, _rearBoomAngleRad - rearBoomSpeedRadPerSec * dt);
    }

    if (input.rearDipperExtend) {
      _rearDipperAngleRad = math.min(1.20, _rearDipperAngleRad + dipperSpeedRadPerSec * dt);
    } else if (input.rearDipperRetract) {
      _rearDipperAngleRad = math.max(0.20, _rearDipperAngleRad - dipperSpeedRadPerSec * dt);
    }

    if (input.rearBucketCurl) {
      _rearBucketAngleRad = math.max(-0.60, _rearBucketAngleRad - bucketSpeedRadPerSec * dt);
    } else if (input.rearBucketDump) {
      _rearBucketAngleRad = math.min(0.70, _rearBucketAngleRad + bucketSpeedRadPerSec * dt);
    }
  }

  Sprite? _getSprite(String key) {
    if (_componentSprites == null) return null;
    return _componentSprites![key] ?? _componentSprites!['backhoe_$key'];
  }

  void _renderHydraulicPair(
    Canvas canvas,
    Offset basePin,
    Offset headPin,
    Sprite? cylSprite,
    Vector2 cylPivot,
    Vector2 cylSize,
    Sprite? pisSprite,
    Vector2 pisPivot,
    Vector2 pisSize,
    double s,
  ) {
    final dx = headPin.dx - basePin.dx;
    final dy = headPin.dy - basePin.dy;
    final angle = math.atan2(dy, dx);

    if (cylSprite != null) {
      canvas.save();
      canvas.translate(basePin.dx, basePin.dy);
      canvas.rotate(angle);
      cylSprite.render(
        canvas,
        position: Vector2(-cylPivot.x * s, -cylPivot.y * s),
        size: Vector2(cylSize.x * s, cylSize.y * s),
      );
      canvas.restore();
    }

    if (pisSprite != null) {
      canvas.save();
      canvas.translate(headPin.dx, headPin.dy);
      canvas.rotate(angle + math.pi);
      final tailOffsetX = pisSize.x - pisPivot.x;
      pisSprite.render(
        canvas,
        position: Vector2(-tailOffsetX * s, -pisPivot.y * s),
        size: Vector2(pisSize.x * s, pisSize.y * s),
      );
      canvas.restore();
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();

    // Align local origin (0, 0) to bottom-center of vehicle at ground level
    canvas.translate(size.x / 2.0, size.y);

    const s = masterScale;
    const cx = masterCenterX;
    const cy = masterGroundY;

    Offset masterToLocal(double mx, double my) {
      return Offset((mx - cx) * s, (my - cy) * s);
    }

    final chassisSprite = _getSprite(GameAssetRepository.idBackhoeChassis) ?? _getSprite('chassis');

    if (chassisSprite == null) {
      // Fallback procedural rendering
      final paint = Paint()..color = Colors.amber;
      canvas.drawRect(Rect.fromLTWH(-120, -60, 240, 50), paint);
      canvas.restore();
      return;
    }

    // Load Sprites
    final counterweightSprite = _getSprite(GameAssetRepository.idBackhoeCounterweight) ?? _getSprite('counterweight');
    final cabSprite = _getSprite(GameAssetRepository.idBackhoeCab) ?? _getSprite('cab');
    final fMudguardSprite = _getSprite(GameAssetRepository.idBackhoeFrontMudguard) ?? _getSprite('front_mudguard');
    final rMudguardSprite = _getSprite(GameAssetRepository.idBackhoeRearMudguard) ?? _getSprite('rear_mudguard');
    final fArmSprite = _getSprite(GameAssetRepository.idBackhoeFrontArm) ?? _getSprite('front_arm');
    final fBucketSprite = _getSprite(GameAssetRepository.idBackhoeFrontBucket) ?? _getSprite('front_bucket');
    final rBoomSprite = _getSprite(GameAssetRepository.idBackhoeRearBoom) ?? _getSprite('rear_boom');
    final rDipperSprite = _getSprite(GameAssetRepository.idBackhoeRearDipper) ?? _getSprite('rear_dipper');
    final rBucketSprite = _getSprite(GameAssetRepository.idBackhoeRearBucket) ?? _getSprite('rear_bucket');
    final stabLegSprite = _getSprite(GameAssetRepository.idBackhoeStabilizerLeg) ?? _getSprite('stabilizer_leg') ?? _getSprite('stabilizer');
    final headlightsSprite = _getSprite(GameAssetRepository.idBackhoeHeadlights) ?? _getSprite('headlights');
    final rearLightsSprite = _getSprite(GameAssetRepository.idBackhoeRearLights) ?? _getSprite('rear_lights');
    final roofBeaconSprite = _getSprite(GameAssetRepository.idBackhoeRoofBeacon) ?? _getSprite('roof_beacon');
    final exhaustSprite = _getSprite(GameAssetRepository.idBackhoeExhaustPipe) ?? _getSprite('exhaust_pipe');
    final fWheelSprite = _getSprite(GameAssetRepository.idBackhoeFrontWheel) ?? _getSprite('front_wheel');
    final rWheelSprite = _getSprite(GameAssetRepository.idBackhoeRearWheel) ?? _getSprite('rear_wheel');

    final fLiftCylSprite = _getSprite(GameAssetRepository.idBackhoeFrontLiftCylinder) ?? _getSprite('front_lift_cylinder');
    final fLiftPisSprite = _getSprite(GameAssetRepository.idBackhoeFrontLiftPiston) ?? _getSprite('front_lift_piston');
    final fBucketCylSprite = _getSprite(GameAssetRepository.idBackhoeFrontBucketCylinder) ?? _getSprite('front_bucket_cylinder');
    final fBucketPisSprite = _getSprite(GameAssetRepository.idBackhoeFrontBucketPiston) ?? _getSprite('front_bucket_piston');

    final rBoomCylSprite = _getSprite(GameAssetRepository.idBackhoeRearBoomCylinder) ?? _getSprite('rear_boom_cylinder');
    final rBoomPisSprite = _getSprite(GameAssetRepository.idBackhoeRearBoomPiston) ?? _getSprite('rear_boom_piston');
    final rDipperCylSprite = _getSprite(GameAssetRepository.idBackhoeRearDipperCylinder) ?? _getSprite('rear_dipper_cylinder');
    final rDipperPisSprite = _getSprite(GameAssetRepository.idBackhoeRearDipperPiston) ?? _getSprite('rear_dipper_piston');
    final rBucketCylSprite = _getSprite(GameAssetRepository.idBackhoeRearBucketCylinder) ?? _getSprite('rear_bucket_cylinder');
    final rBucketPisSprite = _getSprite(GameAssetRepository.idBackhoeRearBucketPiston) ?? _getSprite('rear_bucket_piston');

    final stabCylSprite = _getSprite(GameAssetRepository.idBackhoeStabilizerCylinder) ?? _getSprite('stabilizer_cylinder');
    final stabPisSprite = _getSprite(GameAssetRepository.idBackhoeStabilizerPiston) ?? _getSprite('stabilizer_piston');

    // 1. Stabilizer Assembly
    final stabMountOffset = masterToLocal(752.0, 770.0);
    final stabDeployY = _stabilizerDeployRatio * 60.0 * s;
    final stabLegOffset = Offset(stabMountOffset.dx, stabMountOffset.dy + stabDeployY);

    if (stabLegSprite != null) {
      canvas.save();
      canvas.translate(stabLegOffset.dx, stabLegOffset.dy);
      // Pivot inside leg sprite is (66, -82)
      stabLegSprite.render(
        canvas,
        position: Vector2(-66.0 * s, 82.0 * s),
        size: Vector2(132.0 * s, 198.0 * s),
      );
      canvas.restore();
    }

    final stabCylBaseOffset = masterToLocal(752.0, 778.0);
    final stabCylHeadOffset = Offset(stabMountOffset.dx, stabMountOffset.dy + stabDeployY + (144.0 - (-82.0)) * s);
    _renderHydraulicPair(
      canvas,
      stabCylBaseOffset,
      stabCylHeadOffset,
      stabCylSprite, Vector2(24.0, 29.0), Vector2(202.0, 58.0),
      stabPisSprite, Vector2(215.0, 24.0), Vector2(239.0, 48.0),
      s,
    );

    // 2. Rear Mudguard
    if (rMudguardSprite != null) {
      canvas.save();
      final rAxleOffset = masterToLocal(980.0, 909.5);
      canvas.translate(rAxleOffset.dx, rAxleOffset.dy);
      rMudguardSprite.render(
        canvas,
        position: Vector2(-250.0 * s, -231.5 * s),
        size: Vector2(488.0 * s, 294.0 * s),
      );
      canvas.restore();
    }

    // 3. Rear Wheel
    if (rWheelSprite != null) {
      canvas.save();
      final rAxleOffset = masterToLocal(980.0, 909.5);
      canvas.translate(rAxleOffset.dx, rAxleOffset.dy);
      canvas.rotate(_wheelAngleRad);
      rWheelSprite.render(
        canvas,
        position: Vector2(-189.0 * s, -188.5 * s),
        size: Vector2(378.0 * s, 377.0 * s),
      );
      canvas.restore();
    }

    // 4. Counterweight
    if (counterweightSprite != null) {
      canvas.save();
      final cwMountOffset = masterToLocal(712.0, 840.0);
      canvas.translate(cwMountOffset.dx, cwMountOffset.dy);
      counterweightSprite.render(
        canvas,
        position: Vector2(-76.0 * s, -24.0 * s),
        size: Vector2(116.0 * s, 138.0 * s),
      );
      canvas.restore();
    }

    // 5. Rear Excavator Assembly Kinematics & Rendering
    final boomBaseOffset = masterToLocal(654.0, 878.0);
    final thetaBoom = rearBoomBaseOffsetRad - _rearBoomAngleRad;
    final cosB = math.cos(thetaBoom);
    final sinB = math.sin(thetaBoom);

    final boomCylHeadOffset = Offset(
      boomBaseOffset.dx + (-134.0 * s) * cosB - (-290.0 * s) * sinB,
      boomBaseOffset.dy + (-134.0 * s) * sinB + (-290.0 * s) * cosB,
    );
    final rBoomCylBaseOffset = masterToLocal(696.0, 766.0);
    _renderHydraulicPair(
      canvas,
      rBoomCylBaseOffset,
      boomCylHeadOffset,
      rBoomCylSprite, Vector2(26.0, 32.0), Vector2(221.0, 64.0),
      rBoomPisSprite, Vector2(235.0, 25.0), Vector2(260.0, 50.0),
      s,
    );

    final dipperJointOffset = Offset(
      boomBaseOffset.dx + (-206.0 * s) * cosB - (-444.0 * s) * sinB,
      boomBaseOffset.dy + (-206.0 * s) * sinB + (-444.0 * s) * cosB,
    );

    final thetaDipper = thetaBoom + (_rearDipperAngleRad - 0.50);
    final cosD = math.cos(thetaDipper);
    final sinD = math.sin(thetaDipper);

    final dipperCylHeadOffset = Offset(
      dipperJointOffset.dx + (16.0 * s) * cosD - (-86.0 * s) * sinD,
      dipperJointOffset.dy + (16.0 * s) * sinD + (-86.0 * s) * cosD,
    );
    final rDipperCylBaseOffset = Offset(
      boomBaseOffset.dx + (-82.0 * s) * cosB - (-290.0 * s) * sinB,
      boomBaseOffset.dy + (-82.0 * s) * sinB + (-290.0 * s) * cosB,
    );
    _renderHydraulicPair(
      canvas,
      rDipperCylBaseOffset,
      dipperCylHeadOffset,
      rDipperCylSprite, Vector2(25.0, 31.0), Vector2(220.0, 63.0),
      rDipperPisSprite, Vector2(225.0, 25.0), Vector2(250.0, 50.0),
      s,
    );

    final bucketJointOffset = Offset(
      dipperJointOffset.dx + (-134.0 * s) * cosD - (350.0 * s) * sinD,
      dipperJointOffset.dy + (-134.0 * s) * sinD + (350.0 * s) * cosD,
    );

    final thetaBucket = thetaDipper + _rearBucketAngleRad;
    final cosK = math.cos(thetaBucket);
    final sinK = math.sin(thetaBucket);

    final bucketCylHeadOffset = Offset(
      bucketJointOffset.dx + (48.0 * s) * cosK - (-64.0 * s) * sinK,
      bucketJointOffset.dy + (48.0 * s) * sinK + (-64.0 * s) * cosK,
    );
    final rBucketCylBaseOffset = Offset(
      dipperJointOffset.dx + (-64.0 * s) * cosD - (54.0 * s) * sinD,
      dipperJointOffset.dy + (-64.0 * s) * sinD + (54.0 * s) * cosD,
    );
    _renderHydraulicPair(
      canvas,
      rBucketCylBaseOffset,
      bucketCylHeadOffset,
      rBucketCylSprite, Vector2(24.0, 30.0), Vector2(209.0, 60.0),
      rBucketPisSprite, Vector2(225.0, 24.0), Vector2(249.0, 48.0),
      s,
    );

    // Render Rear Boom Sprite
    if (rBoomSprite != null) {
      canvas.save();
      canvas.translate(boomBaseOffset.dx, boomBaseOffset.dy);
      canvas.rotate(thetaBoom);
      rBoomSprite.render(
        canvas,
        position: Vector2(-245.0 * s, -484.0 * s),
        size: Vector2(292.0 * s, 531.0 * s),
      );
      canvas.restore();
    }

    // Render Rear Dipper Sprite
    if (rDipperSprite != null) {
      canvas.save();
      canvas.translate(dipperJointOffset.dx, dipperJointOffset.dy);
      canvas.rotate(thetaDipper);
      rDipperSprite.render(
        canvas,
        position: Vector2(-171.0 * s, -122.0 * s),
        size: Vector2(226.0 * s, 513.0 * s),
      );
      canvas.restore();
    }

    // Render Rear Bucket Sprite & Soil Fill
    if (rBucketSprite != null) {
      canvas.save();
      canvas.translate(bucketJointOffset.dx, bucketJointOffset.dy);
      canvas.rotate(thetaBucket);
      rBucketSprite.render(
        canvas,
        position: Vector2(-112.0 * s, -106.0 * s),
        size: Vector2(282.0 * s, 290.0 * s),
      );

      if (_rearSoilVolume > 0) {
        final fillPaint = Paint()..color = const Color(0xFF78909C);
        final fillH = 40.0 * s * rearFillRatio;
        canvas.drawRect(Rect.fromLTWH(20.0 * s, 10.0 * s, 90.0 * s, fillH), fillPaint);
      }
      canvas.restore();
    }

    // 6. Main Chassis Frame
    canvas.save();
    final chassisOffset = masterToLocal(980.0, 909.5);
    canvas.translate(chassisOffset.dx, chassisOffset.dy);
    chassisSprite.render(
      canvas,
      position: Vector2(-385.0 * s, -279.5 * s),
      size: Vector2(1287.0 * s, 380.0 * s),
    );
    canvas.restore();

    // 7. Driver Cabin
    if (cabSprite != null) {
      canvas.save();
      final cabMountOffset = masterToLocal(1108.0, 756.0);
      canvas.translate(cabMountOffset.dx, cabMountOffset.dy);
      cabSprite.render(
        canvas,
        position: Vector2(-240.0 * s, -389.0 * s),
        size: Vector2(509.0 * s, 426.0 * s),
      );
      canvas.restore();
    }

    // 8. Rear Lights & Roof Beacon
    if (rearLightsSprite != null) {
      canvas.save();
      final rLightsOffset = masterToLocal(888.0, 718.0);
      canvas.translate(rLightsOffset.dx, rLightsOffset.dy);
      rearLightsSprite.render(
        canvas,
        position: Vector2(-32.0 * s, -50.0 * s),
        size: Vector2(64.0 * s, 102.0 * s),
      );
      canvas.restore();
    }

    if (roofBeaconSprite != null) {
      canvas.save();
      final beaconOffset = masterToLocal(1268.0, 362.0);
      canvas.translate(beaconOffset.dx, beaconOffset.dy);
      roofBeaconSprite.render(
        canvas,
        position: Vector2(-42.0 * s, -41.0 * s),
        size: Vector2(84.0 * s, 93.0 * s),
      );
      canvas.restore();
    }

    // 9. Front Mudguard
    if (fMudguardSprite != null) {
      canvas.save();
      final fAxleOffset = masterToLocal(1640.0, 955.5);
      canvas.translate(fAxleOffset.dx, fAxleOffset.dy);
      fMudguardSprite.render(
        canvas,
        position: Vector2(-188.0 * s, -182.5 * s),
        size: Vector2(362.0 * s, 225.0 * s),
      );
      canvas.restore();
    }

    // 10. Front Wheel
    if (fWheelSprite != null) {
      canvas.save();
      final fAxleOffset = masterToLocal(1640.0, 955.5);
      canvas.translate(fAxleOffset.dx, fAxleOffset.dy);
      canvas.rotate(_wheelAngleRad);
      fWheelSprite.render(
        canvas,
        position: Vector2(-142.5 * s, -142.5 * s),
        size: Vector2(285.0 * s, 285.0 * s),
      );
      canvas.restore();
    }

    // 11. Exhaust Pipe & Headlights
    if (exhaustSprite != null) {
      canvas.save();
      final exhaustOffset = masterToLocal(1515.0, 678.0);
      canvas.translate(exhaustOffset.dx, exhaustOffset.dy);
      exhaustSprite.render(
        canvas,
        position: Vector2(-61.0 * s, -242.0 * s),
        size: Vector2(98.0 * s, 268.0 * s),
      );
      canvas.restore();
    }

    if (headlightsSprite != null) {
      canvas.save();
      final lightsOffset = masterToLocal(1828.0, 742.0);
      canvas.translate(lightsOffset.dx, lightsOffset.dy);
      headlightsSprite.render(
        canvas,
        position: Vector2(-34.0 * s, -38.0 * s),
        size: Vector2(74.0 * s, 82.0 * s),
      );
      canvas.restore();
    }

    // 12. Front Loader Assembly Kinematics & Rendering
    final armPivotOffset = masterToLocal(1412.0, 682.0);
    final thetaArm = -_frontArmAngleRad;
    final cosArm = math.cos(thetaArm);
    final sinArm = math.sin(thetaArm);

    final fLiftCylBaseOffset = masterToLocal(1436.0, 886.0);
    final fLiftCylHeadOffset = Offset(
      armPivotOffset.dx + (320.0 * s) * cosArm - (128.0 * s) * sinArm,
      armPivotOffset.dy + (320.0 * s) * sinArm + (128.0 * s) * cosArm,
    );
    _renderHydraulicPair(
      canvas,
      fLiftCylBaseOffset,
      fLiftCylHeadOffset,
      fLiftCylSprite, Vector2(26.0, 32.0), Vector2(261.0, 64.0),
      fLiftPisSprite, Vector2(260.0, 25.0), Vector2(285.0, 50.0),
      s,
    );

    final fBucketJointOffset = Offset(
      armPivotOffset.dx + (556.0 * s) * cosArm - (300.0 * s) * sinArm,
      armPivotOffset.dy + (556.0 * s) * sinArm + (300.0 * s) * cosArm,
    );

    final thetaFrontBucket = thetaArm + _frontBucketAngleRad;
    final cosFB = math.cos(thetaFrontBucket);
    final sinFB = math.sin(thetaFrontBucket);

    final fBucketCylBaseOffset = Offset(
      armPivotOffset.dx + (176.0 * s) * cosArm - (30.0 * s) * sinArm,
      armPivotOffset.dy + (176.0 * s) * sinArm + (30.0 * s) * cosArm,
    );
    final fBucketCylHeadOffset = Offset(
      fBucketJointOffset.dx + (-16.0 * s) * cosFB - (-110.0 * s) * sinFB,
      fBucketJointOffset.dy + (-16.0 * s) * sinFB + (-110.0 * s) * cosFB,
    );
    _renderHydraulicPair(
      canvas,
      fBucketCylBaseOffset,
      fBucketCylHeadOffset,
      fBucketCylSprite, Vector2(25.0, 30.0), Vector2(295.0, 60.0),
      fBucketPisSprite, Vector2(275.0, 24.0), Vector2(299.0, 48.0),
      s,
    );

    // Render Front Loader Arm
    if (fArmSprite != null) {
      canvas.save();
      canvas.translate(armPivotOffset.dx, armPivotOffset.dy);
      canvas.rotate(thetaArm);
      fArmSprite.render(
        canvas,
        position: Vector2(-42.0 * s, -47.0 * s),
        size: Vector2(642.0 * s, 390.0 * s),
      );
      canvas.restore();
    }

    // Render Front Loader Bucket & Soil Fill
    if (fBucketSprite != null) {
      canvas.save();
      canvas.translate(fBucketJointOffset.dx, fBucketJointOffset.dy);
      canvas.rotate(thetaFrontBucket);
      fBucketSprite.render(
        canvas,
        position: Vector2(-56.0 * s, -158.0 * s),
        size: Vector2(404.0 * s, 246.0 * s),
      );

      if (_frontSoilVolume > 0) {
        final fillPaint = Paint()..color = const Color(0xFF8D6E63);
        final fillH = 50.0 * s * frontFillRatio;
        canvas.drawRect(Rect.fromLTWH(40.0 * s, 80.0 * s - fillH, 140.0 * s, fillH), fillPaint);
      }
      canvas.restore();
    }

    // 13. Debug Overlay
    if (showDebugOverlay) {
      final textPainter = TextPainter(
        text: TextSpan(
          text: 'BACKHOE LOADER | Mode: ${input.activeMode.name.toUpperCase()}\n'
              'Front Arm: ${(_frontArmAngleRad * 180 / math.pi).toStringAsFixed(1)}° | Front Bucket: ${(_frontBucketAngleRad * 180 / math.pi).toStringAsFixed(1)}° | Soil: ${_frontSoilVolume.toStringAsFixed(0)} vol\n'
              'Rear Boom: ${(_rearBoomAngleRad * 180 / math.pi).toStringAsFixed(1)}° | Dipper: ${(_rearDipperAngleRad * 180 / math.pi).toStringAsFixed(1)}° | Rear Bucket: ${(_rearBucketAngleRad * 180 / math.pi).toStringAsFixed(1)}° | Soil: ${_rearSoilVolume.toStringAsFixed(0)} vol\n'
              'Stabilizers: ${isStabilizerDeployed ? "DEPLOYED (DRIVE LOCKED)" : "RAISED"}',
          style: const TextStyle(
            color: Colors.yellowAccent,
            fontSize: 10,
            fontFamily: 'monospace',
            backgroundColor: Colors.black87,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, const Offset(-150, -180));
    }

    canvas.restore();
  }
}
