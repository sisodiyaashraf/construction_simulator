import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/heavy_haul/heavy_haul_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_component.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.6.1 — Delta-Time Stability & Frame-Spike Protection', () {
    test('GameConstants.clampPhysicsDt enforces [0.0, 0.1] and guards non-finite values', () {
      expect(GameConstants.maxPhysicsDt, 0.1);
      expect(GameConstants.clampPhysicsDt(1 / 60), closeTo(1 / 60, 1e-9));
      expect(GameConstants.clampPhysicsDt(1 / 120), closeTo(1 / 120, 1e-9));
      expect(GameConstants.clampPhysicsDt(0.5), 0.1);
      expect(GameConstants.clampPhysicsDt(2.0), 0.1);
      expect(GameConstants.clampPhysicsDt(0.0), 0.0);
      expect(GameConstants.clampPhysicsDt(-0.5), 0.0);
      expect(GameConstants.clampPhysicsDt(double.nan), 0.0);
      expect(GameConstants.clampPhysicsDt(double.infinity), 0.0);
    });

    test('DumpTruckComponent clamps frame spikes, zero/negative/NaN dt, and resumes smoothly', () {
      final truck = DumpTruckComponent(
        minWorldX: -5000.0,
        maxWorldX: 5000.0,
      );
      truck.isDrivingForward = true;

      // Normal 1/60s & 1/120s steps
      truck.update(1 / 60);
      expect(truck.linearVelocity, greaterThan(0.0));
      expect(truck.position.x.isFinite, isTrue);

      truck.update(1 / 120);
      expect(truck.position.x.isFinite, isTrue);

      // Zero & negative & NaN dt produce zero displacement
      final xBeforeInvalid = truck.position.x;
      final vBeforeInvalid = truck.linearVelocity;
      truck.update(0.0);
      truck.update(-0.5);
      truck.update(double.nan);
      expect(truck.position.x, xBeforeInvalid);
      expect(truck.linearVelocity, vBeforeInvalid);

      // 0.5s and 2.0s frame spikes are capped at 0.1s max displacement
      final xBeforeSpike = truck.position.x;
      truck.isRaisingBed = true;
      truck.update(0.5);
      final dxSpike1 = truck.position.x - xBeforeSpike;
      expect(dxSpike1, lessThanOrEqualTo(truck.maxSpeed * 0.1 + 1e-6));
      expect(truck.bedAngleRad, closeTo(DumpTruckComponent.bedRaiseSpeedRadPerSec * 0.1, 1e-6));

      final xBeforeSpike2 = truck.position.x;
      truck.update(2.0);
      expect(truck.position.x - xBeforeSpike2, lessThanOrEqualTo(truck.maxSpeed * 0.1 + 1e-6));

      // Repeated spikes & resume normal 1/60s
      truck.update(5.0);
      truck.update(1 / 60);
      expect(truck.position.x.isFinite, isTrue);
      expect(truck.linearVelocity.isFinite, isTrue);
      expect(truck.bedAngleRad.isFinite, isTrue);
    });

    test('TelehandlerComponent clamps frame spikes, articulation, and resumes smoothly', () {
      final th = TelehandlerComponent(minWorldX: -5000.0, maxWorldX: 5000.0);
      th.isDrivingForward = true;
      th.isRaisingBoom = true;
      th.isExtendingBoom = true;
      th.isTiltingForkUp = true;

      th.update(1 / 60);
      th.update(1 / 120);

      final x0 = th.position.x;
      th.update(0.0);
      th.update(-1.0);
      th.update(double.infinity);
      expect(th.position.x, x0);

      // 2.0s spike capped to 0.1s
      th.update(2.0);
      expect(th.position.x - x0, lessThanOrEqualTo(th.maxSpeed * 0.1 + 1e-6));
      expect(th.boomExtensionRatio, lessThanOrEqualTo(1.0));
      expect(th.boomPitchRad.isFinite, isTrue);
      expect(th.forkTiltRad.isFinite, isTrue);

      th.update(0.5);
      th.update(1 / 60);
      expect(th.position.x.isFinite, isTrue);
      expect(th.linearVelocity.isFinite, isTrue);
    });

    test('MobileCraneComponent clamps frame spikes across drive, slew, boom, and winch cable', () {
      final crane = MobileCraneComponent(minWorldX: -5000.0, maxWorldX: 5000.0);
      crane.input.moveForward = true;
      crane.input.rotateRight = true;
      crane.input.raiseBoom = true;
      crane.input.extendBoom = true;
      crane.input.lowerHook = true;

      crane.update(1 / 60);
      crane.update(1 / 120);

      final x0 = crane.position.x;
      final cable0 = crane.cableLengthPx;
      crane.update(0.0);
      crane.update(-0.25);
      crane.update(double.nan);
      expect(crane.position.x, x0);
      expect(crane.cableLengthPx, cable0);

      // 0.5s and 2.0s spikes capped to 0.1s
      crane.update(0.5);
      expect(crane.position.x - x0, lessThanOrEqualTo(crane.maxSpeed * 0.1 + 1e-6));
      expect(crane.cableLengthPx - cable0, closeTo(MobileCraneComponent.winchSpeedPxPerSec * 0.1, 1e-6));

      final x1 = crane.position.x;
      crane.update(2.0);
      expect(crane.position.x - x1, lessThanOrEqualTo(crane.maxSpeed * 0.1 + 1e-6));
      expect(crane.superstructureRotationRad.isFinite, isTrue);
      expect(crane.boomPitchRad.isFinite, isTrue);

      crane.update(1 / 60);
      expect(crane.position.x.isFinite, isTrue);
    });

    test('HeavyHaulComponent clamps frame spikes across drive, steering, and ramp hydraulics', () {
      final hh = HeavyHaulComponent(minWorldX: -5000.0, maxWorldX: 5000.0);
      hh.input.moveForward = true;
      hh.input.steerLeft = true;

      hh.update(1 / 60);
      hh.update(1 / 120);

      final x0 = hh.position.x;
      hh.update(0.0);
      hh.update(-0.4);
      hh.update(double.nan);
      expect(hh.position.x, x0);

      // 2.0s spike capped to 0.1s
      hh.update(2.0);
      expect(hh.position.x - x0, lessThanOrEqualTo(hh.maxSpeed * 0.1 + 1e-6));
      expect(hh.articulationAngleRad, lessThanOrEqualTo(HeavyHaulComponent.maxArticulationRad));

      hh.update(0.5);
      hh.update(1 / 60);
      expect(hh.position.x.isFinite, isTrue);
      expect(hh.linearVelocity.isFinite, isTrue);
    });

    test('ExcavatorComponent baseline dt clamp remains consistent', () {
      final ex = ExcavatorComponent();
      ex.operatorInput.moveForward = true;
      ex.update(1 / 60);
      final x0 = ex.position.x;
      ex.update(2.0);
      expect(ex.position.x - x0, lessThanOrEqualTo(ex.moveSpeed * 0.1 + 1e-6));
      ex.update(0.0);
      expect(ex.position.x.isFinite, isTrue);
    });
  });
}
