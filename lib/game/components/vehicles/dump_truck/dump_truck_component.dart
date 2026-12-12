import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';

/// Modular Dump Truck vehicle component supporting forward/reverse driving,
/// wheel rotation kinetics, cargo bed tipping, hydraulic cylinder expansion,
/// soil cargo volume accounting, and material delivery transactions.
class DumpTruckComponent extends PositionComponent {
  DumpTruckComponent({
    Vector2? position,
    super.priority = 4,
    this.componentSprites,
    this.maxSpeed = 160.0,
    this.acceleration = 220.0,
    this.deceleration = 300.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.maxCargoCapacity = 10000.0,
    this.showDebugOverlay = false,
  })  : _cargoVolume = 0.0,
        _bedAngleRad = 0.0,
        _linearVelocity = 0.0,
        _wheelAngleRad = 0.0,
        super(
          position: position ?? Vector2(600.0, GameConstants.groundSurfaceY),
          size: Vector2(360.0, 160.0),
          anchor: Anchor.bottomCenter,
        );

  /// Preloaded vehicle component sprites.
  final Map<String, Sprite>? componentSprites;

  final double maxSpeed;
  final double acceleration;
  final double deceleration;
  final double minWorldX;
  final double maxWorldX;
  final double groundY;
  final double maxCargoCapacity;
  bool showDebugOverlay;

  // Runtime State
  double _linearVelocity;
  double _wheelAngleRad;
  double _bedAngleRad; // 0.0 (horizontal) to 0.75 rad (~43 degrees raised)
  double _cargoVolume;
  String _cargoMaterialType = 'soil';

  // Input States
  bool isDrivingForward = false;
  bool isDrivingReverse = false;
  bool isBraking = false;
  bool isRaisingBed = false;
  bool isLoweringBed = false;

  static const double wheelRadiusPx = 22.0;
  static const double maxBedAngleRad = 0.75;
  static const double bedRaiseSpeedRadPerSec = 0.55;

  double get linearVelocity => _linearVelocity;
  double get wheelAngleRad => _wheelAngleRad;
  double get bedAngleRad => _bedAngleRad;
  double get bedAngleDegrees => (_bedAngleRad * 180.0 / math.pi);
  double get cargoVolume => _cargoVolume;
  double get cargoFillRatio => (_cargoVolume / maxCargoCapacity).clamp(0.0, 1.0);
  String get cargoMaterialType => _cargoMaterialType;

  bool get isBedFullyRaised => _bedAngleRad >= maxBedAngleRad - 1e-3;
  bool get isBedFullyLowered => _bedAngleRad <= 1e-3;
  bool get isReadyToUnload => _bedAngleRad > 0.35 && _cargoVolume > 0.0;

  /// Loads cargo into truck bed up to max capacity.
  double loadCargo(double amount, {String materialType = 'soil'}) {
    if (amount <= 0) return 0.0;
    _cargoMaterialType = materialType;
    final spaceLeft = maxCargoCapacity - _cargoVolume;
    final accepted = math.min(spaceLeft, amount);
    _cargoVolume += accepted;
    return accepted;
  }

  /// Discharges cargo volume during tipping.
  double unloadCargo(double amount) {
    if (amount <= 0 || _cargoVolume <= 0) return 0.0;
    final discharged = math.min(_cargoVolume, amount);
    _cargoVolume -= discharged;
    return discharged;
  }

  /// Resets cargo inventory.
  void clearCargo() {
    _cargoVolume = 0.0;
  }

  /// Sets bed angle directly (used for persistence restore).
  void setBedAngle(double angleRad) {
    _bedAngleRad = angleRad.clamp(0.0, maxBedAngleRad);
  }

  /// Sets cargo volume directly (used for persistence restore).
  void setCargoState(double volume, {String materialType = 'soil'}) {
    _cargoVolume = volume.clamp(0.0, maxCargoCapacity);
    _cargoMaterialType = materialType;
  }

  /// Releases all held touch inputs.
  void releaseInputs() {
    isDrivingForward = false;
    isDrivingReverse = false;
    isBraking = false;
    isRaisingBed = false;
    isLoweringBed = false;
  }

  @override
  void update(double dt) {
    super.update(dt);

    // 1. Locomotion & Acceleration Physics (Safety lock: vehicle drive is restricted when dump body is raised)
    double targetVel = 0.0;
    if (_bedAngleRad > 0.30) {
      // Unsafe operating state -> lock drive locomotion while body is raised
      targetVel = 0.0;
    } else if (isDrivingForward && !isBraking) {
      targetVel = maxSpeed;
    } else if (isDrivingReverse && !isBraking) {
      targetVel = -maxSpeed;
    }

    if (isBraking || _bedAngleRad > 0.30) {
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

    // Update X position & enforce world bounds
    position.x = (position.x + _linearVelocity * dt).clamp(minWorldX, maxWorldX);
    position.y = groundY;

    // Update wheel rotation angle proportional to linear movement
    if (_linearVelocity.abs() > 0.1) {
      _wheelAngleRad += (_linearVelocity / wheelRadiusPx) * dt;
    }

    // 2. Cargo Bed Tipping Physics
    if (isRaisingBed) {
      _bedAngleRad = math.min(maxBedAngleRad, _bedAngleRad + bedRaiseSpeedRadPerSec * dt);
    } else if (isLoweringBed) {
      _bedAngleRad = math.max(0.0, _bedAngleRad - bedRaiseSpeedRadPerSec * dt);
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();

    final scale = 0.55;
    canvas.translate(0, 0);

    final chassisSprite = componentSprites?['dumptruck_chassis'];
    final cabSprite = componentSprites?['dumptruck_cab'];
    final bedSprite = componentSprites?['dumptruck_bed'];
    final fWheelSprite = componentSprites?['dumptruck_front_wheel'];
    final rWheelSprite = componentSprites?['dumptruck_rear_wheel'];
    final cylSprite = componentSprites?['dumptruck_hydraulic_cylinder'];
    final rodSprite = componentSprites?['dumptruck_piston_rod'];

    if (chassisSprite != null) {
      // 1. Rear & Front Wheels with rotation
      void renderWheel(Sprite s, double offsetX, double offsetY) {
        canvas.save();
        canvas.translate(offsetX, offsetY);
        canvas.rotate(_wheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-25 * scale, -25 * scale),
          size: Vector2(50 * scale, 50 * scale),
        );
        canvas.restore();
      }

      renderWheel(rWheelSprite ?? fWheelSprite!, -110 * scale, -15 * scale);
      renderWheel(rWheelSprite ?? fWheelSprite!, -50 * scale, -15 * scale);
      renderWheel(fWheelSprite!, 110 * scale, -15 * scale);

      // 2. Chassis
      chassisSprite.render(
        canvas,
        position: Vector2(-170 * scale, -55 * scale),
        size: Vector2(340 * scale, 85 * scale),
      );

      // 3. Cabin
      if (cabSprite != null) {
        cabSprite.render(
          canvas,
          position: Vector2(50 * scale, -130 * scale),
          size: Vector2(110 * scale, 120 * scale),
        );
      }

      // 4. Hydraulic Barrel & Piston Rod
      canvas.save();
      canvas.translate(-20 * scale, -50 * scale);
      canvas.rotate(-_bedAngleRad * 0.4);
      cylSprite?.render(
        canvas,
        position: Vector2(0, -10 * scale),
        size: Vector2(80 * scale, 20 * scale),
      );
      rodSprite?.render(
        canvas,
        position: Vector2((40 + _bedAngleRad * 45) * scale, -6 * scale),
        size: Vector2(70 * scale, 12 * scale),
      );
      canvas.restore();

      // 5. Tilting Cargo Bed & Hinged Tailgate
      if (bedSprite != null) {
        canvas.save();
        // Rear hinge pivot at x = -130*scale, y = -50*scale
        canvas.translate(-130 * scale, -50 * scale);
        canvas.rotate(-_bedAngleRad);

        bedSprite.render(
          canvas,
          position: Vector2(-20 * scale, -110 * scale),
          size: Vector2(220 * scale, 120 * scale),
        );

        // Hinged Tailgate Flap (Opens outward as bed tips)
        final tailgateAngle = math.sin(_bedAngleRad * 1.8) * 0.45;
        canvas.save();
        canvas.translate(-20 * scale, -110 * scale);
        canvas.rotate(-tailgateAngle);
        final tgPaint = Paint()..color = const Color(0xFF3E424A);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(-6 * scale, 0, 10 * scale, 110 * scale),
            const Radius.circular(3),
          ),
          tgPaint,
        );
        canvas.restore();

        // Render carried soil fill inside bed
        if (_cargoVolume > 0) {
          final fillH = 75.0 * scale * cargoFillRatio;
          final soilColor = _cargoMaterialType == 'soil'
              ? const Color(0xFF8D6E63)
              : const Color(0xFF78909C);
          final fillPaint = Paint()..color = soilColor;
          final path = Path()
            ..moveTo(10 * scale, -15 * scale)
            ..lineTo(190 * scale, -15 * scale)
            ..lineTo(180 * scale, -15 * scale - fillH)
            ..lineTo(20 * scale, -15 * scale - fillH)
            ..close();
          canvas.drawPath(path, fillPaint);
        }

        canvas.restore();
      }
    } else {
      // Procedural Scaffolding Fallback
      final paint = Paint()..color = Colors.amber;
      canvas.drawRect(Rect.fromLTWH(-120, -60, 240, 50), paint);

      final wheelPaint = Paint()..color = Colors.black87;
      canvas.drawCircle(Offset(-70, -10), 20, wheelPaint);
      canvas.drawCircle(Offset(70, -10), 20, wheelPaint);
    }

    // 6. Debug Overlay
    if (showDebugOverlay) {
      final textPainter = TextPainter(
        text: TextSpan(
          text: 'DUMP TRUCK | Vel: ${_linearVelocity.toStringAsFixed(1)} px/s\n'
              'Bed: ${bedAngleDegrees.toStringAsFixed(1)}° | Cargo: ${_cargoVolume.toStringAsFixed(0)}/${maxCargoCapacity.toStringAsFixed(0)} vol ($_cargoMaterialType)\n'
              'State: ${isReadyToUnload ? "READY TO UNLOAD" : (isBedFullyRaised ? "BED RAISED" : "DRIVING")}',
          style: const TextStyle(
            color: Colors.limeAccent,
            fontSize: 10,
            fontFamily: 'monospace',
            backgroundColor: Colors.black87,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(-150, -170));
    }

    canvas.restore();
  }
}
