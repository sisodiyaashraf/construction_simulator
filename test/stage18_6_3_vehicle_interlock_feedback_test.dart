import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/vehicles/heavy_haul/heavy_haul_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void _step(dynamic component, double seconds, {double dt = 0.05}) {
  final steps = (seconds / dt).round();
  for (var i = 0; i < steps; i++) {
    component.update(dt);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.6.3 — Vehicle Interlock & Action Feedback System', () {
    test('Dump Truck: raised-bed warning on forward/reverse, clears on lower, threshold 0.30 preserved', () {
      final truck = DumpTruckComponent(position: Vector2(600, 120));

      // Below threshold (0.29 rad) -> allowed, no warning
      truck.setBedAngle(0.29);
      truck.isDrivingForward = true;
      expect(truck.activeInterlockWarning, isNull);
      _step(truck, 0.2);
      expect(truck.linearVelocity, greaterThan(0.0));
      truck.isDrivingForward = false;
      truck.isBraking = true;
      _step(truck, 0.5);
      truck.isBraking = false;

      // Above threshold (0.31 rad) -> blocked with exact warning on forward and reverse
      truck.setBedAngle(0.31);
      final startX = truck.position.x;

      truck.isDrivingForward = true;
      expect(truck.activeInterlockWarning, 'LOWER DUMP BED BEFORE DRIVING');
      _step(truck, 0.3);
      expect(truck.linearVelocity, 0.0);
      expect(truck.position.x, startX);

      truck.isDrivingForward = false;
      truck.isDrivingReverse = true;
      expect(truck.activeInterlockWarning, 'LOWER DUMP BED BEFORE DRIVING');
      _step(truck, 0.3);
      expect(truck.linearVelocity, 0.0);
      expect(truck.position.x, startX);

      // Lower bed back below threshold -> warning clears & driving resumes
      truck.setBedAngle(0.0);
      expect(truck.activeInterlockWarning, isNull);
      _step(truck, 0.3);
      expect(truck.linearVelocity, lessThan(0.0));
    });

    test('Telehandler: outrigger warning on forward/reverse, clears on retract, threshold 0.5 preserved', () {
      final th = TelehandlerComponent(position: Vector2(950, 120));

      // Below threshold (0.49) -> allowed
      th.restoreKinematicState(pitchRad: 0.0, extensionRatio: 0.0, outriggerRatio: 0.49);
      th.isDrivingForward = true;
      expect(th.activeInterlockWarning, isNull);

      // Deployed (>= 0.5) -> blocked with warning
      th.restoreKinematicState(pitchRad: 0.0, extensionRatio: 0.0, outriggerRatio: 0.5);
      final startX = th.position.x;
      expect(th.activeInterlockWarning, 'RETRACT OUTRIGGERS BEFORE DRIVING');
      _step(th, 0.3);
      expect(th.linearVelocity, 0.0);
      expect(th.position.x, startX);

      th.isDrivingForward = false;
      th.isDrivingReverse = true;
      expect(th.activeInterlockWarning, 'RETRACT OUTRIGGERS BEFORE DRIVING');
      _step(th, 0.3);
      expect(th.linearVelocity, 0.0);

      // Boom articulation remains usable while outrigger interlock is active
      final boomBefore = th.boomPitchRad;
      th.isRaisingBoom = true;
      _step(th, 0.2);
      expect(th.boomPitchRad, greaterThan(boomBefore));

      // Retract outriggers -> warning clears & drive works
      th.restoreKinematicState(pitchRad: 0.0, extensionRatio: 0.0, outriggerRatio: 0.0);
      expect(th.activeInterlockWarning, isNull);
      _step(th, 0.3);
      expect(th.linearVelocity, lessThan(0.0));
    });

    test('Mobile Crane: outrigger warning on forward/reverse, clears on retract, threshold 0.5 preserved', () {
      final crane = MobileCraneComponent(position: Vector2(1000, 120));

      crane.restoreKinematicState(outriggerRatio: 0.51);
      final startX = crane.position.x;

      crane.input.moveForward = true;
      expect(crane.activeInterlockWarning, 'RETRACT OUTRIGGERS BEFORE DRIVING');
      _step(crane, 0.3);
      expect(crane.linearVelocity, 0.0);
      expect(crane.position.x, startX);

      crane.input.moveForward = false;
      crane.input.moveReverse = true;
      expect(crane.activeInterlockWarning, 'RETRACT OUTRIGGERS BEFORE DRIVING');
      _step(crane, 0.3);
      expect(crane.linearVelocity, 0.0);

      // Slewing remains usable while outrigger drive interlock is active
      final slewBefore = crane.superstructureRotationRad;
      crane.input.rotateLeft = true;
      _step(crane, 0.2);
      expect(crane.superstructureRotationRad, lessThan(slewBefore));

      crane.restoreKinematicState(outriggerRatio: 0.0);
      expect(crane.activeInterlockWarning, isNull);
      _step(crane, 0.3);
      expect(crane.linearVelocity, lessThan(0.0));
    });

    test('Heavy Haul: ramp & unsecured-cargo warnings, priority order, and resume after clearing', () {
      final hh = HeavyHaulComponent(position: Vector2(1200, 120));
      final startX = hh.position.x;

      // Both ramps deployed AND cargo unsecured -> RAISE RAMPS BEFORE MOVING takes priority
      hh.restoreKinematicState(
        rampRatio: 0.5,
        cargoLoaded: true,
        cargoSecured: false,
      );
      hh.input.moveForward = true;
      expect(hh.activeInterlockWarning, 'RAISE RAMPS BEFORE MOVING');
      _step(hh, 0.3);
      expect(hh.linearVelocity, 0.0);
      expect(hh.position.x, startX);

      // Reverse also triggers ramp warning
      hh.input.moveForward = false;
      hh.input.moveReverse = true;
      expect(hh.activeInterlockWarning, 'RAISE RAMPS BEFORE MOVING');
      _step(hh, 0.3);
      expect(hh.linearVelocity, 0.0);

      // Ramps stowed, cargo still unsecured -> SECURE CARGO BEFORE MOVING
      hh.restoreKinematicState(
        rampRatio: 0.0,
        cargoLoaded: true,
        cargoSecured: false,
      );
      expect(hh.activeInterlockWarning, 'SECURE CARGO BEFORE MOVING');
      _step(hh, 0.3);
      expect(hh.linearVelocity, 0.0);

      // Steering remains usable while movement is blocked
      final steerBefore = hh.articulationAngleRad;
      hh.input.steerLeft = true;
      _step(hh, 0.2);
      expect(hh.articulationAngleRad, greaterThan(steerBefore));

      // Secure cargo -> warning clears and reverse driving works
      hh.restoreKinematicState(
        rampRatio: 0.0,
        cargoLoaded: true,
        cargoSecured: true,
      );
      expect(hh.activeInterlockWarning, isNull);
      _step(hh, 0.3);
      expect(hh.linearVelocity, lessThan(0.0));
    });

    testWidgets(
      'HUD warning pill: displays cleanly at 800x400, deduplicates rebuilds, clears on pause & vehicle switch',
      (tester) async {
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        var notifyCount = 0;
        game.interlockWarningNotifier.addListener(() {
          notifyCount++;
        });

        await tester.binding.setSurfaceSize(const Size(800, 400));
        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: RepaintBoundary(
                key: boundaryKey,
                child: Stack(
                  children: [
                    Container(color: const Color(0xFF8AB4F8)),
                    OperatorControlsOverlayWidget(game: game),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        // Switch to Dump Truck and trigger raised-bed interlock
        game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);
        game.world.dumpTruck.setBedAngle(0.45);
        game.world.dumpTruck.isDrivingForward = true;

        game.update(0.05);
        await tester.pump();

        expect(find.byKey(const ValueKey('interlock_warning_pill')), findsOneWidget);
        expect(find.text('LOWER DUMP BED BEFORE DRIVING'), findsOneWidget);
        expect(notifyCount, 1);

        // Repeated blocked updates do NOT fire duplicate notifications
        game.update(0.05);
        game.update(0.05);
        expect(notifyCount, 1);

        // Capture rendered screenshot for visual inspection
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final byteData = await tester.runAsync(() async {
          final image = await boundary.toImage(pixelRatio: 1.0);
          return image.toByteData(format: ui.ImageByteFormat.png);
        });
        final previewFile = File(
          'verification/stage18_6_3/interlock_warning_pill_preview.png',
        );
        previewFile.parent.createSync(recursive: true);
        previewFile.writeAsBytesSync(byteData!.buffer.asUint8List());
        expect(previewFile.existsSync(), isTrue);

        // Pause clears warning pill cleanly without stale state on resume
        game.pauseGameplay();
        await tester.pump();
        expect(game.interlockWarningNotifier.value, isNull);
        expect(find.byKey(const ValueKey('interlock_warning_pill')), findsNothing);

        game.resumeGameplay();
        await tester.pump();
        expect(game.interlockWarningNotifier.value, isNull);

        // Re-trigger warning, then switch to Excavator -> warning isolated & cleared
        game.world.dumpTruck.isDrivingForward = true;
        game.update(0.05);
        expect(game.interlockWarningNotifier.value, 'LOWER DUMP BED BEFORE DRIVING');

        game.world.vehicleManager.selectVehicle(VehicleType.excavator);
        game.update(0.05);
        await tester.pump();
        expect(game.interlockWarningNotifier.value, isNull);
        expect(find.byKey(const ValueKey('interlock_warning_pill')), findsNothing);

        game.disposeSession();
        await tester.binding.setSurfaceSize(null);
      },
    );

    test('Regression protection: 30 missions, Level 6, and paused vehicles remain intact', () {
      final missions = MissionRegistry.thirtyLevelCampaignMissions();
      expect(missions.length, 30);
      expect(missions[5].missionId, 'utility_trench_site_06');
      expect(missions[5].assignedVehicle, VehicleType.excavator);
      expect(
        missions.any((m) =>
            m.assignedVehicle == VehicleType.backhoeLoader ||
            m.assignedVehicle == VehicleType.cementMixer),
        isFalse,
      );
    });
  });
}
