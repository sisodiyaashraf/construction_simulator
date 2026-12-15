import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../vehicle_scale_config.dart';
import 'backhoe_loader_operator_input.dart';

/// Modular Backhoe Loader vehicle component featuring dual independent working equipment systems:
/// Front Loader (arms & bucket) and Rear Excavator (boom, dipper & bucket), hydraulic stabilizers,
/// wheel kinetics, and 100% soil volume conservation.
class BackhoeLoaderComponent extends PositionComponent {
  BackhoeLoaderComponent({
    Vector2? position,
    super.priority = 4,
    this.componentSprites,
    this.maxSpeed = 140.0,
    this.acceleration = 180.0,
    this.deceleration = 260.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.showDebugOverlay = false,
  })  : _linearVelocity = 0.0,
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

  final Map<String, Sprite>? componentSprites;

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

  /// Computes exact world coordinates of the rear excavator bucket cutting edge
  /// matching the rendered boom -> dipper -> bucket transform hierarchy.
  Vector2 computeRearBucketTipWorld() {
    const cfg = VehicleScaleConfig.backhoeLoader;
    final s = cfg.renderScale;
    final rWheelRadius = cfg.rearWheelRadiusPx;
    final boomBaseX = position.x - 108.0 * s;
    final boomBaseY = position.y - rWheelRadius - 10.0 * s;

    final dipperJointX = boomBaseX - 120.0 * s * math.cos(-_rearBoomAngleRad);
    final dipperJointY = boomBaseY - 120.0 * s * math.sin(-_rearBoomAngleRad);

    final dipperWorldAngle = -(_rearBoomAngleRad + _rearDipperAngleRad);
    final bucketJointX = dipperJointX - 95.0 * s * math.cos(dipperWorldAngle);
    final bucketJointY = dipperJointY - 95.0 * s * math.sin(dipperWorldAngle);

    final bucketWorldAngle = dipperWorldAngle + _rearBucketAngleRad;
    final tipLocalX = -11.0 * (s / 0.55);
    final tipLocalY = 16.5 * (s / 0.55);
    final cosB = math.cos(bucketWorldAngle);
    final sinB = math.sin(bucketWorldAngle);
    return Vector2(
      bucketJointX + tipLocalX * cosB - tipLocalY * sinB,
      bucketJointY + tipLocalX * sinB + tipLocalY * cosB,
    );
  }

  Rect computeRearBucketCollisionBoundsWorld() {
    final tip = computeRearBucketTipWorld();
    return Rect.fromCenter(center: Offset(tip.x, tip.y), width: 32.0, height: 32.0);
  }

  /// Computes exact world coordinates of the front loader bucket cutting lip.
  Vector2 computeFrontBucketTipWorld() {
    const cfg = VehicleScaleConfig.backhoeLoader;
    final s = cfg.renderScale;
    final armPivotX = position.x + 28.0 * s;
    final armPivotY = position.y - 76.0 * s;

    // Loader arm drops +42*s from tower pivot at rest (~0.353 rad)
    final armAngle = -_frontArmAngleRad + 0.353;
    final bucketJointX = armPivotX + 121.5 * s * math.cos(armAngle);
    final bucketJointY = armPivotY + 121.5 * s * math.sin(armAngle);

    final bucketAngle = -_frontArmAngleRad + _frontBucketAngleRad;
    final tipLocalX = 48.0 * s;
    final tipLocalY = 30.0 * s;
    final cosB = math.cos(bucketAngle);
    final sinB = math.sin(bucketAngle);
    return Vector2(
      bucketJointX + tipLocalX * cosB - tipLocalY * sinB,
      bucketJointY + tipLocalX * sinB + tipLocalY * cosB,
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

  @override
  void render(Canvas canvas) {
    canvas.save();

    // Align canvas origin (0, 0) to bottom-center of vehicle at ground level (y = 0)
    canvas.translate(size.x / 2.0, size.y);

    const cfg = VehicleScaleConfig.backhoeLoader;
    final scale = cfg.renderScale; // 0.86 world-calibrated industrial backhoe scale

    final chassisSprite = componentSprites?['backhoe_chassis'];
    final cabSprite = componentSprites?['backhoe_cab'];
    final fArmSprite = componentSprites?['backhoe_front_arm'];
    final fBucketSprite = componentSprites?['backhoe_front_bucket'];
    final rBoomSprite = componentSprites?['backhoe_rear_boom'];
    final rDipperSprite = componentSprites?['backhoe_rear_dipper'];
    final rBucketSprite = componentSprites?['backhoe_rear_bucket'];
    final fWheelSprite = componentSprites?['backhoe_front_wheel'];
    final rWheelSprite = componentSprites?['backhoe_rear_wheel'];
    final stabSprite = componentSprites?['backhoe_stabilizer'];

    if (chassisSprite != null) {
      final rDiameter = cfg.rearWheelDiameterPx;
      final rRad = cfg.rearWheelRadiusPx; // Bottom of rear wheel at y = 0.0
      final fDiameter = cfg.frontWheelDiameterPx;
      final fRad = cfg.frontWheelRadiusPx; // Bottom of front wheel at y = 0.0

      void renderWheel(Sprite s, double offsetX, double wheelCenterY, double diameter) {
        final radius = diameter * 0.5;
        canvas.save();
        canvas.translate(offsetX, wheelCenterY);
        canvas.rotate(_wheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-radius, -radius),
          size: Vector2(diameter, diameter),
        );
        canvas.restore();
      }

      // 1. Dark Steel Main Tractor Frame Rail connecting Rear Mount, Cab & Front Axle
      final framePaint = Paint()..color = const Color(0xFF2B313B);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-122 * scale, -56 * scale, 240 * scale, 26 * scale),
          const Radius.circular(5.0),
        ),
        framePaint,
      );

      // 2. Rear Hydraulic Stabilizer Legs (connected at rear frame -112*scale)
      if (stabSprite != null) {
        canvas.save();
        final deployY = _stabilizerDeployRatio * 24.0 * scale;
        canvas.translate(-112 * scale, -56 * scale + deployY);
        stabSprite.render(
          canvas,
          position: Vector2(-18 * scale, -18 * scale),
          size: Vector2(36 * scale, 65 * scale),
        );
        canvas.restore();
      }

      // 3. Yellow Engine Hood / Cowling (`engine_system_1_cutout_05`, 512x384 -> 4:3)
      chassisSprite.render(
        canvas,
        position: Vector2(20 * scale, -106 * scale),
        size: Vector2(94 * scale, 70 * scale),
      );

      // 4. Enclosed Operator Cabin (`operator_cabin_..._cutout_01`, 510x512 -> 1:1)
      if (cabSprite != null) {
        cabSprite.render(
          canvas,
          position: Vector2(-84 * scale, -150 * scale),
          size: Vector2(114 * scale, 114 * scale),
        );
      }

      // 5. Front & Rear Wheels grounded at y = 0.0 (135.9 px wheelbase, +70.5 px clear gap)
      if (rWheelSprite != null || fWheelSprite != null) {
        renderWheel(rWheelSprite ?? fWheelSprite!, cfg.axleOffsetsX[0], -rRad, rDiameter);
        renderWheel(fWheelSprite ?? rWheelSprite!, cfg.axleOffsetsX[1], -fRad, fDiameter);
      }

      // 6. Front Loader Arm (512x326) & Front Bucket (512x365) Assembly
      canvas.save();
      canvas.translate(28 * scale, -76 * scale); // Loader tower pivot
      canvas.rotate(-_frontArmAngleRad);

      if (fArmSprite != null) {
        fArmSprite.render(
          canvas,
          position: Vector2(-10 * scale, -14 * scale),
          size: Vector2(138 * scale, 88 * scale),
        );
      }

      // Front Bucket pinned at arm tip (+114*scale, +42*scale)
      canvas.save();
      canvas.translate(114 * scale, 42 * scale);
      canvas.rotate(_frontBucketAngleRad);
      if (fBucketSprite != null) {
        fBucketSprite.render(
          canvas,
          position: Vector2(-12 * scale, -26 * scale),
          size: Vector2(72 * scale, 51 * scale),
        );
      }

      if (_frontSoilVolume > 0) {
        final fillPaint = Paint()..color = const Color(0xFF8D6E63);
        final fillH = 22.0 * scale * frontFillRatio;
        canvas.drawRect(Rect.fromLTWH(2 * scale, -6 * scale - fillH, 36 * scale, fillH), fillPaint);
      }

      canvas.restore(); // Restore Front Bucket
      canvas.restore(); // Restore Front Loader Arm

      // 7. Rear Excavator Boom (512x353), Dipper (298x512) & Bucket (372x411)
      canvas.save();
      canvas.translate(-108 * scale, -46 * scale); // Rear kingpost pivot on frame
      canvas.rotate(_rearBoomAngleRad); // +angle swings left-extending boom up

      final boomW = 132.0 * scale;
      final boomH = 91.0 * scale;
      // In original 512x353 PNG, wide kingpost base is bottom-left and narrow
      // dipper tip is top-right; flip X around kingpost so boom extends LEFT.
      const boomLocalLeft = -14.0;
      const boomLocalTop = -76.0;
      if (rBoomSprite != null) {
        final bLeft = boomLocalLeft * scale;
        final bTop = boomLocalTop * scale;
        // Clip stray right-bottom tip artifact (x > 452/512, y > 180/353) in sprite space
        final boomClip = Path()
          ..addRect(Rect.fromLTWH(bLeft, bTop, boomW, boomH * (180.0 / 353.0)))
          ..addRect(
            Rect.fromLTWH(
              bLeft,
              bTop + boomH * (180.0 / 353.0),
              boomW * (452.0 / 512.0),
              boomH * (173.0 / 353.0) + 1.0,
            ),
          );
        canvas.save();
        canvas.scale(-1.0, 1.0);
        canvas.clipPath(boomClip);
        rBoomSprite.render(
          canvas,
          position: Vector2(bLeft, bTop),
          size: Vector2(boomW, boomH),
        );
        canvas.restore();
      }

      // Rear Dipper Arm pivoted at flipped boom outer tip (-109*scale, -68*scale)
      canvas.save();
      canvas.translate(-109 * scale, -68 * scale);
      canvas.rotate(-(_rearDipperAngleRad - 0.65));

      final dipW = 74.0 * scale;
      final dipH = 128.0 * scale;
      // Dipper top pivot inside sprite is ~(240/298*dipW, 35/512*dipH)
      final dipLeft = -dipW * (240.0 / 298.0);
      final dipTop = -dipH * (35.0 / 512.0);
      if (rDipperSprite != null) {
        // Clip stray top-left ear (x < 95/298, y < 180/512) and bottom-right teeth (x > 215/298, y > 380/512)
        final dipClip = Path()
          ..addRect(
            Rect.fromLTWH(
              dipLeft + dipW * (95.0 / 298.0),
              dipTop,
              dipW * (203.0 / 298.0),
              dipH * (180.0 / 512.0),
            ),
          )
          ..addRect(
            Rect.fromLTWH(
              dipLeft,
              dipTop + dipH * (180.0 / 512.0),
              dipW,
              dipH * (200.0 / 512.0),
            ),
          )
          ..addRect(
            Rect.fromLTWH(
              dipLeft,
              dipTop + dipH * (380.0 / 512.0),
              dipW * (215.0 / 298.0),
              dipH * (132.0 / 512.0) + 1.0,
            ),
          );
        canvas.save();
        canvas.clipPath(dipClip);
        rDipperSprite.render(
          canvas,
          position: Vector2(dipLeft, dipTop),
          size: Vector2(dipW, dipH),
        );
        canvas.restore();
      }

      // Rear Bucket pivoted at dipper tip (~(115/298*dipW, 470/512*dipH) -> local offset)
      canvas.save();
      canvas.translate(dipLeft + dipW * (115.0 / 298.0), dipTop + dipH * (470.0 / 512.0));
      canvas.rotate(_rearBucketAngleRad);

      if (rBucketSprite != null) {
        rBucketSprite.render(
          canvas,
          position: Vector2(-36 * scale, -14 * scale),
          size: Vector2(48 * scale, 53 * scale),
        );
      }

      if (_rearSoilVolume > 0) {
        final fillPaint = Paint()..color = const Color(0xFF78909C);
        final fillH = 20.0 * scale * rearFillRatio;
        canvas.drawRect(Rect.fromLTWH(-28 * scale, -2 * scale, 26 * scale, fillH), fillPaint);
      }

      canvas.restore(); // Restore Rear Bucket
      canvas.restore(); // Restore Dipper
      canvas.restore(); // Restore Rear Boom
    } else {
      // Procedural Fallback
      final paint = Paint()..color = Colors.amber;
      canvas.drawRect(Rect.fromLTWH(-120, -60, 240, 50), paint);
    }

    // 7. Debug Overlay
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
      textPainter.paint(canvas, Offset(-150, -180));
    }

    canvas.restore();
  }
}
