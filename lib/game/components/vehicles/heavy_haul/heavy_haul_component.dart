import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../construction_object/physics/construction_object_physical_state.dart';
import '../vehicle_scale_config.dart';
import 'heavy_haul_operator_input.dart';
import 'heavy_haul_tractor_component.dart';
import 'lowboy_cargo_type.dart';
import 'lowboy_trailer_component.dart';

/// Modular Heavy Haul Truck + Lowboy Trailer articulated vehicle component combination controller.
///
/// Coordinates [HeavyHaulTractorComponent] and [LowboyTrailerComponent] as ONE connected transportation unit
/// featuring fifth-wheel articulation, reversing kinematics, hydraulic loading ramps, and secure cargo transport.
class HeavyHaulComponent extends PositionComponent {
  HeavyHaulComponent({
    Vector2? position,
    super.priority = 4,
    Map<String, Sprite>? componentSprites,
    this.maxSpeed = 130.0,
    this.acceleration = 160.0,
    this.deceleration = 240.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.showDebugOverlay = false,
  }) : _componentSprites = componentSprites,
       _linearVelocity = 0.0,
       _truckWheelAngleRad = 0.0,
       _trailerWheelAngleRad = 0.0,
       _articulationAngleRad = 0.0,
       _rampDeployRatio = 0.0,
       _isCargoLoaded = false,
       _isCargoSecured = false,
       _selectedCargoType = LowboyCargoType.compactExcavator,
       _cargoAnimProgress = 1.0,
       _isCargoTransitioning = false,
       _isUnloadingTransition = false,
       tractorComponent = HeavyHaulTractorComponent(
         componentSprites: componentSprites,
       ),
       trailerComponent = LowboyTrailerComponent(
         componentSprites: componentSprites,
       ),
       super(
         position: position ?? Vector2(1200.0, GameConstants.groundSurfaceY),
         size: Vector2(
           VehicleScaleConfig.heavyHaul.componentWidth,
           VehicleScaleConfig.heavyHaul.componentHeight,
         ),
         anchor: Anchor.bottomCenter,
       );

  Map<String, Sprite>? _componentSprites;
  Map<String, Sprite>? get componentSprites => _componentSprites;
  Map<String, Sprite>? get activeSprites => _componentSprites;
  bool get hasResolvedSprites =>
      _componentSprites != null && _componentSprites!.isNotEmpty;

  void applyResolvedSprites(Map<String, Sprite> sprites) {
    _componentSprites = sprites;
    tractorComponent.componentSprites = sprites;
    trailerComponent.componentSprites = sprites;
  }

  final HeavyHaulTractorComponent tractorComponent;
  final LowboyTrailerComponent trailerComponent;

  static const double reverseSpeedRatio = 0.58;
  static const double reverseAccelerationRatio = 0.75;

  final double maxSpeed;
  final double acceleration;
  final double deceleration;
  double get reverseMaxSpeed => maxSpeed * reverseSpeedRatio;
  double get reverseAcceleration => acceleration * reverseAccelerationRatio;
  final double minWorldX;
  final double maxWorldX;
  double groundY;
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
  _articulationAngleRad; // -0.45 rad to +0.45 rad fifth-wheel hitch articulation
  double _rampDeployRatio; // 0.0 (raised) to 1.0 (extended to ground)

  // Secured Transported Equipment Cargo
  LowboyCargoType _selectedCargoType;
  bool _isCargoLoaded;
  bool _isCargoSecured;
  double _cargoAnimProgress; // 0.0 (ground exit) to 1.0 (deck anchor)
  bool _isCargoTransitioning;
  bool _isUnloadingTransition;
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
  bool get isRampFullyDeployed => _rampDeployRatio >= 0.999;
  bool get isCargoLoaded => _isCargoLoaded;
  bool get isCargoSecured => _isCargoSecured;
  bool get isCargoTransitioning => _isCargoTransitioning;
  LowboyCargoType get selectedCargoType => _selectedCargoType;

  /// Authoritative Transport Safety Interlock:
  /// Movement permitted ONLY when ramps are fully stowed AND (trailer is empty OR cargo is secured).
  bool get isTransportMovementAllowed {
    if (_rampDeployRatio > 1e-4) return false;
    if (_isCargoLoaded && !_isCargoSecured) return false;
    if (_isCargoTransitioning) return false;
    return true;
  }

  /// Active safety interlock feedback when movement is attempted while blocked.
  String? get activeInterlockWarning {
    if (input.brake || (!input.moveForward && !input.moveReverse)) {
      return null;
    }
    if (_rampDeployRatio > 1e-4) {
      return 'RAISE RAMPS BEFORE MOVING';
    }
    if (_isCargoLoaded && !_isCargoSecured) {
      return 'SECURE CARGO BEFORE MOVING';
    }
    return null;
  }

  static const double masterScale = 0.20;

  /// Calculates exact world coordinate of Lowboy trailer loading deck center.
  Vector2 computeLowboyDeckWorld() {
    const s = 0.30;
    final hitchX = position.x - 84.0 * s;
    final hitchY = position.y - (1098.0 - 840.0) * s;

    final dxLocal = (740.0 - 1470.0) * s;
    final dyLocal = (976.0 - 840.0) * s;

    final rot = -_articulationAngleRad;
    final cosT = math.cos(rot);
    final sinT = math.sin(rot);

    final deckX = hitchX + dxLocal * cosT - dyLocal * sinT;
    final deckY = hitchY + dxLocal * sinT + dyLocal * cosT;
    return Vector2(deckX, deckY);
  }

  /// Selects cargo type for lowboy loading.
  bool selectCargoType(LowboyCargoType type) {
    if (_isCargoLoaded || _isCargoTransitioning) return false;
    _selectedCargoType = type;
    trailerComponent.cargoType = type;
    return true;
  }

  /// Cycles through available cargo types when trailer is empty.
  void cycleCargoType() {
    if (_isCargoLoaded || _isCargoTransitioning) return;
    final nextIndex =
        (_selectedCargoType.index + 1) % LowboyCargoType.values.length;
    selectCargoType(LowboyCargoType.values[nextIndex]);
  }

  /// Loads equipment onto lowboy deck with smooth ramp transition animation.
  bool loadEquipmentCargo(ConstructionObjectPhysicalState equipment) {
    if (!isRampFullyDeployed || _isCargoLoaded) {
      return false;
    }
    if (_linearVelocity.abs() > 0.1) return false;

    _isCargoLoaded = true;
    carriedEquipment = equipment;
    _isCargoTransitioning = true;
    _isUnloadingTransition = false;
    _cargoAnimProgress = 0.0;
    return true;
  }

  /// Toggles tie-down restraints to secure cargo for transportation.
  bool toggleCargoSecuring(bool secure) {
    if (!_isCargoLoaded) return false;
    _isCargoSecured = secure;
    trailerComponent.isCargoSecured = secure;
    return true;
  }

  /// Unloads equipment off lowboy deck with smooth ramp transition animation.
  bool unloadEquipmentCargo() {
    if (!isRampFullyDeployed || !_isCargoLoaded || _isCargoSecured) {
      return false;
    }
    if (_linearVelocity.abs() > 0.1) return false;

    _isCargoLoaded = false;
    carriedEquipment = null;
    _isCargoTransitioning = true;
    _isUnloadingTransition = true;
    _cargoAnimProgress = 1.0;
    return true;
  }

  /// Restores kinematic states for persistence.
  void restoreKinematicState({
    double articulationRad = 0.0,
    double rampRatio = 0.0,
    bool cargoLoaded = false,
    bool cargoSecured = false,
    LowboyCargoType? cargoType,
    ConstructionObjectPhysicalState? equipment,
  }) {
    _articulationAngleRad = articulationRad.clamp(
      -maxArticulationRad,
      maxArticulationRad,
    );
    _rampDeployRatio = rampRatio <= 1e-4
        ? 0.0
        : (rampRatio >= 0.999 ? 1.0 : rampRatio.clamp(0.0, 1.0));
    _selectedCargoType = cargoType ?? LowboyCargoType.compactExcavator;
    trailerComponent.cargoType = _selectedCargoType;
    _isCargoLoaded = cargoLoaded;
    _isCargoSecured = cargoLoaded ? cargoSecured : false;
    trailerComponent.isCargoLoaded = _isCargoLoaded;
    trailerComponent.isCargoSecured = _isCargoSecured;
    _cargoAnimProgress = cargoLoaded ? 1.0 : 0.0;
    _isCargoTransitioning = false;
    carriedEquipment = cargoLoaded ? equipment : null;
  }

  /// Stops motion, clears held inputs, detaches cargo, and lowers articulation on reset.
  void resetForWorldReset() {
    input.releaseAll();
    _linearVelocity = 0.0;
    restoreKinematicState();
  }

  double _terrainGradeRad = 0.0;
  double get currentTerrainGradeRad => _terrainGradeRad;
  void setTerrainGradeAngle(double gradeRad) {
    _terrainGradeRad = gradeRad.clamp(-0.14, 0.14);
  }

  @override
  void update(double dt) {
    super.update(dt);
    final safeDt = GameConstants.clampPhysicsDt(dt);
    if (safeDt <= 0.0) return;
    angle += (_terrainGradeRad - angle) * math.min(1.0, safeDt * 12.0);

    // 1. Cargo Transition Animation Lifecycle
    if (_isCargoTransitioning) {
      if (!_isUnloadingTransition) {
        // Loading: 0.0 -> 1.0
        _cargoAnimProgress = math.min(1.0, _cargoAnimProgress + 1.5 * safeDt);
        if (_cargoAnimProgress >= 1.0) {
          _isCargoTransitioning = false;
        }
      } else {
        // Unloading: 1.0 -> 0.0
        _cargoAnimProgress = math.max(0.0, _cargoAnimProgress - 1.5 * safeDt);
        if (_cargoAnimProgress <= 0.0) {
          _isCargoTransitioning = false;
        }
      }
    }

    // 2. Hydraulic Loading Ramp Physics (Mechanical Interlock: Stationary Vehicle Required)
    final isMoving = _linearVelocity.abs() > 0.1;
    if (!isMoving && !_isCargoTransitioning) {
      if (input.deployRamps) {
        _rampDeployRatio = math.min(1.0, _rampDeployRatio + 1.0 * safeDt);
        if (_rampDeployRatio >= 0.999) {
          _rampDeployRatio = 1.0;
        }
      } else if (input.retractRamps) {
        _rampDeployRatio = math.max(0.0, _rampDeployRatio - 1.0 * safeDt);
        if (_rampDeployRatio <= 1e-4) {
          _rampDeployRatio = 0.0;
        }
      }
    }

    // Cargo Securing Toggle
    if (input.secureCargo) {
      toggleCargoSecuring(true);
    } else if (input.releaseCargo) {
      toggleCargoSecuring(false);
    }

    // 3. Drive Locomotion & Steering Physics (Strict Mechanical Interlock: Ramps stowed & Cargo secured)
    final canMove = isTransportMovementAllowed;
    double targetVel = 0.0;
    var activeAccel = acceleration;

    if (canMove) {
      if (input.moveForward && !input.brake) {
        targetVel = maxSpeed;
      } else if (input.moveReverse && !input.brake) {
        targetVel = -reverseMaxSpeed;
        activeAccel = reverseAcceleration;
      }
    } else {
      // Interlock Active: Immediately zero out residual velocity & prohibit transport movement
      _linearVelocity = 0.0;
      targetVel = 0.0;
    }

    if (input.brake) {
      targetVel = 0.0;
      if (_linearVelocity > 0) {
        _linearVelocity = math.max(
          0.0,
          _linearVelocity - deceleration * safeDt,
        );
      } else if (_linearVelocity < 0) {
        _linearVelocity = math.min(
          0.0,
          _linearVelocity + deceleration * safeDt,
        );
      }
    } else {
      if (_linearVelocity < targetVel) {
        _linearVelocity = math.min(
          targetVel,
          _linearVelocity + activeAccel * safeDt,
        );
      } else if (_linearVelocity > targetVel) {
        _linearVelocity = math.max(
          targetVel,
          _linearVelocity - activeAccel * safeDt,
        );
      }
    }

    // Enforce world bounds
    position.x = (position.x + _linearVelocity * safeDt).clamp(
      minWorldX,
      maxWorldX,
    );
    position.y = groundY;

    // 4. Articulated Coupling Kinematics
    if (input.steerLeft) {
      _articulationAngleRad = math.min(
        maxArticulationRad,
        _articulationAngleRad + 0.6 * safeDt,
      );
    } else if (input.steerRight) {
      _articulationAngleRad = math.max(
        -maxArticulationRad,
        _articulationAngleRad - 0.6 * safeDt,
      );
    } else if (_linearVelocity.abs() > 0.1) {
      // Natural trailing alignment toward zero articulation when moving straight
      _articulationAngleRad *= math.pow(0.2, safeDt);
    }

    // Update wheel rotation
    if (_linearVelocity.abs() > 0.1) {
      _truckWheelAngleRad += (_linearVelocity / truckWheelRadiusPx) * safeDt;
      _trailerWheelAngleRad +=
          (_linearVelocity / trailerWheelRadiusPx) * safeDt;
    }
  }

  @override
  void render(Canvas canvas) {
    canvas.save();

    // Align canvas origin (0, 0) to bottom-center of vehicle at ground level (y = 0)
    canvas.translate(size.x / 2.0, size.y);

    const s = masterScale;
    final hitchY = (840.0 - 1098.0) * s; // -51.6 px relative to ground baseline

    if (_componentSprites != null && _componentSprites!.isNotEmpty) {
      // 1. Render Tractor Component
      canvas.save();
      canvas.translate(0.0, hitchY);
      tractorComponent.truckWheelAngleRad = _truckWheelAngleRad;
      tractorComponent.render(canvas);
      canvas.restore();

      // 2. Render Articulated Trailer Component
      canvas.save();
      canvas.translate(0.0, hitchY);
      canvas.rotate(-_articulationAngleRad);
      trailerComponent.trailerWheelAngleRad = _trailerWheelAngleRad;
      trailerComponent.rampDeployRatio = _rampDeployRatio;
      trailerComponent.cargoType = _selectedCargoType;
      trailerComponent.isCargoLoaded = _isCargoLoaded;
      trailerComponent.isCargoSecured = _isCargoSecured;
      trailerComponent.cargoAnimProgress = _cargoAnimProgress;
      trailerComponent.render(canvas);
      canvas.restore();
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
              'Cargo: ${_selectedCargoType.displayName} | Loaded: ${_isCargoLoaded ? "YES" : "NO"} | Secured: ${_isCargoSecured ? "SECURED (TIE-DOWNS ENGAGED)" : "UNSECURED"}',
          style: const TextStyle(
            color: Colors.limeAccent,
            fontSize: 10,
            fontFamily: 'monospace',
            backgroundColor: Colors.black87,
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      textPainter.paint(canvas, const Offset(-180, -160));
    }

    canvas.restore();
  }
}
