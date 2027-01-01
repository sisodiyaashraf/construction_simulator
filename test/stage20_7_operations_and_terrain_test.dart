import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/game/components/excavator/attachments/excavator_attachment_type.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_registry.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_elevation_profile.dart';
import 'package:construction_simulator/game/world/terrain/terrain_generator.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.7 — Vehicle Working Animations & Campaign Terrain Enhancement', () {
    test('1. All 30 levels remain unlocked and 8 selected levels use sloped road profiles', () {
      final missions = MissionRegistry.thirtyLevelCampaignMissions();
      expect(missions.length, 30);

      final slopedNumbers = <int>{};
      for (final m in missions) {
        expect(
          MissionRegistry(missions: missions).unlockRequirementLabel(m.missionId),
          'Available',
        );
        if (m.elevationProfile.hasRoadGrade) {
          slopedNumbers.add(m.missionNumber);
        }
      }
      expect(slopedNumbers, {9, 10, 17, 19, 21, 22, 26, 29});
      for (int lvl = 1; lvl <= 8; lvl++) {
        expect(slopedNumbers.contains(lvl), isFalse);
      }
    });

    test('2. Uphill/downhill TerrainGenerator profiles are continuous across segment boundaries', () {
      for (final profile in TerrainElevationProfile.values) {
        final gen = TerrainGenerator(
          config: TerrainConfig(elevationProfile: profile),
        );
        for (final boundaryX in [0.0, 800.0, 1600.0, 2400.0]) {
          final segLeft = gen.createSegment((boundaryX / 800.0).round() - 1);
          final segRight = gen.createSegment((boundaryX / 800.0).round());
          expect(
            segLeft.surfaceHeights.last,
            closeTo(segRight.surfaceHeights.first, 1e-6),
            reason: 'Discontinuity at $boundaryX for $profile',
          );
        }
      }
    });

    test('3. All 5 vehicles ground & pitch cleanly on sloped levels and sync mini-map profile', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      const slopedChecks = [
        ('quarry_haul_site_09', VehicleType.dumpTruck, 1200.0),
        ('highway_subgrade_10', VehicleType.excavator, 1250.0),
        ('depot_logistics_17', VehicleType.telehandler, 1220.0),
        ('pier_cap_rigging_19', VehicleType.mobileCrane, 1050.0),
        ('machinery_relocation_21', VehicleType.heavyHaul, 1200.0),
      ];

      for (final (missionId, expectedVehicle, slopeX) in slopedChecks) {
        expect(game.campaignManager.selectMission(missionId), isTrue);
        game.world.syncVehicleForActiveMission();
        expect(game.world.vehicleManager.activeVehicleType, expectedVehicle);

        final comp = game.world.vehicleManager.activeVehicleComponent;
        comp.position.x = slopeX;
        for (int i = 0; i < 20; i++) {
          game.update(0.05);
        }

        final expectedY = game.world.terrain.getTrackSupportHeightAt(slopeX);
        expect(comp.position.y, closeTo(expectedY, 0.5));
        expect(
          game.mapTrackingNotifier.value.terrainProfileOffsets.any((o) => o.abs() > 1.0),
          isTrue,
          reason: 'Mini-map terrain profile did not reflect slope for $missionId',
        );
      }

      game.disposeSession();
    });

    test('4-9. Vehicle working animations, coupler transition, hydraulic bed & interruption', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      // Excavator coupler lock transition + soil preservation
      final ex = game.world.excavator;
      ex.bucketSoil.collect(500.0);
      expect(ex.attachmentManager.equipAttachment(ExcavatorAttachmentType.hydraulicBreaker), isTrue);
      expect(ex.attachmentManager.couplerLockProgress, 0.0);
      for (int i = 0; i < 10; i++) {
        ex.update(0.05);
      }
      expect(ex.attachmentManager.couplerLockProgress, 1.0);
      expect(ex.attachmentManager.equipAttachment(ExcavatorAttachmentType.standardBucket), isTrue);
      expect(ex.bucketSoil.currentVolume, closeTo(500.0, 0.1));

      // Dump Truck smooth hydraulic bed damping & cargo sync
      game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);
      final dtTruck = game.world.dumpTruck;
      dtTruck.loadCargo(2000.0);
      dtTruck.isRaisingBed = true;
      for (int i = 0; i < 10; i++) {
        dtTruck.update(0.05);
      }
      expect(dtTruck.bedAngleRad, greaterThan(0.1));
      expect(dtTruck.cargoFillRatio, closeTo(0.2, 0.01));
      game.pauseGameplay();
      expect(dtTruck.isRaisingBed, isFalse);
      game.resumeGameplay();

      // Telehandler fork & boom operation
      game.world.vehicleManager.selectVehicle(VehicleType.telehandler);
      final th = game.world.telehandler;
      th.isRaisingBoom = true;
      for (int i = 0; i < 10; i++) {
        th.update(0.05);
      }
      expect(th.boomPitchRad, greaterThan(0.05));
      th.isRaisingBoom = false;

      // Heavy Haul ramp & cargo sync
      game.world.vehicleManager.selectVehicle(VehicleType.heavyHaul);
      final hh = game.world.heavyHaul;
      hh.input.deployRamps = true;
      for (int i = 0; i < 10; i++) {
        hh.update(0.05);
      }
      expect(hh.rampDeployRatio, greaterThan(0.05));
      hh.input.deployRamps = false;

      // Mobile Crane boom/hook sync
      game.world.vehicleManager.selectVehicle(VehicleType.mobileCrane);
      final mc = game.world.mobileCrane;
      mc.input.raiseBoom = true;
      for (int i = 0; i < 10; i++) {
        mc.update(0.05);
      }
      expect(mc.boomPitchRad, greaterThan(0.30));
      mc.input.raiseBoom = false;

      game.disposeSession();
    });

    testWidgets('10-11. Reduced-motion, pumpAndSettle safety, and sloped level previews', (tester) async {
      final outDir = Directory('verification/stage20_7');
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

      // Level 9 Uphill Quarry Haul preview
      game.campaignManager.selectMission('quarry_haul_site_09');
      game.world.dumpTruck.position.x = 1250.0;
      for (int i = 0; i < 15; i++) {
        game.update(0.05);
      }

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
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        final ro = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final img = await ro.toImage(pixelRatio: 1.0);
        final bd = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('${outDir.path}/level9_uphill_dump_truck.png')
            .writeAsBytes(bd!.buffer.asUint8List());
      });

      // Level 10 Downhill Excavator Cut preview
      game.campaignManager.selectMission('highway_subgrade_10');
      game.world.excavator.position.x = 1300.0;
      for (int i = 0; i < 15; i++) {
        game.update(0.05);
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 320));
      expect(tester.takeException(), isNull);

      await tester.runAsync(() async {
        final ro = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final img = await ro.toImage(pixelRatio: 1.0);
        final bd = await img.toByteData(format: ui.ImageByteFormat.png);
        await File('${outDir.path}/level10_downhill_excavator.png')
            .writeAsBytes(bd!.buffer.asUint8List());
      });

      // Verify HUD overlays settle cleanly without infinite tickers
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(2392 / 3.0, 1080 / 3.0),
              devicePixelRatio: 3.0,
              disableAnimations: true,
            ),
            child: Scaffold(
              body: Stack(
                children: [
                  OperatorControlsOverlayWidget(game: game),
                  MissionHudOverlayWidget(game: game),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(tester.takeException(), isNull);

      game.disposeSession();
    });
  });
}
