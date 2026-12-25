import 'dart:math' as math;

import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 17.9 — Cement Mixer Drum Animation & Mechanical States', () {
    test('supports stopped, slow, mixing, fast, and reverseUnloading with smooth acceleration', () {
      final ctrl = CementMixerDrumController();
      expect(ctrl.state, CementMixerDrumState.stopped);
      expect(ctrl.currentAngularVelocity, 0.0);

      ctrl.update(0.5);
      expect(ctrl.drumPhaseRad, 0.0);

      // Slow forward
      ctrl.setState(CementMixerDrumState.slow);
      for (int i = 0; i < 30; i++) {
        ctrl.update(0.05);
      }
      expect(ctrl.currentAngularVelocity, closeTo(ctrl.slowSpeedRadPerSec, 1e-4));
      final phaseSlow = ctrl.drumPhaseRad;
      expect(phaseSlow, greaterThan(0.0));

      // Mixing
      ctrl.setState(CementMixerDrumState.mixing);
      for (int i = 0; i < 30; i++) {
        ctrl.update(0.05);
      }
      expect(ctrl.currentAngularVelocity, closeTo(ctrl.mixingSpeedRadPerSec, 1e-4));

      // Fast
      ctrl.setState(CementMixerDrumState.fast);
      for (int i = 0; i < 30; i++) {
        ctrl.update(0.05);
      }
      expect(ctrl.currentAngularVelocity, closeTo(ctrl.fastSpeedRadPerSec, 1e-4));

      // Reverse unloading
      expect(ctrl.beginUnloading(canUnloadAtCurrentPosition: true), isTrue);
      expect(ctrl.state, CementMixerDrumState.reverseUnloading);
      for (int i = 0; i < 40; i++) {
        ctrl.update(0.05);
      }
      expect(ctrl.currentAngularVelocity,
          closeTo(-ctrl.reverseUnloadSpeedRadPerSec, 1e-4));
    });

    test('continuous wrapping across 2*pi without angle discontinuity and delta-time invariant', () {
      final a = CementMixerDrumController();
      final b = CementMixerDrumController();
      a.setState(CementMixerDrumState.fast);
      b.setState(CementMixerDrumState.fast);

      for (int i = 0; i < 100; i++) {
        a.update(0.04);
      }
      for (int i = 0; i < 200; i++) {
        b.update(0.02);
      }
      expect(a.drumPhaseRad, inInclusiveRange(0.0, 2.0 * math.pi));
      expect(b.drumPhaseRad, inInclusiveRange(0.0, 2.0 * math.pi));
      expect((a.drumPhaseRad - b.drumPhaseRad).abs(), lessThan(0.15));
    });

    test('drum rotation leaves chassis, supports, and truck position stationary', () {
      final truck = CementMixerComponent();
      final startX = truck.position.x;
      final startY = truck.position.y;
      truck.startDrum();
      for (int i = 0; i < 40; i++) {
        truck.update(0.03);
      }
      expect(truck.position.x, startX);
      expect(truck.position.y, startY);
      expect(truck.wheelAngleRad, 0.0);
      expect(truck.drumPhaseRad, isNot(0.0));
    });
  });
}
