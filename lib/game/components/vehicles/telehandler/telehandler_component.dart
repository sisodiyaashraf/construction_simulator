import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../construction_object/physics/construction_object_physical_state.dart';

/// Modular Telehandler vehicle component featuring 4-wheel drive locomotion,
/// telescopic boom pitch lifting, linear boom extension/retraction, fork carriage tilting,
/// hydraulic outrigger stabilization, and high-reach precision pallet pickup/placement.
class TelehandlerComponent extends PositionComponent {
  TelehandlerComponent({
    Vector2? position,
    super.priority = 4,
    this.componentSprites,
    this.maxSpeed = 150.0,
    this.acceleration = 200.0,
    this.deceleration = 280.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.showDebugOverlay = false,
  })  : _linearVelocity = 0.0,
        _wheelAngleRad = 0.0,
        _boomPitchRad = 0.0,
        _boomExtensionRatio = 0.0,
        _forkTiltRad = 0.0,
        _outriggerDeployRatio = 0.0,
        super(
          position: position ?? Vector2(950.0, GameConstants.groundSurfaceY),
          size: Vector2(340.0, 150.0),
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
  bool showDebugOverlay;

  // Kinematic & Physical States
  double _linearVelocity;
  double _wheelAngleRad;
  double _boomPitchRad; // 0.0 (horizontal) to 0.85 rad (~48.7° raised)
  double _boomExtensionRatio; // 0.0 (retracted) to 1.0 (fully extended, +180px stroke)
  double _forkTiltRad; // -0.35 rad (down) to +0.35 rad (up)
  double _outriggerDeployRatio; // 0.0 (raised) to 1.0 (fully deployed down)

  // Held Carried Payload (e.g. Pallet, Rebar, Timber, Pipe)
  ConstructionObjectPhysicalState? carriedPayload;

  // Input Control States
  bool isDrivingForward = false;
  bool isDrivingReverse = false;
  bool isBraking = false;
  bool isRaisingBoom = false;
  bool isLoweringBoom = false;
  bool isExtendingBoom = false;
  bool isRetractingBoom = false;
  bool isTiltingForkUp = false;
  bool isTiltingForkDown = false;
  bool isDeployingOutriggers = false;
  bool isRetractingOutriggers = false;

  static const double wheelRadiusPx = 22.0;
  static const double maxBoomPitchRad = 0.85;
  static const double maxBoomExtensionStrokePx = 180.0;
  static const double pitchSpeedRadPerSec = 0.50;
  static const double extensionSpeedPerSec = 0.60;
  static const double forkTiltSpeedRadPerSec = 0.60;

  double get linearVelocity => _linearVelocity;
  double get wheelAngleRad => _wheelAngleRad;
  double get boomPitchRad => _boomPitchRad;
  double get boomPitchDegrees => (_boomPitchRad * 180.0 / math.pi);
  double get boomExtensionRatio => _boomExtensionRatio;
  double get forkTiltRad => _forkTiltRad;
  double get forkTiltDegrees => (_forkTiltRad * 180.0 / math.pi);
  double get outriggerDeployRatio => _outriggerDeployRatio;
  bool get isOutriggerDeployed => _outriggerDeployRatio > 0.8;
  bool get isCarryingPayload => carriedPayload != null;

  /// Calculates the exact world coordinate of the fork tines tip.
  Vector2 computeForkTipWorld() {
    final rootX = position.x;
    final rootY = position.y - 65.0; // Rear boom pivot offset

    // Base boom length (180px) + extended inner boom length (180px * ratio)
    final totalBoomLen = 180.0 + (maxBoomExtensionStrokePx * _boomExtensionRatio);

    // Vector along boom pitch angle
    final bx = rootX + totalBoomLen * math.cos(-_boomPitchRad);
    final by = rootY + totalBoomLen * math.sin(-_boomPitchRad);

    // Add fork carriage offset (40px) along fork tilt angle
    final fx = bx + 40.0 * math.cos(-_boomPitchRad + _forkTiltRad);
    final fy = by + 40.0 * math.sin(-_boomPitchRad + _forkTiltRad);

    return Vector2(fx, fy);
  }

  /// Sets kinematic states directly (used for persistence restoration).
  void restoreKinematicState({
    double pitchRad = 0.0,
    double extensionRatio = 0.0,
    double tiltRad = 0.0,
    double outriggerRatio = 0.0,
  }) {
    _boomPitchRad = pitchRad.clamp(0.0, maxBoomPitchRad);
    _boomExtensionRatio = extensionRatio.clamp(0.0, 1.0);
    _forkTiltRad = tiltRad.clamp(-0.35, 0.35);
    _outriggerDeployRatio = outriggerRatio.clamp(0.0, 1.0);
  }

  /// Releases all held touch inputs.
  void releaseInputs() {
    isDrivingForward = false;
    isDrivingReverse = false;
    isBraking = false;
    isRaisingBoom = false;
    isLoweringBoom = false;
    isExtendingBoom = false;
    isRetractingBoom = false;
    isTiltingForkUp = false;
    isTiltingForkDown = false;
    isDeployingOutriggers = false;
    isRetractingOutriggers = false;
  }

  @override
  void update(double dt) {
    super.update(dt);

    // 1. Hydraulic Outrigger Stabilization
    if (isDeployingOutriggers) {
      _outriggerDeployRatio = math.min(1.0, _outriggerDeployRatio + 1.2 * dt);
    } else if (isRetractingOutriggers) {
      _outriggerDeployRatio = math.max(0.0, _outriggerDeployRatio - 1.2 * dt);
    }

    // 2. Locomotion & Steering Physics (locked when outriggers are deployed > 50%)
    if (_outriggerDeployRatio > 0.5) {
      // Outriggers firmly on ground -> lock drive movement
      _linearVelocity = 0.0;
    } else {
      double targetVel = 0.0;
      if (isDrivingForward && !isBraking) {
        targetVel = maxSpeed;
      } else if (isDrivingReverse && !isBraking) {
        targetVel = -maxSpeed;
      }

      if (isBraking) {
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

    // 3. Telescopic Boom Pitch Physics
    if (isRaisingBoom) {
      _boomPitchRad = math.min(maxBoomPitchRad, _boomPitchRad + pitchSpeedRadPerSec * dt);
    } else if (isLoweringBoom) {
      _boomPitchRad = math.max(0.0, _boomPitchRad - pitchSpeedRadPerSec * dt);
    }

    // 4. Telescopic Boom Inner Extension Physics
    if (isExtendingBoom) {
      _boomExtensionRatio = math.min(1.0, _boomExtensionRatio + extensionSpeedPerSec * dt);
    } else if (isRetractingBoom) {
      _boomExtensionRatio = math.max(0.0, _boomExtensionRatio - extensionSpeedPerSec * dt);
    }

    // 5. Fork Carriage Tilting Physics
    if (isTiltingForkUp) {
      _forkTiltRad = math.min(0.35, _forkTiltRad + forkTiltSpeedRadPerSec * dt);
    } else if (isTiltingForkDown) {
      _forkTiltRad = math.max(-0.35, _forkTiltRad - forkTiltSpeedRadPerSec * dt);
    }
  }

  /// Calculates moment of payload load relative to wheelbase stability center.
  double calculateLoadMoment() {
    final payloadWeight = isCarryingPayload ? 1200.0 : 400.0;
    final totalReachPx = 180.0 + (maxBoomExtensionStrokePx * _boomExtensionRatio);
    return payloadWeight * totalReachPx;
  }

  /// Stability warning triggers when load moment exceeds safe stability envelope
  /// or when boom is extended high without outriggers deployed.
  bool get isStabilityWarningActive =>
      calculateLoadMoment() > 300000.0 ||
      (_boomExtensionRatio > 0.8 && _boomPitchRad > 0.6 && _outriggerDeployRatio < 0.5);

  @override
  void render(Canvas canvas) {
    canvas.save();

    final scale = 0.55;

    final chassisSprite = componentSprites?['telehandler_chassis'];
    final cabSprite = componentSprites?['telehandler_cab'];
    final baseBoomSprite = componentSprites?['telehandler_boom_base'];
    final innerBoomSprite = componentSprites?['telehandler_boom_inner'];
    final forkSprite = componentSprites?['telehandler_fork_carriage'];
    final fWheelSprite = componentSprites?['telehandler_front_wheel'];
    final rWheelSprite = componentSprites?['telehandler_rear_wheel'];
    final outriggerSprite = componentSprites?['telehandler_outrigger'];

    if (chassisSprite != null) {
      // 1. Wheels (Rear & Front Axles)
      void renderWheel(Sprite s, double offsetX, double offsetY) {
        canvas.save();
        canvas.translate(offsetX, offsetY);
        canvas.rotate(_wheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-32.5 * scale, -32.5 * scale),
          size: Vector2(65 * scale, 65 * scale),
        );
        canvas.restore();
      }

      renderWheel(rWheelSprite ?? fWheelSprite!, -90 * scale, -25 * scale);
      renderWheel(fWheelSprite!, 90 * scale, -25 * scale);

      // 2. Outriggers / Stabilizers
      if (outriggerSprite != null) {
        canvas.save();
        final deployY = _outriggerDeployRatio * 22.0 * scale;
        canvas.translate(125 * scale, -25 * scale + deployY);
        outriggerSprite.render(
          canvas,
          position: Vector2(-17.5 * scale, 0),
          size: Vector2(35 * scale, 55 * scale),
        );
        canvas.restore();
      }

      // 3. Chassis Frame
      chassisSprite.render(
        canvas,
        position: Vector2(-150 * scale, -70 * scale),
        size: Vector2(300 * scale, 75 * scale),
      );

      // 4. Enclosed Operator Cab
      if (cabSprite != null) {
        cabSprite.render(
          canvas,
          position: Vector2(-50 * scale, -130 * scale),
          size: Vector2(95 * scale, 95 * scale),
        );
      }

      // 5. Boom Pitch Hydraulic Cylinder & Piston Rod
      canvas.save();
      canvas.translate(-20 * scale, -45 * scale);
      canvas.rotate(-_boomPitchRad * 0.7);
      final cylPaint = Paint()..color = const Color(0xFF2C3038);
      final rodPaint = Paint()..color = const Color(0xFFE0E0E0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, -5 * scale, 60 * scale, 10 * scale),
          const Radius.circular(3),
        ),
        cylPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH((30 + _boomPitchRad * 35) * scale, -3.5 * scale, 50 * scale, 7 * scale),
          const Radius.circular(2),
        ),
        rodPaint,
      );
      canvas.restore();

      // 6. Telescopic Boom Assembly (Pivoted at rear chassis X = -100, Y = -55)
      canvas.save();
      canvas.translate(-100 * scale, -55 * scale);
      canvas.rotate(-_boomPitchRad);

      // Base Outer Boom
      if (baseBoomSprite != null) {
        baseBoomSprite.render(
          canvas,
          position: Vector2(0, -22.5 * scale),
          size: Vector2(210 * scale, 45 * scale),
        );
      }

      // Inner Telescopic Boom Extension
      final extPx = _boomExtensionRatio * maxBoomExtensionStrokePx * scale;
      if (innerBoomSprite != null) {
        innerBoomSprite.render(
          canvas,
          position: Vector2(100 * scale + extPx, -18 * scale),
          size: Vector2(170 * scale, 36 * scale),
        );
      }

      // 6. Fork Carriage & Tilting Tines (At tip of inner boom)
      final tipX = 245 * scale + extPx;
      canvas.save();
      canvas.translate(tipX, 0);
      canvas.rotate(_forkTiltRad);

      if (forkSprite != null) {
        forkSprite.render(
          canvas,
          position: Vector2(-15 * scale, -32.5 * scale),
          size: Vector2(65 * scale, 65 * scale),
        );
      }

      // Render Carried Payload on Fork Tines
      if (carriedPayload != null) {
        final payloadColor = const Color(0xFFB5651D); // Brick / Timber / Pallet color
        final pPaint = Paint()..color = payloadColor;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(20 * scale, -30 * scale, 50 * scale, 35 * scale),
            const Radius.circular(4),
          ),
          pPaint,
        );
      }

      canvas.restore(); // Restore Fork Carriage
      canvas.restore(); // Restore Boom Assembly
    } else {
      // Procedural Scaffolding Fallback
      final paint = Paint()..color = Colors.orangeAccent;
      canvas.drawRect(Rect.fromLTWH(-120, -60, 240, 50), paint);

      final wheelPaint = Paint()..color = Colors.black87;
      canvas.drawCircle(Offset(-70, -10), 20, wheelPaint);
      canvas.drawCircle(Offset(70, -10), 20, wheelPaint);
    }

    // 7. Debug Overlay
    if (showDebugOverlay) {
      final forkTip = computeForkTipWorld();
      final textPainter = TextPainter(
        text: TextSpan(
          text: 'TELEHANDLER | Vel: ${_linearVelocity.toStringAsFixed(1)} px/s\n'
              'Pitch: ${boomPitchDegrees.toStringAsFixed(1)}° | Ext: ${(_boomExtensionRatio * 100).toStringAsFixed(0)}% | Tilt: ${forkTiltDegrees.toStringAsFixed(1)}°\n'
              'ForkTip: (${forkTip.x.toStringAsFixed(0)}, ${forkTip.y.toStringAsFixed(0)}) | Payload: ${carriedPayload?.id ?? "NONE"}\n'
              'Outriggers: ${isOutriggerDeployed ? "DEPLOYED (LOCKED)" : "RAISED"}',
          style: const TextStyle(
            color: Colors.cyanAccent,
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
