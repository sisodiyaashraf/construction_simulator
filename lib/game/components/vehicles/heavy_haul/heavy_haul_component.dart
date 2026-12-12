import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../construction_object/physics/construction_object_physical_state.dart';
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
  })  : _linearVelocity = 0.0,
        _truckWheelAngleRad = 0.0,
        _trailerWheelAngleRad = 0.0,
        _articulationAngleRad = 0.0,
        _rampDeployRatio = 0.0,
        _isCargoLoaded = false,
        _isCargoSecured = false,
        super(
          position: position ?? Vector2(1200.0, GameConstants.groundSurfaceY),
          size: Vector2(620.0, 160.0),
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
  double _truckWheelAngleRad;
  double _trailerWheelAngleRad;
  double _articulationAngleRad; // -0.45 rad to +0.45 radfifth-wheel hitch articulation
  double _rampDeployRatio; // 0.0 (raised) to 1.0 (extended to ground)

  // Secured Transported Equipment Cargo
  bool _isCargoLoaded;
  bool _isCargoSecured;
  ConstructionObjectPhysicalState? carriedEquipment;

  // Input States
  HeavyHaulOperatorInput input = HeavyHaulOperatorInput();

  static const double truckWheelRadiusPx = 22.0;
  static const double trailerWheelRadiusPx = 18.0;
  static const double maxArticulationRad = 0.45; // ~25.8° max hitch angle

  double get linearVelocity => _linearVelocity;
  double get truckWheelAngleRad => _truckWheelAngleRad;
  double get trailerWheelAngleRad => _trailerWheelAngleRad;
  double get articulationAngleRad => _articulationAngleRad;
  double get articulationAngleDegrees => (_articulationAngleRad * 180.0 / math.pi);
  double get rampDeployRatio => _rampDeployRatio;
  bool get isRampFullyDeployed => _rampDeployRatio > 0.85;
  bool get isCargoLoaded => _isCargoLoaded;
  bool get isCargoSecured => _isCargoSecured;

  /// Calculates exact world coordinate of Lowboy trailer loading deck center.
  Vector2 computeLowboyDeckWorld() {
    final hitchX = position.x - 90.0 * 0.55;
    final hitchY = position.y - 45.0 * 0.55;
    final deckX = hitchX - 160.0 * 0.55 * math.cos(_articulationAngleRad);
    final deckY = hitchY - 160.0 * 0.55 * math.sin(_articulationAngleRad);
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
    if (!isRampFullyDeployed || !_isCargoLoaded || _isCargoSecured) return false;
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
  }) {
    _articulationAngleRad = articulationRad.clamp(-maxArticulationRad, maxArticulationRad);
    _rampDeployRatio = rampRatio.clamp(0.0, 1.0);
    _isCargoLoaded = cargoLoaded;
    _isCargoSecured = cargoSecured;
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
        _linearVelocity = math.min(targetVel, _linearVelocity + acceleration * dt);
      } else if (_linearVelocity > targetVel) {
        _linearVelocity = math.max(targetVel, _linearVelocity - acceleration * dt);
      }
    }

    // Enforce world bounds
    position.x = (position.x + _linearVelocity * dt).clamp(minWorldX, maxWorldX);
    position.y = groundY;

    // 3. Articulated Coupling Kinematics
    if (input.steerLeft) {
      _articulationAngleRad = math.min(maxArticulationRad, _articulationAngleRad + 0.6 * dt);
    } else if (input.steerRight) {
      _articulationAngleRad = math.max(-maxArticulationRad, _articulationAngleRad - 0.6 * dt);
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

    final scale = 0.55;

    final chassisSprite = componentSprites?['heavyhaul_chassis'];
    final cabSprite = componentSprites?['heavyhaul_cab'];
    final truckWheelSprite = componentSprites?['heavyhaul_wheel'];
    final deckSprite = componentSprites?['lowboy_deck'];
    final gooseneckSprite = componentSprites?['lowboy_gooseneck'];
    final rampSprite = componentSprites?['lowboy_ramp'];
    final trailerWheelSprite = componentSprites?['lowboy_wheel'];

    if (chassisSprite != null) {
      // --- PART A: HEAVY HAUL TRACTOR TRUCK ---
      // 1. Truck Wheels
      void renderTruckWheel(Sprite s, double offsetX, double offsetY) {
        canvas.save();
        canvas.translate(offsetX, offsetY);
        canvas.rotate(_truckWheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-22.5 * scale, -22.5 * scale),
          size: Vector2(45 * scale, 45 * scale),
        );
        canvas.restore();
      }

      renderTruckWheel(truckWheelSprite!, -60 * scale, -20 * scale); // Rear axle 1
      renderTruckWheel(truckWheelSprite, -15 * scale, -20 * scale);  // Rear axle 2
      renderTruckWheel(truckWheelSprite, 80 * scale, -20 * scale);   // Front steering axle

      // 2. Truck Chassis
      chassisSprite.render(
        canvas,
        position: Vector2(-80 * scale, -50 * scale),
        size: Vector2(200 * scale, 40 * scale),
      );

      // 3. Truck Cabin
      if (cabSprite != null) {
        cabSprite.render(
          canvas,
          position: Vector2(20 * scale, -120 * scale),
          size: Vector2(90 * scale, 90 * scale),
        );
      }

      // --- PART B: ARTICULATED LOWBOY TRAILER ---
      // Fifth-wheel hitch pivot joint at x = -50*scale, y = -40*scale
      canvas.save();
      canvas.translate(-50 * scale, -40 * scale);
      canvas.rotate(-_articulationAngleRad);

      // Gooseneck Coupler
      if (gooseneckSprite != null) {
        gooseneckSprite.render(
          canvas,
          position: Vector2(-80 * scale, -30 * scale),
          size: Vector2(100 * scale, 50 * scale),
        );
      }

      // Lowboy Deck Frame
      if (deckSprite != null) {
        deckSprite.render(
          canvas,
          position: Vector2(-300 * scale, -30 * scale),
          size: Vector2(250 * scale, 45 * scale),
        );
      }

      // Trailer Axle Group & Wheels
      void renderTrailerWheel(Sprite s, double offsetX, double offsetY) {
        canvas.save();
        canvas.translate(offsetX, offsetY);
        canvas.rotate(_trailerWheelAngleRad);
        s.render(
          canvas,
          position: Vector2(-18 * scale, -18 * scale),
          size: Vector2(36 * scale, 36 * scale),
        );
        canvas.restore();
      }

      final trWheel = trailerWheelSprite ?? truckWheelSprite;
      renderTrailerWheel(trWheel, -280 * scale, -10 * scale);
      renderTrailerWheel(trWheel, -240 * scale, -10 * scale);
      renderTrailerWheel(trWheel, -200 * scale, -10 * scale);

      // Hydraulic Loading Ramps
      if (rampSprite != null) {
        canvas.save();
        final deployY = _rampDeployRatio * 20.0 * scale;
        canvas.translate(-300 * scale, -15 * scale + deployY);
        canvas.rotate(_rampDeployRatio * 0.3);
        rampSprite.render(
          canvas,
          position: Vector2(-70 * scale, 0),
          size: Vector2(70 * scale, 30 * scale),
        );
        canvas.restore();
      }

      // Render Transported Secured Equipment Cargo
      if (_isCargoLoaded) {
        final cargoPaint = Paint()..color = _isCargoSecured ? const Color(0xFF2E7D32) : const Color(0xFFC62828);
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(-230 * scale, -65 * scale, 120 * scale, 45 * scale),
            const Radius.circular(4),
          ),
          cargoPaint,
        );

        // Tie-Down Straps when secured
        if (_isCargoSecured) {
          final strapPaint = Paint()
            ..color = Colors.amber
            ..strokeWidth = 3.0 * scale;
          canvas.drawLine(Offset(-220 * scale, -65 * scale), Offset(-210 * scale, -20 * scale), strapPaint);
          canvas.drawLine(Offset(-130 * scale, -65 * scale), Offset(-120 * scale, -20 * scale), strapPaint);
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
          text: 'HEAVY HAUL TRUCK + LOWBOY TRAILER | Speed: ${_linearVelocity.toStringAsFixed(1)} px/s\n'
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
