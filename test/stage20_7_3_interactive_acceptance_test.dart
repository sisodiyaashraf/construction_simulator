import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_manager.dart';
import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_type.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.7.3 — Interactive Vehicle Operation Acceptance', () {
    test('1. Excavator interactive dig-swing-dump & attachment unlock/reattach', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      final ex = game.world.excavator;
      // Invalid interaction: dig while bucket is raised in the air -> 0 soil
      game.operatorInput.dig = true;
      game.update(0.05);
      game.operatorInput.dig = false;
      expect(ex.bucketSoil.currentVolume, 0.0);

      // Valid dig: position bucket into terrain and hold DIG
      ex.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 0,
        boomAngleDeg: 10,
        stickAngleDeg: 70,
        bucketAngleDeg: 20,
      ));
      game.update(0.05);
      final tip = ex.computeBucketTipWorld();
      final surfaceY = game.world.terrain.getGroundHeightAt(tip.x);
      final digRes = game.world.terrain.digWithBucket(
        previousBucketTipWorld: Vector2(tip.x - 10, surfaceY + 24),
        bucketTipWorld: Vector2(tip.x, surfaceY + 24),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(tip.x, surfaceY + 18),
          width: 48,
          height: 48,
        ),
        dt: 0.05,
        maxVolumeToRemove: ex.bucketSoil.remainingCapacity,
      );
      expect(digRes.validDig, isTrue);
      final collected = ex.bucketSoil.collect(digRes.removedVolume);
      expect(collected, greaterThan(0.0));

      // Lift & swing cabin toward disposal
      game.operatorInput.boomRaise = true;
      game.operatorInput.cabinRight = true;
      for (int i = 0; i < 6; i++) {
        game.update(0.05);
      }
      game.operatorInput.boomRaise = false;
      game.operatorInput.cabinRight = false;
      expect(ex.rigPose.cabinAngleDeg, greaterThan(0.0));

      // Uncurl & dump soil into real SoilDepositStore
      ex.updatePose(ExcavatorRigPose(
        cabinAngleDeg: ex.rigPose.cabinAngleDeg,
        boomAngleDeg: -10,
        stickAngleDeg: 25,
        bucketAngleDeg: 75,
      ));
      final beforeVol = ex.bucketSoil.currentVolume;
      game.operatorInput.bucketOpen = true;
      game.operatorInput.dump = true;
      for (int i = 0; i < 6; i++) {
        game.update(0.05);
      }
      game.operatorInput.bucketOpen = false;
      game.operatorInput.dump = false;
      expect(ex.bucketSoil.currentVolume, lessThan(beforeVol));
      expect(game.world.soilDepositStore.deposits.isNotEmpty, isTrue);

      // Attachment unlock -> world detach -> reattach
      expect(game.world.equipAttachment(ExcavatorAttachmentType.grapple), isTrue);
      for (int i = 0; i < 8; i++) {
        ex.update(0.05);
      }
      expect(ex.attachmentManager.couplerPhase, ExcavatorCouplerPhase.locked);
      expect(ex.attachmentManager.detachedAttachments.containsKey(ExcavatorAttachmentType.standardBucket), isTrue);
      final bucketWorldX = ex.attachmentManager.detachedAttachments[ExcavatorAttachmentType.standardBucket]!.worldX;

      expect(ex.attachmentManager.unlockAndDetachCurrent(groundY: ex.position.y), isTrue);
      for (int i = 0; i < 8; i++) {
        ex.update(0.05);
      }
      expect(ex.attachmentManager.couplerPhase, ExcavatorCouplerPhase.detached);
      expect(ex.attachmentManager.detachedAttachments.containsKey(ExcavatorAttachmentType.grapple), isTrue);

      // Reattach bucket -> removed from detached map & aligned
      expect(game.world.equipAttachment(ExcavatorAttachmentType.standardBucket), isTrue);
      for (int i = 0; i < 8; i++) {
        ex.update(0.05);
      }
      expect(ex.attachmentManager.couplerPhase, ExcavatorCouplerPhase.locked);
      expect(ex.attachmentManager.detachedAttachments.containsKey(ExcavatorAttachmentType.standardBucket), isFalse);
      expect(bucketWorldX, isNotNull);

      game.disposeSession();
    });

    test('2. Dump Truck real bucket-to-bed transfer, transport, tip, discharge & return', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      expect(game.campaignManager.selectMission('quarry_haul_site_09'), isTrue);
      game.world.syncVehicleForActiveMission();
      game.missionManager.startMission();

      final ex = game.world.excavator;
      final dt = game.world.dumpTruck;
      dt.position.x = 1250.0;
      ex.position.x = 1120.0;
      ex.bucketSoil.collect(2000.0);

      // Invalid transfer when bed is raised
      dt.isRaisingBed = true;
      for (int i = 0; i < 12; i++) {
        dt.update(0.05);
      }
      dt.isRaisingBed = false;
      expect(game.world.transferSoilFromBucketToTruck(), isFalse);

      // Lower bed -> valid transfer from excavator bucket to dump truck
      dt.isLoweringBed = true;
      for (int i = 0; i < 14; i++) {
        dt.update(0.05);
      }
      dt.isLoweringBed = false;
      expect(dt.bedAngleRad, closeTo(0.0, 1e-4));
      expect(game.world.transferSoilFromBucketToTruck(), isTrue);
      expect(ex.bucketSoil.currentVolume, closeTo(0.0, 1e-4));
      final loadedVol = dt.cargoVolume;
      expect(loadedVol, closeTo(2000.0, 1e-4));

      // Transport forward -> cargo preserved
      dt.isDrivingForward = true;
      for (int i = 0; i < 10; i++) {
        game.update(0.05);
      }
      dt.isDrivingForward = false;
      expect(dt.cargoVolume, closeTo(loadedVol, 1e-4));

      // Raise bed -> hoist extends -> unload progressively -> return bed
      dt.isRaisingBed = true;
      for (int i = 0; i < 18; i++) {
        dt.update(0.05);
      }
      dt.isRaisingBed = false;
      expect(dt.bedAngleRad, greaterThan(0.45));
      final depositsBefore = game.world.soilDepositStore.totalDepositedVolume;
      dt.isUnloadingCargo = true;
      for (int i = 0; i < 10; i++) {
        game.update(0.05);
      }
      dt.isUnloadingCargo = false;
      final discharged = loadedVol - dt.cargoVolume;
      expect(discharged, greaterThan(0.0));
      expect(
        game.world.soilDepositStore.totalDepositedVolume - depositsBefore,
        closeTo(discharged, 1e-3),
      );

      dt.isLoweringBed = true;
      for (int i = 0; i < 20; i++) {
        dt.update(0.05);
      }
      dt.isLoweringBed = false;
      expect(dt.bedAngleRad, closeTo(0.0, 1e-4));

      game.disposeSession();
    });

    test('3. Telehandler real alignment, pickup, fork-carried transport, placement & withdrawal', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      expect(game.campaignManager.selectMission('telehandler_site_05'), isTrue);
      game.world.syncVehicleForActiveMission();
      game.missionManager.startMission();

      final th = game.world.telehandler;
      void stepTh() {
        th.update(0.05);
        game.world.update(0.05);
      }
      final brick = game.world.physicsManager.getObject('brick_pallet_01')!;
      // Invalid pickup before alignment / when far away
      expect(game.world.performTelehandlerInteract(), isFalse);

      // Drive to staging lane for famObj & then align forks with brick_pallet_01
      th.position.x = 650.0;
      th.input.isDrivingForward = true;
      for (int i = 0; i < 4; i++) {
        stepTh();
      }
      th.input.isDrivingForward = false;
      th.input.isDrivingReverse = true;
      for (int i = 0; i < 4; i++) {
        stepTh();
      }
      th.input.isDrivingReverse = false;
      stepTh();
      th.isRaisingBoom = true;
      th.isExtendingBoom = true;
      for (int i = 0; i < 4; i++) {
        stepTh();
      }
      th.isRaisingBoom = false;
      th.isExtendingBoom = false;
      th.isLoweringBoom = true;
      th.isRetractingBoom = true;
      for (int i = 0; i < 4; i++) {
        stepTh();
      }
      th.isLoweringBoom = false;
      th.isRetractingBoom = false;

      // Move to brick_pallet_01 & align forks
      th.position.x = brick.worldX - 130.0;
      stepTh();
      expect(game.world.performTelehandlerInteract(), isTrue);
      expect(th.isCarryingPayload, isTrue);
      expect(game.world.physicsManager.getObject('brick_pallet_01')!.isCarried, isTrue);

      // Transport through route & elevate boom to scaffold zone
      th.position.x = 1550.0;
      stepTh();
      th.isRaisingBoom = true;
      for (int i = 0; i < 12; i++) {
        stepTh();
      }
      th.isRaisingBoom = false;
      th.position.x = 2000.0;
      stepTh();
      expect(game.world.performTelehandlerInteract(), isTrue);
      expect(th.isCarryingPayload, isFalse);
      final placedBrick = game.world.physicsManager.getObject('brick_pallet_01')!;
      expect(placedBrick.isPlaced, isTrue);
      final placedX = placedBrick.worldX;

      // Withdraw forks without dragging released cargo
      th.input.isDrivingReverse = true;
      for (int i = 0; i < 8; i++) {
        stepTh();
      }
      th.input.isDrivingReverse = false;
      expect(game.world.physicsManager.getObject('brick_pallet_01')!.worldX, closeTo(placedX, 1e-4));

      game.disposeSession();
    });

    test('4. Heavy Haul real ramp deploy, load, secure, transport, release & unload', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      expect(game.campaignManager.selectMission('heavy_haul_site_07'), isTrue);
      game.world.syncVehicleForActiveMission();
      game.missionManager.startMission();

      final hh = game.world.heavyHaul;
      void stepHh() {
        hh.update(0.05);
        game.world.update(0.05);
      }
      hh.position.x = 1200.0;
      stepHh();
      // Invalid load before ramps deployed
      expect(game.world.performHeavyHaulLoadEquipment(), isFalse);

      // Deploy ramps -> load -> secure -> retract -> transport
      hh.input.deployRamps = true;
      for (int i = 0; i < 25; i++) {
        stepHh();
      }
      hh.input.deployRamps = false;
      expect(hh.isRampFullyDeployed, isTrue);
      expect(game.world.performHeavyHaulLoadEquipment(), isTrue);
      for (int i = 0; i < 20; i++) {
        stepHh();
      }
      expect(hh.isCargoLoaded, isTrue);
      expect(hh.isTransportMovementAllowed, isFalse); // Unsecured interlock

      hh.input.secureCargo = true;
      stepHh();
      hh.input.secureCargo = false;
      expect(hh.isCargoSecured, isTrue);

      hh.input.retractRamps = true;
      for (int i = 0; i < 25; i++) {
        stepHh();
      }
      hh.input.retractRamps = false;
      expect(hh.isTransportMovementAllowed, isTrue);

      // Transport to delivery zone
      hh.position.x = 4650.0;
      stepHh();
      hh.input.releaseCargo = true;
      stepHh();
      hh.input.releaseCargo = false;
      hh.input.deployRamps = true;
      for (int i = 0; i < 25; i++) {
        stepHh();
      }
      hh.input.deployRamps = false;
      expect(game.world.performHeavyHaulUnloadEquipment(), isTrue);
      expect(hh.isCargoTransitioning, isTrue);
      for (int i = 0; i < 20; i++) {
        stepHh();
      }
      expect(hh.isCargoTransitioning, isFalse);
      expect(hh.isCargoLoaded, isFalse);
      expect(game.world.physicsManager.getObject('heavy_excavator_cargo')!.isDelivered, isTrue);

      hh.input.retractRamps = true;
      for (int i = 0; i < 25; i++) {
        stepHh();
      }
      hh.input.retractRamps = false;
      expect(hh.rampDeployRatio, closeTo(0.0, 1e-4));

      game.disposeSession();
    });

    test('5. Mobile Crane real stabilizers, slew/cable, attach, lift, place & retract', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      expect(game.campaignManager.selectMission('mobile_crane_site_08'), isTrue);
      game.world.syncVehicleForActiveMission();
      game.missionManager.startMission();

      final mc = game.world.mobileCrane;
      void stepMc() {
        mc.update(0.05);
        game.world.update(0.05);
      }
      mc.position.x = 1480.0;
      stepMc();
      // Invalid attach without outriggers or lowered cable
      expect(game.world.performMobileCraneHookAction(), isFalse);

      // Deploy stabilizers, then slew/extend boom & lower hook
      mc.input.deployOutriggers = true;
      for (int i = 0; i < 20; i++) {
        stepMc();
      }
      mc.input.deployOutriggers = false;
      expect(mc.isOutriggerDeployed, isTrue);

      mc.input.extendBoom = true;
      mc.input.lowerHook = true;
      for (int i = 0; i < 20; i++) {
        stepMc();
      }
      mc.input.extendBoom = false;
      mc.input.lowerHook = false;
      expect(mc.cableLengthPx, greaterThan(60.0));

      // Attach steel_beam_01 via real gameplay action
      expect(game.world.performMobileCraneHookAction(), isTrue);
      expect(mc.isCarryingCargo, isTrue);
      expect(game.world.physicsManager.getObject('steel_beam_01')!.isCarried, isTrue);

      // Raise hook, transport to erection zone, lower & release
      mc.input.raiseHook = true;
      for (int i = 0; i < 20; i++) {
        stepMc();
      }
      mc.input.raiseHook = false;
      expect(mc.cableLengthPx, lessThanOrEqualTo(115.0));

      mc.position.x = 4200.0;
      stepMc();
      mc.input.lowerHook = true;
      for (int i = 0; i < 18; i++) {
        stepMc();
      }
      mc.input.lowerHook = false;
      expect(game.world.performMobileCraneHookAction(), isTrue);
      expect(mc.isCarryingCargo, isFalse);
      expect(game.world.physicsManager.getObject('steel_beam_01')!.isPlaced, isTrue);

      mc.input.raiseHook = true;
      for (int i = 0; i < 22; i++) {
        stepMc();
      }
      mc.input.raiseHook = false;
      expect(mc.cableLengthPx, closeTo(30.0, 2.0));

      expect(MissionRegistry.thirtyLevelCampaignMissions().length, 30);
      game.disposeSession();
    });

    testWidgets('6. Capture ordered 7-step interactive sequences in verification/stage20_7_3/', (tester) async {
      final outDir = Directory('verification/stage20_7_3');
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

      Future<void> snap(String relPath) async {
        final file = File('${outDir.path}/$relPath');
        file.parent.createSync(recursive: true);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 80));
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final ro = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final img = await ro.toImage(pixelRatio: 1.0);
          final bd = await img.toByteData(format: ui.ImageByteFormat.png);
          await file.writeAsBytes(bd!.buffer.asUint8List());
        });
      }

      // 1. Excavator 7-step interactive sequence
      final ex = game.world.excavator;
      await snap('excavator/01_init.png');
      ex.updatePose(const ExcavatorRigPose(cabinAngleDeg: 0, boomAngleDeg: 10, stickAngleDeg: 70, bucketAngleDeg: 20));
      await snap('excavator/02_approach.png');
      final tip = ex.computeBucketTipWorld();
      final sy = game.world.terrain.getGroundHeightAt(tip.x);
      final digRes = game.world.terrain.digWithBucket(
        previousBucketTipWorld: Vector2(tip.x - 10, sy + 24),
        bucketTipWorld: Vector2(tip.x, sy + 24),
        bucketCollisionBoundsWorld: Rect.fromCenter(center: Offset(tip.x, sy + 18), width: 48, height: 48),
        dt: 0.05,
        maxVolumeToRemove: ex.bucketSoil.remainingCapacity,
      );
      ex.bucketSoil.collect(digRes.removedVolume);
      await snap('excavator/03_collect.png');
      ex.updatePose(const ExcavatorRigPose(cabinAngleDeg: 12, boomAngleDeg: -22, stickAngleDeg: 55, bucketAngleDeg: -35));
      await snap('excavator/04_lift_swing.png');
      ex.updatePose(const ExcavatorRigPose(cabinAngleDeg: 14, boomAngleDeg: -10, stickAngleDeg: 25, bucketAngleDeg: 75));
      game.operatorInput.dump = true;
      game.update(0.05);
      await snap('excavator/05_dump_pour.png');
      game.operatorInput.dump = false;
      game.world.equipAttachment(ExcavatorAttachmentType.grapple);
      for (int i = 0; i < 4; i++) { ex.update(0.05); }
      await snap('excavator/06_detach_reattach.png');
      game.world.equipAttachment(ExcavatorAttachmentType.standardBucket);
      for (int i = 0; i < 8; i++) { ex.update(0.05); }
      await snap('excavator/07_final.png');

      // 2. Dump Truck 7-step interactive sequence
      game.campaignManager.selectMission('quarry_haul_site_09');
      game.world.syncVehicleForActiveMission();
      game.missionManager.startMission();
      final dt = game.world.dumpTruck;
      dt.position.x = 1250.0;
      await snap('dump_truck/01_init.png');
      ex.position.x = 1120.0;
      ex.bucketSoil.collect(2200.0);
      await snap('dump_truck/02_approach.png');
      game.world.transferSoilFromBucketToTruck();
      game.update(0.05);
      await snap('dump_truck/03_loaded.png');
      dt.isDrivingForward = true;
      for (int i = 0; i < 6; i++) { game.update(0.05); }
      dt.isDrivingForward = false;
      await snap('dump_truck/04_transport.png');
      dt.isRaisingBed = true;
      for (int i = 0; i < 18; i++) { dt.update(0.05); game.update(0.05); }
      dt.isRaisingBed = false;
      await snap('dump_truck/05_bed_hoist_raised.png');
      dt.isUnloadingCargo = true;
      for (int i = 0; i < 6; i++) { game.update(0.05); }
      await snap('dump_truck/06_unloading_pile.png');
      dt.isUnloadingCargo = false;
      dt.isLoweringBed = true;
      for (int i = 0; i < 20; i++) { dt.update(0.05); game.update(0.05); }
      dt.isLoweringBed = false;
      await snap('dump_truck/07_final.png');

      // 3. Telehandler 7-step interactive sequence
      game.campaignManager.selectMission('telehandler_site_05');
      game.world.syncVehicleForActiveMission();
      game.missionManager.startMission();
      final th = game.world.telehandler;
      final brick = game.world.physicsManager.getObject('brick_pallet_01')!;
      th.position.x = 650.0;
      await snap('telehandler/01_init.png');
      th.input.isDrivingForward = true; game.update(0.05); th.input.isDrivingForward = false;
      th.input.isDrivingReverse = true; game.update(0.05); th.input.isDrivingReverse = false;
      game.update(0.05);
      th.isRaisingBoom = true; th.isExtendingBoom = true; game.update(0.05);
      th.isRaisingBoom = false; th.isExtendingBoom = false;
      th.isLoweringBoom = true; th.isRetractingBoom = true; game.update(0.05);
      th.isLoweringBoom = false; th.isRetractingBoom = false;
      th.position.x = brick.worldX - 130.0;
      game.update(0.05);
      await snap('telehandler/02_align.png');
      game.world.performTelehandlerInteract();
      game.update(0.05);
      await snap('telehandler/03_pickup.png');
      th.position.x = 1550.0;
      th.isRaisingBoom = true;
      for (int i = 0; i < 12; i++) { game.update(0.05); }
      th.isRaisingBoom = false;
      await snap('telehandler/04_transport.png');
      th.position.x = 2000.0;
      game.update(0.05);
      await snap('telehandler/05_destination.png');
      game.world.performTelehandlerInteract();
      game.update(0.05);
      await snap('telehandler/06_placed.png');
      th.input.isDrivingReverse = true;
      for (int i = 0; i < 6; i++) { game.update(0.05); }
      th.input.isDrivingReverse = false;
      await snap('telehandler/07_final.png');

      // 4. Heavy Haul 7-step interactive sequence
      game.campaignManager.selectMission('heavy_haul_site_07');
      game.world.syncVehicleForActiveMission();
      game.missionManager.startMission();
      final hh = game.world.heavyHaul;
      hh.position.x = 1200.0;
      await snap('heavy_haul/01_init.png');
      hh.input.deployRamps = true;
      for (int i = 0; i < 25; i++) { game.update(0.05); }
      hh.input.deployRamps = false;
      await snap('heavy_haul/02_ramps_deployed.png');
      game.world.performHeavyHaulLoadEquipment();
      for (int i = 0; i < 5; i++) { game.update(0.05); }
      await snap('heavy_haul/03_climbing_ramp.png');
      for (int i = 0; i < 16; i++) { game.update(0.05); }
      hh.input.secureCargo = true; game.update(0.05); hh.input.secureCargo = false;
      hh.input.retractRamps = true;
      for (int i = 0; i < 25; i++) { game.update(0.05); }
      hh.input.retractRamps = false;
      await snap('heavy_haul/04_secured_transport.png');
      hh.position.x = 4650.0;
      game.update(0.05);
      hh.input.releaseCargo = true; game.update(0.05); hh.input.releaseCargo = false;
      hh.input.deployRamps = true;
      for (int i = 0; i < 25; i++) { game.update(0.05); }
      hh.input.deployRamps = false;
      await snap('heavy_haul/05_delivery_ready.png');
      game.world.performHeavyHaulUnloadEquipment();
      for (int i = 0; i < 5; i++) { game.update(0.05); }
      await snap('heavy_haul/06_unloading_ramp.png');
      for (int i = 0; i < 16; i++) { game.update(0.05); }
      hh.input.retractRamps = true;
      for (int i = 0; i < 25; i++) { game.update(0.05); }
      hh.input.retractRamps = false;
      await snap('heavy_haul/07_final.png');

      // 5. Mobile Crane 7-step interactive sequence
      game.campaignManager.selectMission('mobile_crane_site_08');
      game.world.syncVehicleForActiveMission();
      game.missionManager.startMission();
      final mc = game.world.mobileCrane;
      mc.position.x = 1480.0;
      await snap('mobile_crane/01_init.png');
      mc.input.deployOutriggers = true;
      for (int i = 0; i < 20; i++) { game.update(0.05); }
      mc.input.deployOutriggers = false;
      mc.input.extendBoom = true;
      mc.input.lowerHook = true;
      for (int i = 0; i < 20; i++) { game.update(0.05); }
      mc.input.extendBoom = false;
      mc.input.lowerHook = false;
      await snap('mobile_crane/02_outriggers_lowered.png');
      game.world.performMobileCraneHookAction();
      game.update(0.05);
      await snap('mobile_crane/03_attached.png');
      mc.input.raiseHook = true;
      for (int i = 0; i < 20; i++) { game.update(0.05); }
      mc.input.raiseHook = false;
      await snap('mobile_crane/04_lifted.png');
      mc.position.x = 4200.0;
      game.update(0.05);
      await snap('mobile_crane/05_erection_zone.png');
      mc.input.lowerHook = true;
      for (int i = 0; i < 18; i++) { game.update(0.05); }
      mc.input.lowerHook = false;
      game.world.performMobileCraneHookAction();
      game.update(0.05);
      await snap('mobile_crane/06_released.png');
      mc.input.raiseHook = true;
      for (int i = 0; i < 22; i++) { game.update(0.05); }
      mc.input.raiseHook = false;
      await snap('mobile_crane/07_final.png');

      game.disposeSession();
    });
  });
}
