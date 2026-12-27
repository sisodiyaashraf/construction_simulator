import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../../core/constants/game_constants.dart';
import '../../../construction_game.dart';
import 'cement_mixer_drum_state.dart';
import 'cement_mixer_geometry.dart';
import 'cement_mixer_operator_input.dart';
import 'cement_mixer_parts.dart';

/// Playable Cement Mixer Truck V1.2 component with 39 modular Flame parts,
/// circular wheel rotation, independent longitudinal mixing drum rotation,
/// articulated discharge chute, and concrete delivery state machine.
class CementMixerComponent extends PositionComponent
    with HasGameReference<ConstructionGame>, HasVisibility {
  CementMixerComponent({
    Vector2? position,
    super.priority = 4,
    this.componentSprites,
    this.maxSpeed = 155.0,
    this.acceleration = 210.0,
    this.deceleration = 290.0,
    this.minWorldX = GameConstants.worldMinX,
    this.maxWorldX = GameConstants.worldMaxX,
    this.groundY = GameConstants.groundSurfaceY,
    this.canUnloadChecker,
  }) : super(
          position: position ?? Vector2(400.0, GameConstants.groundSurfaceY),
          size: Vector2(
            CementMixerGeometrySpec.componentWidth,
            CementMixerGeometrySpec.componentHeight,
          ),
          anchor: Anchor.bottomCenter,
        ) {
    if (componentSprites != null) {
      _rebuildModularRig();
    }
  }

  final Map<String, Sprite>? componentSprites;
  Map<String, Sprite>? _resolvedSprites;
  bool _rigBuilt = false;

  final double maxSpeed;
  final double acceleration;
  final double deceleration;
  final double minWorldX;
  final double maxWorldX;
  final double groundY;
  bool Function(double worldX)? canUnloadChecker;

  final CementMixerOperatorInput input = CementMixerOperatorInput();
  final CementMixerDrumController drumController = CementMixerDrumController();

  double _linearVelocity = 0.0;
  double _wheelAngleRad = 0.0;
  double _rearRollerAngleRad = 0.0;
  double _frontRollerAngleRad = 0.0;
  double _chuteDeployRatio = 0.0;

  CementMixerAssemblyRoot? _assemblyRoot;

  double get linearVelocity => _linearVelocity;
  double get wheelAngleRad => _wheelAngleRad;
  double get rearRollerAngleRad => _rearRollerAngleRad;
  double get frontRollerAngleRad => _frontRollerAngleRad;
  double get chuteDeployRatio => _chuteDeployRatio;
  bool get hasModularRig => _assemblyRoot != null;
  CementMixerAssemblyRoot? get assemblyRoot => _assemblyRoot;

  CementMixerDrumState get drumState => drumController.state;
  double get drumPhaseRad => drumController.drumPhaseRad;
  double get concreteVolume => drumController.concreteVolume;
  double get totalDeliveredVolume => drumController.totalDeliveredVolume;

  Map<String, Sprite>? get activeSprites =>
      componentSprites ?? _resolvedSprites;

  void applyResolvedSprites(Map<String, Sprite> sprites) {
    _resolvedSprites = sprites;
    _rebuildModularRig();
  }

  void _rebuildModularRig() {
    if (_rigBuilt) return;
    final sprites = activeSprites;
    if (sprites == null || sprites.isEmpty) return;

    _assemblyRoot = CementMixerAssemblyRoot(sprites: sprites);
    _assemblyRoot!.position = Vector2(size.x * 0.5, size.y);
    add(_assemblyRoot!);
    _rigBuilt = true;
    _syncVisuals();
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    _rebuildModularRig();
  }

  // Gameplay actions
  void startDrum() => drumController.startDrum();
  void stopDrum() {
    drumController.stopDrum();
    _syncVisuals();
  }

  void setDrumState(CementMixerDrumState state) {
    drumController.setState(state);
    _syncVisuals();
  }

  void cycleDrumSpeed() {
    drumController.cycleForwardSpeed();
    _syncVisuals();
  }

  bool beginUnloading() {
    final allowed =
        canUnloadChecker == null ? true : canUnloadChecker!(position.x);
    final started =
        drumController.beginUnloading(canUnloadAtCurrentPosition: allowed);
    _syncVisuals();
    return started;
  }

  void finishUnloading() {
    drumController.finishUnloading();
    _syncVisuals();
  }

  double loadConcrete(double amount) => drumController.loadConcrete(amount);

  @override
  void update(double dt) {
    super.update(dt);
    if (dt <= 0) return;
    final clampedDt = math.min(dt, 0.05);

    // 1. Locomotion
    double targetVel = 0.0;
    if (!input.brake) {
      if (input.driveForward) targetVel += maxSpeed;
      if (input.driveReverse) targetVel -= maxSpeed * 0.72;
    }

    final rate =
        (targetVel == 0.0 || input.brake) ? deceleration : acceleration;
    final vDiff = targetVel - _linearVelocity;
    final maxDelta = rate * clampedDt;
    if (vDiff.abs() <= maxDelta) {
      _linearVelocity = targetVel;
    } else {
      _linearVelocity += vDiff.sign * maxDelta;
    }

    final prevX = position.x;
    position.x = (position.x + _linearVelocity * clampedDt)
        .clamp(minWorldX, maxWorldX);
    position.y = groundY;
    final actualDx = position.x - prevX;

    // 2. Circular wheel rotation
    _wheelAngleRad = (_wheelAngleRad +
            actualDx / CementMixerGeometrySpec.wheelRadiusWorldPx) %
        (2.0 * math.pi);

    // 3. Drum state machine & unloading
    final canUnload =
        canUnloadChecker == null ? true : canUnloadChecker!(position.x);
    drumController.update(
      clampedDt,
      canUnloadAtCurrentPosition: canUnload,
    );

    // 3b. Delta-time roller integration from exact contact radii:
    // omega_r = -omega_d * (R_track / R_roller)
    final omegaD = drumController.currentAngularVelocity;
    _rearRollerAngleRad = (_rearRollerAngleRad -
            omegaD * CementMixerGeometrySpec.rearRollerGearRatio * clampedDt) %
        (2.0 * math.pi);
    if (_rearRollerAngleRad < 0) _rearRollerAngleRad += 2.0 * math.pi;

    _frontRollerAngleRad = (_frontRollerAngleRad -
            omegaD * CementMixerGeometrySpec.frontRollerGearRatio * clampedDt) %
        (2.0 * math.pi);
    if (_frontRollerAngleRad < 0) _frontRollerAngleRad += 2.0 * math.pi;

    // 4. Chute deployment tracks unloading state smoothly
    final targetChute = drumController.isReverseUnloading ? 1.0 : 0.0;
    final cDiff = targetChute - _chuteDeployRatio;
    final cStep = 2.4 * clampedDt;
    if (cDiff.abs() <= cStep) {
      _chuteDeployRatio = targetChute;
    } else {
      _chuteDeployRatio += cDiff.sign * cStep;
    }

    _syncVisuals();
  }

  void _syncVisuals() {
    _assemblyRoot?.updatePose(
      wheelAngleRad: _wheelAngleRad,
      drumPhaseRad: drumController.drumPhaseRad,
      drumAngularVelocity: drumController.currentAngularVelocity,
      rearRollerAngleRad: _rearRollerAngleRad,
      frontRollerAngleRad: _frontRollerAngleRad,
      isUnloading: drumController.isReverseUnloading,
      hasConcrete: drumController.hasConcrete,
      chuteDeployRatio: _chuteDeployRatio,
    );
  }

  void restoreKinematicState({
    double? worldX,
    CementMixerDrumState? drumState,
    double? drumPhaseRad,
    double? concreteVolume,
    double? chuteDeployRatio,
  }) {
    if (worldX != null) {
      position.x = worldX.clamp(minWorldX, maxWorldX);
    }
    drumController.restore(
      state: drumState ?? drumController.state,
      phaseRad: drumPhaseRad ?? drumController.drumPhaseRad,
      concreteVolume: concreteVolume ?? drumController.concreteVolume,
    );
    if (drumPhaseRad != null) {
      _rearRollerAngleRad = (-drumPhaseRad *
              CementMixerGeometrySpec.rearRollerGearRatio) %
          (2.0 * math.pi);
      if (_rearRollerAngleRad < 0) _rearRollerAngleRad += 2.0 * math.pi;
      _frontRollerAngleRad = (-drumPhaseRad *
              CementMixerGeometrySpec.frontRollerGearRatio) %
          (2.0 * math.pi);
      if (_frontRollerAngleRad < 0) _frontRollerAngleRad += 2.0 * math.pi;
    }
    if (chuteDeployRatio != null) {
      _chuteDeployRatio = chuteDeployRatio.clamp(0.0, 1.0);
    } else if (drumController.isReverseUnloading) {
      _chuteDeployRatio = 1.0;
    }
    _syncVisuals();
  }

  void resetForWorldReset() {
    _linearVelocity = 0.0;
    _wheelAngleRad = 0.0;
    _rearRollerAngleRad = 0.0;
    _frontRollerAngleRad = 0.0;
    _chuteDeployRatio = 0.0;
    input.releaseAll();
    drumController.reset();
    _syncVisuals();
  }
}
