import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../construction_object/physics/construction_object_physical_state.dart';
import '../vehicle_scale_config.dart';
import 'mobile_crane_operator_input.dart';

/// Modular Mobile Crane vehicle component featuring independent upper superstructure slewing,
/// telescopic boom pitch & extension, double-acting hydraulic cylinders, winch cable & hook block,
/// hydraulic outrigger stabilization, and load moment stability calculations.
class MobileCraneComponent extends PositionComponent {
  MobileCraneComponent({
    Vector2? position,
    super.priority = 4,
    this.componentSprites,
    this.maxSpeed = 135.0,
    this.acceleration = 170.0,
    this.deceleration = 250.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    double? groundY,
    this.showDebugOverlay = false,
  })  : groundY = groundY ?? position?.y ?? GameConstants.groundSurfaceY,
        _linearVelocity = 0.0,
        _wheelAngleRad = 0.0,
        _superstructureRotationRad = 0.0,
        _boomPitchRad = 0.20,
        _boomExtensionRatio = 0.0,
        _cableLengthPx = 40.0,
        _outriggerDeployRatio = 0.0,
        super(
          position: position ?? Vector2(1000.0, GameConstants.groundSurfaceY),
          size: Vector2(
            VehicleScaleConfig.mobileCrane.componentWidth,
            VehicleScaleConfig.mobileCrane.componentHeight,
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

  // Slewing Superstructure & Boom Kinematics
  double _superstructureRotationRad; // -1.2 rad (left) to +1.2 rad (right)
  double _boomPitchRad; // 0.10 rad (horizontal) to 1.10 rad (~63° elevated)
  double
  _boomExtensionRatio; // 0.0 (retracted) to 1.0 (fully extended, +200px stroke)
  double _cableLengthPx; // 30.0 px (winch up) to 160.0 px (winch down)

  // Outrigger Stabilizer State
  double _outriggerDeployRatio; // 0.0 (raised) to 1.0 (deployed)

  // Suspended Lifted Cargo
  ConstructionObjectPhysicalState? suspendedCargo;

  // Input States
  MobileCraneOperatorInput input = MobileCraneOperatorInput();

  static double get wheelRadiusPx =>
      VehicleScaleConfig.mobileCrane.frontWheelRadiusPx;
  static const double maxBoomExtensionStrokePx = 180.0;
  static const double maxCableLengthPx = 160.0;
  static const double minCableLengthPx = 30.0;
  static const double slewSpeedRadPerSec = 0.40;
  static const double pitchSpeedRadPerSec = 0.45;
  static const double extensionSpeedPerSec = 0.50;
  static const double winchSpeedPxPerSec = 45.0;

  double get linearVelocity => _linearVelocity;
  double get wheelAngleRad => _wheelAngleRad;
  double get superstructureRotationRad => _superstructureRotationRad;
  double get superstructureRotationDegrees =>
      (_superstructureRotationRad * 180.0 / math.pi);

  double get boomPitchRad => _boomPitchRad;
  double get boomPitchDegrees => (_boomPitchRad * 180.0 / math.pi);
  double get boomExtensionRatio => _boomExtensionRatio;
  double get cableLengthPx => _cableLengthPx;

  double get outriggerDeployRatio => _outriggerDeployRatio;
  bool get isOutriggerDeployed => _outriggerDeployRatio > 0.8;
  bool get isCarryingCargo => suspendedCargo != null;

  /// Calculates exact world coordinates of the hook block tip.
  Vector2 computeHookTipWorld() {
    const cfg = VehicleScaleConfig.mobileCrane;
    final s = cfg.renderScale;
    final rootX = position.x + cfg.primaryPivotDesignOffset[0] * s;
    final rootY = position.y - cfg.frontWheelRadiusPx - 62.0 * s;

    // Apply superstructure rotation offset
    final slewCos = math.cos(_superstructureRotationRad);

    // Total boom length matched to 290*s base reach + inner boom stroke
    final totalBoomLen = (290.0 * s) + (maxBoomExtensionStrokePx * _boomExtensionRatio);

    // Boom tip relative coordinates
    final relTipX = totalBoomLen * math.cos(-_boomPitchRad) * slewCos;
    final relTipY = totalBoomLen * math.sin(-_boomPitchRad);

    // Hook drops vertically down from boom tip
    final hookX = rootX + relTipX;
    final hookY = rootY + relTipY + _cableLengthPx;

    return Vector2(hookX, hookY);
  }

  /// Calculates load moment relative to crane tipping center.
  double calculateLoadMoment() {
    final cargoMass = isCarryingCargo ? 1500.0 : 500.0;
    final totalReachPx =
        200.0 + (maxBoomExtensionStrokePx * _boomExtensionRatio);
    return cargoMass * totalReachPx;
  }

  /// Stability warning triggers when load moment exceeds safe envelope
  /// or when lifting heavy load without outriggers deployed.
  bool get isStabilityWarningActive =>
      calculateLoadMoment() > 350000.0 ||
      (_boomExtensionRatio > 0.7 &&
          _boomPitchRad > 0.5 &&
          _outriggerDeployRatio < 0.5);

  /// Restores kinematic states for persistence.
  void restoreKinematicState({
    double slewRad = 0.0,
    double pitchRad = 0.20,
    double extensionRatio = 0.0,
    double cableLen = 40.0,
    double outriggerRatio = 0.0,
    ConstructionObjectPhysicalState? cargo,
  }) {
    _superstructureRotationRad = slewRad.clamp(-1.2, 1.2);
    _boomPitchRad = pitchRad.clamp(0.10, 1.10);
    _boomExtensionRatio = extensionRatio.clamp(0.0, 1.0);
    _cableLengthPx = cableLen.clamp(minCableLengthPx, maxCableLengthPx);
    _outriggerDeployRatio = outriggerRatio.clamp(0.0, 1.0);
    if (cargo != null) {
      suspendedCargo = cargo;
    }
  }

  /// Stops motion, releases inputs, clears suspended cargo, and resets crane boom/winch.
  void resetForWorldReset() {
    input.releaseAll();
    _linearVelocity = 0.0;
    suspendedCargo = null;
    restoreKinematicState();
  }

  @override
  void update(double dt) {
    super.update(dt);

    // 1. Outrigger Stabilization Physics
    if (input.deployOutriggers) {
      _outriggerDeployRatio = math.min(1.0, _outriggerDeployRatio + 1.2 * dt);
    } else if (input.retractOutriggers) {
      _outriggerDeployRatio = math.max(0.0, _outriggerDeployRatio - 1.2 * dt);
    }

    // 2. Drive Locomotion Physics (Locked when outriggers are deployed > 50%)
    if (_outriggerDeployRatio > 0.5) {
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
    }

    // 3. Superstructure Slewing Physics
    if (input.rotateLeft) {
      _superstructureRotationRad = math.max(
        -1.2,
        _superstructureRotationRad - slewSpeedRadPerSec * dt,
      );
    } else if (input.rotateRight) {
      _superstructureRotationRad = math.min(
        1.2,
        _superstructureRotationRad + slewSpeedRadPerSec * dt,
      );
    }

    // 4. Telescopic Boom Pitch & Extension Physics
    if (input.raiseBoom) {
      _boomPitchRad = math.min(1.10, _boomPitchRad + pitchSpeedRadPerSec * dt);
    } else if (input.lowerBoom) {
      _boomPitchRad = math.max(0.10, _boomPitchRad - pitchSpeedRadPerSec * dt);
    }

    if (input.extendBoom) {
      _boomExtensionRatio = math.min(
        1.0,
        _boomExtensionRatio + extensionSpeedPerSec * dt,
      );
    } else if (input.retractBoom) {
      _boomExtensionRatio = math.max(
        0.0,
        _boomExtensionRatio - extensionSpeedPerSec * dt,
      );
    }

    // 5. Winch Cable Physics
    if (input.lowerHook) {
      _cableLengthPx = math.min(
        maxCableLengthPx,
        _cableLengthPx + winchSpeedPxPerSec * dt,
      );
    } else if (input.raiseHook) {
      _cableLengthPx = math.max(
        minCableLengthPx,
        _cableLengthPx - winchSpeedPxPerSec * dt,
      );
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();

    // Align canvas origin (0, 0) to bottom-center of vehicle at ground level (y = 0)
    canvas.translate(size.x / 2.0, size.y);

    const cfg = VehicleScaleConfig.mobileCrane;
    final scale = cfg.renderScale; // 0.92 calibrated 4-axle crane scale
    final wRadius = cfg.frontWheelRadiusPx; // 25.76 px -> 51.52 px AT tyre diameter
    final wheelCenterY = -wRadius;

    final chassisSprite = componentSprites?['crane_chassis'];
    final cabSprite = componentSprites?['crane_cab'];
    final superSprite = componentSprites?['crane_superstructure'];
    final baseBoomSprite = componentSprites?['crane_boom_base'];
    final innerBoomSprite = componentSprites?['crane_boom_inner'];
    final hookSprite = componentSprites?['crane_hook_block'];
    final wheelSprite = componentSprites?['crane_wheel'];
    final outriggerSprite = componentSprites?['crane_outrigger'];

    if (chassisSprite != null) {
      // 1. Multi-Axle Truck Wheels - bottoms touching y = 0.0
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

      final wSprite = wheelSprite ?? chassisSprite;
      for (final axleX in cfg.axleOffsetsX) {
        renderWheel(wSprite, axleX);
      }

      // 2. Outrigger Beams & Ground Pads (hover cleanly when raised, touch y = 0 when deployed)
      if (outriggerSprite != null) {
        canvas.save();
        final deployY = _outriggerDeployRatio * 14.0 * scale;
        canvas.translate(154 * scale, wheelCenterY - 6.0 * scale + deployY);
        outriggerSprite.render(
          canvas,
          position: Vector2(-15 * scale, -30.0 * scale),
          size: Vector2(30 * scale, 50 * scale),
        );
        canvas.restore();

        canvas.save();
        canvas.translate(-154 * scale, wheelCenterY - 6.0 * scale + deployY);
        outriggerSprite.render(
          canvas,
          position: Vector2(-15 * scale, -30.0 * scale),
          size: Vector2(30 * scale, 50 * scale),
        );
        canvas.restore();
      }

      // 3. Multi-Axle Carrier Chassis Frame (~313 px)
      chassisSprite.render(
        canvas,
        position: Vector2(-168 * scale, wheelCenterY - 40 * scale),
        size: Vector2(336 * scale, 66 * scale),
      );

      // 4. Lower Driver Cabin
      if (cabSprite != null) {
        cabSprite.render(
          canvas,
          position: Vector2(68 * scale, wheelCenterY - 108 * scale),
          size: Vector2(96 * scale, 96 * scale),
        );
      }

      // 5. Slewing Upper Superstructure
      canvas.save();
      canvas.translate(cfg.primaryPivotDesignOffset[0] * scale, wheelCenterY - 30 * scale);
      canvas.rotate(_superstructureRotationRad * 0.15);

      if (superSprite != null) {
        // Clip stray floating yellow bar in top-right (x > 330/512, y < 65/262)
        final supLeft = -86.0 * scale;
        final supTop = -64.0 * scale;
        final supW = 172.0 * scale;
        final supH = 80.0 * scale;
        final supClip = Path()
          ..addRect(
            Rect.fromLTWH(
              supLeft,
              supTop,
              supW * (330.0 / 512.0),
              supH * (65.0 / 262.0),
            ),
          )
          ..addRect(
            Rect.fromLTWH(
              supLeft,
              supTop + supH * (65.0 / 262.0),
              supW,
              supH * (197.0 / 262.0) + 1.0,
            ),
          );
        canvas.save();
        canvas.clipPath(supClip);
        superSprite.render(
          canvas,
          position: Vector2(supLeft, supTop),
          size: Vector2(supW, supH),
        );
        canvas.restore();
      }

      // Hydraulic Elevation Cylinder & Piston Rod
      canvas.save();
      canvas.translate(10 * scale, -20 * scale);
      canvas.rotate(-_boomPitchRad * 0.7);
      final cylPaint = Paint()..color = const Color(0xFF2C3038);
      final rodPaint = Paint()..color = const Color(0xFFE0E0E0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(0, -6 * scale, 70 * scale, 12 * scale),
          const Radius.circular(3),
        ),
        cylPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            (35 + _boomPitchRad * 40) * scale,
            -4 * scale,
            60 * scale,
            8 * scale,
          ),
          const Radius.circular(2),
        ),
        rodPaint,
      );
      canvas.restore();

      // 6. Telescopic Boom Assembly
      canvas.save();
      canvas.translate(-40 * scale, -30 * scale);
      canvas.rotate(-_boomPitchRad);

      // Main Outer Boom
      if (baseBoomSprite != null) {
        baseBoomSprite.render(
          canvas,
          position: Vector2(0, -20 * scale),
          size: Vector2(220 * scale, 40 * scale),
        );
      }

      // Inner Telescoping Arm Extension (stays nested inside 220*s outer boom at 100% ext)
      final extPx = _boomExtensionRatio * maxBoomExtensionStrokePx;
      if (innerBoomSprite != null) {
        innerBoomSprite.render(
          canvas,
          position: Vector2(10 * scale + extPx, -16 * scale),
          size: Vector2(265 * scale, 32 * scale),
        );
      }

      // Winch Cable & Hook Block (Hanging down from inner boom tip)
      final tipX = 270 * scale + extPx;
      final cablePaint = Paint()
        ..color = Colors.black87
        ..strokeWidth = 2.0 * scale;

      canvas.drawLine(
        Offset(tipX, 0),
        Offset(tipX, _cableLengthPx * scale),
        cablePaint,
      );

      // Hook Block
      canvas.save();
      canvas.translate(tipX, _cableLengthPx * scale);
      canvas.rotate(
        _boomPitchRad,
      ); // Keep hook block vertical relative to world

      if (hookSprite != null) {
        // Real yellow pulley hook block (283x477 -> portrait 1:1.685)
        hookSprite.render(
          canvas,
          position: Vector2(-17 * scale, -4 * scale),
          size: Vector2(34 * scale, 57 * scale),
        );
      }

      // Render Suspended Lifted Cargo
      if (suspendedCargo != null) {
        final cargoPaint = Paint()..color = const Color(0xFF1565C0);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(-25 * scale, 45 * scale, 50 * scale, 40 * scale),
            const Radius.circular(4),
          ),
          cargoPaint,
        );
      }

      canvas.restore(); // Restore Hook Block
      canvas.restore(); // Restore Boom
      canvas.restore(); // Restore Superstructure
    } else {
      // Procedural Fallback
      final paint = Paint()..color = Colors.amber;
      canvas.drawRect(Rect.fromLTWH(-150, -50, 300, 45), paint);
    }

    // 7. Debug Overlay
    if (showDebugOverlay) {
      final hookTip = computeHookTipWorld();
      final textPainter = TextPainter(
        text: TextSpan(
          text:
              'MOBILE CRANE | Speed: ${_linearVelocity.toStringAsFixed(1)} px/s\n'
              'Slew: ${superstructureRotationDegrees.toStringAsFixed(1)}° | Pitch: ${boomPitchDegrees.toStringAsFixed(1)}° | Ext: ${(_boomExtensionRatio * 100).toStringAsFixed(0)}%\n'
              'Winch Cable: ${_cableLengthPx.toStringAsFixed(0)} px | HookTip: (${hookTip.x.toStringAsFixed(0)}, ${hookTip.y.toStringAsFixed(0)})\n'
              'Outriggers: ${isOutriggerDeployed ? "DEPLOYED (DRIVE LOCKED)" : "RAISED"} | Cargo: ${suspendedCargo?.id ?? "NONE"}',
          style: const TextStyle(
            color: Colors.lightGreenAccent,
            fontSize: 10,
            fontFamily: 'monospace',
            backgroundColor: Colors.black87,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(-160, -220));
    }

    canvas.restore();
  }
}
