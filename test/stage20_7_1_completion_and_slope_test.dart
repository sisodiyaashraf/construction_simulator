import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_type.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.7.1 — Vehicle Operation Completion & 8-Level Slope Traversal', () {
    test('1. All 8 sloped levels (9,10,17,19,21,22,26,29) traverse smoothly with grounded wheels/tracks', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      const cases = [
        ('quarry_haul_site_09', VehicleType.dumpTruck),
        ('highway_subgrade_10', VehicleType.excavator),
        ('depot_logistics_17', VehicleType.telehandler),
        ('pier_cap_rigging_19', VehicleType.mobileCrane),
        ('machinery_relocation_21', VehicleType.heavyHaul),
        ('dam_spillway_haul_22', VehicleType.dumpTruck),
        ('expressway_ballast_26', VehicleType.dumpTruck),
        ('interchange_earth_29', VehicleType.dumpTruck),
      ];

      for (final (missionId, expectedType) in cases) {
        expect(game.campaignManager.selectMission(missionId), isTrue);
        game.world.syncVehicleForActiveMission();
        expect(game.world.vehicleManager.activeVehicleType, expectedType);

        final comp = game.world.vehicleManager.activeVehicleComponent;
        double? prevY;
        for (double x = 500.0; x <= 2000.0; x += 150.0) {
          comp.position.x = x;
          for (int i = 0; i < 8; i++) {
            game.update(0.05);
          }
          final groundY = game.world.terrain.getTrackSupportHeightAt(x);
          expect(
            comp.position.y,
            closeTo(groundY, 0.5),
            reason: 'Ungrounded at x=$x in $missionId',
          );
          if (prevY != null) {
            expect(
              (comp.position.y - prevY).abs(),
              lessThan(18.0),
              reason: 'Sudden vertical jump at x=$x in $missionId',
            );
          }
          prevY = comp.position.y;
        }

        // Verify mini-map terrain profile matches non-flat slope
        expect(
          game.mapTrackingNotifier.value.terrainProfileOffsets.any((o) => o.abs() > 1.0),
          isTrue,
        );
      }

      // Verify digging deformation works cleanly on sloped Level 10
      expect(game.campaignManager.selectMission('highway_subgrade_10'), isTrue);
      game.world.syncVehicleForActiveMission();
      final ex = game.world.excavator;
      ex.position.x = 2150.0;
      ex.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 0,
        boomAngleDeg: 10,
        stickAngleDeg: 70,
        bucketAngleDeg: 20,
      ));
      game.update(0.05);
      final tip = ex.computeBucketTipWorld();
      final surfaceY = game.world.terrain.getGroundHeightAt(tip.x);
      final digTip = Vector2(tip.x, surfaceY + 24.0);
      final digRes = game.world.terrain.digWithBucket(
        previousBucketTipWorld: digTip - Vector2(10, 0),
        bucketTipWorld: digTip,
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(digTip.x, digTip.y - 4),
          width: 48,
          height: 48,
        ),
        dt: 0.05,
        maxVolumeToRemove: 500.0,
      );
      expect(digRes.validDig, isTrue);
      expect(digRes.removedVolume, greaterThan(0.0));

      // Confirm all 30 levels remain unlocked
      final all30 = MissionRegistry.thirtyLevelCampaignMissions();
      expect(all30.length, 30);
      for (final m in all30) {
        expect(game.campaignManager.isMissionUnlocked(m.missionId), isTrue);
      }

      game.disposeSession();
    });

    test('2. Complete operation state sync across all 5 vehicles (coupler, bed slide, fork, lowboy, crane)', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      // Excavator coupler lock visual offset + soil conservation
      final ex = game.world.excavator;
      ex.bucketSoil.collect(600.0);
      expect(ex.attachmentManager.equipAttachment(ExcavatorAttachmentType.grapple), isTrue);
      ex.update(0.01);
      expect(ex.attachmentManager.couplerLockProgress, lessThan(0.2));
      for (int i = 0; i < 10; i++) {
        ex.update(0.05);
      }
      expect(ex.attachmentManager.couplerLockProgress, 1.0);
      expect(ex.attachmentManager.equipAttachment(ExcavatorAttachmentType.standardBucket), isTrue);
      expect(ex.bucketSoil.currentVolume, closeTo(600.0, 0.1));

      // Dump Truck progressive load -> bed tip -> unload -> return
      game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);
      final dt = game.world.dumpTruck;
      expect(dt.loadCargo(4000.0), closeTo(4000.0, 0.1));
      expect(dt.cargoFillRatio, closeTo(0.4, 0.01));
      dt.isRaisingBed = true;
      for (int i = 0; i < 20; i++) {
        dt.update(0.05);
      }
      expect(dt.bedAngleRad, greaterThan(0.5));
      dt.isRaisingBed = false;
      dt.isLoweringBed = true;
      for (int i = 0; i < 25; i++) {
        dt.update(0.05);
      }
      expect(dt.bedAngleRad, closeTo(0.0, 0.05));

      // Telehandler boom/extension/fork/outrigger
      game.world.vehicleManager.selectVehicle(VehicleType.telehandler);
      final th = game.world.telehandler;
      th.isRaisingBoom = true;
      th.isExtendingBoom = true;
      for (int i = 0; i < 15; i++) {
        th.update(0.05);
      }
      expect(th.boomPitchRad, greaterThan(0.1));
      expect(th.boomExtensionRatio, greaterThan(0.1));
      th.isRaisingBoom = false;
      th.isExtendingBoom = false;

      // Heavy Haul ramp deploy & stow
      game.world.vehicleManager.selectVehicle(VehicleType.heavyHaul);
      final hh = game.world.heavyHaul;
      hh.input.deployRamps = true;
      for (int i = 0; i < 15; i++) {
        hh.update(0.05);
      }
      expect(hh.rampDeployRatio, greaterThan(0.3));
      hh.input.deployRamps = false;
      hh.input.retractRamps = true;
      for (int i = 0; i < 30; i++) {
        hh.update(0.05);
      }
      expect(hh.rampDeployRatio, closeTo(0.0, 0.01));

      // Mobile Crane outriggers, boom, cable/hook
      game.world.vehicleManager.selectVehicle(VehicleType.mobileCrane);
      final mc = game.world.mobileCrane;
      mc.input.deployOutriggers = true;
      mc.input.lowerHook = true;
      final initialCable = mc.cableLengthPx;
      for (int i = 0; i < 15; i++) {
        mc.update(0.05);
      }
      expect(mc.outriggerDeployRatio, greaterThan(0.3));
      expect(mc.cableLengthPx, greaterThan(initialCable));
      mc.input.deployOutriggers = false;
      mc.input.lowerHook = false;

      game.disposeSession();
    });

    testWidgets('3. Generate multi-frame operation & slope sequence previews', (tester) async {
      final outDir = Directory('verification/stage20_7_1');
      outDir.createSync(recursive: true);

      tester.view.physicalSize = const Size(2392, 1080);
      tester.view.devicePixelRatio = 3.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      final boundaryKey = GlobalKey();
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(2392 / 3.0, 1080 / 3.0),
              devicePixelRatio: 3.0,
              disableAnimations: true,
            ),
            child: RepaintBoundary(
              key: boundaryKey,
              child: Scaffold(
                body: Stack(
                  children: [
                    GameWidget(game: game),
                    OperatorControlsOverlayWidget(game: game),
                    MissionHudOverlayWidget(game: game),
                  ],
                ),
              ),
            ),
          ),
        ),
      );

      Future<void> snap(String filename) async {
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 120));
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final ro = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final img = await ro.toImage(pixelRatio: 1.0);
          final bd = await img.toByteData(format: ui.ImageByteFormat.png);
          await File('${outDir.path}/$filename')
              .writeAsBytes(bd!.buffer.asUint8List());
        });
      }

      // 1. Excavator dig -> loaded -> dump sequence
      game.world.excavator.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 0,
        boomAngleDeg: 10,
        stickAngleDeg: 70,
        bucketAngleDeg: 20,
      ));
      await snap('01a_excavator_dig.png');
      game.world.excavator.bucketSoil.collect(2000.0);
      game.world.excavator.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 0,
        boomAngleDeg: -22,
        stickAngleDeg: 55,
        bucketAngleDeg: -35,
      ));
      await snap('01b_excavator_lift_loaded.png');

      // 2. Dump Truck loaded & tipping on Level 9 uphill
      game.campaignManager.selectMission('quarry_haul_site_09');
      game.world.syncVehicleForActiveMission();
      game.world.dumpTruck.position.x = 1250.0;
      game.world.dumpTruck.loadCargo(8000.0);
      game.world.dumpTruck.isRaisingBed = true;
      for (int i = 0; i < 15; i++) {
        game.world.dumpTruck.update(0.05);
        game.update(0.05);
      }
      await snap('02_dump_truck_uphill_tipping.png');

      // 3. Telehandler on Level 17 ramp
      game.campaignManager.selectMission('depot_logistics_17');
      game.world.syncVehicleForActiveMission();
      game.world.telehandler.position.x = 1220.0;
      game.world.telehandler.isRaisingBoom = true;
      for (int i = 0; i < 12; i++) {
        game.world.telehandler.update(0.05);
        game.update(0.05);
      }
      await snap('03_telehandler_ramp_boom.png');

      // 4. Mobile Crane on Level 19 raised pad
      game.campaignManager.selectMission('pier_cap_rigging_19');
      game.world.syncVehicleForActiveMission();
      game.world.mobileCrane.position.x = 1100.0;
      game.world.mobileCrane.input.deployOutriggers = true;
      game.world.mobileCrane.input.raiseBoom = true;
      for (int i = 0; i < 15; i++) {
        game.world.mobileCrane.update(0.05);
        game.update(0.05);
      }
      await snap('04_mobile_crane_raised_pad.png');

      // 5. Heavy Haul on Level 21 elevated platform
      game.campaignManager.selectMission('machinery_relocation_21');
      game.world.syncVehicleForActiveMission();
      game.world.heavyHaul.position.x = 1200.0;
      game.world.heavyHaul.input.deployRamps = true;
      for (int i = 0; i < 15; i++) {
        game.world.heavyHaul.update(0.05);
        game.update(0.05);
      }
      await snap('05_heavy_haul_platform_ramps.png');

      game.disposeSession();
    });
  });
}
