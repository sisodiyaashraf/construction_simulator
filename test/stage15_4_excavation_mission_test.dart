import 'dart:convert';
import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/debug_overlay.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_archive.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/missions/mission_state.dart';
import 'package:construction_simulator/game/overlays/mission_briefing_overlay.dart';
import 'package:construction_simulator/game/overlays/mission_completed_overlay.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:construction_simulator/game/world/terrain/soil_state_archive.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_region_archive.dart';
import 'package:construction_simulator/game/world/terrain/world_state_archive.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const diggingPose = ExcavatorRigPose(
    cabinAngleDeg: 0.0,
    boomAngleDeg: 15.0,
    stickAngleDeg: 40.0,
    bucketAngleDeg: -60.0,
  );

  const dumpingPose = ExcavatorRigPose(
    cabinAngleDeg: 0.0,
    boomAngleDeg: -15.0,
    stickAngleDeg: 68.0,
    bucketAngleDeg: 100.0,
  );

  Future<Directory> createTempDir(String prefix) async =>
      Directory.systemTemp.createTempSync(prefix);

  Future<void> safeDeleteDir(Directory dir) async {
    if (!await dir.exists()) return;
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  }

  Future<({
    LocalFileTerrainRegionArchive terrain,
    LocalFileSoilStateArchive soil,
    LocalFileWorldStateArchive world,
    LocalFileMissionArchive mission,
  })> openArchives(Directory dir) async {
    final t = LocalFileTerrainRegionArchive(directory: dir);
    final s = LocalFileSoilStateArchive(directory: dir);
    final w = LocalFileWorldStateArchive(directory: dir);
    final m = LocalFileMissionArchive(directory: dir);
    await Future.wait([t.initialize(), s.initialize(), w.initialize(), m.initialize()]);
    return (terrain: t, soil: s, world: w, mission: m);
  }

  Future<ConstructionGame> mountFullMissionGame(
    WidgetTester tester, {
    required LocalFileTerrainRegionArchive terrainBackend,
    required LocalFileSoilStateArchive soilBackend,
    required LocalFileWorldStateArchive worldBackend,
    required LocalFileMissionArchive missionBackend,
    MissionConfig? missionConfig,
    TerrainConfig terrainConfig = const TerrainConfig(),
    bool cameraFollowEnabled = true,
  }) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;

    final game = ConstructionGame(
      autoPreload: false,
      usePersistentArchive: false,
      terrainConfig: terrainConfig,
      terrainArchiveBackend: terrainBackend,
      soilStateArchiveBackend: soilBackend,
      worldStateArchiveBackend: worldBackend,
      missionArchiveBackend: missionBackend,
      missionConfig: missionConfig,
      config: GameConfig(
        showDebugOverlay: false,
        showOperatorControls: true,
        cameraFollowEnabled: cameraFollowEnabled,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameWidget<ConstructionGame>(
            game: game,
            overlayBuilderMap: {
              GameConstants.operatorOverlayKey: (_, g) =>
                  OperatorControlsOverlayWidget(game: g),
              GameConstants.missionHudOverlayKey: (_, g) =>
                  MissionHudOverlayWidget(game: g),
              GameConstants.missionBriefingOverlayKey: (_, g) =>
                  MissionBriefingOverlayWidget(game: g),
              GameConstants.missionCompletedOverlayKey: (_, g) =>
                  MissionCompletedOverlayWidget(game: g),
              GameConstants.debugOverlayKey: (_, g) =>
                  DebugOverlayWidget(game: g),
            },
            initialActiveOverlays: const [
              GameConstants.operatorOverlayKey,
              GameConstants.missionHudOverlayKey,
              GameConstants.missionBriefingOverlayKey,
            ],
          ),
        ),
      ),
    );
    for (int i = 0; i < 60 && !game.world.isReady; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 10)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(game.world.isReady, isTrue);
    await tester.pump();
    await tester.pump();
    return game;
  }

  Future<ConstructionGame> createHeadlessGame({
    TerrainConfig terrainConfig = const TerrainConfig(),
    MissionConfig? missionConfig,
    double bucketCapacity = GameConstants.defaultBucketCapacity,
  }) async {
    final game = ConstructionGame(
      autoPreload: false,
      usePersistentArchive: false,
      terrainConfig: terrainConfig,
      missionConfig: missionConfig,
      config: GameConfig(
        showDebugOverlay: false,
        showOperatorControls: false,
        cameraFollowEnabled: true,
        bucketCapacity: bucketCapacity,
        rigPose: diggingPose,
      ),
    );
    await game.onLoad();
    await game.world.onLoad();
    game.update(0.02);
    return game;
  }

  /// Helper that empties the bucket cleanly at current excavator world position.
  void dumpAtCurrentSpot(ConstructionGame game) {
    game.world.excavator.updatePose(dumpingPose);
    game.setOperatorControl(OperatorControlAction.dump, true);
    for (int i = 0; i < 80 && game.world.excavator.bucketSoil.hasSoil; i++) {
      game.update(0.03);
    }
    game.setOperatorControl(OperatorControlAction.dump, false);
  }

  group('Stage 15.4 Mission 01 Foundation Excavation Tests', () {
    testWidgets(
        'Briefing opens on start, blocks counting before START MISSION, and activates cleanly',
        (WidgetTester tester) async {
      final dir = await createTempDir('s154_briefing_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final a1 = await tester.runAsync(() => openArchives(dir));
      final game = await mountFullMissionGame(
        tester,
        terrainBackend: a1!.terrain,
        soilBackend: a1.soil,
        worldBackend: a1.world,
        missionBackend: a1.mission,
      );

      // 1. Briefing opens on startup
      expect(find.byKey(const ValueKey('mission_btn_start')), findsOneWidget);
      expect(find.textContaining('FOUNDATION EXCAVATION'), findsWidgets);
      expect(game.missionManager.progress.state, MissionState.briefing);
      expect(game.missionManager.progress.missionStarted, isFalse);

      // 2. Digging while in BRIEFING (even inside excavation zone) must NOT count!
      game.world.excavator.position.x = 320.0;
      game.world.excavator.updatePose(diggingPose);
      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 15; i++) {
        game.update(0.03);
      }
      game.setOperatorControl(OperatorControlAction.dig, false);

      expect(game.world.deformationStore.totalExcavatedVolume, greaterThan(0.0));
      expect(game.missionManager.progress.excavatedVolume, 0.0);
      expect(game.missionManager.progress.maxDepthAchievedPx, 0.0);

      // 3. Tapping START MISSION closes briefing and transitions to ACTIVE
      await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 100));

      expect(game.missionManager.progress.state, MissionState.active);
      expect(game.missionManager.progress.missionStarted, isTrue);
      expect(find.byKey(const ValueKey('mission_btn_start')), findsNothing);

      // Player can reopen & close briefing anytime without resetting mission state
      await tester.tap(find.byKey(const ValueKey('mission_btn_open_briefing')));
      await tester.pump();
      expect(find.byKey(const ValueKey('mission_btn_close_briefing')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mission_btn_close_briefing')));
      await tester.pump();
      expect(game.missionManager.progress.state, MissionState.active);

      // Mission HUD collapses cleanly without hiding mission status
      expect(find.text('Soil Removed'), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mission_btn_toggle_hud')));
      await tester.pump();
      expect(find.text('Soil Removed'), findsNothing);
      await tester.tap(find.byKey(const ValueKey('mission_btn_toggle_hud')));
      await tester.pump();
      expect(find.text('Soil Removed'), findsOneWidget);
    });

    testWidgets(
        'Zone boundaries strictly enforced: outside digs ignored, inside counted, straddle split accurately',
        (WidgetTester tester) async {
      final config = MissionConfig.mission01Foundation();
      final game = await createHeadlessGame(missionConfig: config);
      game.missionManager.startMission();

      final terrain = game.world.terrain;
      final zoneMin = config.excavationZone.minX; // 280.0
      final zoneMax = config.excavationZone.maxX; // 980.0

      // Outside zone dig (X = 120.0, radius 46 -> max reach 166 < 280)
      final outRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(120.0, GameConstants.groundSurfaceY + 30.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(120.0, GameConstants.groundSurfaceY + 24.0),
          width: 32,
          height: 32,
        ),
        dt: 0.04,
      );
      expect(outRes.validDig, isTrue);
      expect(outRes.removedVolumeInRange(zoneMin, zoneMax), 0.0);
      final creditedOut = game.missionManager.recordDig(outRes);
      expect(creditedOut, 0.0);
      expect(game.missionManager.progress.excavatedVolume, 0.0);
      expect(game.missionManager.progress.maxDepthAchievedPx, 0.0);

      // Straddling boundary dig right on zoneMin (X = 280.0 -> ~half outside, ~half inside)
      final straddleRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(zoneMin, GameConstants.groundSurfaceY + 35.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(zoneMin, GameConstants.groundSurfaceY + 28.0),
          width: 32,
          height: 32,
        ),
        dt: 0.04,
      );
      expect(straddleRes.validDig, isTrue);
      final inZonePart = straddleRes.removedVolumeInRange(zoneMin, zoneMax);
      expect(inZonePart, greaterThan(0.0));
      expect(inZonePart, lessThan(straddleRes.removedVolume));
      final outZonePart = straddleRes.removedVolumeInRange(-5000.0, zoneMin);
      expect(inZonePart + outZonePart, closeTo(straddleRes.removedVolume, 1e-4));

      final creditedStraddle = game.missionManager.recordDig(straddleRes);
      expect(creditedStraddle, closeTo(inZonePart, 1e-6));
      expect(game.missionManager.progress.excavatedVolume, closeTo(inZonePart, 1e-6));

      // Live currentDepthPx reflects depth inside zone vs 0.0 outside zone
      game.world.excavator.position.x = 120.0; // bucket outside zone (<280)
      game.update(0.02);
      expect(game.missionManager.progress.currentDepthPx, 0.0);

      // Deep inside zone dig (X = 620.0, completely inside 280..980)
      final insideBefore = game.missionManager.progress.excavatedVolume;
      final inRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(620.0, GameConstants.groundSurfaceY + 45.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(620.0, GameConstants.groundSurfaceY + 38.0),
          width: 32,
          height: 32,
        ),
        dt: 0.04,
      );
      expect(inRes.validDig, isTrue);
      expect(inRes.removedVolumeInRange(zoneMin, zoneMax), closeTo(inRes.removedVolume, 1e-6));
      game.missionManager.recordDig(inRes);
      expect(
        game.missionManager.progress.excavatedVolume,
        closeTo(insideBefore + inRes.removedVolume, 1e-6),
      );
      expect(
        game.missionManager.progress.maxDepthAchievedPx,
        closeTo(inRes.maxDepthInRange(zoneMin, zoneMax), 1e-6),
      );
    });

    testWidgets(
        'Multi-cycle excavation & disposal: ignores outside dumps/outside soil, completes only with all 3 objectives, grants reward once',
        (WidgetTester tester) async {
      // Slightly faster dig/dump rate only for deterministic test speed while preserving real capacity 2500
      final config = MissionConfig.mission01Foundation();
      final game = await createHeadlessGame(missionConfig: config);
      game.missionManager.startMission();

      final ex = game.world.excavator;
      final zone = config.excavationZone;
      final disposal = config.disposalZone;

      // 1. Dig outside zone, then dump INSIDE disposal zone -> must NOT count toward disposal!
      ex.position.x = -120.0;
      ex.updatePose(diggingPose);
      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 20; i++) {
        game.update(0.03);
      }
      game.setOperatorControl(OperatorControlAction.dig, false);
      expect(ex.bucketSoil.currentVolume, greaterThan(50.0));
      expect(game.missionManager.progress.excavatedVolume, 0.0);
      expect(game.missionManager.progress.creditedBucketSoilVolume, 0.0);

      // Haul and dump inside Disposal Zone (discharge mouth ~+100 ahead of ex.position.x)
      ex.position.x = disposal.centerX - 100.0;
      dumpAtCurrentSpot(game);
      expect(ex.bucketSoil.isEmpty, isTrue);
      expect(game.missionManager.progress.disposedVolume, 0.0);
      expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);

      // 2. Dig in-zone, then dump OUTSIDE disposal zone (between zone & disposal at ~1080) -> must NOT count!
      ex.position.x = zone.minX + 120.0;
      ex.updatePose(diggingPose);
      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 35; i++) {
        game.update(0.03);
      }
      game.setOperatorControl(OperatorControlAction.dig, false);
      final firstInZone = game.missionManager.progress.excavatedVolume;
      expect(firstInZone, greaterThan(200.0));

      ex.position.x = 960.0; // Discharge ~ 1060, strictly outside [1180..1580]
      dumpAtCurrentSpot(game);
      expect(game.missionManager.progress.disposedVolume, 0.0);
      expect(game.missionManager.progress.creditedBucketSoilVolume, 0.0);
      expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);

      // 3. Bucket capacity (2500) cannot complete mission requiring 7000 volume!
      // Execute multiple real dig -> haul -> dump cycles until requiredVolume (7000) & depth (>=70px)
      double pitX = zone.minX + 120.0;
      int cycles = 0;
      while (game.missionManager.progress.state != MissionState.completed && cycles < 16) {
        ex.position.x = pitX;
        ex.updatePose(diggingPose);
        game.setOperatorControl(OperatorControlAction.dig, true);
        int steps = 0;
        while (!ex.bucketSoil.isFull && steps < 110) {
          game.update(0.04);
          steps++;
          if (steps % 25 == 0 && game.world.lastRemovedVolumePerUpdate == 0.0) {
            pitX += 48.0;
            if (pitX > zone.maxX - 180.0) pitX = zone.minX + 120.0;
            ex.position.x = pitX;
          }
        }
        game.setOperatorControl(OperatorControlAction.dig, false);

        // Before all 3 objectives are satisfied, state MUST remain active and coins == 0
        if (!game.missionManager.progress.allObjectivesMet(config)) {
          expect(game.missionManager.progress.state, MissionState.active);
          expect(game.missionManager.progress.rewardClaimed, isFalse);
          expect(game.missionManager.progress.coinsAwarded, 0);
        }

        // Haul & dump inside Disposal Zone
        ex.position.x = disposal.centerX - 100.0;
        dumpAtCurrentSpot(game);
        cycles++;
        pitX += 70.0;
        if (pitX > zone.maxX - 180.0) pitX = zone.minX + 120.0;
      }

      final doneProgress = game.missionManager.progress;
      expect(doneProgress.state, MissionState.completed);
      expect(doneProgress.isDepthMet(config), isTrue);
      expect(doneProgress.isExcavationVolumeMet(config), isTrue);
      expect(doneProgress.isDisposalVolumeMet(config), isTrue);
      expect(doneProgress.maxDepthAchievedPx, greaterThanOrEqualTo(config.requiredDepthPx - 1e-3));
      expect(doneProgress.excavatedVolume, greaterThanOrEqualTo(config.requiredVolume - 1e-3));
      expect(doneProgress.disposedVolume, greaterThanOrEqualTo(config.requiredVolume - 1e-3));
      expect(doneProgress.rewardClaimed, isTrue);
      expect(doneProgress.coinsAwarded, config.rewardCoins);
      expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);

      // Further digging/dumping MUST NOT duplicate reward!
      ex.position.x = zone.centerX;
      ex.updatePose(diggingPose);
      game.setOperatorControl(OperatorControlAction.dig, true);
      game.update(0.04);
      game.setOperatorControl(OperatorControlAction.dig, false);
      ex.position.x = disposal.centerX - 180.0;
      dumpAtCurrentSpot(game);
      expect(game.missionManager.progress.coinsAwarded, config.rewardCoins);
    });

    testWidgets(
        'Completion strictly requires ALL 3 objectives: depth < 70 fails completion even with 7000 volume',
        (WidgetTester tester) async {
      // Shallow maxDigDepth = 45.0 forces depth below 70.0 even after hauling > 7000 soil!
      final config = MissionConfig.mission01Foundation();
      final game = await createHeadlessGame(
        terrainConfig: const TerrainConfig(maxDigDepth: 45.0),
        missionConfig: config,
      );
      game.missionManager.startMission();

      final ex = game.world.excavator;
      double pitX = config.excavationZone.minX + 60.0;
      for (int c = 0; c < 4; c++) {
        ex.position.x = pitX;
        ex.updatePose(diggingPose);
        game.setOperatorControl(OperatorControlAction.dig, true);
        for (int s = 0; s < 60 && !ex.bucketSoil.isFull; s++) {
          game.update(0.04);
          if (s % 15 == 0) {
            pitX += 32.0;
            ex.position.x = pitX;
          }
        }
        game.setOperatorControl(OperatorControlAction.dig, false);
        ex.position.x = config.disposalZone.centerX - 180.0;
        dumpAtCurrentSpot(game);
        pitX += 80.0;
      }

      expect(game.missionManager.progress.excavatedVolume, greaterThan(config.requiredVolume));
      expect(game.missionManager.progress.disposedVolume, greaterThan(config.requiredVolume));
      expect(game.missionManager.progress.maxDepthAchievedPx, lessThan(config.requiredDepthPx));
      expect(game.missionManager.progress.state, MissionState.active);
      expect(game.missionManager.progress.rewardClaimed, isFalse);
      expect(game.missionManager.progress.coinsAwarded, 0);
    });

    testWidgets(
        'Camera movement, terrain segment eviction, background/resume, and cold restart preserve mission state',
        (WidgetTester tester) async {
      final dir = await createTempDir('s154_persist_evict_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final tightTerrain = const TerrainConfig(
        retainBehindMargin: 600.0,
        maxRetainedSegments: 5,
      );

      final a1 = await tester.runAsync(() => openArchives(dir));
      final g1 = await mountFullMissionGame(
        tester,
        terrainBackend: a1!.terrain,
        soilBackend: a1.soil,
        worldBackend: a1.world,
        missionBackend: a1.mission,
        terrainConfig: tightTerrain,
      );

      // Start Mission via UI
      await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
      await tester.pump();
      expect(g1.missionManager.progress.state, MissionState.active);

      // Dig inside zone
      g1.world.excavator.position.x = 340.0;
      g1.world.excavator.updatePose(diggingPose);
      g1.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 40; i++) {
        g1.update(0.03);
      }
      g1.setOperatorControl(OperatorControlAction.dig, false);

      // Haul and dump partial load inside Disposal Zone
      g1.world.excavator.position.x = 1200.0; // Discharge ~ 1380 inside [1180..1580]
      dumpAtCurrentSpot(g1);

      final savedExcav = g1.missionManager.progress.excavatedVolume;
      final savedDepth = g1.missionManager.progress.maxDepthAchievedPx;
      final savedDisposed = g1.missionManager.progress.disposedVolume;
      expect(savedExcav, greaterThan(200.0));
      expect(savedDepth, greaterThan(15.0));
      expect(savedDisposed, greaterThan(200.0));

      // Move far away (camX = +4500) to force segment eviction of [0..1600]!
      g1.world.excavator.position.x = 4500.0;
      for (int i = 0; i < 60; i++) {
        g1.update(0.04);
      }
      expect(g1.camera.viewfinder.position.x, greaterThan(3000.0));
      // Zone coordinates and mission counters remain completely intact after camera pan & eviction!
      expect(g1.missionManager.config.excavationZone.minX, 280.0);
      expect(g1.missionManager.config.disposalZone.minX, 1180.0);
      expect(g1.missionManager.progress.excavatedVolume, closeTo(savedExcav, 1e-6));
      expect(g1.missionManager.progress.disposedVolume, closeTo(savedDisposed, 1e-6));

      // Background/resume lifecycle flush
      await tester.runAsync(() async {
        await g1.saveAndFlushAllState();
        g1.onDispose();
      });

      // Cold restart with fresh archives
      final a2 = await tester.runAsync(() => openArchives(dir));
      expect(a2!.mission.hasSavedState, isTrue);
      final g2 = await mountFullMissionGame(
        tester,
        terrainBackend: a2.terrain,
        soilBackend: a2.soil,
        worldBackend: a2.world,
        missionBackend: a2.mission,
        terrainConfig: tightTerrain,
      );

      expect(g2.missionManager.progress.state, MissionState.active);
      expect(g2.missionManager.progress.missionStarted, isTrue);
      expect(g2.missionManager.progress.excavatedVolume, closeTo(savedExcav, 1e-4));
      expect(g2.missionManager.progress.maxDepthAchievedPx, closeTo(savedDepth, 1e-4));
      expect(g2.missionManager.progress.disposedVolume, closeTo(savedDisposed, 1e-4));
      expect(find.byKey(const ValueKey('mission_btn_start')), findsNothing);
      expect(g2.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);
    });

    testWidgets(
        'Arm RESET preserves mission state; MENU -> RESET WORLD clears mission progress & reward, and interrupted crash reset cannot restore old mission',
        (WidgetTester tester) async {
      final dir = await createTempDir('s154_reset_world_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // Use compact test mission config so full completion + UI flow runs deterministically
      const compactConfig = MissionConfig(
        missionId: 'foundation_excavation_01',
        title: 'MISSION 01 — FOUNDATION EXCAVATION',
        shortTitle: 'MISSION 01 — FOUNDATION',
        objectiveSummary: 'Test mission',
        excavationZone: ExcavationZoneConfig(
          minX: 280.0,
          maxX: 980.0,
          targetDepthPx: 30.0,
        ),
        disposalZone: DisposalZoneConfig(
          minX: 1180.0,
          maxX: 1580.0,
        ),
        requiredVolume: 400.0,
        rewardCoins: 500,
      );

      final a1 = await tester.runAsync(() => openArchives(dir));
      final g1 = await mountFullMissionGame(
        tester,
        terrainBackend: a1!.terrain,
        soilBackend: a1.soil,
        worldBackend: a1.world,
        missionBackend: a1.mission,
        missionConfig: compactConfig,
      );

      await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
      await tester.pump();

      // Dig & complete compact Mission 01
      g1.world.excavator.position.x = 340.0;
      g1.world.excavator.updatePose(diggingPose);
      g1.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 45; i++) {
        g1.update(0.03);
      }
      g1.setOperatorControl(OperatorControlAction.dig, false);

      g1.world.excavator.position.x = 1260.0;
      dumpAtCurrentSpot(g1);
      await tester.pump(const Duration(milliseconds: 50));

      expect(g1.missionManager.progress.state, MissionState.completed);
      expect(g1.missionManager.progress.coinsAwarded, 500);
      expect(find.byKey(const ValueKey('mission_btn_continue')), findsOneWidget);
      await tester.tap(find.byKey(const ValueKey('mission_btn_continue')));
      await tester.pump();
      expect(find.byKey(const ValueKey('mission_btn_continue')), findsNothing);

      // Arm RESET preserves mission state & coins
      await tester.tap(find.byKey(const ValueKey('op_btn_reset_pose')));
      await tester.pump();
      expect(g1.missionManager.progress.state, MissionState.completed);
      expect(g1.missionManager.progress.coinsAwarded, 500);

      // Flush and verify RESET WORLD clears mission state completely
      await tester.runAsync(() => g1.saveAndFlushAllState());
      expect(a1.mission.stateFile.existsSync(), isTrue);

      await tester.tap(find.byKey(const ValueKey('op_btn_pause_menu')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('menu_btn_reset_world')));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.tap(find.byKey(const ValueKey('confirm_reset_confirm')));
      for (int i = 0; i < 40 && g1.missionManager.progress.state != MissionState.briefing; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 200));

      expect(g1.missionManager.progress.state, MissionState.briefing);
      expect(g1.missionManager.progress.excavatedVolume, 0.0);
      expect(g1.missionManager.progress.maxDepthAchievedPx, 0.0);
      expect(g1.missionManager.progress.disposedVolume, 0.0);
      expect(g1.missionManager.progress.rewardClaimed, isFalse);
      expect(g1.missionManager.progress.coinsAwarded, 0);
      expect(find.byKey(const ValueKey('mission_btn_start')), findsOneWidget);
      expect(a1.mission.stateFile.existsSync(), isFalse);

      // Start fresh mission again after reset & test interrupted reset recovery!
      await tester.tap(find.byKey(const ValueKey('mission_btn_start')));
      await tester.pump();
      expect(g1.missionManager.progress.state, MissionState.active);
      g1.world.excavator.position.x = 340.0;
      g1.world.excavator.updatePose(diggingPose);
      g1.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 20; i++) {
        g1.update(0.03);
      }
      g1.setOperatorControl(OperatorControlAction.dig, false);

      await tester.runAsync(() async {
        await g1.saveAndFlushAllState();
        // Simulate crash immediately after staging `phase: resetting` before deleting mission_state.json!
        final staged = await a1.world.beginResetTransaction();
        expect(staged, isTrue);
        g1.onDispose();
      });
      expect(a1.mission.stateFile.existsSync(), isTrue);

      final a2 = await tester.runAsync(() => openArchives(dir));
      expect(a2!.world.requiresResetRecovery, isTrue);
      final g2 = await mountFullMissionGame(
        tester,
        terrainBackend: a2.terrain,
        soilBackend: a2.soil,
        worldBackend: a2.world,
        missionBackend: a2.mission,
        missionConfig: compactConfig,
      );

      // Interrupted reset MUST have purged old mission progress cleanly!
      expect(g2.missionManager.progress.state, MissionState.briefing);
      expect(g2.missionManager.progress.excavatedVolume, 0.0);
      expect(g2.missionManager.progress.coinsAwarded, 0);
      expect(a2.mission.stateFile.existsSync(), isFalse);
    });

    test('Corrupted mission archive recovers cleanly without crash', () async {
      final dir = await createTempDir('s154_corrupt_');
      addTearDown(() => safeDeleteDir(dir));

      final file = File('${dir.path}${Platform.pathSeparator}mission_state.json');

      // 1. Malformed JSON
      await file.writeAsString('{broken json', flush: true);
      final a1 = LocalFileMissionArchive(directory: dir);
      await a1.initialize();
      expect(a1.corruptedCount, 1);
      expect(a1.hasSavedState, isFalse);

      // 2. Valid JSON with tampered checksum
      final valid = const MissionSnapshot(
        worldGeneration: 2,
        missionId: 'foundation_excavation_01',
        state: MissionState.active,
        missionStarted: true,
        excavatedVolume: 1200.0,
        maxDepthAchievedPx: 40.0,
        creditedBucketSoilVolume: 500.0,
        disposedVolume: 700.0,
        rewardClaimed: false,
        coinsAwarded: 0,
      );
      final parsed = jsonDecode(valid.encodeJson()) as Map<String, dynamic>;
      parsed['coins_awarded'] = 999999; // tampered!
      await file.writeAsString(jsonEncode(parsed), flush: true);

      final a2 = LocalFileMissionArchive(directory: dir);
      await a2.initialize();
      expect(a2.corruptedCount, 1);
      expect(a2.hasSavedState, isFalse);

      // 3. Stale generation save is fenced out & rejected cleanly
      a2.setAcceptedGeneration(3);
      expect(a2.queueSave(valid), isFalse);
      expect(a2.staleSaveRejectedCount, 1);
    });

    testWidgets(
        'Responsive viewport expands seamlessly on ultrawide 2392x1080 screens without blue pillarbox bars',
        (WidgetTester tester) async {
      final dir = await createTempDir('s154_ultrawide_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final a = await tester.runAsync(() => openArchives(dir));
      final g = await mountFullMissionGame(
        tester,
        terrainBackend: a!.terrain,
        soilBackend: a.soil,
        worldBackend: a.world,
        missionBackend: a.mission,
      );

      // Resize canvas to ultrawide RMX5110 aspect ratio (2392x1080 = ~2.215:1)
      tester.view.physicalSize = const Size(2392, 1080);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(g.camera.viewport.size.x, closeTo(2392.0, 1.0));
      expect(g.camera.viewport.size.y, closeTo(1080.0, 1.0));
      expect(g.camera.viewport.virtualSize.y, closeTo(720.0, 1.0));
      expect(g.camera.viewport.virtualSize.x, greaterThan(1590.0));
      expect(g.currentLogicalViewportWidth, greaterThan(1590.0));
    });
  });
}
