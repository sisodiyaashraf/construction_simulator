import 'dart:math' as math;

import '../cement_mixer/cement_mixer_drum_state.dart';
import 'cement_mixer_v2_geometry.dart';

/// Animation-first controller for Cement Mixer Truck V2.
///
/// Drives:
/// - Smooth delta-time acceleration/deceleration across all 5 states,
/// - Continuous `drumPhaseRad` in `[0, 2*pi)` and 12-frame sprite index (`0..11`),
/// - Coupled external rolling contact integration for both cylindrical support rollers.
class CementMixerV2DrumAnimationController {
  CementMixerV2DrumAnimationController({
    CementMixerDrumController? drumController,
  }) : drumController = drumController ?? CementMixerDrumController();

  final CementMixerDrumController drumController;

  double _rearRollerAngleRad = 0.0;
  double _frontRollerAngleRad = 0.0;

  CementMixerDrumState get state => drumController.state;
  double get drumPhaseRad => drumController.drumPhaseRad;
  double get currentAngularVelocity => drumController.currentAngularVelocity;
  double get rearRollerAngleRad => _rearRollerAngleRad;
  double get frontRollerAngleRad => _frontRollerAngleRad;

  int get currentFrameIndex {
    final norm = (drumPhaseRad / (2.0 * math.pi)) % 1.0;
    return (norm * 12.0).floor() % 12;
  }

  void update(double dt, {bool canUnloadAtCurrentPosition = true}) {
    if (dt <= 0) return;
    final clampedDt = math.min(dt, 0.05);
    drumController.update(
      clampedDt,
      canUnloadAtCurrentPosition: canUnloadAtCurrentPosition,
    );
    final omegaD = drumController.currentAngularVelocity;
    _rearRollerAngleRad = (_rearRollerAngleRad -
            omegaD * CementMixerV2GeometrySpec.rearRollerGearRatio * clampedDt) %
        (2.0 * math.pi);
    if (_rearRollerAngleRad < 0) _rearRollerAngleRad += 2.0 * math.pi;

    _frontRollerAngleRad = (_frontRollerAngleRad -
            omegaD *
                CementMixerV2GeometrySpec.frontRollerGearRatio *
                clampedDt) %
        (2.0 * math.pi);
    if (_frontRollerAngleRad < 0) _frontRollerAngleRad += 2.0 * math.pi;
  }

  void restore({
    required CementMixerDrumState state,
    required double phaseRad,
    required double concreteVolume,
  }) {
    drumController.restore(
      state: state,
      phaseRad: phaseRad,
      concreteVolume: concreteVolume,
    );
    _rearRollerAngleRad =
        (-phaseRad * CementMixerV2GeometrySpec.rearRollerGearRatio) %
            (2.0 * math.pi);
    if (_rearRollerAngleRad < 0) _rearRollerAngleRad += 2.0 * math.pi;
    _frontRollerAngleRad =
        (-phaseRad * CementMixerV2GeometrySpec.frontRollerGearRatio) %
            (2.0 * math.pi);
    if (_frontRollerAngleRad < 0) _frontRollerAngleRad += 2.0 * math.pi;
  }

  void reset() {
    drumController.reset();
    _rearRollerAngleRad = 0.0;
    _frontRollerAngleRad = 0.0;
  }
}
