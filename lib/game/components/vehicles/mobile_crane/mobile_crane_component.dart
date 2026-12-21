import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../construction_object/physics/construction_object_physical_state.dart';
import '../vehicle_scale_config.dart';
import 'mobile_crane_operator_input.dart';
import 'mobile_crane_v5_geometry.dart';
import 'mobile_crane_v5_parts.dart';

/// Modular Mobile Crane V5 vehicle component featuring independent 5-axle
/// carrier, 4 hydraulic outrigger assemblies, slewing upper superstructure,
/// multi-section telescopic boom, luffing hydraulic cylinder & piston,
/// rotating winch drum, dynamic wire rope route, and hook block + lifting hook.
class MobileCraneComponent extends PositionComponent {
  MobileCraneComponent({
    Vector2? position,
    super.priority = 4,
    Map<String, Sprite>? componentSprites,
    this.maxSpeed = 135.0,
    this.acceleration = 170.0,
    this.deceleration = 250.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    double? groundY,
    this.showDebugOverlay = false,
  })  : groundY = groundY ?? position?.y ?? GameConstants.groundSurfaceY,
        _componentSprites = componentSprites,
        _linearVelocity = 0.0,
        _wheelAngleRad = 0.0,
        _superstructureRotationRad = 0.0,
        _boomPitchRad = 0.30,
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
        ) {
    _rebuildModularRig();
  }

  Map<String, Sprite>? _componentSprites;
  Map<String, Sprite>? get componentSprites => _componentSprites;
  Map<String, Sprite>? get activeSprites => _componentSprites;

  final double maxSpeed;
  final double acceleration;
  final double deceleration;
  final double minWorldX;
  final double maxWorldX;
  final double groundY;
  bool showDebugOverlay;
  bool isVisible = true;

  MobileCraneV5AssemblyRoot? _assemblyRoot;
  MobileCraneV5CarrierGroup? _carrierGroup;
  MobileCraneV5UpperStructureGroup? _upperGroup;

  bool get hasModularRig => _assemblyRoot != null;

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
  double _boomPitchRad; // 0.10 rad to 1.10 rad
  double _boomExtensionRatio; // 0.0 (retracted) to 1.0 (fully extended)
  double _cableLengthPx; // 30.0 px (winch up) to 160.0 px (winch down)

  // Outrigger Stabilizer State
  double _outriggerDeployRatio; // 0.0 (raised) to 1.0 (deployed)

  // Suspended Lifted Cargo
  ConstructionObjectPhysicalState? suspendedCargo;

  // Input States
  MobileCraneOperatorInput input = MobileCraneOperatorInput();

  static double get wheelRadiusPx =>
      VehicleScaleConfig.mobileCrane.frontWheelRadiusPx;
  static const double maxBoomExtensionStrokePx =
      MobileCraneV5GeometrySpec.totalMaxStrokeMasterPx *
      MobileCraneV5GeometrySpec.worldScale;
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

  /// Replaces resolved V5 sprites after deferred on-demand loading.
  void applyResolvedSprites(Map<String, Sprite> sprites) {
    _componentSprites = sprites;
    _rebuildModularRig();
  }

  void _rebuildModularRig() {
    _assemblyRoot?.removeFromParent();
    _assemblyRoot = null;
    _carrierGroup = null;
    _upperGroup = null;

    final sprites = _componentSprites;
    if (sprites == null ||
        sprites['v5_carrier_chassis'] == null ||
        sprites['v5_boom_base'] == null ||
        sprites['v5_outrigger_leg'] == null ||
        sprites['v5_outrigger_footpad'] == null) {
      return;
    }

    final root = MobileCraneV5AssemblyRoot(
      position: Vector2(size.x / 2.0, size.y),
    );
    final carrier = MobileCraneV5CarrierGroup(sprites: sprites, priority: 10);
    final upper = MobileCraneV5UpperStructureGroup(
      sprites: sprites,
      priority: 20,
    );

    root.addAll([carrier, upper]);
    add(root);

    _assemblyRoot = root;
    _carrierGroup = carrier;
    _upperGroup = upper;
    _syncVisualRig();
  }

  void _syncVisualRig() {
    _carrierGroup?.updatePose(
      wheelAngleRad: _wheelAngleRad,
      outriggerDeployRatio: _outriggerDeployRatio,
    );
    _upperGroup?.updatePose(
      slewRad: _superstructureRotationRad,
      boomPitchRad: _boomPitchRad,
      boomExtensionRatio: _boomExtensionRatio,
      cableLengthPx: _cableLengthPx,
      cargo: suspendedCargo,
    );
  }

  /// Calculates exact world coordinates of the lifting hook tip matching
  /// the V5 boom-head pulley route and slewing deck transform.
  Vector2 computeHookTipWorld() {
    const s = MobileCraneV5GeometrySpec.worldScale;
    final slewShiftX =
        math.sin(_superstructureRotationRad) *
        MobileCraneV5GeometrySpec.slewMaxVisualShiftMasterPx *
        s;
    final boomPivotX =
        position.x +
        (MobileCraneV5GeometrySpec.boomPivotMasterX -
                MobileCraneV5GeometrySpec.masterOriginX) *
            s +
        slewShiftX;
    final boomPivotY =
        position.y +
        (MobileCraneV5GeometrySpec.boomPivotMasterY -
                MobileCraneV5GeometrySpec.masterGroundY) *
            s;

    final totalStroke =
        _boomExtensionRatio.clamp(0.0, 1.0) *
        MobileCraneV5GeometrySpec.totalMaxStrokeMasterPx;
    final headCenterX =
        ((MobileCraneV5GeometrySpec.headBottomSheaveLeftLocalX +
                    MobileCraneV5GeometrySpec.headBottomSheaveRightLocalX) *
                0.5 +
            totalStroke) *
        s;
    final headCenterY =
        MobileCraneV5GeometrySpec.headBottomSheaveLeftLocalY * s;

    final cosB = math.cos(-_boomPitchRad);
    final sinB = math.sin(-_boomPitchRad);
    final sheaveWorldX = boomPivotX + headCenterX * cosB - headCenterY * sinB;
    final sheaveWorldY = boomPivotY + headCenterX * sinB + headCenterY * cosB;

    final hookBottomOffset =
        (MobileCraneV5GeometrySpec.liftingHookOffsetFromBlockY -
            MobileCraneV5GeometrySpec.hookBlockPivotLocalY +
            100.0) *
        s;
    return Vector2(
      sheaveWorldX,
      sheaveWorldY + _cableLengthPx + hookBottomOffset,
    );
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
    double pitchRad = 0.30,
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
    _syncVisualRig();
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
      if (_outriggerDeployRatio >= 1.0) {
        input.deployOutriggers = false;
      }
    } else if (input.retractOutriggers) {
      _outriggerDeployRatio = math.max(0.0, _outriggerDeployRatio - 1.2 * dt);
      if (_outriggerDeployRatio <= 0.0) {
        input.retractOutriggers = false;
      }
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

    _syncVisualRig();
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    if (showDebugOverlay) {
      canvas.save();
      canvas.translate(size.x / 2.0, size.y);
      final hookTip = computeHookTipWorld();
      final textPainter = TextPainter(
        text: TextSpan(
          text:
              'MOBILE CRANE V5 | Speed: ${_linearVelocity.toStringAsFixed(1)} px/s\n'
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
      textPainter.paint(canvas, const Offset(-160, -220));
      canvas.restore();
    }
  }
}
