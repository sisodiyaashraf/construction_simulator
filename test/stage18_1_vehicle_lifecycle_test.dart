import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_manager.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_registry.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/campaign_archive.dart';
import 'package:construction_simulator/game/missions/campaign_config.dart';
import 'package:construction_simulator/game/missions/campaign_state.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/world/terrain/soil_state_archive.dart';
import 'package:construction_simulator/game/world/terrain/terrain_region_archive.dart';
import 'package:construction_simulator/game/world/terrain/world_state_archive.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/world_readiness.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  CampaignConfig createThirtyLevelCampaignConfig() =>
      CampaignConfig.thirtyLevels();

  Future<
      ({
        LocalFileTerrainRegionArchive terrain,
        LocalFileSoilStateArchive soil,
        LocalFileWorldStateArchive world,
        LocalFileMissionArchive mission,
        LocalFileCampaignArchive campaign,
      })> openArchives(Directory dir) async {
    final t = LocalFileTerrainRegionArchive(directory: dir);
    final s = LocalFileSoilStateArchive(directory: dir);
    final w = LocalFileWorldStateArchive(directory: dir);
    final m = LocalFileMissionArchive(directory: dir);
    final c = LocalFileCampaignArchive(directory: dir);
    await Future.wait([
      t.initialize(),
      s.initialize(),
      w.initialize(),
      m.initialize(),
      c.initialize(),
    ]);
    return (terrain: t, soil: s, world: w, mission: m, campaign: c);
  }

  Future<ConstructionGame> mountGame(
    WidgetTester tester, {
    LocalFileTerrainRegionArchive? terrainBackend,
    LocalFileSoilStateArchive? soilBackend,
    LocalFileWorldStateArchive? worldBackend,
    LocalFileMissionArchive? missionBackend,
    LocalFileCampaignArchive? campaignBackend,
    CampaignConfig? campaignConfig,
  }) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;

    final game = ConstructionGame(
      autoPreload: false,
      usePersistentArchive: false,
      terrainArchiveBackend: terrainBackend,
      soilStateArchiveBackend: soilBackend,
      worldStateArchiveBackend: worldBackend,
      missionArchiveBackend: missionBackend,
      campaignArchiveBackend: campaignBackend,
      campaignConfig: campaignConfig,
      config: const GameConfig(
        showDebugOverlay: false,
        showOperatorControls: false,
        cameraFollowEnabled: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameWidget<ConstructionGame>(game: game),
        ),
      ),
    );
    await pumpUntilWorldReady(tester, game);
    await tester.pump();
    return game;
  }

  group('Stage 18.1 — Vehicle Registry, Garage Separation & Paused Vehicles', () {
    test('All vehicle IDs remain unique and bi-directional with VehicleType', () {
      final defs = VehicleRegistry.allDefinitions;
      final ids = defs.map((d) => d.vehicleId).toSet();
      final types = defs.map((d) => d.type).toSet();

      expect(defs.length, VehicleType.values.length);
      expect(ids.length, defs.length);
      expect(types.length, defs.length);

      for (final type in VehicleType.values) {
        final id = VehicleRegistry.idForType(type);
        expect(VehicleRegistry.typeForId(id), type);
        expect(VehicleManager.parseVehicleType(id), type);
        expect(VehicleManager.parseVehicleType(type.name), type);
      }

      // Cement Mixer and Backhoe Loader remain marked paused from expansion scope
      expect(
        VehicleRegistry.definitionForType(VehicleType.backhoeLoader)
            .isCampaignEnabled,
        isFalse,
      );
      expect(
        VehicleRegistry.definitionForType(VehicleType.cementMixer)
            .isCampaignEnabled,
        isFalse,
      );
      expect(VehicleRegistry.activeCampaignVehicles.length, 5);
    });

    test('Garage selection never deletes other vehicles or resets upgrades', () {
      final garage = GarageStateController();

      expect(garage.selectedVehicleId, VehicleRegistry.idExcavator);
      expect(garage.allRecords.length, VehicleType.values.length);

      garage.setVehicleUpgrade(
        VehicleRegistry.idDumpTruck,
        engineLevel: 3,
        capacityLevel: 4,
      );
      garage.setVehicleUpgrade(
        VehicleRegistry.idMobileCrane,
        hydraulicsLevel: 5,
      );

      expect(garage.selectGarageVehicle(VehicleRegistry.idTelehandler), isTrue);
      expect(garage.selectedVehicleType, VehicleType.telehandler);
      expect(garage.allRecords.length, VehicleType.values.length);

      // Unselected vehicles retain exact upgrade & ownership state
      final dtRec = garage.recordFor(VehicleRegistry.idDumpTruck);
      expect(dtRec.owned, isTrue);
      expect(dtRec.unlocked, isTrue);
      expect(dtRec.engineLevel, 3);
      expect(dtRec.capacityLevel, 4);

      final mcRec = garage.recordFor(VehicleRegistry.idMobileCrane);
      expect(mcRec.hydraulicsLevel, 5);

      // Serialization roundtrip preserves all records without altering registry
      final raw = garage.toJsonMap();
      final restored = GarageStateController()..restoreFromJsonMap(raw);
      expect(restored.selectedVehicleId, VehicleRegistry.idTelehandler);
      expect(restored.recordFor(VehicleRegistry.idDumpTruck).engineLevel, 3);
      expect(restored.recordFor(VehicleRegistry.idMobileCrane).hydraulicsLevel, 5);
      expect(restored.allRecords.length, VehicleType.values.length);
    });

    test('HeavyHaul asset group covers all registered heavy haul/lowboy definitions', () {
      final repo = GameAssetRepository();
      expect(GameAssetRepository.heavyHaulAssetIds.length, 7);
      for (final id in GameAssetRepository.heavyHaulAssetIds) {
        expect(repo.getAsset(id), isNotNull);
      }
    });
  });

  group('Stage 18.1 — All-Levels Unlocked Accessibility (Levels 1–30)', () {
    testWidgets('All 30 campaign levels are unlocked and selectable immediately without completing any prior level', (
      WidgetTester tester,
    ) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cfg30 = createThirtyLevelCampaignConfig();
      final game = await mountGame(tester, campaignConfig: cfg30);

      expect(game.campaignManager.totalMissionCount, 30);
      expect(game.campaignManager.completedMissionCount, 0);

      for (final mission in cfg30.missions) {
        expect(
          game.campaignManager.isMissionUnlocked(mission.missionId),
          isTrue,
          reason: '${mission.missionId} must be unlocked from start',
        );
        expect(
          game.campaignManager.cardStatusFor(mission.missionId),
          isNot(MissionCardStatus.locked),
        );
      }

      // Jump directly to Level 30 without completing Levels 1..29
      final m30 = cfg30.missions.last;
      expect(game.campaignManager.selectMission(m30.missionId), isTrue);
      expect(game.campaignManager.selectedMissionId, m30.missionId);
      expect(game.missionManager.startMission(), isTrue);
      expect(game.missionManager.progress.state, MissionState.active);
      expect(
        game.world.vehicleManager.activeVehicleType,
        m30.resolvedAssignedVehicle,
      );
      expect(
        game.world.vehicleManager.activeVehicleWorldX,
        closeTo(m30.startingVehicleX, 1e-4),
      );
    });

    testWidgets('Legacy archive with locked missions is auto-unlocked while keeping completions and coins', (
      WidgetTester tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('s181_legacy_lock_');
      addTearDown(() async {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final cfg30 = createThirtyLevelCampaignConfig();
      final archives = await tester.runAsync(() => openArchives(dir));

      // Seed campaign snapshot where levels 2..30 were marked unlocked: false
      final seeded = CampaignSnapshot(
        worldGeneration: 1,
        campaignId: cfg30.campaignId,
        selectedMissionId: cfg30.missions.first.missionId,
        walletBalance: 500,
        transactions: const [],
        entries: [
          for (int i = 0; i < cfg30.missions.length; i++)
            MissionCampaignEntry(
              missionId: cfg30.missions[i].missionId,
              unlocked: i == 0,
              completed: i == 0,
              rewardClaimed: i == 0,
              attemptCount: i == 0 ? 1 : 0,
              replayCount: 0,
            ),
        ],
        activeAttempt: MissionSnapshot(
          worldGeneration: 1,
          missionId: cfg30.missions.first.missionId,
          state: MissionState.briefing,
          missionStarted: false,
          excavatedVolume: 0.0,
          maxDepthAchievedPx: 0.0,
          creditedBucketSoilVolume: 0.0,
          disposedVolume: 0.0,
          rewardClaimed: false,
          coinsAwarded: 0,
        ),
      );
      archives!.campaign.queueSave(seeded);
      await tester.runAsync(() => archives.campaign.flushPending());

      final reopened = await tester.runAsync(() => openArchives(dir));
      final game = await mountGame(
        tester,
        terrainBackend: reopened!.terrain,
        soilBackend: reopened.soil,
        worldBackend: reopened.world,
        missionBackend: reopened.mission,
        campaignBackend: reopened.campaign,
        campaignConfig: cfg30,
      );

      expect(game.campaignManager.walletBalance, 500);
      expect(
        game.campaignManager.isMissionCompleted(cfg30.missions.first.missionId),
        isTrue,
      );
      for (final m in cfg30.missions) {
        expect(game.campaignManager.isMissionUnlocked(m.missionId), isTrue);
      }
      expect(
        game.campaignManager.selectMission(cfg30.missions[24].missionId),
        isTrue,
      );
    });
  });

  group('Stage 18.1 — Vehicle Visibility, Mounting, Garage Isolation & Position Persistence', () {
    testWidgets('Garage selection never overrides mission-assigned vehicle; transitions spawn correct single vehicle with no duplicates', (
      WidgetTester tester,
    ) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await mountGame(tester);

      // Select Heavy Haul in the Garage while Level 1 (Excavator) is active
      expect(
        game.garageController.selectGarageVehicle(VehicleRegistry.idHeavyHaul),
        isTrue,
      );
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);

      // Select Level 5 (Telehandler) while Garage still has Heavy Haul selected
      expect(game.campaignManager.selectMission('telehandler_site_05'), isTrue);
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.telehandler);
      expect(
        game.world.vehicleManager.sceneVisibleVehicles,
        {VehicleType.telehandler},
      );
      expect(game.world.telehandler.isMounted, isTrue);
      expect(game.world.excavator.parent, isNull);
      expect(game.world.dumpTruck.parent, isNull);
      expect(game.world.mobileCrane.parent, isNull);

      // Select Level 8 (Mobile Crane), then back to Level 7 (Heavy Haul) -> single mounted vehicle each time, no duplicates
      expect(game.campaignManager.selectMission('mobile_crane_site_08'), isTrue);
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.mobileCrane);
      expect(game.world.mobileCrane.isMounted, isTrue);
      expect(game.world.telehandler.parent, isNull);

      expect(game.campaignManager.selectMission('heavy_haul_site_07'), isTrue);
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.heavyHaul);
      expect(game.world.heavyHaul.isMounted, isTrue);
      expect(game.world.mobileCrane.parent, isNull);
      expect(game.garageController.selectedVehicleId, VehicleRegistry.idHeavyHaul);

      // Count mounted vehicle components in world -> strictly 1
      final mountedVehicles = game.world.children.where((c) =>
          identical(c, game.world.excavator) ||
          identical(c, game.world.dumpTruck) ||
          identical(c, game.world.telehandler) ||
          identical(c, game.world.heavyHaul) ||
          identical(c, game.world.mobileCrane));
      expect(mountedVehicles.length, 1);
    });

    testWidgets('Level 4 keeps both Dump Truck and companion Excavator visible and mounted across switching', (
      WidgetTester tester,
    ) async {
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = await mountGame(tester);
      expect(game.campaignManager.selectMission('dump_truck_site_04'), isTrue);
      await tester.pump();

      final vm = game.world.vehicleManager;
      expect(vm.activeVehicleType, VehicleType.dumpTruck);
      expect(vm.isVehicleVisible(VehicleType.dumpTruck), isTrue);
      expect(vm.isVehicleVisible(VehicleType.excavator), isTrue);
      expect(game.world.dumpTruck.isMounted, isTrue);
      expect(game.world.excavator.isMounted, isTrue);
      expect(game.world.dumpTruck.position.x, closeTo(0.0, 1e-4));
      expect(game.world.excavator.position.x, closeTo(950.0, 1e-4));

      // Switch to Excavator via top-bar action -> Dump Truck must NOT disappear!
      game.world.handleTopBarVehicleAction(developerDebugMode: false);
      expect(vm.activeVehicleType, VehicleType.excavator);
      expect(vm.isVehicleVisible(VehicleType.excavator), isTrue);
      expect(vm.isVehicleVisible(VehicleType.dumpTruck), isTrue);
      expect(game.world.dumpTruck.isVisible, isTrue);
      expect(game.world.excavator.isVisible, isTrue);

      // Switch back to Dump Truck -> Excavator remains visible at X = 950!
      game.world.handleTopBarVehicleAction(developerDebugMode: false);
      expect(vm.activeVehicleType, VehicleType.dumpTruck);
      expect(vm.isVehicleVisible(VehicleType.dumpTruck), isTrue);
      expect(vm.isVehicleVisible(VehicleType.excavator), isTrue);
      expect(game.world.excavator.position.x, closeTo(950.0, 1e-4));
    });

    testWidgets('Independent vehicle positions and garage upgrades persist across cold restart', (
      WidgetTester tester,
    ) async {
      final dir = Directory.systemTemp.createTempSync('s181_persist_');
      addTearDown(() async {
        if (dir.existsSync()) dir.deleteSync(recursive: true);
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final a1 = await tester.runAsync(() => openArchives(dir));
      final g1 = await mountGame(
        tester,
        terrainBackend: a1!.terrain,
        soilBackend: a1.soil,
        worldBackend: a1.world,
        missionBackend: a1.mission,
        campaignBackend: a1.campaign,
      );

      // Upgrade Telehandler in Garage and select Mobile Crane in Garage
      g1.garageController.setVehicleUpgrade(
        VehicleRegistry.idTelehandler,
        engineLevel: 4,
      );
      g1.garageController.selectGarageVehicle(VehicleRegistry.idMobileCrane);

      // Switch to Level 4 (Dump Truck + Excavator), move both to distinct coordinates
      expect(g1.campaignManager.selectMission('dump_truck_site_04'), isTrue);
      g1.world.dumpTruck.position.x = 1240.0;
      g1.world.excavator.position.x = 1025.0;
      g1.world.telehandler.position.x = 710.0;
      g1.world.heavyHaul.position.x = 1880.0;
      g1.world.mobileCrane.position.x = 2250.0;
      g1.world.queueSoilStateCheckpoint(force: true);
      g1.world.queueWorldStateCheckpoint(force: true);
      g1.campaignManager.queueCampaignCheckpoint(force: true);

      await tester.runAsync(() async {
        await g1.saveAndFlushAllState();
        g1.onDispose();
      });

      // Cold restart
      final a2 = await tester.runAsync(() => openArchives(dir));
      final g2 = await mountGame(
        tester,
        terrainBackend: a2!.terrain,
        soilBackend: a2.soil,
        worldBackend: a2.world,
        missionBackend: a2.mission,
        campaignBackend: a2.campaign,
      );

      expect(g2.campaignManager.selectedMissionId, 'dump_truck_site_04');
      expect(g2.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);
      expect(g2.world.dumpTruck.position.x, closeTo(1240.0, 1e-4));
      expect(g2.world.excavator.position.x, closeTo(1025.0, 1e-4));
      expect(g2.world.telehandler.position.x, closeTo(710.0, 1e-4));
      expect(g2.world.heavyHaul.position.x, closeTo(1880.0, 1e-4));
      expect(g2.world.mobileCrane.position.x, closeTo(2250.0, 1e-4));

      // Garage selection & upgrades preserved independently of Level 4 mission vehicle
      expect(
        g2.garageController.selectedVehicleId,
        VehicleRegistry.idMobileCrane,
      );
      expect(
        g2.garageController.recordFor(VehicleRegistry.idTelehandler).engineLevel,
        4,
      );

      // Terrain ground support height synchronizes onto visible vehicles cleanly
      g2.update(0.05);
      final expectedGround = g2.world.terrain.getTrackSupportHeightAt(
        g2.world.dumpTruck.position.x,
      );
      expect(g2.world.dumpTruck.groundY, closeTo(expectedGround, 1e-4));
      expect(g2.world.dumpTruck.position.y, closeTo(expectedGround, 1e-4));
    });
  });
}
