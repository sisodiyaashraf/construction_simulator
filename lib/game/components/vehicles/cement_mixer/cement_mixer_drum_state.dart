import 'dart:math' as math;

/// Mechanical operating states for the Cement Mixer Truck's mixing drum.
enum CementMixerDrumState {
  /// Stationary drum.
  stopped,

  /// Slow continuous forward agitation rotation.
  slow,

  /// Normal forward concrete mixing rotation.
  mixing,

  /// High-speed forward mixing rotation.
  fast,

  /// Reverse drum rotation for concrete discharge through the chute.
  reverseUnloading,
}

/// Deterministic delta-time state machine for drum angular velocity,
/// continuous longitudinal rotation phase, and concrete cargo unloading.
class CementMixerDrumController {
  CementMixerDrumController({
    this.maxConcreteCapacity = 8000.0,
    double initialConcreteVolume = 8000.0,
    this.slowSpeedRadPerSec = 0.85,
    this.mixingSpeedRadPerSec = 1.95,
    this.fastSpeedRadPerSec = 3.45,
    this.reverseUnloadSpeedRadPerSec = 2.15,
    this.angularAccelerationRadPerSec2 = 4.2,
    this.unloadRateUnitsPerSec = 650.0,
  }) : _concreteVolume = initialConcreteVolume.clamp(0.0, maxConcreteCapacity);

  final double maxConcreteCapacity;
  final double slowSpeedRadPerSec;
  final double mixingSpeedRadPerSec;
  final double fastSpeedRadPerSec;
  final double reverseUnloadSpeedRadPerSec;
  final double angularAccelerationRadPerSec2;
  final double unloadRateUnitsPerSec;

  CementMixerDrumState _state = CementMixerDrumState.stopped;
  double _currentAngularVelocity = 0.0;
  double _drumPhaseRad = 0.0;
  double _concreteVolume;
  double _totalDeliveredVolume = 0.0;
  int _completedDeliveryTransactions = 0;
  bool _unloadingTransactionActive = false;

  CementMixerDrumState get state => _state;
  double get currentAngularVelocity => _currentAngularVelocity;
  double get drumPhaseRad => _drumPhaseRad;
  double get concreteVolume => _concreteVolume;
  double get totalDeliveredVolume => _totalDeliveredVolume;
  int get completedDeliveryTransactions => _completedDeliveryTransactions;
  bool get hasConcrete => _concreteVolume > 0.01;
  bool get isReverseUnloading => _state == CementMixerDrumState.reverseUnloading;

  double targetAngularVelocityFor(CementMixerDrumState s) {
    switch (s) {
      case CementMixerDrumState.stopped:
        return 0.0;
      case CementMixerDrumState.slow:
        return slowSpeedRadPerSec;
      case CementMixerDrumState.mixing:
        return mixingSpeedRadPerSec;
      case CementMixerDrumState.fast:
        return fastSpeedRadPerSec;
      case CementMixerDrumState.reverseUnloading:
        return -reverseUnloadSpeedRadPerSec;
    }
  }

  void startDrum() {
    if (_state == CementMixerDrumState.stopped) {
      _state = CementMixerDrumState.mixing;
    }
  }

  void stopDrum() {
    _state = CementMixerDrumState.stopped;
    _unloadingTransactionActive = false;
  }

  void setState(CementMixerDrumState next) {
    if (next == CementMixerDrumState.reverseUnloading && !hasConcrete) {
      return;
    }
    _state = next;
    if (next != CementMixerDrumState.reverseUnloading) {
      _unloadingTransactionActive = false;
    }
  }

  void cycleForwardSpeed() {
    switch (_state) {
      case CementMixerDrumState.stopped:
      case CementMixerDrumState.reverseUnloading:
        _state = CementMixerDrumState.slow;
        break;
      case CementMixerDrumState.slow:
        _state = CementMixerDrumState.mixing;
        break;
      case CementMixerDrumState.mixing:
        _state = CementMixerDrumState.fast;
        break;
      case CementMixerDrumState.fast:
        _state = CementMixerDrumState.slow;
        break;
    }
    _unloadingTransactionActive = false;
  }

  bool beginUnloading({required bool canUnloadAtCurrentPosition}) {
    if (!canUnloadAtCurrentPosition || !hasConcrete) {
      return false;
    }
    _state = CementMixerDrumState.reverseUnloading;
    _unloadingTransactionActive = true;
    return true;
  }

  void finishUnloading() {
    if (_unloadingTransactionActive) {
      _unloadingTransactionActive = false;
    }
    if (_state == CementMixerDrumState.reverseUnloading) {
      _state = CementMixerDrumState.stopped;
    }
  }

  double loadConcrete(double amount) {
    if (amount <= 0) return 0.0;
    final space = maxConcreteCapacity - _concreteVolume;
    final added = math.min(space, amount);
    _concreteVolume += added;
    return added;
  }

  /// Advances angular velocity smoothly, integrates longitudinal drum phase in
  /// `[0, 2*pi)`, and discharges concrete when in [CementMixerDrumState.reverseUnloading].
  /// Returns the concrete volume discharged during this step.
  double update(
    double dt, {
    bool canUnloadAtCurrentPosition = true,
    double? deliveryTargetRemaining,
  }) {
    if (dt <= 0) return 0.0;
    final clampedDt = math.min(dt, 0.1);

    final targetVel = targetAngularVelocityFor(_state);
    final diff = targetVel - _currentAngularVelocity;
    final maxStep = angularAccelerationRadPerSec2 * clampedDt;
    if (diff.abs() <= maxStep) {
      _currentAngularVelocity = targetVel;
    } else {
      _currentAngularVelocity += diff.sign * maxStep;
    }

    _drumPhaseRad =
        (_drumPhaseRad + _currentAngularVelocity * clampedDt) % (2.0 * math.pi);
    if (_drumPhaseRad < 0) {
      _drumPhaseRad += 2.0 * math.pi;
    }

    double discharged = 0.0;
    if (_state == CementMixerDrumState.reverseUnloading &&
        canUnloadAtCurrentPosition &&
        hasConcrete) {
      final rawOut = unloadRateUnitsPerSec * clampedDt;
      final capByTarget = deliveryTargetRemaining != null
          ? math.max(0.0, deliveryTargetRemaining)
          : _concreteVolume;
      discharged = math.min(_concreteVolume, math.min(rawOut, capByTarget));
      if (discharged > 0) {
        _concreteVolume -= discharged;
        _totalDeliveredVolume += discharged;
      }
      if (!hasConcrete ||
          (deliveryTargetRemaining != null &&
              discharged >= deliveryTargetRemaining - 1e-4)) {
        if (_unloadingTransactionActive) {
          _completedDeliveryTransactions++;
          _unloadingTransactionActive = false;
        }
        _state = CementMixerDrumState.stopped;
      }
    }
    return discharged;
  }

  void restore({
    required CementMixerDrumState state,
    required double phaseRad,
    required double concreteVolume,
  }) {
    _state = state;
    _currentAngularVelocity = targetAngularVelocityFor(state);
    _drumPhaseRad = phaseRad % (2.0 * math.pi);
    if (_drumPhaseRad < 0) _drumPhaseRad += 2.0 * math.pi;
    _concreteVolume = concreteVolume.clamp(0.0, maxConcreteCapacity);
  }

  void reset({double initialConcreteVolume = 8000.0}) {
    _state = CementMixerDrumState.stopped;
    _currentAngularVelocity = 0.0;
    _drumPhaseRad = 0.0;
    _concreteVolume = initialConcreteVolume.clamp(0.0, maxConcreteCapacity);
    _totalDeliveredVolume = 0.0;
    _completedDeliveryTransactions = 0;
    _unloadingTransactionActive = false;
  }
}
