import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../construction_object/physics/construction_object_physical_state.dart';
import '../vehicle_scale_config.dart';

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
          size: Vector2(
            VehicleScaleConfig.telehandler.componentWidth,
            VehicleScaleConfig.telehandler.componentHeight,
          ),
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
  bool isVisible = true;

  @override
  void renderTree(Canvas canvas) {
    if (!isVisible) return;
    super.renderTree(canvas);
  }

  // Kinematic & Physical States
  double _linearVelocity;
  double _wheelAngleRad;
  double _boomPitchRad; // 0.0 (horizontal) to 0.85 rad (~48.7° raised)
  double
  _boomExtensionRatio; // 0.0 (retracted) to 1.0 (fully extended, +180px stroke)
  double _forkTiltRad; // -0.35 rad (down) to +0.35 rad (up)
  double _outriggerDeployRatio; // 0.0 (raised) to 1.0 (fully deployed down)

  // Held Carried Payload (e.g. Pallet, Rebar, Timber, Pipe)
  ConstructionObjectPhysicalState? carriedPayload;

  // Genuine operator interaction tracking for familiarization / boom ops checks
  bool hasDrivenForward = false;
  bool hasDrivenReverse = false;
  bool hasPitchedBoom = false;
  bool hasExtendedBoom = false;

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

  static double get wheelRadiusPx =>
      VehicleScaleConfig.telehandler.frontWheelRadiusPx;
  static const double maxBoomPitchRad = 0.85;
  static const double maxBoomExtensionStrokePx = 156.0;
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
    const cfg = VehicleScaleConfig.telehandler;
    final s = cfg.renderScale;
    final rootX = position.x + cfg.primaryPivotDesignOffset[0] * s;
    final rootY = position.y - cfg.frontWheelRadiusPx - 52.0 * s;

    // Scaled outer boom (180 px) + inner boom stroke (up to +156 px)
    final totalBoomLen = (225.0 * s) + (maxBoomExtensionStrokePx * _boomExtensionRatio);

    // Vector along boom pitch angle
    final bx = rootX + totalBoomLen * math.cos(-_boomPitchRad);
    final by = rootY + totalBoomLen * math.sin(-_boomPitchRad);

    // Add fork carriage offset along fork tilt angle
    final fx = bx + (56.0 * s) * math.cos(-_boomPitchRad + _forkTiltRad);
    final fy = by + (56.0 * s) * math.sin(-_boomPitchRad + _forkTiltRad);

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

  /// Clears payload, kinematics, velocity, and interaction counters on reset/switch.
  void resetForWorldReset() {
    releaseInputs();
    _linearVelocity = 0.0;
    carriedPayload = null;
    hasDrivenForward = false;
    hasDrivenReverse = false;
    hasPitchedBoom = false;
    hasExtendedBoom = false;
    restoreKinematicState();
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
          _linearVelocity = math.min(
            targetVel,
            _linearVelocity + acceleration * dt,
          );
        } else if (_linearVelocity > targetVel) {
          _linearVelocity = math.max(
            targetVel,
            _linearVelocity - acceleration * dt,
          );
        }
      }

      position.x = (position.x + _linearVelocity * dt).clamp(
        minWorldX,
        maxWorldX,
      );
      position.y = groundY;

      if (_linearVelocity.abs() > 0.1) {
        _wheelAngleRad += (_linearVelocity / wheelRadiusPx) * dt;
      }
      if (_linearVelocity > 15.0) hasDrivenForward = true;
      if (_linearVelocity < -15.0) hasDrivenReverse = true;
    }

    // 3. Telescopic Boom Pitch Physics
    if (isRaisingBoom) {
      _boomPitchRad = math.min(
        maxBoomPitchRad,
        _boomPitchRad + pitchSpeedRadPerSec * dt,
      );
    } else if (isLoweringBoom) {
      _boomPitchRad = math.max(0.0, _boomPitchRad - pitchSpeedRadPerSec * dt);
    }
    if (_boomPitchRad > 0.12) hasPitchedBoom = true;

    // 4. Telescopic Boom Inner Extension Physics
    if (isExtendingBoom) {
      _boomExtensionRatio = math.min(
        1.0,
        _boomExtensionRatio + extensionSpeedPerSec * dt,
      );
    } else if (isRetractingBoom) {
      _boomExtensionRatio = math.max(
        0.0,
        _boomExtensionRatio - extensionSpeedPerSec * dt,
      );
    }
    if (_boomExtensionRatio > 0.12) hasExtendedBoom = true;

    // 5. Fork Carriage Tilting Physics
    if (isTiltingForkUp) {
      _forkTiltRad = math.min(0.35, _forkTiltRad + forkTiltSpeedRadPerSec * dt);
    } else if (isTiltingForkDown) {
      _forkTiltRad = math.max(
        -0.35,
        _forkTiltRad - forkTiltSpeedRadPerSec * dt,
      );
    }
  }

  /// Calculates moment of payload load relative to wheelbase stability center.
  double calculateLoadMoment() {
    final payloadWeight = isCarryingPayload ? 1200.0 : 400.0;
    final totalReachPx =
        180.0 + (maxBoomExtensionStrokePx * _boomExtensionRatio);
    return payloadWeight * totalReachPx;
  }

  /// Stability warning triggers when load moment exceeds safe stability envelope
  /// or when boom is extended high without outriggers deployed.
  bool get isStabilityWarningActive =>
      calculateLoadMoment() > 300000.0 ||
      (_boomExtensionRatio > 0.8 &&
          _boomPitchRad > 0.6 &&
          _outriggerDeployRatio < 0.5);

  @override
  void render(Canvas canvas) {
    canvas.save();

    // Align canvas origin (0, 0) to bottom-center of vehicle at ground level (y = 0)
    canvas.translate(size.x / 2.0, size.y);

    const cfg = VehicleScaleConfig.telehandler;
    final scale = cfg.renderScale; // 0.80 world-calibrated scale
    final wRadius = cfg.frontWheelRadiusPx; // 36.0 px -> 72.0 px wheel diameter
    final wheelCenterY = -wRadius;

    final chassisSprite = componentSprites?['telehandler_chassis'];
    final cabSprite = componentSprites?['telehandler_cab'];
    final baseBoomSprite = componentSprites?['telehandler_boom_base'];
    final innerBoomSprite = componentSprites?['telehandler_boom_inner'];
    final forkSprite = componentSprites?['telehandler_fork_carriage'];
    final fWheelSprite = componentSprites?['telehandler_front_wheel'];
    final rWheelSprite = componentSprites?['telehandler_rear_wheel'];
    final outriggerSprite = componentSprites?['telehandler_outrigger'];

    if (baseBoomSprite != null || fWheelSprite != null) {
      final bodyColor = const Color(0xFFE6A122);
      final bodyShade = const Color(0xFFC27F12);
      final steelDark = const Color(0xFF2B313B);
      final glassPaint = Paint()
        ..color = const Color(0xFF9AC4D9).withAlpha(210);
      final outlinePaint = Paint()
        ..color = const Color(0xFF1A1F26)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2.0 * scale;

      // 1. Outriggers / Stabilizers (touch y = 0.0 cleanly when deployed)
      if (outriggerSprite != null) {
        canvas.save();
        final deployY = _outriggerDeployRatio * 23.0 * scale;
        canvas.translate(142 * scale, wheelCenterY - 8.0 * scale + deployY);
        outriggerSprite.render(
          canvas,
          position: Vector2(-22.0 * scale, -44.0 * scale),
          size: Vector2(44.0 * scale, 74.0 * scale),
        );
        canvas.restore();
      }

      // 2. Cohesive Procedural Chassis + Enclosed Operator Cab
      //    (telehandler_chassis / telehandler_cab marked unresolved in manifest)
      if (chassisSprite != null && cabSprite != null) {
        chassisSprite.render(
          canvas,
          position: Vector2(-150 * scale, wheelCenterY - 45 * scale),
          size: Vector2(300 * scale, 75 * scale),
        );
        cabSprite.render(
          canvas,
          position: Vector2(-50 * scale, wheelCenterY - 105 * scale),
          size: Vector2(95 * scale, 95 * scale),
        );
      } else {
        // Lower dark steel chassis rail (~256 px total length)
        final frameRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(-158 * scale, wheelCenterY - 28 * scale, 316 * scale, 34 * scale),
          const Radius.circular(6),
        );
        canvas.drawRRect(frameRect, Paint()..color = steelDark);

        // Main yellow counterweight / engine hood body
        final bodyPath = Path()
          ..moveTo(-154 * scale, wheelCenterY - 12 * scale)
          ..lineTo(-154 * scale, wheelCenterY - 70 * scale)
          ..lineTo(-62 * scale, wheelCenterY - 78 * scale)
          ..lineTo(138 * scale, wheelCenterY - 60 * scale)
          ..lineTo(148 * scale, wheelCenterY - 14 * scale)
          ..close();
        canvas.drawPath(bodyPath, Paint()..color = bodyColor);
        canvas.drawPath(
          Path()
            ..moveTo(-154 * scale, wheelCenterY - 32 * scale)
            ..lineTo(144 * scale, wheelCenterY - 32 * scale)
            ..lineTo(148 * scale, wheelCenterY - 14 * scale)
            ..lineTo(-154 * scale, wheelCenterY - 12 * scale)
            ..close(),
          Paint()..color = bodyShade,
        );
        canvas.drawPath(bodyPath, outlinePaint);

        // Operator ROPS Cabin (proportioned to ~144 px overall vehicle height)
        final cabRect = RRect.fromRectAndRadius(
          Rect.fromLTWH(-58 * scale, wheelCenterY - 134 * scale, 108 * scale, 78 * scale),
          const Radius.circular(7),
        );
        canvas.drawRRect(cabRect, Paint()..color = steelDark);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(-49 * scale, wheelCenterY - 126 * scale, 88 * scale, 54 * scale),
            const Radius.circular(4),
          ),
          glassPaint,
        );
        canvas.drawRRect(cabRect, outlinePaint);
      }

      // 3. Wheels (Rear & Front Axles) - bottoms touching y = 0.0
      void renderWheel(Sprite s, double offsetX) {
        canvas.save();
        canvas.translate(offsetX, wheelCenterY);
        canvas.rotate(_wheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-wRadius, -wRadius),
          size: Vector2(wRadius * 2.0, wRadius * 2.0),
        );
        canvas.restore();
      }

      if (fWheelSprite != null || rWheelSprite != null) {
        renderWheel(rWheelSprite ?? fWheelSprite!, cfg.axleOffsetsX[0]);
        renderWheel(fWheelSprite ?? rWheelSprite!, cfg.axleOffsetsX[1]);
      }

      // 4. Boom Pitch Hydraulic Cylinder & Piston Rod (chassis -> boom)
      canvas.save();
      canvas.translate(-12 * scale, wheelCenterY - 30 * scale);
      canvas.rotate(-_boomPitchRad * 0.72);
      final cylPaint = Paint()..color = const Color(0xFF2C3038);
      final rodPaint = Paint()..color = const Color(0xFFE0E0E0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, -5 * scale, 72 * scale, 10 * scale),
          const Radius.circular(3),
        ),
        cylPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH((36 + _boomPitchRad * 42) * scale, -3.5 * scale, 58 * scale, 7 * scale),
          const Radius.circular(2),
        ),
        rodPaint,
      );
      canvas.restore();

      // 5. Telescopic Boom Assembly (Pivoted at rear chassis X = -115*scale)
      canvas.save();
      canvas.translate(cfg.primaryPivotDesignOffset[0] * scale, wheelCenterY - 52 * scale);
      canvas.rotate(-_boomPitchRad);

      final extPx = _boomExtensionRatio * maxBoomExtensionStrokePx;

      // Inner Telescopic Boom Extension (stays nested inside outer boom at 100% extension)
      if (innerBoomSprite != null) {
        innerBoomSprite.render(
          canvas,
          position: Vector2(8 * scale + extPx, -26 * scale),
          size: Vector2(215 * scale, 52 * scale),
        );
      }

      // Base Outer Boom (221x87 -> ~2.54:1)
      if (baseBoomSprite != null) {
        baseBoomSprite.render(
          canvas,
          position: Vector2(-18 * scale, -44 * scale),
          size: Vector2(226 * scale, 88 * scale),
        );
      }

      // 6. Fork Carriage & Tilting Tines (At tip of inner boom)
      final tipX = 225 * scale + extPx;
      canvas.save();
      canvas.translate(tipX, 0);
      canvas.rotate(_forkTiltRad);

      if (forkSprite != null) {
        forkSprite.render(
          canvas,
          position: Vector2(-12 * scale, -30 * scale),
          size: Vector2(72 * scale, 52 * scale),
        );
      }

      // Render Carried Payload seated on Horizontal Fork Tines
      if (carriedPayload != null) {
        final payloadColor = carriedPayload!.id.contains('rebar')
            ? const Color(0xFF607D8B)
            : const Color(0xFFB5651D);
        final pPaint = Paint()..color = payloadColor;
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(16 * scale, -18 * scale, 44 * scale, 30 * scale),
            const Radius.circular(3),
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
          text:
              'TELEHANDLER | Vel: ${_linearVelocity.toStringAsFixed(1)} px/s\n'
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
      textPainter.paint(canvas, Offset(-150, -220));
    }

    canvas.restore();
  }
}
