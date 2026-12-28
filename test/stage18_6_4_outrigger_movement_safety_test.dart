import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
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

  group('Stage 18.6.4 — Telehandler & Mobile Crane Outrigger Movement Safety', () {
    test('Telehandler: deploys when stationary, decelerates smoothly from forward/reverse without velocity snap', () {
      final th = TelehandlerComponent(position: Vector2(950, 120));

      // 1. Deploying while stationary works immediately
      th.isDeployingOutriggers = true;
      _step(th, 0.5);
      expect(th.outriggerDeployRatio, greaterThan(0.5));
      expect(th.linearVelocity, 0.0);

      // 6. Retraction while stationary restores drive
      th.isDeployingOutriggers = false;
      th.isRetractingOutriggers = true;
      _step(th, 1.0);
      th.isRetractingOutriggers = false;
      expect(th.outriggerDeployRatio, 0.0);

      // 2 & 5. Attempting deployment while moving forward decelerates smoothly (no 1-frame snap)
      th.isDrivingForward = true;
      _step(th, 1.0);
      final forwardVel = th.linearVelocity;
      expect(forwardVel, closeTo(th.maxSpeed, 1e-3));

      th.isDeployingOutriggers = true;
      th.update(0.05);
      // Outriggers do NOT deploy while still moving; velocity steps down by deceleration * dt
      expect(th.outriggerDeployRatio, 0.0);
      expect(th.linearVelocity, closeTo(forwardVel - th.deceleration * 0.05, 1e-3));
      expect(th.linearVelocity, greaterThan(0.0));

      // 8. Releasing deployment input before stopping allows smooth drive resumption (no stuck state)
      th.isDeployingOutriggers = false;
      th.update(0.05);
      expect(th.linearVelocity, greaterThan(forwardVel - th.deceleration * 0.05));

      // 3 & 5. Attempting deployment while reversing decelerates smoothly without snap
      th.isDrivingForward = false;
      th.isDrivingReverse = true;
      _step(th, 1.7);
      final reverseVel = th.linearVelocity;
      expect(reverseVel, closeTo(-th.reverseMaxSpeed, 1e-3));

      th.isDeployingOutriggers = true;
      th.update(0.05);
      expect(th.outriggerDeployRatio, 0.0);
      expect(th.linearVelocity, closeTo(reverseVel + th.deceleration * 0.05, 1e-3));
      expect(th.linearVelocity, lessThan(0.0));

      // Continue holding deploy until stopped -> outriggers deploy once stationary
      th.isDrivingReverse = false;
      _step(th, 1.0);
      expect(th.linearVelocity, 0.0);
      expect(th.outriggerDeployRatio, greaterThan(0.5));
      th.isDeployingOutriggers = false;

      // 7 & 9. Repeated deploy/retract cycles and drive resumption
      th.isRetractingOutriggers = true;
      _step(th, 1.0);
      th.isRetractingOutriggers = false;
      expect(th.outriggerDeployRatio, 0.0);

      th.isDrivingForward = true;
      _step(th, 0.3);
      expect(th.linearVelocity, greaterThan(0.0));
      th.isDrivingForward = false;

      // 4. Deployment while braking decelerates cleanly then deploys
      th.isBraking = true;
      th.isDeployingOutriggers = true;
      _step(th, 1.0);
      expect(th.linearVelocity, 0.0);
      expect(th.outriggerDeployRatio, greaterThan(0.5));
      th.isBraking = false;
      th.isDeployingOutriggers = false;
    });

    test('Mobile Crane: deploys when stationary, decelerates smoothly from forward/reverse without velocity snap', () {
      final crane = MobileCraneComponent(position: Vector2(1000, 120));

      // 1 & 6. Stationary deploy & retract
      crane.input.deployOutriggers = true;
      _step(crane, 1.0);
      expect(crane.outriggerDeployRatio, 1.0);
      expect(crane.input.deployOutriggers, isFalse);

      crane.input.retractOutriggers = true;
      _step(crane, 1.0);
      expect(crane.outriggerDeployRatio, 0.0);
      expect(crane.input.retractOutriggers, isFalse);

      // 2 & 5. Forward -> deployOutriggers decelerates smoothly (no 1-frame snap)
      crane.input.moveForward = true;
      _step(crane, 1.5);
      final forwardVel = crane.linearVelocity;
      expect(forwardVel, closeTo(crane.maxSpeed, 1e-3));

      crane.input.deployOutriggers = true;
      crane.update(0.05);
      expect(crane.outriggerDeployRatio, 0.0);
      expect(crane.linearVelocity, closeTo(forwardVel - crane.deceleration * 0.05, 1e-3));

      // 8. Releasing deploy input resumes drive cleanly
      crane.input.deployOutriggers = false;
      crane.update(0.05);
      expect(crane.linearVelocity, greaterThan(forwardVel - crane.deceleration * 0.05));

      // 3 & 5. Reverse -> deployOutriggers decelerates smoothly (no 1-frame snap)
      crane.input.moveForward = false;
      crane.input.moveReverse = true;
      _step(crane, 2.0);
      final reverseVel = crane.linearVelocity;
      expect(reverseVel, closeTo(-crane.reverseMaxSpeed, 1e-3));

      crane.input.deployOutriggers = true;
      crane.update(0.05);
      expect(crane.outriggerDeployRatio, 0.0);
      expect(crane.linearVelocity, closeTo(reverseVel + crane.deceleration * 0.05, 1e-3));

      // Finish deceleration & deployment, then retract & resume
      crane.input.moveReverse = false;
      _step(crane, 1.5);
      expect(crane.linearVelocity, 0.0);
      expect(crane.outriggerDeployRatio, 1.0);

      crane.input.retractOutriggers = true;
      _step(crane, 1.0);
      expect(crane.outriggerDeployRatio, 0.0);

      crane.input.moveForward = true;
      _step(crane, 0.3);
      expect(crane.linearVelocity, greaterThan(0.0));
      crane.input.moveForward = false;

      // 4. Deployment while braking
      crane.input.brake = true;
      crane.input.deployOutriggers = true;
      _step(crane, 1.5);
      expect(crane.linearVelocity, 0.0);
      expect(crane.outriggerDeployRatio, 1.0);
      crane.input.brake = false;
    });

    test('10. Frame spikes and invalid dt values stay clamped and finite during outrigger transitions', () {
      final th = TelehandlerComponent(position: Vector2(950, 120));
      final crane = MobileCraneComponent(position: Vector2(1000, 120));

      th.isDrivingForward = true;
      _step(th, 0.5);
      th.isDeployingOutriggers = true;
      th.update(-0.5);
      th.update(double.nan);
      th.update(5.0); // Clamped to 0.1s
      expect(th.linearVelocity.isFinite, isTrue);
      expect(th.outriggerDeployRatio, 0.0); // Still decelerating, no spike deploy

      crane.input.moveForward = true;
      _step(crane, 0.5);
      crane.input.deployOutriggers = true;
      crane.update(0.0);
      crane.update(double.infinity);
      crane.update(5.0); // Clamped to 0.1s
      expect(crane.linearVelocity.isFinite, isTrue);
      expect(crane.outriggerDeployRatio, 0.0);
    });

    testWidgets('11 & 12. Pause/resume, restart, and Telehandler/Mobile Crane state isolation', (tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      // Deploy Telehandler outriggers while Mobile Crane remains stowed
      game.world.vehicleManager.selectVehicle(VehicleType.telehandler);
      game.world.telehandler.isDeployingOutriggers = true;
      _step(game.world.telehandler, 1.0);
      game.world.telehandler.isDeployingOutriggers = false;
      game.world.telehandler.isDrivingForward = true;
      game.update(0.05);
      expect(game.interlockWarningNotifier.value, 'RETRACT OUTRIGGERS BEFORE DRIVING');
      expect(game.world.mobileCrane.outriggerDeployRatio, 0.0);

      // Pause clears warning; resume does not leak stale warning
      game.pauseGameplay();
      expect(game.interlockWarningNotifier.value, isNull);
      game.resumeGameplay();
      expect(game.interlockWarningNotifier.value, isNull);

      // Switch to Mobile Crane -> isolated state (drives freely)
      game.world.vehicleManager.selectVehicle(VehicleType.mobileCrane);
      game.world.mobileCrane.input.moveForward = true;
      game.world.mobileCrane.update(0.05);
      game.update(0.05);
      expect(game.interlockWarningNotifier.value, isNull);
      expect(game.world.mobileCrane.linearVelocity, greaterThan(0.0));

      // Reset world clears both vehicles cleanly
      await tester.runAsync(() => game.resetWorldSafely());
      expect(game.world.telehandler.outriggerDeployRatio, 0.0);
      expect(game.world.mobileCrane.outriggerDeployRatio, 0.0);
      expect(game.interlockWarningNotifier.value, isNull);

      game.disposeSession();
    });
  });
}
