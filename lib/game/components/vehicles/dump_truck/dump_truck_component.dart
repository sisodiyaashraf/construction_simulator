import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../../construction_game.dart';
import '../vehicle_scale_config.dart';

/// Modular Dump Truck vehicle component supporting forward/reverse driving,
/// wheel rotation kinetics, cargo bed tipping, hydraulic cylinder expansion,
/// soil cargo volume accounting, and material delivery transactions.
class DumpTruckComponent extends PositionComponent with HasGameReference<ConstructionGame> {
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
          size: Vector2(
            VehicleScaleConfig.dumpTruck.componentWidth,
            VehicleScaleConfig.dumpTruck.componentHeight,
          ),
          anchor: Anchor.bottomCenter,
        );

  /// Preloaded vehicle component sprites.
  final Map<String, Sprite>? componentSprites;
  Map<String, Sprite>? _resolvedSprites;
  bool _isResolvingSprites = false;

  Map<String, Sprite>? get activeSprites {
    if (componentSprites != null) return componentSprites;
    if (_resolvedSprites != null) return _resolvedSprites;

    if (isMounted && !_isResolvingSprites) {
      _isResolvingSprites = true;
      _loadComponentSprites();
    }
    return _resolvedSprites;
  }

  Future<void> _loadComponentSprites() async {
    try {
      final images = game.images;

      final chImg = await images.load('vehicles/dump_truck/components/chassis.png');
      final cabImg = await images.load('vehicles/dump_truck/components/cabin.png');
      final bedImg = await images.load('vehicles/dump_truck/components/dump_bed.png');
      final fwImg = await images.load('vehicles/dump_truck/components/wheel_front.png');
      final rwImg = await images.load('vehicles/dump_truck/components/wheel_rear.png');
      final cylImg = await images.load('vehicles/dump_truck/components/hydraulic_cylinder.png');
      final rodImg = await images.load('vehicles/dump_truck/components/piston_rod.png');
      final hingeImg = await images.load('vehicles/dump_truck/components/bed_hinge.png');
      final tgImg = await images.load('vehicles/dump_truck/components/tailgate.png');

      _resolvedSprites = {
        'dumptruck_chassis': Sprite(chImg),
        'dumptruck_cab': Sprite(cabImg),
        'dumptruck_bed': Sprite(bedImg),
        'dumptruck_front_wheel': Sprite(fwImg),
        'dumptruck_rear_wheel': Sprite(rwImg),
        'dumptruck_hydraulic_cylinder': Sprite(cylImg),
        'dumptruck_piston_rod': Sprite(rodImg),
        'dumptruck_bed_hinge': Sprite(hingeImg),
        'dumptruck_tailgate': Sprite(tgImg),
      };
    } catch (e) {
      debugPrint('DumpTruckComponent sprite loading error: $e');
    } finally {
      _isResolvingSprites = false;
    }
  }

  final double maxSpeed;
  final double acceleration;
  final double deceleration;
  final double minWorldX;
  final double maxWorldX;
  final double groundY;
  final double maxCargoCapacity;
  bool showDebugOverlay;
  bool isVisible = true;

  @override
  void renderTree(Canvas canvas) {
    if (!isVisible) return;
    super.renderTree(canvas);
  }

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
  bool isUnloadingCargo = false;

  static double get wheelRadiusPx =>
      VehicleScaleConfig.dumpTruck.frontWheelRadiusPx;
  static const double maxBedAngleRad = 0.75;
  static const double bedRaiseSpeedRadPerSec = 0.55;
  static const double bedUnloadRatePerSec = 2500.0;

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

  /// Approximate world coordinates where tipped cargo pours behind the bed.
  Vector2 computeRearDischargeWorld() =>
      Vector2(position.x - 165.0, position.y - 45.0);

  /// Releases all held touch inputs.
  void releaseInputs() {
    isDrivingForward = false;
    isDrivingReverse = false;
    isBraking = false;
    isRaisingBed = false;
    isLoweringBed = false;
    isUnloadingCargo = false;
  }

  /// Stops motion, lowers bed, and empties cargo for world reset / mission switch.
  void resetForWorldReset() {
    releaseInputs();
    _linearVelocity = 0.0;
    _bedAngleRad = 0.0;
    _cargoVolume = 0.0;
    _cargoMaterialType = 'soil';
  }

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

    // Align canvas origin (0, 0) to the bottom-center of the vehicle at ground level (y = 0).
    // Flame PositionComponent with anchor = Anchor.bottomCenter places canvas top-left at (-size.x / 2, -size.y).
    // Translating canvas by (size.x / 2, size.y) sets (0, 0) to the exact ground contact point!
    canvas.translate(size.x / 2.0, size.y);

    final sprites = activeSprites;
    final chassisSprite = sprites?['dumptruck_chassis'];
    final cabSprite = sprites?['dumptruck_cab'];
    final bedSprite = sprites?['dumptruck_bed'];
    final fWheelSprite = sprites?['dumptruck_front_wheel'];
    final rWheelSprite = sprites?['dumptruck_rear_wheel'];
    final cylSprite = sprites?['dumptruck_hydraulic_cylinder'];
    final rodSprite = sprites?['dumptruck_piston_rod'];
    final hingeSprite = sprites?['dumptruck_bed_hinge'];
    final tailgateSprite = sprites?['dumptruck_tailgate'];

    if (chassisSprite != null) {
      const cfg = VehicleScaleConfig.dumpTruck;
      final scale = cfg.renderScale; // 0.72 world-calibrated heavy truck scale
      final wRadius = cfg.frontWheelRadiusPx; // 31.68 px -> 63.36 px diameter
      final wDiameter = cfg.frontWheelDiameterPx;

      // Bottom of wheel touches y = 0.0 (ground level line)
      final wheelCenterY = -wRadius;

      void renderWheel(Sprite sprite, double cx) {
        canvas.save();
        canvas.translate(cx, wheelCenterY);
        canvas.rotate(_wheelAngleRad);
        sprite.render(
          canvas,
          position: Vector2(-wRadius, -wRadius),
          size: Vector2(wDiameter, wDiameter),
        );
        canvas.restore();
      }

      // 1. Main Chassis Frame Rail + Dark Steel Undercarriage Details
      final chW = 524.0 * scale; // ~377.3 px longitudinal heavy chassis frame
      final chH = 44.0 * scale; // ~31.7 px
      final chY = -wRadius - 36.0 * scale;

      // Subframe, rear tandem suspension bolster & fuel tank between axles
      final subFramePaint = Paint()..color = const Color(0xFF282F38);
      final tankPaint = Paint()..color = const Color(0xFF7B8794);
      final rimDarkPaint = Paint()..color = const Color(0xFF1D2229);
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-220.0 * scale, chY + 20.0 * scale, 440.0 * scale, 22.0 * scale),
          const Radius.circular(3.0),
        ),
        subFramePaint,
      );
      // Rear tandem walking-beam suspension bracket spanning -194*s .. -86*s
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
            cfg.axleOffsetsX[0] - 10.0 * scale,
            wheelCenterY - 8.0 * scale,
            (cfg.axleOffsetsX[1] - cfg.axleOffsetsX[0]) + 20.0 * scale,
            14.0 * scale,
          ),
          const Radius.circular(4.0),
        ),
        rimDarkPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(-8.0 * scale, chY + 24.0 * scale, 70.0 * scale, 32.0 * scale),
          const Radius.circular(6.0),
        ),
        tankPaint,
      );
      canvas.drawRect(
        Rect.fromLTWH(24.0 * scale, chY + 24.0 * scale, 6.0 * scale, 32.0 * scale),
        rimDarkPaint,
      );

      chassisSprite.render(
        canvas,
        position: Vector2(-chW / 2.0, chY),
        size: Vector2(chW, chH),
      );

      // 2. Driver Cabin Exterior (510x512 -> 1:1 ratio, wheel arch over front axle)
      if (cabSprite != null) {
        final cabSize = 186.0 * scale; // ~133.9 px tall construction cab
        final cabLeft = 64.0 * scale;
        final cabTop = chY - cabSize + 58.0 * scale;
        cabSprite.render(
          canvas,
          position: Vector2(cabLeft, cabTop),
          size: Vector2(cabSize, cabSize),
        );
      }

      // 3. Rear Bed Hinge Pivot Coordinate
      final hingeX = cfg.primaryPivotDesignOffset[0] * scale;
      final hingeY = chY + 8.0 * scale;

      // 4. Hydraulic Hoist Barrel (160x540 portrait) & Piston Rod (89x401 portrait)
      // Connect exact chassis hoist pin to moving bed underbody pin.
      final chassisPin = Offset(-20.0 * scale, chY + 26.0 * scale);
      final localBedPinX = 165.0 * scale;
      final localBedPinY = -22.0 * scale;
      final cosB = math.cos(-_bedAngleRad);
      final sinB = math.sin(-_bedAngleRad);
      final bedPin = Offset(
        hingeX + localBedPinX * cosB - localBedPinY * sinB,
        hingeY + localBedPinX * sinB + localBedPinY * cosB,
      );
      final hoistDx = bedPin.dx - chassisPin.dx;
      final hoistDy = bedPin.dy - chassisPin.dy;
      final hoistLen = math.max(
        24.0 * scale,
        math.sqrt(hoistDx * hoistDx + hoistDy * hoistDy),
      );
      final hoistAngle = math.atan2(hoistDy, hoistDx);

      canvas.save();
      canvas.translate(chassisPin.dx, chassisPin.dy);
      canvas.rotate(hoistAngle + math.pi / 2.0);
      final barrelH = hoistLen * 0.62;
      final rodH = hoistLen * 0.62;
      if (cylSprite != null) {
        cylSprite.render(
          canvas,
          position: Vector2(-12.0 * scale, -barrelH),
          size: Vector2(24.0 * scale, barrelH),
        );
      }
      if (rodSprite != null) {
        rodSprite.render(
          canvas,
          position: Vector2(-7.0 * scale, -hoistLen),
          size: Vector2(14.0 * scale, rodH),
        );
      }
      canvas.restore();

      // 5. Rear Bed Hinge Bracket
      if (hingeSprite != null) {
        hingeSprite.render(
          canvas,
          position: Vector2(hingeX - 15.0 * scale, hingeY - 15.0 * scale),
          size: Vector2(30.0 * scale, 30.0 * scale),
        );
      } else {
        canvas.drawCircle(
          Offset(hingeX, hingeY),
          6.0 * scale,
          Paint()..color = const Color(0xFF424A54),
        );
      }

      // 6. Steel Dump Body / Tipping Bed (512x247, aspect 2.07:1)
      if (bedSprite != null) {
        final bedW = 334.0 * scale;
        final bedH = 161.0 * scale;

        canvas.save();
        canvas.translate(hingeX, hingeY);
        canvas.rotate(-_bedAngleRad); // Tip bed upward around rear hinge pin

        // Render carried soil/gravel inside the bed cavity before body panel overlay
        if (_cargoVolume > 0) {
          final fillH = (bedH * 0.42) * cargoFillRatio;
          final soilColor = _cargoMaterialType == 'soil'
              ? const Color(0xFF8D6E63)
              : const Color(0xFF78909C);
          final fillPaint = Paint()..color = soilColor;
          final path = Path()
            ..moveTo(-10.0 * scale, -bedH * 0.62)
            ..lineTo(bedW * 0.66, -bedH * 0.62)
            ..lineTo(bedW * 0.56, -bedH * 0.62 - fillH)
            ..lineTo(10.0 * scale, -bedH * 0.62 - fillH)
            ..close();
          canvas.drawPath(path, fillPaint);
        }

        // Clip tiny stray fragment in bottom-right corner (x > 475/512, y > 178/247)
        final bedLeft = -50.0 * scale;
        final bedTop = -bedH + 10.0 * scale;
        final clipPath = Path()
          ..addRect(Rect.fromLTWH(bedLeft, bedTop, bedW, bedH * (178.0 / 247.0)))
          ..addRect(
            Rect.fromLTWH(
              bedLeft,
              bedTop + bedH * (178.0 / 247.0),
              bedW * (475.0 / 512.0),
              bedH * (69.0 / 247.0) + 1.0,
            ),
          );
        canvas.save();
        canvas.clipPath(clipPath);
        bedSprite.render(
          canvas,
          position: Vector2(bedLeft, bedTop),
          size: Vector2(bedW, bedH),
        );
        canvas.restore();

        // Hinged Tailgate Flap Accent (opens outward as bed tips)
        final tailgateAngle = math.sin(_bedAngleRad * 1.6) * 0.45;
        if (tailgateAngle.abs() > 0.02) {
          canvas.save();
          canvas.translate(bedLeft + 18.0 * scale, bedTop + 26.0 * scale);
          canvas.rotate(tailgateAngle);
          if (tailgateSprite != null) {
            tailgateSprite.render(
              canvas,
              position: Vector2(-8.0 * scale, 0),
              size: Vector2(16.0 * scale, bedH * 0.68),
            );
          } else {
            canvas.drawRRect(
              RRect.fromRectAndRadius(
                Rect.fromLTWH(-4.0 * scale, 0, 8.0 * scale, bedH * 0.68),
                const Radius.circular(2.0),
              ),
              Paint()..color = const Color(0xFFD9931E),
            );
          }
          canvas.restore();
        }

        canvas.restore();
      }

      // 7. Render Clearly Separated Rear Tandem Wheels & Front Steering Wheel (touching y = 0)
      final rearWheelSprite = rWheelSprite ?? fWheelSprite!;
      renderWheel(rearWheelSprite, cfg.axleOffsetsX[0]);
      renderWheel(rearWheelSprite, cfg.axleOffsetsX[1]);
      renderWheel(fWheelSprite ?? rearWheelSprite, cfg.axleOffsetsX[2]);
    } else {
      // Procedural Scaffolding Fallback
      final paint = Paint()..color = Colors.amber;
      canvas.drawRect(Rect.fromLTWH(-120, -60, 240, 50), paint);

      final wheelPaint = Paint()..color = Colors.black87;
      canvas.drawCircle(Offset(-70, -10), 20, wheelPaint);
      canvas.drawCircle(Offset(70, -10), 20, wheelPaint);
    }

    // 7. Debug Overlay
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
      textPainter.paint(canvas, Offset(-150, -220));
    }

    canvas.restore();
  }
}
