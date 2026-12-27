import 'dart:math' as math;

import 'package:flame/components.dart';

import '../../../../core/constants/game_constants.dart';
import '../cement_mixer/cement_mixer_drum_state.dart';
import '../cement_mixer/cement_mixer_operator_input.dart';
import 'cement_mixer_v2_drum_controller.dart';
import 'cement_mixer_v2_geometry.dart';
import 'cement_mixer_v2_parts.dart';

/// Playable Cement Mixer Truck V2 component with animation-first 12-frame
/// brushed-silver drum strip, two cylindrical support rollers, 3 circular
/// wheels, and pin-to-pin articulated discharge chute.
class CementMixerV2Component extends PositionComponent with HasVisibility {
  CementMixerV2Component({
    Vector2? position,
    super.priority = 4,
    this.componentSprites,
    this.drumFrames,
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
            CementMixerV2GeometrySpec.componentWidth,
            CementMixerV2GeometrySpec.componentHeight,
          ),
          anchor: Anchor.bottomCenter,
        ) {
    if (componentSprites != null && drumFrames != null) {
      _rebuildRig();
    }
  }

  final Map<String, Sprite>? componentSprites;
  final List<Sprite>? drumFrames;
  final double maxSpeed;
  final double acceleration;
  final double deceleration;
  final double minWorldX;
  final double maxWorldX;
  final double groundY;
  bool Function(double worldX)? canUnloadChecker;

  final CementMixerOperatorInput input = CementMixerOperatorInput();
  final CementMixerV2DrumAnimationController animationController =
      CementMixerV2DrumAnimationController();

  double _linearVelocity = 0.0;
  double _wheelAngleRad = 0.0;
  double _chuteDeployRatio = 0.0;
  CementMixerV2AssemblyRoot? _assemblyRoot;

  double get linearVelocity => _linearVelocity;
  double get wheelAngleRad => _wheelAngleRad;
  double get chuteDeployRatio => _chuteDeployRatio;
  CementMixerV2AssemblyRoot? get assemblyRoot => _assemblyRoot;
  CementMixerDrumState get drumState => animationController.state;
  double get drumPhaseRad => animationController.drumPhaseRad;

  void _rebuildRig() {
    if (_assemblyRoot != null) return;
    if (componentSprites == null || drumFrames == null || drumFrames!.isEmpty) {
      return;
    }
    _assemblyRoot = CementMixerV2AssemblyRoot(
      sprites: componentSprites!,
      drumFrames: drumFrames!,
    )..position = Vector2(size.x * 0.5, size.y);
    add(_assemblyRoot!);
    _syncVisuals();
  }

  void setDrumState(CementMixerDrumState next) {
    animationController.drumController.setState(next);
    _syncVisuals();
  }

  void stopDrum() {
    animationController.drumController.stopDrum();
    _syncVisuals();
  }

  bool beginUnloading() {
    final allowed =
        canUnloadChecker == null ? true : canUnloadChecker!(position.x);
    final started = animationController.drumController
        .beginUnloading(canUnloadAtCurrentPosition: allowed);
    _syncVisuals();
    return started;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (dt <= 0) return;
    final clampedDt = math.min(dt, 0.05);

    double targetVel = 0.0;
    if (!input.brake) {
      if (input.driveForward) targetVel += maxSpeed;
      if (input.driveReverse) targetVel -= maxSpeed * 0.72;
    }
    final rate = (targetVel == 0.0 || input.brake) ? deceleration : acceleration;
    final vDiff = targetVel - _linearVelocity;
    final maxDelta = rate * clampedDt;
    _linearVelocity = vDiff.abs() <= maxDelta
        ? targetVel
        : _linearVelocity + vDiff.sign * maxDelta;

    final prevX = position.x;
    position.x = (position.x + _linearVelocity * clampedDt).clamp(minWorldX, maxWorldX);
    position.y = groundY;
    final actualDx = position.x - prevX;

    _wheelAngleRad = (_wheelAngleRad +
            actualDx / CementMixerV2GeometrySpec.wheelRadiusWorldPx) %
        (2.0 * math.pi);

    final canUnload = canUnloadChecker == null ? true : canUnloadChecker!(position.x);
    animationController.update(clampedDt, canUnloadAtCurrentPosition: canUnload);

    final targetChute =
        animationController.drumController.isReverseUnloading ? 1.0 : 0.0;
    final cDiff = targetChute - _chuteDeployRatio;
    final cStep = 2.4 * clampedDt;
    _chuteDeployRatio = cDiff.abs() <= cStep
        ? targetChute
        : _chuteDeployRatio + cDiff.sign * cStep;

    _syncVisuals();
  }

  void _syncVisuals() {
    _assemblyRoot?.updatePose(
      wheelAngleRad: _wheelAngleRad,
      drumFrameIndex: animationController.currentFrameIndex,
      drumPhaseRad: animationController.drumPhaseRad,
      rearRollerAngleRad: animationController.rearRollerAngleRad,
      frontRollerAngleRad: animationController.frontRollerAngleRad,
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
    if (worldX != null) position.x = worldX.clamp(minWorldX, maxWorldX);
    animationController.restore(
      state: drumState ?? animationController.state,
      phaseRad: drumPhaseRad ?? animationController.drumPhaseRad,
      concreteVolume:
          concreteVolume ?? animationController.drumController.concreteVolume,
    );
    if (chuteDeployRatio != null) {
      _chuteDeployRatio = chuteDeployRatio.clamp(0.0, 1.0);
    } else if (animationController.drumController.isReverseUnloading) {
      _chuteDeployRatio = 1.0;
    }
    _syncVisuals();
  }
}
