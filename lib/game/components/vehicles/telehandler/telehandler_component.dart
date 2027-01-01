import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../../../data/repositories/game_asset_repository.dart';
import '../../../construction_game.dart';
import '../../construction_object/physics/construction_object_physical_state.dart';
import '../vehicle_scale_config.dart';
import 'telehandler_geometry.dart';
import 'telehandler_operator_input.dart';
import 'telehandler_parts.dart';

/// Modular Telehandler vehicle component assembled strictly from the 19 Phase
/// 13.1/13.2 approved lateral sprites, supporting forward/reverse driving,
/// braking, independent wheel rotation kinetics, pivoting telescopic boom,
/// unstretched coaxial inner boom extension, 2-pin lift hydraulics, self-leveling
/// fork carriage with independent tilt, deployable front stabilizer outrigger,
/// pallet/rebar transport, and load-moment stability monitoring.
class TelehandlerComponent extends PositionComponent
    with HasGameReference<ConstructionGame> {
  TelehandlerComponent({
    Vector2? position,
    super.priority = 4,
    this.componentSprites,
    this.maxSpeed = 145.0,
    this.acceleration = 200.0,
    this.deceleration = 290.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.showDebugOverlay = false,
    this.showCalibrationOverlay = false,
  }) : super(
          position: position ?? Vector2(950.0, GameConstants.groundSurfaceY),
          size: Vector2(
            VehicleScaleConfig.telehandler.componentWidth,
            VehicleScaleConfig.telehandler.componentHeight,
          ),
          anchor: Anchor.bottomCenter,
        ) {
    if (componentSprites != null) {
      _rebuildModularRig();
    }
  }

  /// Preloaded vehicle component sprites injected by [ConstructionWorld].
  final Map<String, Sprite>? componentSprites;
  Map<String, Sprite>? _resolvedSprites;
  bool _isResolvingSprites = false;
  bool _rigBuilt = false;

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

      Future<Sprite> loadPath(String rel) async {
        final img = await images.load(rel);
        return Sprite(img);
      }

      _resolvedSprites = {
        GameAssetRepository.idTelehandlerChassis:
            await loadPath('vehicles/telehandler/body/telehandler_main_chassis.png'),
        GameAssetRepository.idTelehandlerCounterweight:
            await loadPath('vehicles/telehandler/body/telehandler_counterweight.png'),
        GameAssetRepository.idTelehandlerCab:
            await loadPath('vehicles/telehandler/cabin/telehandler_driver_cabin.png'),
        GameAssetRepository.idTelehandlerFrontWheel:
            await loadPath('vehicles/telehandler/wheels/telehandler_wheel_movement_cutout_01.png'),
        GameAssetRepository.idTelehandlerRearWheel:
            await loadPath('vehicles/telehandler/wheels/telehandler_wheel_movement_cutout_02.png'),
        GameAssetRepository.idTelehandlerFrontMudguard:
            await loadPath('vehicles/telehandler/mudguards/telehandler_front_mudguard.png'),
        GameAssetRepository.idTelehandlerRearMudguard:
            await loadPath('vehicles/telehandler/mudguards/telehandler_rear_mudguard.png'),
        GameAssetRepository.idTelehandlerBoomBase:
            await loadPath('vehicles/telehandler/boom/telehandler_boom_base.png'),
        GameAssetRepository.idTelehandlerBoomInner:
            await loadPath('vehicles/telehandler/boom/telehandler_boom_inner.png'),
        GameAssetRepository.idTelehandlerBoomHeadCoupler:
            await loadPath('vehicles/telehandler/boom/telehandler_boom_head_coupler.png'),
        GameAssetRepository.idTelehandlerBoomHydraulicCylinder:
            await loadPath('vehicles/telehandler/hydraulics/telehandler_boom_hydraulic_cylinder.png'),
        GameAssetRepository.idTelehandlerBoomHydraulicPiston:
            await loadPath('vehicles/telehandler/hydraulics/telehandler_boom_hydraulic_piston.png'),
        GameAssetRepository.idTelehandlerForkCarriage:
            await loadPath('vehicles/telehandler/attachments/telehandler_fork_carriage.png'),
        GameAssetRepository.idTelehandlerForkPair:
            await loadPath('vehicles/telehandler/attachments/telehandler_fork_pair.png'),
        GameAssetRepository.idTelehandlerOutrigger:
            await loadPath('vehicles/telehandler/attachments/telehandler_outrigger.png'),
        GameAssetRepository.idTelehandlerHeadlights:
            await loadPath('vehicles/telehandler/details/telehandler_headlights.png'),
        GameAssetRepository.idTelehandlerRearLights:
            await loadPath('vehicles/telehandler/details/telehandler_rear_lights.png'),
        GameAssetRepository.idTelehandlerRoofBeacon:
            await loadPath('vehicles/telehandler/details/telehandler_roof_beacon.png'),
        GameAssetRepository.idTelehandlerExhaustPipe:
            await loadPath('vehicles/telehandler/details/telehandler_exhaust_pipe.png'),
      };
      if (!_rigBuilt) {
        _rebuildModularRig();
      }
    } catch (e) {
      debugPrint('TelehandlerComponent sprite loading error: $e');
    } finally {
      _isResolvingSprites = false;
    }
  }

  /// Applies externally preloaded modular sprites (used when Level 5 assets
  /// are decoded on demand after booting on another vehicle).
  void applyResolvedSprites(Map<String, Sprite> sprites) {
    if (sprites.isEmpty) return;
    _resolvedSprites = sprites;
    if (!_rigBuilt) {
      _rebuildModularRig();
    }
  }

  static const double reverseSpeedRatio = 0.60;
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
  bool showCalibrationOverlay;

  bool isVisible = true;

  @override
  void renderTree(Canvas canvas) {
    if (!isVisible) return;
    super.renderTree(canvas);
  }

  // Modular Flame Child Hierarchy
  TelehandlerAssemblyRoot? assemblyRoot;
  TelehandlerChassisComponent? chassisPart;
  TelehandlerCounterweightComponent? counterweightPart;
  TelehandlerCabinComponent? cabinPart;
  TelehandlerFrontWheelComponent? frontWheelPart;
  TelehandlerRearWheelComponent? rearWheelPart;
  TelehandlerFrontMudguardComponent? frontMudguardPart;
  TelehandlerRearMudguardComponent? rearMudguardPart;
  TelehandlerHydraulicCylinderComponent? hydraulicCylinderPart;
  TelehandlerHydraulicPistonComponent? hydraulicPistonPart;
  TelehandlerOutriggerComponent? outriggerPart;
  TelehandlerHeadlightsComponent? headlightsPart;
  TelehandlerExhaustPipeComponent? exhaustPipePart;
  TelehandlerBoomAssemblyComponent? boomAssemblyPart;
  TelehandlerCalibrationOverlayComponent? calibrationOverlayPart;

  TelehandlerRearLightsComponent? get rearLightsPart =>
      counterweightPart?.rearLightsPart;
  TelehandlerRoofBeaconComponent? get roofBeaconPart =>
      cabinPart?.roofBeaconPart;
  TelehandlerBoomBaseComponent? get boomBasePart =>
      boomAssemblyPart?.boomBasePart;
  TelehandlerInnerBoomComponent? get innerBoomPart =>
      boomAssemblyPart?.innerBoomPart;
  TelehandlerBoomHeadComponent? get boomHeadPart =>
      boomAssemblyPart?.boomHeadPart;
  TelehandlerForkCarriageComponent? get forkCarriagePart =>
      boomAssemblyPart?.forkCarriagePart;
  TelehandlerForkPairComponent? get forkPairPart =>
      boomAssemblyPart?.forkCarriagePart.forkPairPart;

  // Kinematic State
  double _linearVelocity = 0.0;
  double _wheelAngleRad = 0.0;
  double _boomPitchRad = 0.0; // 0.0 (rest) to 0.85 rad (~49 deg raised)
  double _boomExtensionRatio = 0.0; // 0.0 (retracted) to 1.0 (+260 master px)
  double _forkTiltRad = 0.0; // -0.35 (tilt down) to +0.35 (tilt up)
  double _outriggerDeployRatio = 0.0; // 0.0 (stowed) to 1.0 (grounded)

  // Carried Payload State
  ConstructionObjectPhysicalState? _carriedPayload;
  bool hasDrivenForward = false;
  bool hasDrivenReverse = false;
  bool hasPitchedBoom = false;
  bool hasExtendedBoom = false;

  // Held Operator Inputs
  final TelehandlerOperatorInput input = TelehandlerOperatorInput();

  bool get isDrivingForward => input.isDrivingForward;
  set isDrivingForward(bool v) => input.isDrivingForward = v;

  bool get isDrivingReverse => input.isDrivingReverse;
  set isDrivingReverse(bool v) => input.isDrivingReverse = v;

  bool get isBraking => input.isBraking;
  set isBraking(bool v) => input.isBraking = v;

  bool get isRaisingBoom => input.isRaisingBoom;
  set isRaisingBoom(bool v) => input.isRaisingBoom = v;

  bool get isLoweringBoom => input.isLoweringBoom;
  set isLoweringBoom(bool v) => input.isLoweringBoom = v;

  bool get isExtendingBoom => input.isExtendingBoom;
  set isExtendingBoom(bool v) => input.isExtendingBoom = v;

  bool get isRetractingBoom => input.isRetractingBoom;
  set isRetractingBoom(bool v) => input.isRetractingBoom = v;

  bool get isTiltingForkUp => input.isTiltingForkUp;
  set isTiltingForkUp(bool v) => input.isTiltingForkUp = v;

  bool get isTiltingForkDown => input.isTiltingForkDown;
  set isTiltingForkDown(bool v) => input.isTiltingForkDown = v;

  bool get isDeployingOutriggers => input.isDeployingOutriggers;
  set isDeployingOutriggers(bool v) => input.isDeployingOutriggers = v;

  bool get isRetractingOutriggers => input.isRetractingOutriggers;
  set isRetractingOutriggers(bool v) => input.isRetractingOutriggers = v;

  static double get wheelRadiusPx =>
      VehicleScaleConfig.telehandler.frontWheelRadiusPx;
  static const double minBoomPitchRad = -0.04;
  static const double maxBoomPitchRad = 0.85;
  static const double boomPitchSpeedRadPerSec = 0.50;
  static const double boomExtensionSpeedPerSec = 0.70;
  static const double forkTiltSpeedRadPerSec = 0.75;
  static const double minForkTiltRad = -0.35;
  static const double maxForkTiltRad = 0.35;
  static const double outriggerSpeedPerSec = 1.25;

  double get linearVelocity => _linearVelocity;
  double get wheelAngleRad => _wheelAngleRad;
  double get boomPitchRad => _boomPitchRad;
  double get boomPitchDegrees => (_boomPitchRad * 180.0 / math.pi);
  double get boomExtensionRatio => _boomExtensionRatio;
  double get forkTiltRad => _forkTiltRad;
  double get forkTiltDegrees => (_forkTiltRad * 180.0 / math.pi);
  double get outriggerDeployRatio => _outriggerDeployRatio;
  bool get isOutriggerDeployed => _outriggerDeployRatio >= 0.5;

  /// Active safety interlock feedback when driving is attempted while blocked.
  String? get activeInterlockWarning {
    if (isOutriggerDeployed &&
        !isBraking &&
        (isDrivingForward != isDrivingReverse)) {
      return 'RETRACT OUTRIGGERS BEFORE DRIVING';
    }
    return null;
  }
  bool get isCarryingPayload => _carriedPayload != null;
  ConstructionObjectPhysicalState? get carriedPayload => _carriedPayload;
  bool get hasModularRig => _rigBuilt;

  set carriedPayload(ConstructionObjectPhysicalState? payload) {
    _carriedPayload = payload;
    _syncModularRigPose();
  }

  /// Calculates load moment stability ratio (`1.0` = caution, `1.2` = unsafe limit).
  double calculateLoadMoment() {
    if (_carriedPayload == null) return 0.0;
    const baseLoadMass = 1.2;
    final horizontalReach = 1.0 +
        _boomExtensionRatio * 1.45 * math.cos(_boomPitchRad.clamp(0.0, 1.0));
    final stabilizerMultiplier = isOutriggerDeployed ? 0.55 : 1.0;
    return baseLoadMass * horizontalReach * stabilizerMultiplier;
  }

  bool get isStabilityWarningActive => calculateLoadMoment() > 1.85;

  /// Computes exact world coordinates of the front fork tines tip.
  Vector2 computeForkTipWorld() {
    final localTip = TelehandlerGeometrySpec.computeForkTipLocal(
      boomPitchRad: _boomPitchRad,
      boomExtensionRatio: _boomExtensionRatio,
      forkTiltRad: _forkTiltRad,
    );
    return Vector2(position.x + localTip.x, position.y + localTip.y);
  }

  /// Releases all held operator inputs immediately.
  void releaseInputs() {
    input.releaseAll();
  }

  /// Stops motion, retracts boom & outriggers, and clears payload on mission reset.
  void resetForWorldReset() {
    releaseInputs();
    _linearVelocity = 0.0;
    _boomPitchRad = 0.0;
    _boomExtensionRatio = 0.0;
    _forkTiltRad = 0.0;
    _outriggerDeployRatio = 0.0;
    _carriedPayload = null;
    hasDrivenForward = false;
    hasDrivenReverse = false;
    hasPitchedBoom = false;
    hasExtendedBoom = false;
    _syncModularRigPose();
  }

  /// Restores kinematic joints (used during checkpoint load).
  void restoreKinematicState({
    required double pitchRad,
    required double extensionRatio,
    double tiltRad = 0.0,
    double outriggerRatio = 0.0,
  }) {
    _boomPitchRad = pitchRad.clamp(minBoomPitchRad, maxBoomPitchRad);
    _boomExtensionRatio = extensionRatio.clamp(0.0, 1.0);
    _forkTiltRad = tiltRad.clamp(minForkTiltRad, maxForkTiltRad);
    _outriggerDeployRatio = outriggerRatio.clamp(0.0, 1.0);
    _syncModularRigPose();
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    if (!_rigBuilt) {
      _rebuildModularRig();
    }
  }

  void _rebuildModularRig() {
    final sprites = componentSprites ?? _resolvedSprites;
    final chassisSprite = sprites?[GameAssetRepository.idTelehandlerChassis];
    final cabSprite = sprites?[GameAssetRepository.idTelehandlerCab];
    final boomBaseSprite =
        sprites?[GameAssetRepository.idTelehandlerBoomBase];
    final innerBoomSprite =
        sprites?[GameAssetRepository.idTelehandlerBoomInner];
    final boomHeadSprite =
        sprites?[GameAssetRepository.idTelehandlerBoomHeadCoupler];
    final forkCarriageSprite =
        sprites?[GameAssetRepository.idTelehandlerForkCarriage];
    final forkPairSprite =
        sprites?[GameAssetRepository.idTelehandlerForkPair];
    final frontWheelSprite =
        sprites?[GameAssetRepository.idTelehandlerFrontWheel];
    final rearWheelSprite =
        sprites?[GameAssetRepository.idTelehandlerRearWheel];

    if (chassisSprite == null ||
        cabSprite == null ||
        boomBaseSprite == null ||
        innerBoomSprite == null ||
        boomHeadSprite == null ||
        forkCarriageSprite == null ||
        forkPairSprite == null ||
        (frontWheelSprite == null && rearWheelSprite == null)) {
      return;
    }

    assemblyRoot?.removeFromParent();

    final root = TelehandlerAssemblyRoot(
      position: Vector2(size.x * 0.5, size.y),
    );
    assemblyRoot = root;

    // Layer order matching validated Phase 13.1 composite hierarchy
    final cwSprite = sprites?[GameAssetRepository.idTelehandlerCounterweight];
    if (cwSprite != null) {
      counterweightPart = TelehandlerCounterweightComponent(
        sprite: cwSprite,
        rearLightsSprite:
            sprites?[GameAssetRepository.idTelehandlerRearLights],
        priority: 20,
      );
      root.add(counterweightPart!);
    } else {
      counterweightPart = null;
    }

    final exhaustSprite = sprites?[GameAssetRepository.idTelehandlerExhaustPipe];
    if (exhaustSprite != null) {
      exhaustPipePart = TelehandlerExhaustPipeComponent(
        sprite: exhaustSprite,
        priority: 24,
      );
      root.add(exhaustPipePart!);
    } else {
      exhaustPipePart = null;
    }

    cabinPart = TelehandlerCabinComponent(
      sprite: cabSprite,
      roofBeaconSprite: sprites?[GameAssetRepository.idTelehandlerRoofBeacon],
      priority: 25,
    );
    root.add(cabinPart!);

    final outSprite = sprites?[GameAssetRepository.idTelehandlerOutrigger];
    if (outSprite != null) {
      outriggerPart = TelehandlerOutriggerComponent(
        sprite: outSprite,
        priority: 28,
      );
      root.add(outriggerPart!);
    } else {
      outriggerPart = null;
    }

    chassisPart = TelehandlerChassisComponent(
      sprite: chassisSprite,
      priority: 30,
    );
    root.add(chassisPart!);

    final headlightsSprite =
        sprites?[GameAssetRepository.idTelehandlerHeadlights];
    if (headlightsSprite != null) {
      headlightsPart = TelehandlerHeadlightsComponent(
        sprite: headlightsSprite,
        priority: 34,
      );
      root.add(headlightsPart!);
    } else {
      headlightsPart = null;
    }

    // Use matching solid-hub circular wheel sprite on both axles while keeping
    // the alternate wheel asset registered and available as fallback.
    final resolvedWheelSprite = frontWheelSprite ?? rearWheelSprite!;
    rearWheelPart = TelehandlerRearWheelComponent(
      sprite: resolvedWheelSprite,
      priority: 40,
    );
    frontWheelPart = TelehandlerFrontWheelComponent(
      sprite: resolvedWheelSprite,
      priority: 40,
    );
    root.add(rearWheelPart!);
    root.add(frontWheelPart!);

    final rMudSprite = sprites?[GameAssetRepository.idTelehandlerRearMudguard];
    if (rMudSprite != null) {
      rearMudguardPart = TelehandlerRearMudguardComponent(
        sprite: rMudSprite,
        priority: 42,
      );
      root.add(rearMudguardPart!);
    } else {
      rearMudguardPart = null;
    }

    final fMudSprite =
        sprites?[GameAssetRepository.idTelehandlerFrontMudguard];
    if (fMudSprite != null) {
      frontMudguardPart = TelehandlerFrontMudguardComponent(
        sprite: fMudSprite,
        priority: 42,
      );
      root.add(frontMudguardPart!);
    } else {
      frontMudguardPart = null;
    }

    final pisSprite =
        sprites?[GameAssetRepository.idTelehandlerBoomHydraulicPiston];
    if (pisSprite != null) {
      hydraulicPistonPart = TelehandlerHydraulicPistonComponent(
        sprite: pisSprite,
        priority: 46,
      );
      root.add(hydraulicPistonPart!);
    } else {
      hydraulicPistonPart = null;
    }

    final cylSprite =
        sprites?[GameAssetRepository.idTelehandlerBoomHydraulicCylinder];
    if (cylSprite != null) {
      hydraulicCylinderPart = TelehandlerHydraulicCylinderComponent(
        sprite: cylSprite,
        priority: 48,
      );
      root.add(hydraulicCylinderPart!);
    } else {
      hydraulicCylinderPart = null;
    }

    boomAssemblyPart = TelehandlerBoomAssemblyComponent(
      boomBaseSprite: boomBaseSprite,
      innerBoomSprite: innerBoomSprite,
      boomHeadSprite: boomHeadSprite,
      forkCarriageSprite: forkCarriageSprite,
      forkPairSprite: forkPairSprite,
      priority: 60,
    );
    root.add(boomAssemblyPart!);

    calibrationOverlayPart = TelehandlerCalibrationOverlayComponent(
      priority: 80,
    );
    root.add(calibrationOverlayPart!);

    add(root);
    _rigBuilt = true;
    _syncModularRigPose();
  }

  void _syncModularRigPose() {
    frontWheelPart?.setWheelRotation(_wheelAngleRad);
    rearWheelPart?.setWheelRotation(_wheelAngleRad);
    outriggerPart?.setDeployRatio(_outriggerDeployRatio);

    boomAssemblyPart?.syncKinematics(
      boomPitchRad: _boomPitchRad,
      extensionRatio: _boomExtensionRatio,
      forkTiltRad: _forkTiltRad,
      carriedPayload: _carriedPayload,
    );

    final clevisLocal =
        TelehandlerGeometrySpec.computeBoomClevisLocal(_boomPitchRad);
    hydraulicCylinderPart?.syncAim(
      clevisLocal: clevisLocal,
      piston: hydraulicPistonPart,
    );

    final cal = calibrationOverlayPart;
    if (cal != null) {
      cal.enabled = showCalibrationOverlay || showDebugOverlay;
      cal.clevisLocal.setFrom(clevisLocal);
      cal.forkTipLocal.setFrom(
        TelehandlerGeometrySpec.computeForkTipLocal(
          boomPitchRad: _boomPitchRad,
          boomExtensionRatio: _boomExtensionRatio,
          forkTiltRad: _forkTiltRad,
        ),
      );
    }
  }

  double _terrainGradeRad = 0.0;
  double get currentTerrainGradeRad => _terrainGradeRad;
  void setTerrainGradeAngle(double gradeRad) {
    _terrainGradeRad = gradeRad.clamp(-0.14, 0.14);
  }

  @override
  void update(double dt) {
    super.update(dt);
    activeSprites;

    final safeDt = GameConstants.clampPhysicsDt(dt);
    if (safeDt <= 0.0) return;
    angle += (_terrainGradeRad - angle) * math.min(1.0, safeDt * 12.0);

    final wantsDeployOutriggers =
        isDeployingOutriggers && !isRetractingOutriggers;

    // 1. Front Outrigger Hydraulic Articulation (deploy only once stationary)
    if (wantsDeployOutriggers) {
      if (_linearVelocity.abs() <= 1e-3) {
        _linearVelocity = 0.0;
        _outriggerDeployRatio =
            (_outriggerDeployRatio + outriggerSpeedPerSec * safeDt)
                .clamp(0.0, 1.0);
      }
    } else if (isRetractingOutriggers && !isDeployingOutriggers) {
      _outriggerDeployRatio =
          (_outriggerDeployRatio - outriggerSpeedPerSec * safeDt).clamp(0.0, 1.0);
    }

    // 2. Drive Locomotion (locked when stabilizers are deployed; decelerates smoothly while deploying)
    if (isOutriggerDeployed) {
      _linearVelocity = 0.0;
    } else {
      double targetAccel = 0.0;
      if (isBraking) {
        if (_linearVelocity.abs() <= deceleration * safeDt * 2.0) {
          _linearVelocity = 0.0;
        } else {
          _linearVelocity -=
              _linearVelocity.sign * deceleration * safeDt * 2.0;
        }
      } else if (wantsDeployOutriggers) {
        if (_linearVelocity.abs() <= deceleration * safeDt) {
          _linearVelocity = 0.0;
        } else {
          _linearVelocity -= _linearVelocity.sign * deceleration * safeDt;
        }
      } else if (isDrivingForward && !isDrivingReverse) {
        targetAccel = acceleration;
        hasDrivenForward = true;
      } else if (isDrivingReverse && !isDrivingForward) {
        targetAccel = -reverseAcceleration;
        hasDrivenReverse = true;
      } else {
        if (_linearVelocity.abs() <= deceleration * safeDt) {
          _linearVelocity = 0.0;
        } else {
          _linearVelocity -= _linearVelocity.sign * deceleration * safeDt;
        }
      }

      if (targetAccel != 0.0 && !isBraking) {
        _linearVelocity = (_linearVelocity + targetAccel * safeDt)
            .clamp(-reverseMaxSpeed, maxSpeed);
      }

      final deltaX = _linearVelocity * safeDt;
      if (deltaX.abs() > 1e-6) {
        final nextX = (position.x + deltaX).clamp(minWorldX, maxWorldX);
        final actualDelta = nextX - position.x;
        position.x = nextX.toDouble();
        _wheelAngleRad += actualDelta / wheelRadiusPx;
      }
    }

    // 3. Boom Lift & Lower Articulation
    if (isRaisingBoom && !isLoweringBoom) {
      _boomPitchRad = (_boomPitchRad + boomPitchSpeedRadPerSec * safeDt)
          .clamp(minBoomPitchRad, maxBoomPitchRad);
      hasPitchedBoom = true;
    } else if (isLoweringBoom && !isRaisingBoom) {
      _boomPitchRad = (_boomPitchRad - boomPitchSpeedRadPerSec * safeDt)
          .clamp(minBoomPitchRad, maxBoomPitchRad);
      hasPitchedBoom = true;
    }

    // 4. Inner Telescopic Boom Extension & Retraction
    if (isExtendingBoom && !isRetractingBoom) {
      _boomExtensionRatio =
          (_boomExtensionRatio + boomExtensionSpeedPerSec * safeDt).clamp(0.0, 1.0);
      hasExtendedBoom = true;
    } else if (isRetractingBoom && !isExtendingBoom) {
      _boomExtensionRatio =
          (_boomExtensionRatio - boomExtensionSpeedPerSec * safeDt).clamp(0.0, 1.0);
      hasExtendedBoom = true;
    }

    // 5. Fork Carriage Tilt
    if (isTiltingForkUp && !isTiltingForkDown) {
      _forkTiltRad = (_forkTiltRad + forkTiltSpeedRadPerSec * safeDt)
          .clamp(minForkTiltRad, maxForkTiltRad);
    } else if (isTiltingForkDown && !isTiltingForkUp) {
      _forkTiltRad = (_forkTiltRad - forkTiltSpeedRadPerSec * safeDt)
          .clamp(minForkTiltRad, maxForkTiltRad);
    }

    _syncModularRigPose();
  }
}
