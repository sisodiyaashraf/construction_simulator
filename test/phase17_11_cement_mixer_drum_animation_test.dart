import 'dart:math' as math;

import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 17.11 — Realistic Drum Mechanical Rotation & State Integrity', () {
    test('forward and reverse states wrap continuously and preserve stationary chassis', () {
      final truck = CementMixerComponent();
      final startX = truck.position.x;
      final startY = truck.position.y;

      truck.setDrumState(CementMixerDrumState.slow);
      for (int i = 0; i < 20; i++) {
        truck.update(0.05);
      }
      final slowPhase = truck.drumPhaseRad;
      expect(slowPhase, greaterThan(0.0));
      expect(truck.position.x, startX);
      expect(truck.position.y, startY);

      expect(truck.beginUnloading(), isTrue);
      expect(truck.drumState, CementMixerDrumState.reverseUnloading);
      for (int i = 0; i < 30; i++) {
        truck.update(0.05);
      }
      expect(truck.drumPhaseRad, inInclusiveRange(0.0, 2.0 * math.pi));
      expect(truck.drumController.currentAngularVelocity, lessThan(0.0));
      expect(truck.position.x, startX);
    });
  });
}
