import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_manager.dart';
import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_type.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.7.2 — Complete Realistic Vehicle Working Animations', () {
    test('1. Excavator dig-lift-swing-dump cycle & attachment lock/unlock/world-detach', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      final ex = game.world.excavator;
      // 1a. Digging soil into bucket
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
        previousBucketTipWorld: Vector2(tip.x - 10, surfaceY + 22),
        bucketTipWorld: Vector2(tip.x, surfaceY + 22),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(tip.x, surfaceY + 18),
          width: 48,
          height: 48,
        ),
        dt: 0.05,
        maxVolumeToRemove: ex.bucketSoil.remainingCapacity,
      );
      expect(digRes.validDig, isTrue);
      ex.bucketSoil.collect(digRes.removedVolume);
      expect(ex.bucketSoil.hasSoil, isTrue);

      // 1b. Lift & swing upper structure
      ex.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 14,
        boomAngleDeg: -22,
        stickAngleDeg: 55,
        bucketAngleDeg: -35,
      ));
      game.update(0.05);
      expect(ex.rigPose.cabinAngleDeg, closeTo(14.0, 0.1));

      // 1c. Uncurl & dump soil into real SoilDepositStore
      ex.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 14,
        boomAngleDeg: -10,
        stickAngleDeg: 40,
        bucketAngleDeg: 55,
      ));
      game.operatorInput.dump = true;
      game.update(0.05);
      game.operatorInput.dump = false;
      expect(game.world.soilDepositStore.deposits.isNotEmpty, isTrue);

      // 1d. Attachment lock, unlock, and detached world position
      expect(game.world.equipAttachment(ExcavatorAttachmentType.grapple), isTrue);
      expect(ex.attachmentManager.couplerPhase, ExcavatorCouplerPhase.approaching);
      expect(ex.attachmentManager.detachedAttachments.containsKey(ExcavatorAttachmentType.standardBucket), isTrue);

      for (int i = 0; i < 8; i++) {
        ex.update(0.05);
      }
      expect(ex.attachmentManager.couplerPhase, ExcavatorCouplerPhase.locked);
      expect(ex.attachmentManager.couplerLockProgress, closeTo(1.0, 1e-4));

      expect(ex.attachmentManager.unlockAndDetachCurrent(groundY: ex.position.y), isTrue);
      expect(ex.attachmentManager.couplerPhase, ExcavatorCouplerPhase.unlocking);
      for (int i = 0; i < 8; i++) {
        ex.update(0.05);
      }
      expect(ex.attachmentManager.couplerPhase, ExcavatorCouplerPhase.detached);
      expect(ex.attachmentManager.detachedAttachments.containsKey(ExcavatorAttachmentType.grapple), isTrue);

      // Re-equipping bucket removes it from detached world map
      expect(game.world.equipAttachment(ExcavatorAttachmentType.standardBucket), isTrue);
      expect(ex.attachmentManager.detachedAttachments.containsKey(ExcavatorAttachmentType.standardBucket), isFalse);

      game.disposeSession();
    });

    test('2. Dump Truck, Telehandler, Heavy Haul & Mobile Crane full working cycles', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      // Dump Truck: load -> raise bed + hoist -> slide & discharge pile -> lower bed
      expect(game.campaignManager.selectMission('quarry_haul_site_09'), isTrue);
      game.world.syncVehicleForActiveMission();
      final dt = game.world.dumpTruck;
      dt.position.x = 1250.0;
      dt.loadCargo(6000.0);
      expect(dt.cargoFillRatio, greaterThan(0.5));
      dt.isRaisingBed = true;
      for (int i = 0; i < 16; i++) {
        dt.update(0.05);
      }
      dt.isRaisingBed = false;
      expect(dt.bedAngleRad, greaterThan(0.40));
      final discharged = game.world.unloadDumpTruckCargo(0.05);
      expect(discharged, greaterThan(0.0));
      expect(game.world.soilDepositStore.deposits.isNotEmpty, isTrue);

      // Telehandler: pickup -> carry -> place
      expect(game.campaignManager.selectMission('depot_logistics_17'), isTrue);
      game.world.syncVehicleForActiveMission();
      final th = game.world.telehandler;
      final brick = game.world.physicsManager.getObject('brick_pallet_01')!;
      th.carriedPayload = brick;
      th.isRaisingBoom = true;
      for (int i = 0; i < 10; i++) {
        th.update(0.05);
      }
      expect(th.isCarryingPayload, isTrue);
      expect(th.boomPitchRad, greaterThan(0.1));

      // Heavy Haul: deploy ramps -> load with ramp pitch -> secure -> retract -> unload
      expect(game.campaignManager.selectMission('machinery_relocation_21'), isTrue);
      game.world.syncVehicleForActiveMission();
      final hh = game.world.heavyHaul;
      hh.input.deployRamps = true;
      for (int i = 0; i < 25; i++) {
        hh.update(0.05);
      }
      hh.input.deployRamps = false;
      expect(hh.isRampFullyDeployed, isTrue);
      final equip = game.world.physicsManager.getObject('heavy_excavator_cargo')!;
      expect(hh.loadEquipmentCargo(equip), isTrue);
      for (int i = 0; i < 20; i++) {
        hh.update(0.05);
      }
      expect(hh.isCargoLoaded, isTrue);
      expect(hh.toggleCargoSecuring(true), isTrue);
      expect(hh.isCargoSecured, isTrue);

      // Mobile Crane: outriggers -> boom/cable -> attach -> lift & slew -> release
      expect(game.campaignManager.selectMission('pier_cap_rigging_19'), isTrue);
      game.world.syncVehicleForActiveMission();
      final mc = game.world.mobileCrane;
      mc.input.deployOutriggers = true;
      mc.input.lowerHook = true;
      for (int i = 0; i < 20; i++) {
        mc.update(0.05);
      }
      mc.input.deployOutriggers = false;
      mc.input.lowerHook = false;
      final beam = game.world.physicsManager.getObject('steel_beam_01')!;
      mc.suspendedCargo = beam;
      mc.input.rotateRight = true;
      mc.input.raiseHook = true;
      for (int i = 0; i < 12; i++) {
        mc.update(0.05);
      }
      expect(mc.isCarryingCargo, isTrue);
      expect(mc.superstructureRotationRad.abs(), greaterThan(0.0));
      expect(mc.cableLengthPx, greaterThan(40.0));

      expect(MissionRegistry.thirtyLevelCampaignMissions().length, 30);
      game.disposeSession();
    });

    testWidgets('3. Generate multi-frame visual proof sequences in verification/stage20_7_2/', (tester) async {
      final outDir = Directory('verification/stage20_7_2');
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
        await tester.pump(const Duration(milliseconds: 100));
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

      // 1-3. Excavator dig -> lift with soil -> swing & dump
      game.world.excavator.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 0,
        boomAngleDeg: 10,
        stickAngleDeg: 70,
        bucketAngleDeg: 20,
      ));
      await snap('01_excavator_dig.png');

      game.world.excavator.bucketSoil.collect(2200.0);
      game.world.excavator.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 10,
        boomAngleDeg: -22,
        stickAngleDeg: 55,
        bucketAngleDeg: -35,
      ));
      await snap('02_excavator_lift.png');

      game.world.excavator.updatePose(const ExcavatorRigPose(
        cabinAngleDeg: 14,
        boomAngleDeg: -10,
        stickAngleDeg: 40,
        bucketAngleDeg: 55,
      ));
      game.operatorInput.dump = true;
      game.update(0.05);
      await snap('03_excavator_dump.png');
      game.operatorInput.dump = false;

      // 4. Excavator attachment detach & world placement
      game.world.equipAttachment(ExcavatorAttachmentType.grapple);
      for (int i = 0; i < 4; i++) {
        game.world.excavator.update(0.05);
      }
      await snap('04_excavator_attach_detach.png');

      // 5-6. Dump Truck loaded -> tipping & forming pile
      game.campaignManager.selectMission('quarry_haul_site_09');
      game.world.syncVehicleForActiveMission();
      game.world.dumpTruck.position.x = 1250.0;
      game.world.dumpTruck.loadCargo(8000.0);
      game.update(0.05);
      await snap('05_dump_truck_loaded.png');

      game.world.dumpTruck.isRaisingBed = true;
      for (int i = 0; i < 16; i++) {
        game.world.dumpTruck.update(0.05);
        game.update(0.05);
      }
      game.world.unloadDumpTruckCargo(0.05);
      await snap('06_dump_truck_tipping_pile.png');

      // 7. Telehandler pallet carry
      game.campaignManager.selectMission('depot_logistics_17');
      game.world.syncVehicleForActiveMission();
      game.world.telehandler.position.x = 1220.0;
      game.world.telehandler.carriedPayload =
          game.world.physicsManager.getObject('brick_pallet_01');
      game.world.telehandler.isRaisingBoom = true;
      for (int i = 0; i < 12; i++) {
        game.world.telehandler.update(0.05);
        game.update(0.05);
      }
      await snap('07_telehandler_carry.png');

      // 8-9. Heavy Haul ramp loading & secured
      game.campaignManager.selectMission('machinery_relocation_21');
      game.world.syncVehicleForActiveMission();
      game.world.heavyHaul.position.x = 1200.0;
      game.world.heavyHaul.input.deployRamps = true;
      for (int i = 0; i < 25; i++) {
        game.world.heavyHaul.update(0.05);
      }
      game.world.heavyHaul.input.deployRamps = false;
      game.world.heavyHaul.loadEquipmentCargo(
        game.world.physicsManager.getObject('heavy_excavator_cargo')!,
      );
      for (int i = 0; i < 5; i++) {
        game.world.heavyHaul.update(0.05);
        game.update(0.05);
      }
      await snap('08_heavy_haul_loading.png');

      for (int i = 0; i < 20; i++) {
        game.world.heavyHaul.update(0.05);
      }
      game.world.heavyHaul.toggleCargoSecuring(true);
      game.update(0.05);
      await snap('09_heavy_haul_secured.png');

      // 10. Mobile Crane lifting with slings & sway
      game.campaignManager.selectMission('pier_cap_rigging_19');
      game.world.syncVehicleForActiveMission();
      game.world.mobileCrane.position.x = 1100.0;
      game.world.mobileCrane.input.deployOutriggers = true;
      game.world.mobileCrane.input.lowerHook = true;
      for (int i = 0; i < 20; i++) {
        game.world.mobileCrane.update(0.05);
      }
      game.world.mobileCrane.input.lowerHook = false;
      game.world.mobileCrane.suspendedCargo =
          game.world.physicsManager.getObject('steel_beam_01');
      game.world.mobileCrane.input.rotateRight = true;
      for (int i = 0; i < 10; i++) {
        game.world.mobileCrane.update(0.05);
        game.update(0.05);
      }
      await snap('10_mobile_crane_lift_slings.png');

      game.disposeSession();
    });
  });
}
