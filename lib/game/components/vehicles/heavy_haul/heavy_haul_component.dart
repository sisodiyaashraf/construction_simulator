import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../construction_object/physics/construction_object_physical_state.dart';
import '../vehicle_scale_config.dart';
import 'heavy_haul_operator_input.dart';

/// Modular Heavy Haul Truck + Lowboy Trailer articulated vehicle component.
///
/// Operates as ONE connected transportation combination featuring realistic fifth-wheel
/// articulation, reversing kinematics, hydraulic loading ramps, and secure cargo transport.
class HeavyHaulComponent extends PositionComponent {
  HeavyHaulComponent({
    Vector2? position,
    super.priority = 4,
    this.componentSprites,
    this.maxSpeed = 130.0,
    this.acceleration = 160.0,
    this.deceleration = 240.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.showDebugOverlay = false,
  }) : _linearVelocity = 0.0,
       _truckWheelAngleRad = 0.0,
       _trailerWheelAngleRad = 0.0,
       _articulationAngleRad = 0.0,
       _rampDeployRatio = 0.0,
       _isCargoLoaded = false,
       _isCargoSecured = false,
       super(
         position: position ?? Vector2(1200.0, GameConstants.groundSurfaceY),
         size: Vector2(
           VehicleScaleConfig.heavyHaul.componentWidth,
           VehicleScaleConfig.heavyHaul.componentHeight,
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
  double _truckWheelAngleRad;
  double _trailerWheelAngleRad;
  double
  _articulationAngleRad; // -0.45 rad to +0.45 radfifth-wheel hitch articulation
  double _rampDeployRatio; // 0.0 (raised) to 1.0 (extended to ground)

  // Secured Transported Equipment Cargo
  bool _isCargoLoaded;
  bool _isCargoSecured;
  ConstructionObjectPhysicalState? carriedEquipment;

  // Input States
  HeavyHaulOperatorInput input = HeavyHaulOperatorInput();

  static double get truckWheelRadiusPx =>
      VehicleScaleConfig.heavyHaul.frontWheelRadiusPx;
  static double get trailerWheelRadiusPx =>
      VehicleScaleConfig.heavyHaul.secondaryWheelRadiusPx;
  static const double maxArticulationRad = 0.45; // ~25.8° max hitch angle

  double get linearVelocity => _linearVelocity;
  double get truckWheelAngleRad => _truckWheelAngleRad;
  double get trailerWheelAngleRad => _trailerWheelAngleRad;
  double get articulationAngleRad => _articulationAngleRad;
  double get articulationAngleDegrees =>
      (_articulationAngleRad * 180.0 / math.pi);
  double get rampDeployRatio => _rampDeployRatio;
  bool get isRampFullyDeployed => _rampDeployRatio > 0.85;
  bool get isCargoLoaded => _isCargoLoaded;
  bool get isCargoSecured => _isCargoSecured;

  /// Calculates exact world coordinate of Lowboy trailer loading deck center.
  Vector2 computeLowboyDeckWorld() {
    const cfg = VehicleScaleConfig.heavyHaul;
    final s = cfg.renderScale;
    final hitchX = position.x + cfg.primaryPivotDesignOffset[0] * s;
    final hitchY = position.y - cfg.frontWheelRadiusPx - 22.0 * s;
    final deckOffset = 215.0 * s;
    final deckX = hitchX - deckOffset * math.cos(_articulationAngleRad);
    final deckY = hitchY - deckOffset * math.sin(_articulationAngleRad);
    return Vector2(deckX, deckY);
  }

  /// Loads equipment onto lowboy deck.
  bool loadEquipmentCargo(ConstructionObjectPhysicalState equipment) {
    if (!isRampFullyDeployed && !_isCargoLoaded) return false;
    _isCargoLoaded = true;
    carriedEquipment = equipment;
    return true;
  }

  /// Toggles tie-down restraints to secure cargo for transportation.
  bool toggleCargoSecuring(bool secure) {
    if (!_isCargoLoaded) return false;
    _isCargoSecured = secure;
    return true;
  }

  /// Unloads equipment off lowboy deck.
  bool unloadEquipmentCargo() {
    if (!isRampFullyDeployed || !_isCargoLoaded || _isCargoSecured) {
      return false;
    }
    _isCargoLoaded = false;
    carriedEquipment = null;
    return true;
  }

  /// Restores kinematic states for persistence.
  void restoreKinematicState({
    double articulationRad = 0.0,
    double rampRatio = 0.0,
    bool cargoLoaded = false,
    bool cargoSecured = false,
    ConstructionObjectPhysicalState? equipment,
  }) {
    _articulationAngleRad = articulationRad.clamp(
      -maxArticulationRad,
      maxArticulationRad,
    );
    _rampDeployRatio = rampRatio.clamp(0.0, 1.0);
    _isCargoLoaded = cargoLoaded;
    _isCargoSecured = cargoLoaded ? cargoSecured : false;
    carriedEquipment = cargoLoaded ? equipment : null;
  }

  /// Stops motion, clears held inputs, detaches cargo, and lowers articulation on reset.
  void resetForWorldReset() {
    input.releaseAll();
    _linearVelocity = 0.0;
    restoreKinematicState();
  }

  @override
  void update(double dt) {
    super.update(dt);

    // 1. Hydraulic Loading Ramp Physics
    if (input.deployRamps) {
      _rampDeployRatio = math.min(1.0, _rampDeployRatio + 1.0 * dt);
    } else if (input.retractRamps) {
      _rampDeployRatio = math.max(0.0, _rampDeployRatio - 1.0 * dt);
    }

    // Cargo Securing Toggle
    if (input.secureCargo) {
      toggleCargoSecuring(true);
    } else if (input.releaseCargo) {
      toggleCargoSecuring(false);
    }

    // 2. Drive Locomotion & Steering Physics (Drive speed is governed when ramps are down)
    double targetVel = 0.0;
    final speedCap = isRampFullyDeployed ? maxSpeed * 0.2 : maxSpeed;

    if (input.moveForward && !input.brake) {
      targetVel = speedCap;
    } else if (input.moveReverse && !input.brake) {
      targetVel = -speedCap;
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

    // Enforce world bounds
    position.x = (position.x + _linearVelocity * dt).clamp(
      minWorldX,
      maxWorldX,
    );
    position.y = groundY;

    // 3. Articulated Coupling Kinematics
    if (input.steerLeft) {
      _articulationAngleRad = math.min(
        maxArticulationRad,
        _articulationAngleRad + 0.6 * dt,
      );
    } else if (input.steerRight) {
      _articulationAngleRad = math.max(
        -maxArticulationRad,
        _articulationAngleRad - 0.6 * dt,
      );
    } else if (_linearVelocity.abs() > 0.1) {
      // Natural trailing alignment toward zero articulation when moving straight
      _articulationAngleRad *= math.pow(0.2, dt);
    }

    // Update wheel rotation
    if (_linearVelocity.abs() > 0.1) {
      _truckWheelAngleRad += (_linearVelocity / truckWheelRadiusPx) * dt;
      _trailerWheelAngleRad += (_linearVelocity / trailerWheelRadiusPx) * dt;
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();

    // Align canvas origin (0, 0) to bottom-center of vehicle at ground level (y = 0)
    canvas.translate(size.x / 2.0, size.y);

    const cfg = VehicleScaleConfig.heavyHaul;
    final scale = cfg.renderScale; // 0.95 calibrated semi + lowboy rig scale
    final wRadius = cfg.frontWheelRadiusPx; // 26.6 px -> 53.2 px tyre diameter
    final wheelCenterY = -wRadius;

    final chassisSprite = componentSprites?['heavyhaul_chassis'];
    final cabSprite = componentSprites?['heavyhaul_cab'];
    final truckWheelSprite = componentSprites?['heavyhaul_wheel'];
    final deckSprite = componentSprites?['lowboy_deck'];
    final gooseneckSprite = componentSprites?['lowboy_gooseneck'];
    final rampSprite = componentSprites?['lowboy_ramp'];
    final trailerWheelSprite = componentSprites?['lowboy_wheel'];

    if (chassisSprite != null) {
      // --- PART A: HEAVY HAUL TRACTOR TRUCK ---
      // 1. Truck Wheels - bottoms touching y = 0.0
      void renderTruckWheel(Sprite s, double offsetX) {
        canvas.save();
        canvas.translate(offsetX, wheelCenterY);
        canvas.rotate(_truckWheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-wRadius, -wRadius),
          size: Vector2(wRadius * 2.0, wRadius * 2.0),
        );
        canvas.restore();
      }

      renderTruckWheel(truckWheelSprite!, cfg.axleOffsetsX[0]); // Rear axle 1
      renderTruckWheel(truckWheelSprite, cfg.axleOffsetsX[1]); // Rear axle 2
      renderTruckWheel(truckWheelSprite, cfg.axleOffsetsX[2]); // Front steer axle

      // 2. Heavy Tractor Chassis Frame Rail
      chassisSprite.render(
        canvas,
        position: Vector2(-148 * scale, wheelCenterY - 34 * scale),
        size: Vector2(280 * scale, 44 * scale),
      );

      // 3. Heavy Sleeper Cab
      if (cabSprite != null) {
        cabSprite.render(
          canvas,
          position: Vector2(10 * scale, wheelCenterY - 122 * scale),
          size: Vector2(122 * scale, 122 * scale),
        );
      }

      // --- PART B: ARTICULATED LOWBOY TRAILER ---
      // Fifth-wheel hitch pivot centered over tractor rear tandem
      final hitchX = cfg.primaryPivotDesignOffset[0] * scale;
      final hitchY = wheelCenterY - 22 * scale;
      final trailerGroundY = -hitchY; // Exact ground surface line (y = 0) in hitch space
      final trWheelDiameter = cfg.secondaryWheelDiameterPx; // 43.7 px
      final trWheelRadius = cfg.secondaryWheelRadiusPx; // 21.85 px
      final trWheelCenterY = trailerGroundY - trWheelRadius;

      canvas.save();
      canvas.translate(hitchX, hitchY);
      canvas.rotate(-_articulationAngleRad);

      // Gooseneck Coupler (413x238 -> ~1.735:1) bridging fifth wheel to lowboy well
      if (gooseneckSprite != null) {
        gooseneckSprite.render(
          canvas,
          position: Vector2(-124 * scale, -22 * scale),
          size: Vector2(146 * scale, 84 * scale),
        );
      }

      // Lowboy Structural Deck Beam (512x61 -> ~8.39:1) sitting cleanly over tri-axles
      final deckTopY = trWheelCenterY - trWheelRadius - 14 * scale;
      if (deckSprite != null) {
        deckSprite.render(
          canvas,
          position: Vector2(-360 * scale, deckTopY),
          size: Vector2(285 * scale, 34 * scale),
        );
      }

      // Trailer Tri-Axle Bogies & True Circular Wheels grounded cleanly at y = 0.0
      void renderTrailerWheel(Sprite s, double offsetX, double offsetY) {
        canvas.save();
        canvas.translate(offsetX, offsetY);
        canvas.rotate(_trailerWheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-trWheelRadius, -trWheelRadius),
          size: Vector2(trWheelDiameter, trWheelDiameter),
        );
        canvas.restore();
      }

      final trWheel = trailerWheelSprite ?? truckWheelSprite;
      for (final axleX in cfg.secondaryAxleOffsetsX) {
        renderTrailerWheel(trWheel, axleX, trWheelCenterY);
      }

      // Hydraulic Loading Ramps (257x66 -> anchored cleanly onto trailer rear deck hinge)
      if (rampSprite != null) {
        canvas.save();
        final rampHingeY = trWheelCenterY - trWheelRadius + 5 * scale;
        canvas.translate(-342 * scale, rampHingeY);
        canvas.rotate(-_rampDeployRatio * 0.44);
        rampSprite.render(
          canvas,
          position: Vector2(-88 * scale, -10 * scale),
          size: Vector2(98 * scale, 25 * scale),
        );
        canvas.restore();
      }

      // Render Transported Equipment Cargo directly on trailer deck top
      if (_isCargoLoaded) {
        final cargoPaint = Paint()
          ..color = _isCargoSecured
              ? const Color(0xFF2E7D32)
              : const Color(0xFFC62828);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(-250 * scale, deckTopY - 48 * scale, 128 * scale, 48 * scale),
            const Radius.circular(4),
          ),
          cargoPaint,
        );

        // Tie-Down Straps when secured
        if (_isCargoSecured) {
          final strapPaint = Paint()
            ..color = Colors.amber
            ..strokeWidth = 3.0 * scale;
          canvas.drawLine(Offset(-240 * scale, deckTopY - 48 * scale), Offset(-226 * scale, deckTopY), strapPaint);
          canvas.drawLine(Offset(-136 * scale, deckTopY - 48 * scale), Offset(-122 * scale, deckTopY), strapPaint);
        }
      }

      canvas.restore(); // Restore Articulated Trailer
    } else {
      // Procedural Fallback
      final paint = Paint()..color = Colors.amber;
      canvas.drawRect(Rect.fromLTWH(-200, -50, 400, 40), paint);
    }

    // 4. Debug Overlay
    if (showDebugOverlay) {
      final textPainter = TextPainter(
        text: TextSpan(
          text:
              'HEAVY HAUL TRUCK + LOWBOY TRAILER | Speed: ${_linearVelocity.toStringAsFixed(1)} px/s\n'
              'Articulation Angle: ${articulationAngleDegrees.toStringAsFixed(1)}° | Ramps: ${(_rampDeployRatio * 100).toStringAsFixed(0)}%\n'
              'Cargo Loaded: ${_isCargoLoaded ? "YES" : "NO"} | Secured: ${_isCargoSecured ? "SECURED (TIE-DOWNS ENGAGED)" : "UNSECURED"}',
          style: const TextStyle(
            color: Colors.limeAccent,
            fontSize: 10,
            fontFamily: 'monospace',
            backgroundColor: Colors.black87,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, Offset(-180, -160));
    }

    canvas.restore();
  }
}
