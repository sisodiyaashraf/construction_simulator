import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/heavy_haul/heavy_haul_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void _step(dynamic component, double seconds, {double dt = 0.05}) {
  final steps = (seconds / dt).round();
  for (var i = 0; i < steps; i++) {
    component.update(dt);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.6.2 — Vehicle-Specific Reverse Speed & Handling Tuning', () {
    test('Excavator: 75% reverse ratio, forward preserved, smooth direction switches & boom active', () {
      final ex = ExcavatorComponent(position: Vector2(0, 120));

      // 1. Forward speed remains unchanged (140.0 px/s)
      ex.operatorInput.moveForward = true;
      _step(ex, 1.0);
      expect(ex.currentVelocityX, closeTo(140.0, 1e-3));

      // 6. Switching forward -> reverse does not spike velocity
      ex.operatorInput.moveForward = false;
      ex.operatorInput.moveReverse = true;
      ex.update(0.05);
      expect(ex.currentVelocityX, greaterThan(100.0));
      expect(ex.currentVelocityX, lessThan(140.0));

      // 2 & 4. Reverse max speed is 75% (105.0 px/s) with controlled acceleration
      _step(ex, 1.5);
      expect(ex.currentVelocityX, closeTo(-105.0, 1e-3));
      expect(ex.currentVelocityX.abs(), lessThan(ex.moveSpeed));

      // 9. Simultaneous boom articulation while reversing remains functional
      final initialBoom = ex.rigPose.boomAngleDeg;
      ex.operatorInput.boomRaise = true;
      ex.update(0.05);
      expect(ex.rigPose.boomAngleDeg, isNot(equals(initialBoom)));
      expect(ex.currentVelocityX, closeTo(-105.0, 1e-3));
      ex.operatorInput.boomRaise = false;

      // 7. Switching reverse -> forward does not spike velocity
      ex.operatorInput.moveReverse = false;
      ex.operatorInput.moveForward = true;
      ex.update(0.05);
      expect(ex.currentVelocityX, lessThan(-75.0));
      expect(ex.currentVelocityX, greaterThan(-105.0));

      // 8. Releasing input decelerates cleanly to 0
      ex.operatorInput.moveForward = false;
      _step(ex, 1.0);
      expect(ex.currentVelocityX, 0.0);

      // 10 & 11. Frame-spike clamping & finite state
      ex.operatorInput.moveReverse = true;
      ex.update(2.0);
      expect(ex.currentVelocityX.abs(), lessThanOrEqualTo(ex.reverseMoveSpeed));
      expect(ex.position.x.isFinite, isTrue);
      expect(ex.currentVelocityX.isFinite, isTrue);
    });

    test('Dump Truck: 65% reverse ratio, forward preserved, braking & direction switches', () {
      final truck = DumpTruckComponent(position: Vector2(600, 120));

      // 1. Forward speed remains 160.0 px/s
      truck.isDrivingForward = true;
      _step(truck, 1.5);
      expect(truck.linearVelocity, closeTo(160.0, 1e-3));

      // 6. Switching forward -> reverse decelerates smoothly without spike
      truck.isDrivingForward = false;
      truck.isDrivingReverse = true;
      truck.update(0.05);
      expect(truck.linearVelocity, lessThan(160.0));
      expect(truck.linearVelocity, greaterThan(140.0));

      // 2 & 4. Reverse max speed is 65% (104.0 px/s)
      _step(truck, 2.5);
      expect(truck.linearVelocity, closeTo(-104.0, 1e-3));

      // 5. Braking works while reversing
      truck.isBraking = true;
      truck.update(0.1);
      expect(truck.linearVelocity, greaterThan(-104.0));
      _step(truck, 1.0);
      expect(truck.linearVelocity, 0.0);
      truck.isBraking = false;

      // 7. Switching reverse -> forward does not spike
      _step(truck, 1.0);
      expect(truck.linearVelocity, closeTo(-104.0, 1e-3));
      truck.isDrivingReverse = false;
      truck.isDrivingForward = true;
      truck.update(0.05);
      expect(truck.linearVelocity, greaterThan(-104.0));
      expect(truck.linearVelocity, lessThan(-85.0));

      // 8. Releasing reverse input stops acceleration cleanly
      truck.isDrivingForward = false;
      _step(truck, 2.0);
      expect(truck.linearVelocity, 0.0);

      // 10 & 11. Frame-spike clamping & finite state
      truck.isDrivingReverse = true;
      truck.update(5.0);
      expect(truck.linearVelocity.abs(), lessThan(20.0));
      expect(truck.position.x.isFinite, isTrue);
    });

    test('Telehandler: 60% reverse ratio, braking, outrigger interlock & boom control', () {
      final th = TelehandlerComponent(position: Vector2(950, 120));

      // 1. Forward speed remains 145.0 px/s
      th.isDrivingForward = true;
      _step(th, 1.5);
      expect(th.linearVelocity, closeTo(145.0, 1e-3));

      // 6. Switching forward -> reverse smoothly decelerates
      th.isDrivingForward = false;
      th.isDrivingReverse = true;
      th.update(0.05);
      expect(th.linearVelocity, lessThan(145.0));
      expect(th.linearVelocity, greaterThan(130.0));

      // 2 & 4. Reverse max speed is 60% (87.0 px/s)
      _step(th, 2.5);
      expect(th.linearVelocity, closeTo(-87.0, 1e-3));

      // 5. Braking while reversing
      th.isBraking = true;
      _step(th, 0.5);
      expect(th.linearVelocity, 0.0);
      th.isBraking = false;

      // 7. Reverse -> forward smooth transition
      _step(th, 1.0);
      expect(th.linearVelocity, closeTo(-87.0, 1e-3));
      th.isDrivingReverse = false;
      th.isDrivingForward = true;
      th.update(0.05);
      expect(th.linearVelocity, greaterThan(-87.0));
      expect(th.linearVelocity, lessThan(-70.0));

      // 8. Releasing reverse input decelerates to 0
      th.isDrivingForward = false;
      _step(th, 1.5);
      expect(th.linearVelocity, 0.0);

      // 13. Outrigger interlock still blocks reverse movement when deployed
      th.isDeployingOutriggers = true;
      _step(th, 1.0);
      th.isDeployingOutriggers = false;
      expect(th.isOutriggerDeployed, isTrue);
      th.isDrivingReverse = true;
      _step(th, 0.5);
      expect(th.linearVelocity, 0.0);

      // 10 & 11. Frame-spike clamping & finite state
      th.isDrivingReverse = false;
      th.isRetractingOutriggers = true;
      _step(th, 1.0);
      th.isRetractingOutriggers = false;
      expect(th.linearVelocity, 0.0);
      th.isDrivingReverse = true;
      th.update(2.0);
      expect(th.linearVelocity.abs(), lessThan(20.0));
      expect(th.position.x.isFinite, isTrue);
    });

    test('Mobile Crane: 55% reverse ratio, slew while reversing, outrigger interlock', () {
      final crane = MobileCraneComponent(position: Vector2(1000, 120));

      // 1. Forward speed remains 135.0 px/s
      crane.input.moveForward = true;
      _step(crane, 1.5);
      expect(crane.linearVelocity, closeTo(135.0, 1e-3));

      // 6. Forward -> reverse smooth transition
      crane.input.moveForward = false;
      crane.input.moveReverse = true;
      crane.update(0.05);
      expect(crane.linearVelocity, lessThan(135.0));
      expect(crane.linearVelocity, greaterThan(120.0));

      // 2 & 4. Reverse max speed is 55% (74.25 px/s)
      _step(crane, 2.5);
      expect(crane.linearVelocity, closeTo(-74.25, 1e-3));

      // 9. Simultaneous slew while reversing
      final initialSlew = crane.superstructureRotationRad;
      crane.input.rotateLeft = true;
      crane.update(0.05);
      expect(crane.superstructureRotationRad, lessThan(initialSlew));
      crane.input.rotateLeft = false;

      // 5. Braking while reversing
      crane.input.brake = true;
      _step(crane, 1.0);
      expect(crane.linearVelocity, 0.0);
      crane.input.brake = false;

      // 7. Reverse -> forward smooth transition
      _step(crane, 1.0);
      expect(crane.linearVelocity, closeTo(-74.25, 1e-3));
      crane.input.moveReverse = false;
      crane.input.moveForward = true;
      crane.update(0.05);
      expect(crane.linearVelocity, greaterThan(-74.25));
      expect(crane.linearVelocity, lessThan(-60.0));

      // 8. Releasing input decelerates to 0
      crane.input.moveForward = false;
      _step(crane, 1.5);
      expect(crane.linearVelocity, 0.0);

      // 13. Outrigger interlock blocks reverse movement
      crane.input.deployOutriggers = true;
      _step(crane, 1.0);
      expect(crane.outriggerDeployRatio, greaterThan(0.5));
      crane.input.moveReverse = true;
      _step(crane, 0.5);
      expect(crane.linearVelocity, 0.0);

      // 10 & 11. Frame-spike clamping & finite state
      crane.input.moveReverse = false;
      crane.input.retractOutriggers = true;
      _step(crane, 1.0);
      expect(crane.linearVelocity, 0.0);
      crane.input.moveReverse = true;
      crane.update(2.0);
      expect(crane.linearVelocity.abs(), lessThan(20.0));
      expect(crane.position.x.isFinite, isTrue);
    });

    test('Heavy Haul: 58% reverse ratio, steering while reversing, ramp interlock', () {
      final hh = HeavyHaulComponent(position: Vector2(1200, 120));

      // 1. Forward speed remains 130.0 px/s
      hh.input.moveForward = true;
      _step(hh, 1.5);
      expect(hh.linearVelocity, closeTo(130.0, 1e-3));

      // 6. Forward -> reverse smooth transition
      hh.input.moveForward = false;
      hh.input.moveReverse = true;
      hh.update(0.05);
      expect(hh.linearVelocity, lessThan(130.0));
      expect(hh.linearVelocity, greaterThan(115.0));

      // 2 & 4. Reverse max speed is 58% (75.4 px/s)
      _step(hh, 2.5);
      expect(hh.linearVelocity, closeTo(-75.4, 1e-3));

      // 9. Simultaneous steering while reversing remains functional
      final initialSteer = hh.articulationAngleRad;
      hh.input.steerLeft = true;
      hh.update(0.05);
      expect(hh.articulationAngleRad, greaterThan(initialSteer));
      hh.input.steerLeft = false;

      // 5. Braking while reversing
      hh.input.brake = true;
      _step(hh, 1.0);
      expect(hh.linearVelocity, 0.0);
      hh.input.brake = false;

      // 7. Reverse -> forward smooth transition
      _step(hh, 1.0);
      expect(hh.linearVelocity, closeTo(-75.4, 1e-3));
      hh.input.moveReverse = false;
      hh.input.moveForward = true;
      hh.update(0.05);
      expect(hh.linearVelocity, greaterThan(-75.4));
      expect(hh.linearVelocity, lessThan(-60.0));

      // 8. Releasing input decelerates to 0
      hh.input.moveForward = false;
      _step(hh, 1.5);
      expect(hh.linearVelocity, 0.0);

      // 12. Ramp interlock blocks reverse movement when deployed
      hh.input.deployRamps = true;
      _step(hh, 0.5);
      hh.input.deployRamps = false;
      expect(hh.rampDeployRatio, greaterThan(0.0));
      hh.input.moveReverse = true;
      _step(hh, 0.5);
      expect(hh.linearVelocity, 0.0);

      // 10 & 11. Frame-spike clamping & finite state
      hh.input.retractRamps = true;
      _step(hh, 0.5);
      hh.input.retractRamps = false;
      hh.update(2.0);
      expect(hh.linearVelocity.abs(), lessThan(20.0));
      expect(hh.position.x.isFinite, isTrue);
    });

    test('3. All five vehicles have distinct reverse speed tunings & protected campaign state holds', () {
      final ex = ExcavatorComponent();
      final dt = DumpTruckComponent();
      final th = TelehandlerComponent();
      final mc = MobileCraneComponent();
      final hh = HeavyHaulComponent();

      final ratios = <double>[
        ex.reverseMoveSpeed / ex.moveSpeed,
        dt.reverseMaxSpeed / dt.maxSpeed,
        th.reverseMaxSpeed / th.maxSpeed,
        mc.reverseMaxSpeed / mc.maxSpeed,
        hh.reverseMaxSpeed / hh.maxSpeed,
      ];
      expect(ratios.toSet().length, 5);
      for (final r in ratios) {
        expect(r, lessThan(1.0));
        expect(r, greaterThan(0.4));
      }

      // Regression protection: paused vehicles & 30-level campaign
      final missions = MissionRegistry.thirtyLevelCampaignMissions();
      expect(missions.length, 30);
      expect(
        missions.any((m) =>
            m.assignedVehicle == VehicleType.backhoeLoader ||
            m.assignedVehicle == VehicleType.cementMixer),
        isFalse,
      );
      final level6 = missions[5];
      expect(level6.missionId, 'utility_trench_site_06');
      expect(level6.assignedVehicle, VehicleType.excavator);
    });
  });
}
