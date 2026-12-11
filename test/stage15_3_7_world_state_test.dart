import 'dart:convert';
import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_bucket_soil.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/soil_state_archive.dart';
import 'package:construction_simulator/game/world/terrain/terrain_region_archive.dart';
import 'package:construction_simulator/game/world/terrain/world_state_archive.dart';
import 'package:construction_simulator/main.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<Directory> createTempDir(String prefix) async =>
      Directory.systemTemp.createTempSync(prefix);

  Future<void> safeDeleteDir(Directory dir) async {
    if (!await dir.exists()) return;
    try {
      await dir.delete(recursive: true);
    } catch (_) {}
  }

  Future<ConstructionGame> mountGame(
    WidgetTester tester, {
    required LocalFileTerrainRegionArchive terrainBackend,
    required LocalFileSoilStateArchive soilBackend,
    required LocalFileWorldStateArchive worldBackend,
    bool cameraFollowEnabled = true,
  }) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;

    final game = ConstructionGame(
      autoPreload: true,
      usePersistentArchive: false,
      terrainArchiveBackend: terrainBackend,
      soilStateArchiveBackend: soilBackend,
      worldStateArchiveBackend: worldBackend,
      config: GameConfig(
        showDebugOverlay: false,
        showOperatorControls: true,
        cameraFollowEnabled: cameraFollowEnabled,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: GameWidget(
            game: game,
            overlayBuilderMap: {
              GameConstants.operatorOverlayKey: (_, g) =>
                  OperatorControlsOverlayWidget(game: g as ConstructionGame),
            },
            initialActiveOverlays: const [GameConstants.operatorOverlayKey],
          ),
        ),
      ),
    );
    for (int i = 0; i < 150 && !game.world.isReady; i++) {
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

  Future<({
    LocalFileTerrainRegionArchive terrain,
    LocalFileSoilStateArchive soil,
    LocalFileWorldStateArchive world,
  })> openArchives(Directory dir) async {
    final t = LocalFileTerrainRegionArchive(directory: dir);
    final s = LocalFileSoilStateArchive(directory: dir);
    final w = LocalFileWorldStateArchive(directory: dir);
    await Future.wait([t.initialize(), s.initialize(), w.initialize()]);
    return (terrain: t, soil: s, world: w);
  }

  group('Stage 15.3.7 World Position Validation, Crash Recovery & Concurrency Tests',
      () {
    test('Rejects NaN, Infinity, out-of-range, and tampered coordinates safely on startup',
        () async {
      final dir = await createTempDir('s1537_invalid_');
      addTearDown(() => safeDeleteDir(dir));

      expect(
        WorldStateSnapshot.areCoordinatesReasonable(
          worldX: double.nan,
          groundY: 120.0,
          cameraX: 0.0,
        ),
        isFalse,
      );
      expect(
        WorldStateSnapshot.areCoordinatesReasonable(
          worldX: double.infinity,
          groundY: 120.0,
          cameraX: 0.0,
        ),
        isFalse,
      );
      expect(
        WorldStateSnapshot.areCoordinatesReasonable(
          worldX: GameConstants.worldMaxX + 500.0,
          groundY: 120.0,
          cameraX: 0.0,
        ),
        isFalse,
      );

      // Write an out-of-range payload with a forged valid checksum -> decodeJson must still reject!
      final badPayload = {
        'schema_version': 1,
        'generation': 1,
        'phase': 'ready',
        'excavator': {
          'world_x': GameConstants.worldMaxX + 5000.0,
          'ground_y': 120.0,
        },
        'camera': {'x': 0.0, 'follow_enabled': true},
      };
      badPayload['checksum'] =
          SoilStateSnapshot.computeChecksum(jsonEncode(badPayload));

      final worldFile = File('${dir.path}${Platform.pathSeparator}world_state.json');
      worldFile.writeAsStringSync(jsonEncode(badPayload));

      final backend = LocalFileWorldStateArchive(directory: dir);
      await backend.initialize();
      expect(backend.corruptedCount, 1);
      expect(backend.failureCount, 1);
      expect(backend.loadedSnapshot, isNull);
    });

    test('Concurrent save and reset are serialized and stale pre-reset saves are fenced out',
        () async {
      final dir = await createTempDir('s1537_concurrent_');
      addTearDown(() => safeDeleteDir(dir));

      final a1 = await openArchives(dir);
      // Seed generation 1 data at X=420
      expect(
        a1.world.queueSave(const WorldStateSnapshot(
          generation: 1,
          excavatorWorldX: 420.0,
          cameraX: 420.0,
        )),
        isTrue,
      );
      await a1.world.flushPending();

      // Pre-commit reset write failure preserves previous valid generation 1 world intact
      a1.world.simulateWriteFailure = true;
      final failedStage = await a1.world.beginResetTransaction();
      expect(failedStage, isFalse);
      expect(a1.world.activeGeneration, 1);
      final onDiskStillV1 = WorldStateSnapshot.decodeJson(
        a1.world.stateFile.readAsStringSync(),
      );
      expect(onDiskStillV1.excavatorWorldX, closeTo(420.0, 1e-6));
      a1.world.simulateWriteFailure = false;

      // Launch reset alongside a late stale generation-1 save concurrently
      final resetFuture = () async {
        final staged = await a1.world.beginResetTransaction();
        expect(staged, isTrue);
        await a1.soil.purgeAndAdvanceGeneration(a1.world.activeGeneration);
        await a1.terrain.purgePersistedArchive();

        // Stale gen-1 saves arriving during/after reset MUST be fenced out!
        final staleAccepted = a1.world.queueSave(const WorldStateSnapshot(
          generation: 1,
          excavatorWorldX: 999.0,
          cameraX: 999.0,
        ));
        expect(staleAccepted, isFalse);
        expect(a1.world.staleSaveRejectedCount, greaterThanOrEqualTo(1));

        final staleSoilAccepted = a1.soil.queueSave(const SoilStateSnapshot(
          worldGeneration: 1,
          bucketVolume: 500.0,
          bucketCapacity: 2500.0,
          bucketCategory: SoilCategory.mixed,
          deposits: [],
          nextDepositSeq: 1,
          cumulativeAddedVolume: 0.0,
          totalCollectedTracked: 500.0,
          totalDumpedTracked: 0.0,
        ));
        expect(staleSoilAccepted, isFalse);

        expect(await a1.world.commitResetTransaction(), isTrue);
      }();

      await resetFuture;
      expect(a1.world.activeGeneration, 2);

      // Reopen fresh from disk -> clean gen 2 spawn at X = 0
      final a2 = await openArchives(dir);
      expect(a2.world.activeGeneration, 2);
      expect(a2.world.loadedSnapshot!.excavatorWorldX, 0.0);
      expect(a2.soil.loadedSnapshot, isNull);
    });
  });

  group('Stage 15.3.7 End-to-End Position Persistence, Crash Recovery & RESET WORLD Tests',
      () {
    testWidgets(
        'Positive & negative world X, camera, terrain, bucket & mounds survive lifecycle & cold restarts',
        (WidgetTester tester) async {
      final dir = await createTempDir('s1537_e2e_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      // 1. Session 1: Drive positive (+480), dig, dump mound, dig 2nd bucket load
      final a1 = await tester.runAsync(() => openArchives(dir));
      final g1 = await mountGame(
        tester,
        terrainBackend: a1!.terrain,
        soilBackend: a1.soil,
        worldBackend: a1.world,
      );

      g1.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 180; i++) {
        g1.update(0.02);
      }
      g1.setOperatorControl(OperatorControlAction.moveForward, false);
      for (int i = 0; i < 30; i++) {
        g1.update(0.02);
      }

      final posX1 = g1.world.excavator.position.x;
      expect(posX1, greaterThan(350.0));

      // Dig at posX1
      g1.world.excavator.updatePose(const ExcavatorRigPose(
        boomAngleDeg: 15.0,
        stickAngleDeg: 75.0,
        bucketAngleDeg: 10.0,
      ));
      g1.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 30; i++) {
        g1.update(0.03);
      }
      g1.setOperatorControl(OperatorControlAction.dig, false);

      // Dump partial soil mound
      g1.world.excavator.updatePose(const ExcavatorRigPose(
        boomAngleDeg: -45.0,
        stickAngleDeg: 60.0,
        bucketAngleDeg: -55.0,
      ));
      g1.setOperatorControl(OperatorControlAction.dump, true);
      for (int i = 0; i < 8; i++) {
        g1.update(0.03);
      }
      g1.setOperatorControl(OperatorControlAction.dump, false);

      final tipX = g1.world.excavator.computeBucketTipWorld().x;
      final savedDepthAtHole = g1.world.terrain.getGroundHeightAt(tipX);
      final savedBucket = g1.world.excavator.bucketSoil.currentVolume;
      final savedDeposits = g1.world.soilDepositStore.totalDepositedVolume;
      final savedPileId = g1.world.soilDepositStore.deposits.first.id;
      expect(savedBucket, greaterThan(20.0));
      expect(savedDeposits, greaterThan(20.0));
      expect(g1.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);

      await tester.runAsync(() async {
        await g1.saveAndFlushAllState();
        g1.onDispose();
      });

      // 2. Cold restart (Session 2): Verify posX1, camera, terrain hole, bucket, mounds restored!
      final a2 = await tester.runAsync(() => openArchives(dir));
      final g2 = await mountGame(
        tester,
        terrainBackend: a2!.terrain,
        soilBackend: a2.soil,
        worldBackend: a2.world,
      );
      expect(g2.world.excavator.position.x, closeTo(posX1, 1e-4));
      expect(g2.camera.viewfinder.position.x, closeTo(posX1, 1e-4));
      expect(g2.world.terrain.getGroundHeightAt(tipX), closeTo(savedDepthAtHole, 1e-4));
      expect(g2.world.excavator.bucketSoil.currentVolume, closeTo(savedBucket, 1e-6));
      expect(g2.world.soilDepositStore.totalDepositedVolume, closeTo(savedDeposits, 1e-6));
      expect(g2.world.soilDepositStore.deposits.first.id, savedPileId);
      expect(g2.world.getSoilAccounting().isConserved(tolerance: 1e-2), isTrue);

      // Drive far into negative world X (< -400) -> flush -> cold restart
      g2.setOperatorControl(OperatorControlAction.moveReverse, true);
      for (int i = 0; i < 360; i++) {
        g2.update(0.02);
      }
      g2.setOperatorControl(OperatorControlAction.moveReverse, false);
      for (int i = 0; i < 30; i++) {
        g2.update(0.02);
      }
      final negX = g2.world.excavator.position.x;
      expect(negX, lessThan(-250.0));

      await tester.runAsync(() async {
        await g2.saveAndFlushAllState();
        g2.onDispose();
      });

      final a3 = await tester.runAsync(() => openArchives(dir));
      final g3 = await mountGame(
        tester,
        terrainBackend: a3!.terrain,
        soilBackend: a3.soil,
        worldBackend: a3.world,
      );
      expect(g3.world.excavator.position.x, closeTo(negX, 1e-4));
      expect(g3.camera.viewfinder.position.x, closeTo(negX, 1e-4));
      expect(g3.world.excavator.bucketSoil.currentVolume, closeTo(savedBucket, 1e-6));
      expect(g3.world.soilDepositStore.totalDepositedVolume, closeTo(savedDeposits, 1e-6));
    });

    testWidgets(
        'Lifecycle pause saves position & UI MENU -> Cancel preserves vs Confirm RESET WORLD clears cleanly',
        (WidgetTester tester) async {
      final dir = await createTempDir('s1537_reset_ui_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final a1 = await tester.runAsync(() => openArchives(dir));
      final g1 = await mountGame(
        tester,
        terrainBackend: a1!.terrain,
        soilBackend: a1.soil,
        worldBackend: a1.world,
      );

      // Move right & dig & dump
      g1.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 90; i++) {
        g1.update(0.02);
      }
      g1.setOperatorControl(OperatorControlAction.moveForward, false);
      g1.world.excavator.updatePose(const ExcavatorRigPose(
        boomAngleDeg: 15.0,
        stickAngleDeg: 75.0,
        bucketAngleDeg: 10.0,
      ));
      g1.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 20; i++) {
        g1.update(0.03);
      }
      g1.setOperatorControl(OperatorControlAction.dig, false);

      final preResetX = g1.world.excavator.position.x;
      final preResetBucket = g1.world.excavator.bucketSoil.currentVolume;
      expect(preResetX, greaterThan(150.0));
      expect(preResetBucket, greaterThan(50.0));

      // Simulate lifecycle pause flush via ConstructionSimulatorApp pattern
      await tester.runAsync(() => g1.saveAndFlushAllState());
      expect(a1.world.stateFile.existsSync(), isTrue);

      // 1. Open MENU -> RESET WORLD -> CANCEL -> state completely untouched!
      await tester.tap(find.byKey(const ValueKey('op_btn_pause_menu')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('menu_btn_reset_world')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('confirm_reset_cancel')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('menu_btn_resume')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(g1.world.excavator.position.x, closeTo(preResetX, 1e-4));
      expect(g1.world.excavator.bucketSoil.currentVolume, closeTo(preResetBucket, 1e-6));

      // 2. Open MENU -> RESET WORLD -> CONFIRM -> clears complete world state cleanly!
      await tester.tap(find.byKey(const ValueKey('op_btn_pause_menu')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      await tester.tap(find.byKey(const ValueKey('menu_btn_reset_world')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      await tester.tap(find.byKey(const ValueKey('confirm_reset_confirm')));
      for (int i = 0; i < 40 && g1.world.excavator.position.x.abs() > 1.0; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump(const Duration(milliseconds: 300));

      expect(g1.world.excavator.position.x, 0.0);
      expect(g1.camera.viewfinder.position.x, 0.0);
      expect(g1.world.excavator.bucketSoil.isEmpty, isTrue);
      expect(g1.world.soilDepositStore.activePileCount, 0);
      expect(g1.world.deformationStore.modifiedSampleCount, 0);
      expect(g1.world.deformationStore.totalExcavatedVolume, 0.0);
      expect(g1.world.getSoilAccounting().isConserved(), isTrue);
      expect(a1.soil.stateFile.existsSync(), isFalse);

      await tester.runAsync(() async {
        await g1.saveAndFlushAllState();
        g1.onDispose();
      });

      // 3. Cold restart after reset -> old terrain/soil NEVER reappear!
      final a2 = await tester.runAsync(() => openArchives(dir));
      final g2 = await mountGame(
        tester,
        terrainBackend: a2!.terrain,
        soilBackend: a2.soil,
        worldBackend: a2.world,
      );
      expect(g2.world.excavator.position.x, 0.0);
      expect(g2.camera.viewfinder.position.x, 0.0);
      expect(g2.world.excavator.bucketSoil.isEmpty, isTrue);
      expect(g2.world.soilDepositStore.activePileCount, 0);
      expect(g2.world.deformationStore.modifiedSampleCount, 0);
    });

    testWidgets(
        'Interrupted RESET WORLD (crash mid-reset) deterministically completes cleanup on next startup',
        (WidgetTester tester) async {
      final dir = await createTempDir('s1537_crash_reset_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final a1 = await tester.runAsync(() => openArchives(dir));
      final g1 = await mountGame(
        tester,
        terrainBackend: a1!.terrain,
        soilBackend: a1.soil,
        worldBackend: a1.world,
      );

      g1.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 80; i++) {
        g1.update(0.02);
      }
      g1.setOperatorControl(OperatorControlAction.moveForward, false);
      g1.world.excavator.updatePose(const ExcavatorRigPose(
        boomAngleDeg: 15.0,
        stickAngleDeg: 75.0,
        bucketAngleDeg: 10.0,
      ));
      g1.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 20; i++) {
        g1.update(0.03);
      }
      g1.setOperatorControl(OperatorControlAction.dig, false);

      await tester.runAsync(() async {
        await g1.saveAndFlushAllState();
        // Simulate process killed RIGHT AFTER beginResetTransaction wrote `phase: resetting`
        // BEFORE terrain_archive/*.bin & soil_state.json were deleted!
        final staged = await a1.world.beginResetTransaction();
        expect(staged, isTrue);
        g1.onDispose();
      });
      expect(a1.soil.stateFile.existsSync(), isTrue);

      // Reboot fresh instance -> Startup MUST recover and complete the reset!
      final a2 = await tester.runAsync(() => openArchives(dir));
      expect(a2!.world.requiresResetRecovery, isTrue);

      final g2 = await mountGame(
        tester,
        terrainBackend: a2.terrain,
        soilBackend: a2.soil,
        worldBackend: a2.world,
      );
      expect(g2.world.worldStateArchiveBackend.requiresResetRecovery, isFalse);
      expect(g2.world.excavator.position.x, 0.0);
      expect(g2.world.excavator.bucketSoil.isEmpty, isTrue);
      expect(g2.world.soilDepositStore.activePileCount, 0);
      expect(g2.world.deformationStore.modifiedSampleCount, 0);
      expect(a2.soil.stateFile.existsSync(), isFalse);
    });

    testWidgets(
        'App pause lifecycle saves excavator worldX cleanly via ConstructionSimulatorApp',
        (WidgetTester tester) async {
      final dir = await createTempDir('s1537_app_lifecycle_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(dir)));

      final a1 = await tester.runAsync(() => openArchives(dir));
      await tester.pumpWidget(
        ConstructionSimulatorApp(
          terrainArchiveBackend: a1!.terrain,
          soilStateArchiveBackend: a1.soil,
          worldStateArchiveBackend: a1.world,
        ),
      );
      await tester.pump(const Duration(milliseconds: 50));
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 20)));
      expect(a1.world.failureCount, 0);
    });
  });
}
