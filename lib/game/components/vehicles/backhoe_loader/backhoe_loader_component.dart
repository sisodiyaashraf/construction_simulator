import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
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
          size: Vector2(360.0, 160.0),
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

  static const double wheelRadiusPx = 24.0;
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

  double get stabilizerDeployRatio => _stabilizerDeployRatio;
  bool get isStabilizerDeployed => _stabilizerDeployRatio > 0.8;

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

    final scale = 0.55;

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
      // 1. Wheels (Rear Large Wheel & Front Wheel)
      void renderWheel(Sprite s, double offsetX, double offsetY, double sizePx) {
        canvas.save();
        canvas.translate(offsetX, offsetY);
        canvas.rotate(_wheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-sizePx * 0.5 * scale, -sizePx * 0.5 * scale),
          size: Vector2(sizePx * scale, sizePx * scale),
        );
        canvas.restore();
      }

      renderWheel(rWheelSprite ?? fWheelSprite!, -60 * scale, -30 * scale, 75.0);
      renderWheel(fWheelSprite!, 100 * scale, -20 * scale, 55.0);

      // 2. Rear Hydraulic Stabilizer Legs
      if (stabSprite != null) {
        canvas.save();
        final deployY = _stabilizerDeployRatio * 25.0 * scale;
        canvas.translate(-120 * scale, -25 * scale + deployY);
        stabSprite.render(
          canvas,
          position: Vector2(-15 * scale, 0),
          size: Vector2(30 * scale, 60 * scale),
        );
        canvas.restore();
      }

      // 3. Chassis Frame
      chassisSprite.render(
        canvas,
        position: Vector2(-150 * scale, -70 * scale),
        size: Vector2(300 * scale, 80 * scale),
      );

      // 4. Operator Cabin
      if (cabSprite != null) {
        cabSprite.render(
          canvas,
          position: Vector2(-30 * scale, -130 * scale),
          size: Vector2(100 * scale, 100 * scale),
        );
      }

      // 5. Front Loader Arm & Front Bucket Assembly
      canvas.save();
      canvas.translate(60 * scale, -45 * scale); // Front arm pivot
      canvas.rotate(-_frontArmAngleRad);

      if (fArmSprite != null) {
        fArmSprite.render(
          canvas,
          position: Vector2(0, -20 * scale),
          size: Vector2(140 * scale, 40 * scale),
        );
      }

      // Front Bucket at arm tip
      canvas.save();
      canvas.translate(130 * scale, 0);
      canvas.rotate(_frontBucketAngleRad);
      if (fBucketSprite != null) {
        fBucketSprite.render(
          canvas,
          position: Vector2(-10 * scale, -25 * scale),
          size: Vector2(70 * scale, 60 * scale),
        );
      }

      // Render Front Bucket Soil Fill
      if (_frontSoilVolume > 0) {
        final fillPaint = Paint()..color = const Color(0xFF8D6E63);
        final fillH = 30.0 * scale * frontFillRatio;
        canvas.drawRect(Rect.fromLTWH(0, -15 * scale, 45 * scale, fillH), fillPaint);
      }

      canvas.restore(); // Restore Front Bucket
      canvas.restore(); // Restore Front Loader Arm

      // 6. Rear Excavator Boom, Dipper & Bucket Assembly
      canvas.save();
      canvas.translate(-130 * scale, -55 * scale); // Rear boom pivot
      canvas.rotate(-_rearBoomAngleRad);

      if (rBoomSprite != null) {
        rBoomSprite.render(
          canvas,
          position: Vector2(-130 * scale, -20 * scale),
          size: Vector2(130 * scale, 45 * scale),
        );
      }

      // Dipper Arm
      canvas.save();
      canvas.translate(-120 * scale, 0);
      canvas.rotate(-_rearDipperAngleRad);

      if (rDipperSprite != null) {
        rDipperSprite.render(
          canvas,
          position: Vector2(-100 * scale, -15 * scale),
          size: Vector2(100 * scale, 35 * scale),
        );
      }

      // Rear Bucket
      canvas.save();
      canvas.translate(-95 * scale, 0);
      canvas.rotate(_rearBucketAngleRad);

      if (rBucketSprite != null) {
        rBucketSprite.render(
          canvas,
          position: Vector2(-20 * scale, -20 * scale),
          size: Vector2(50 * scale, 50 * scale),
        );
      }

      // Render Rear Bucket Soil Fill
      if (_rearSoilVolume > 0) {
        final fillPaint = Paint()..color = const Color(0xFF78909C);
        final fillH = 25.0 * scale * rearFillRatio;
        canvas.drawRect(Rect.fromLTWH(-15 * scale, -10 * scale, 35 * scale, fillH), fillPaint);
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
