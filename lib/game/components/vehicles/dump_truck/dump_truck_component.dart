import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../../../core/constants/game_constants.dart';
import '../../../construction_game.dart';
import '../vehicle_scale_config.dart';
import 'dump_truck_parts.dart';

/// Modular Dump Truck vehicle component assembled from the 11 Phase 12 approved
/// lateral sprites, supporting forward/reverse driving, independent wheel
/// rotation kinetics, rear-hinged cargo bed tipping, telescopic hydraulic hoist
/// articulation, gravity-synchronized tailgate swing, soil cargo conservation,
/// and optional dev-only calibration diagnostics.
class DumpTruckComponent extends PositionComponent
    with HasGameReference<ConstructionGame> {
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
    this.showCalibrationOverlay = false,
    this.showExteriorFrontMudguard = true,
  })  : _cargoVolume = 0.0,
        _bedAngleRad = 0.0,
        _linearVelocity = 0.0,
        _frontWheelAngleRad = 0.0,
        _rearFrontWheelAngleRad = 0.0,
        _rearBackWheelAngleRad = 0.0,
        super(
          position: position ?? Vector2(600.0, GameConstants.groundSurfaceY),
          size: Vector2(
            VehicleScaleConfig.dumpTruck.componentWidth,
            VehicleScaleConfig.dumpTruck.componentHeight,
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

      final chImg = await images.load('vehicles/dump_truck/body/dump_truck_chassis.png');
      final cabImg = await images.load('vehicles/dump_truck/body/dump_truck_cabin.png');
      final bedImg = await images.load('vehicles/dump_truck/body/dump_truck_dump_bed.png');
      final fMudImg = await images.load('vehicles/dump_truck/details/dump_truck_front_mudguard.png');
      final rMudImg = await images.load('vehicles/dump_truck/details/dump_truck_rear_tandem_mudguard.png');
      final fwImg = await images.load('vehicles/dump_truck/wheels/dump_truck_front_tyre.png');
      final rwImg = await images.load('vehicles/dump_truck/wheels/dump_truck_rear_tyre.png');
      final cylImg = await images.load('vehicles/dump_truck/attachments/dump_truck_hoist_cylinder.png');
      final tgImg = await images.load('vehicles/dump_truck/attachments/dump_truck_tailgate.png');
      final fuelImg = await images.load('vehicles/dump_truck/details/dump_truck_fuel_tank.png');
      final exhImg = await images.load('vehicles/dump_truck/details/dump_truck_exhaust_stack.png');
      final carrierImg = await images.load('vehicles/dump_truck/details/dump_truck_spare_tire_carrier.png');
      final toolboxImg = await images.load('vehicles/dump_truck/details/dump_truck_utility_toolbox.png');

      _resolvedSprites = {
        'dumptruck_chassis': Sprite(chImg),
        'dumptruck_cab': Sprite(cabImg),
        'dumptruck_bed': Sprite(bedImg),
        'dumptruck_front_mudguard': Sprite(fMudImg),
        'dumptruck_rear_mudguard': Sprite(rMudImg),
        'dumptruck_front_wheel': Sprite(fwImg),
        'dumptruck_rear_wheel': Sprite(rwImg),
        'dumptruck_hydraulic_cylinder': Sprite(cylImg),
        'dumptruck_tailgate': Sprite(tgImg),
        'dumptruck_fuel_tank': Sprite(fuelImg),
        'dumptruck_exhaust_stack': Sprite(exhImg),
        'dumptruck_spare_tire_carrier': Sprite(carrierImg),
        'dumptruck_utility_toolbox': Sprite(toolboxImg),
      };
      if (isMounted && !_rigBuilt) {
        _rebuildModularRig();
      }
    } catch (e) {
      debugPrint('DumpTruckComponent sprite loading error: $e');
    } finally {
      _isResolvingSprites = false;
    }
  }

  /// Applies externally preloaded modular sprites (used when Dump Truck
  /// decoding is deferred on non-Dump-Truck startup missions).
  void applyResolvedSprites(Map<String, Sprite> sprites) {
    if (sprites.isEmpty) return;
    _resolvedSprites = sprites;
    if (isMounted && !_rigBuilt) {
      _rebuildModularRig();
    }
  }

  static const double reverseSpeedRatio = 0.65;
  static const double reverseAccelerationRatio = 0.80;

  final double maxSpeed;
  final double acceleration;
  final double deceleration;
  double get reverseMaxSpeed => maxSpeed * reverseSpeedRatio;
  double get reverseAcceleration => acceleration * reverseAccelerationRatio;
  final double minWorldX;
  final double maxWorldX;
  double groundY;
  final double maxCargoCapacity;
  bool showDebugOverlay;
  bool showCalibrationOverlay;

  /// Exterior front wheel-arch mudguard (`dump_truck_front_mudguard.png`),
  /// enabled by default behind the cabin (`priority = 3`) so its mudflap and
  /// bolted fender arch complete the front wheel well smoothly without double lines.
  bool showExteriorFrontMudguard;

  bool isVisible = true;

  @override
  void renderTree(Canvas canvas) {
    if (!isVisible) return;
    super.renderTree(canvas);
  }

  // Modular Flame Child Sub-Assembly
  DumpTruckAssemblyRoot? assemblyRoot;
  DumpTruckChassisComponent? chassisPart;
  DumpTruckRearMudguardComponent? rearMudguardPart;
  DumpTruckFrontMudguardComponent? frontMudguardPart;
  DumpTruckHoistComponent? hoistPart;
  DumpTruckDetailsComponent? detailsPart;
  DumpTruckSpareTireCarrierComponent? spareTireCarrierPart;
  DumpTruckUtilityToolboxComponent? utilityToolboxPart;
  DumpTruckCabinComponent? cabinPart;
  DumpTruckDumpBedComponent? dumpBedPart;
  DumpTruckFrontWheelComponent? frontWheelPart;
  DumpTruckRearWheelFrontPositionComponent? rearFrontWheelPart;
  DumpTruckRearWheelBackPositionComponent? rearBackWheelPart;
  DumpTruckCalibrationOverlayComponent? calibrationOverlayPart;

  DumpTruckTailgateComponent? get tailgatePart => dumpBedPart?.tailgate;

  // Runtime Kinematic State
  double _linearVelocity;
  double _frontWheelAngleRad;
  double _rearFrontWheelAngleRad;
  double _rearBackWheelAngleRad;
  double _bedAngleRad; // 0.0 (horizontal) to 0.75 rad (~43 degrees raised)
  double _bedAngularVel = 0.0;
  double _cargoVolume;
  String _cargoMaterialType = 'soil';

  // Held Input States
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
  double get frontWheelAngleRad => _frontWheelAngleRad;
  double get rearFrontWheelAngleRad => _rearFrontWheelAngleRad;
  double get rearBackWheelAngleRad => _rearBackWheelAngleRad;
  double get wheelAngleRad => _frontWheelAngleRad;
  double get bedAngleRad => _bedAngleRad;
  double get bedAngleDegrees => (_bedAngleRad * 180.0 / math.pi);
  double get cargoVolume => _cargoVolume;
  double get cargoFillRatio => (_cargoVolume / maxCargoCapacity).clamp(0.0, 1.0);
  String get cargoMaterialType => _cargoMaterialType;

  bool get isBedFullyRaised => _bedAngleRad >= maxBedAngleRad - 1e-3;
  bool get isBedFullyLowered => _bedAngleRad <= 1e-3;
  bool get isReadyToUnload => _bedAngleRad > 0.35 && _cargoVolume > 0.0;
  bool get isDriveBlockedByBed => _bedAngleRad > 0.30;

  /// Active safety interlock feedback when driving is attempted while blocked.
  String? get activeInterlockWarning {
    if (isDriveBlockedByBed &&
        !isBraking &&
        (isDrivingForward || isDrivingReverse)) {
      return 'LOWER DUMP BED BEFORE DRIVING';
    }
    return null;
  }
  bool get hasModularRig => _rigBuilt;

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
    _syncModularRigPose();
  }

  /// Loads cargo into truck bed up to max capacity.
  double loadCargo(double amount, {String materialType = 'soil'}) {
    if (amount <= 0) return 0.0;
    _cargoMaterialType = materialType;
    final spaceLeft = maxCargoCapacity - _cargoVolume;
    final accepted = math.min(spaceLeft, amount);
    _cargoVolume += accepted;
    _syncModularRigPose();
    return accepted;
  }

  /// Discharges cargo volume during tipping.
  double unloadCargo(double amount) {
    if (amount <= 0 || _cargoVolume <= 0) return 0.0;
    final discharged = math.min(_cargoVolume, amount);
    _cargoVolume -= discharged;
    _syncModularRigPose();
    return discharged;
  }

  /// Resets cargo inventory.
  void clearCargo() {
    _cargoVolume = 0.0;
    _syncModularRigPose();
  }

  /// Sets bed angle directly (used for persistence restore).
  void setBedAngle(double angleRad) {
    _bedAngleRad = angleRad.clamp(0.0, maxBedAngleRad);
    _syncModularRigPose();
  }

  /// Sets cargo volume directly (used for persistence restore).
  void setCargoState(double volume, {String materialType = 'soil'}) {
    _cargoVolume = volume.clamp(0.0, maxCargoCapacity);
    _cargoMaterialType = materialType;
    _syncModularRigPose();
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _rebuildModularRig();
  }

  void _rebuildModularRig() {
    final sprites = componentSprites ?? _resolvedSprites;
    final chSprite = sprites?['dumptruck_chassis'];
    final cabSprite = sprites?['dumptruck_cab'];
    final bedSprite = sprites?['dumptruck_bed'];
    final fwSprite = sprites?['dumptruck_front_wheel'];
    final rwSprite = sprites?['dumptruck_rear_wheel'];

    if (chSprite == null ||
        cabSprite == null ||
        bedSprite == null ||
        fwSprite == null ||
        rwSprite == null) {
      return;
    }

    assemblyRoot?.removeFromParent();

    final root = DumpTruckAssemblyRoot(
      position: Vector2(size.x * 0.5, size.y),
    );
    assemblyRoot = root;

    // Deliberate Z-order calibrated against rigid chassis & wheel arches:
    // 1 Chassis -> 2 Rear Mudguard -> 3 Front Mudguard -> 4 Spare Carrier -> 5 Hoist/Fuel/Exhaust/Toolbox -> 6 Cabin -> 7 Bed (& Tailgate) -> 8 Wheels -> 10 Calibration
    chassisPart = DumpTruckChassisComponent(sprite: chSprite, priority: 1);
    root.add(chassisPart!);

    final rMudSprite = sprites?['dumptruck_rear_mudguard'];
    if (rMudSprite != null) {
      rearMudguardPart = DumpTruckRearMudguardComponent(
        sprite: rMudSprite,
        priority: 2,
      );
      root.add(rearMudguardPart!);
    }

    final fMudSprite = sprites?['dumptruck_front_mudguard'];
    if (fMudSprite != null) {
      frontMudguardPart = DumpTruckFrontMudguardComponent(
        sprite: fMudSprite,
        isEnabled: showExteriorFrontMudguard,
        priority: 3,
      );
      root.add(frontMudguardPart!);
    }

    final carrierSprite = sprites?['dumptruck_spare_tire_carrier'];
    if (carrierSprite != null) {
      spareTireCarrierPart = DumpTruckSpareTireCarrierComponent(
        sprite: carrierSprite,
        priority: 4,
      );
      root.add(spareTireCarrierPart!);
    } else {
      spareTireCarrierPart = null;
    }

    final cylSprite = sprites?['dumptruck_hydraulic_cylinder'];
    if (cylSprite != null) {
      hoistPart = DumpTruckHoistComponent(
        cylinderImage: cylSprite.image,
        priority: 5,
      );
      root.add(hoistPart!);
    }

    detailsPart = DumpTruckDetailsComponent(
      fuelTankSprite: sprites?['dumptruck_fuel_tank'],
      exhaustStackSprite: sprites?['dumptruck_exhaust_stack'],
      priority: 5,
    );
    root.add(detailsPart!);

    final toolboxSprite = sprites?['dumptruck_utility_toolbox'];
    if (toolboxSprite != null) {
      utilityToolboxPart = DumpTruckUtilityToolboxComponent(
        sprite: toolboxSprite,
        priority: 5,
      );
      root.add(utilityToolboxPart!);
    } else {
      utilityToolboxPart = null;
    }

    cabinPart = DumpTruckCabinComponent(sprite: cabSprite, priority: 6);
    root.add(cabinPart!);

    dumpBedPart = DumpTruckDumpBedComponent(
      bedSprite: bedSprite,
      tailgateSprite: sprites?['dumptruck_tailgate'],
      priority: 7,
    );
    root.add(dumpBedPart!);

    rearBackWheelPart = DumpTruckRearWheelBackPositionComponent(
      sprite: rwSprite,
      priority: 8,
    );
    rearFrontWheelPart = DumpTruckRearWheelFrontPositionComponent(
      sprite: rwSprite,
      priority: 8,
    );
    frontWheelPart = DumpTruckFrontWheelComponent(
      sprite: fwSprite,
      priority: 8,
    );
    root.add(rearBackWheelPart!);
    root.add(rearFrontWheelPart!);
    root.add(frontWheelPart!);

    calibrationOverlayPart = DumpTruckCalibrationOverlayComponent(priority: 10);
    root.add(calibrationOverlayPart!);

    add(root);
    _rigBuilt = true;
    _syncModularRigPose();
  }

  void _syncModularRigPose() {
    frontWheelPart?.setWheelRotation(_frontWheelAngleRad);
    rearFrontWheelPart?.setWheelRotation(_rearFrontWheelAngleRad);
    rearBackWheelPart?.setWheelRotation(_rearBackWheelAngleRad);

    dumpBedPart?.setDumpPose(
      bedAngleRad: _bedAngleRad,
      fillRatio: cargoFillRatio,
      materialType: _cargoMaterialType,
    );

    hoistPart?.updateAttachmentTarget(_bedAngleRad);
    frontMudguardPart?.isEnabled = showExteriorFrontMudguard;

    if (calibrationOverlayPart != null) {
      calibrationOverlayPart!.enabled = showCalibrationOverlay || showDebugOverlay;
      if (hoistPart != null) {
        calibrationOverlayPart!.hoistUpperLocal = hoistPart!.upperTargetLocal;
      }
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
    final safeDt = GameConstants.clampPhysicsDt(dt);

    if (safeDt > 0.0) {
      angle += (_terrainGradeRad - angle) * math.min(1.0, safeDt * 12.0);
      // 1. Locomotion & Braking Physics (Safety lock while body is raised > 0.30 rad)
      double targetVel = 0.0;
      var activeAccel = acceleration;
      if (_bedAngleRad > 0.30) {
        targetVel = 0.0;
      } else if (isDrivingForward && !isBraking) {
        targetVel = maxSpeed;
      } else if (isDrivingReverse && !isBraking) {
        targetVel = -reverseMaxSpeed;
        activeAccel = reverseAcceleration;
      }

      if (isBraking || _bedAngleRad > 0.30) {
        targetVel = 0.0;
        if (_linearVelocity > 0) {
          _linearVelocity = math.max(0.0, _linearVelocity - deceleration * safeDt);
        } else if (_linearVelocity < 0) {
          _linearVelocity = math.min(0.0, _linearVelocity + deceleration * safeDt);
        }
      } else {
        if (_linearVelocity < targetVel) {
          _linearVelocity = math.min(targetVel, _linearVelocity + activeAccel * safeDt);
        } else if (_linearVelocity > targetVel) {
          _linearVelocity = math.max(targetVel, _linearVelocity - activeAccel * safeDt);
        }
      }

      // Update world X & enforce strict ground contact at y = groundY
      position.x = (position.x + _linearVelocity * safeDt).clamp(minWorldX, maxWorldX);
      position.y = groundY;

      // Independent rotation angle state for front, forward rear, and aft rear axles
      if (_linearVelocity.abs() > 0.1) {
        final deltaAngle = (_linearVelocity / wheelRadiusPx) * safeDt;
        _frontWheelAngleRad += deltaAngle;
        _rearFrontWheelAngleRad += deltaAngle;
        _rearBackWheelAngleRad += deltaAngle;
      }

      // 2. Cargo Bed Tipping Physics with smooth hydraulic ramp-in/out
      final targetBedVel = isRaisingBed
          ? bedRaiseSpeedRadPerSec
          : (isLoweringBed ? -bedRaiseSpeedRadPerSec : 0.0);
      _bedAngularVel +=
          (targetBedVel - _bedAngularVel) * math.min(1.0, safeDt * 14.0);
      if (targetBedVel == 0.0 && _bedAngularVel.abs() < 1e-3) {
        _bedAngularVel = 0.0;
      }
      if (_bedAngularVel != 0.0) {
        _bedAngleRad =
            (_bedAngleRad + _bedAngularVel * safeDt).clamp(0.0, maxBedAngleRad);
        if (_bedAngleRad == 0.0 || _bedAngleRad == maxBedAngleRad) {
          _bedAngularVel = 0.0;
        }
      }
    }

    if (!_rigBuilt && activeSprites != null) {
      _rebuildModularRig();
    }
    _syncModularRigPose();
  }

  @override
  void render(Canvas canvas) {
    // Ensure sprites trigger loading if component was created without ConstructionWorld
    final sprites = activeSprites;

    if (!_rigBuilt) {
      if (sprites != null && isMounted) {
        _rebuildModularRig();
      } else if (sprites == null) {
        // Minimal headless / unmounted scaffolding fallback
        canvas.save();
        canvas.translate(size.x * 0.5, size.y);
        canvas.drawRect(
          const Rect.fromLTWH(-120, -60, 240, 50),
          Paint()..color = Colors.amber,
        );
        final wheelPaint = Paint()..color = Colors.black87;
        canvas.drawCircle(const Offset(-70, -10), 20, wheelPaint);
        canvas.drawCircle(const Offset(70, -10), 20, wheelPaint);
        canvas.restore();
      }
    }

    if (showDebugOverlay) {
      canvas.save();
      canvas.translate(size.x * 0.5, size.y);
      final textPainter = TextPainter(
        text: TextSpan(
          text:
              'DUMP TRUCK | Vel: ${_linearVelocity.toStringAsFixed(1)} px/s\n'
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
      textPainter.paint(canvas, const Offset(-150, -210));
      canvas.restore();
    }
  }
}
