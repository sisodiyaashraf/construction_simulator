import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/soil_deposit.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_deformation_store.dart';
import 'package:construction_simulator/game/world/terrain/terrain_region_archive.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const diggingPose = ExcavatorRigPose(
    cabinAngleDeg: 0.0,
    boomAngleDeg: 15.0,
    stickAngleDeg: 75.0,
    bucketAngleDeg: -35.0,
  );

  const dumpingPose = ExcavatorRigPose(
    cabinAngleDeg: 0.0,
    boomAngleDeg: -15.0,
    stickAngleDeg: 68.0,
    bucketAngleDeg: 100.0,
  );

  Future<ConstructionGame> createHeadlessGame({
    double bucketCapacity = 400.0,
    double bucketDumpRate = 1200.0,
    TerrainConfig terrainConfig = const TerrainConfig(),
    TerrainRegionArchiveBackend? archiveBackend,
  }) async {
    final game = ConstructionGame(
      autoPreload: false,
      terrainConfig: terrainConfig,
      terrainArchiveBackend: archiveBackend,
      config: GameConfig(
        showDebugOverlay: false,
        developerDebugMode: false,
        showOperatorControls: false,
        cameraFollowEnabled: true,
        bucketCapacity: bucketCapacity,
        bucketDumpRate: bucketDumpRate,
        rigPose: diggingPose,
      ),
    );
    await game.onLoad();
    await game.world.onLoad();
    return game;
  }

  group('Stage 15.3.1 Soil Conservation & Capacity-Limited Digging Tests', () {
    testWidgets(
        'Empty, partial, nearly-full, and full bucket strictly prevent soil loss',
        (WidgetTester tester) async {
      // 1. Empty bucket: collects exact removed terrain volume
      final game = await createHeadlessGame(bucketCapacity: 800.0);
      final ex = game.world.excavator;
      final terrain = game.world.terrain;

      expect(ex.bucketSoil.isEmpty, isTrue);
      expect(ex.bucketSoil.remainingCapacity, closeTo(800.0, 1e-6));

      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 6; i++) {
        game.update(0.02);
      }
      final partialVol = ex.bucketSoil.currentVolume;
      expect(partialVol, greaterThan(10.0));
      expect(partialVol, lessThan(650.0));
      expect(
        partialVol,
        closeTo(terrain.deformationStore.totalExcavatedVolume, 1e-4),
      );
      expect(game.world.getSoilAccounting().isConserved(), isTrue);

      // 2. Partially filled -> drive to fresh ground & top up until nearly full, then hit full!
      game.setOperatorControl(OperatorControlAction.dig, false);
      game.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 40; i++) {
        game.update(0.02);
      }
      game.setOperatorControl(OperatorControlAction.moveForward, false);

      // Top up carefully until remainingCapacity is small (< 45 px^2)
      game.setOperatorControl(OperatorControlAction.dig, true);
      int safetySteps = 0;
      while (ex.bucketSoil.remainingCapacity > 45.0 && safetySteps < 140) {
        game.update(0.008);
        safetySteps++;
        if (game.world.lastRemovedVolumePerUpdate == 0.0) {
          game.setOperatorControl(OperatorControlAction.moveForward, true);
          game.update(0.02);
          game.setOperatorControl(OperatorControlAction.moveForward, false);
        }
      }
      expect(ex.bucketSoil.remainingCapacity, lessThanOrEqualTo(45.0));
      expect(ex.bucketSoil.remainingCapacity, greaterThan(0.0));
      expect(game.world.getSoilAccounting().isConserved(), isTrue);

      // 3. Dig with nearly-full bucket -> terrain removes NO MORE than remainingCapacity
      final nearlyFullRem = ex.bucketSoil.remainingCapacity;
      final excavatedBeforeFill = terrain.deformationStore.totalExcavatedVolume;
      for (int i = 0; i < 30 && !ex.bucketSoil.isFull; i++) {
        game.update(0.03);
        if (game.world.lastRemovedVolumePerUpdate == 0.0 && !ex.bucketSoil.isFull) {
          game.setOperatorControl(OperatorControlAction.moveForward, true);
          game.update(0.03);
          game.setOperatorControl(OperatorControlAction.moveForward, false);
        }
      }
      final deltaRemoved =
          terrain.deformationStore.totalExcavatedVolume - excavatedBeforeFill;
      expect(deltaRemoved, lessThanOrEqualTo(nearlyFullRem + 1e-4));
      expect(ex.bucketSoil.isFull, isTrue);
      expect(ex.bucketSoil.currentVolume, closeTo(800.0, 1e-3));
      expect(game.world.getSoilAccounting().isConserved(), isTrue);

      // 4. Digging while FULL removes ZERO terrain even on untouched fresh ground!
      game.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 35; i++) {
        game.update(0.02);
      }
      game.setOperatorControl(OperatorControlAction.moveForward, false);

      final freshTipX = ex.computeBucketTipWorld().x;
      final freshBeforeY = terrain.getGroundHeightAt(freshTipX);
      final totalExcavatedAtFull = terrain.deformationStore.totalExcavatedVolume;

      for (int i = 0; i < 30; i++) {
        game.update(0.03);
        expect(game.world.lastRemovedVolumePerUpdate, 0.0);
      }
      expect(terrain.getGroundHeightAt(freshTipX), closeTo(freshBeforeY, 1e-9));
      expect(
        terrain.deformationStore.totalExcavatedVolume,
        closeTo(totalExcavatedAtFull, 1e-9),
      );
      expect(game.world.getSoilAccounting().isConserved(), isTrue);

      game.onDispose();
    });

    test('TerrainComponent.digWithBucket obeys exact maxVolumeToRemove and zero-capacity guard',
        () {
      const cfg = TerrainConfig(
        sampleSpacing: 8.0,
        maxDigDepth: 90.0,
        digRatePerSecond: 100.0,
        maxDeformationPerUpdate: 6.0,
        deformationRadius: 32.0,
      );
      final terrain = TerrainComponent(config: cfg);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );

      // Zero remaining capacity -> ZERO terrain removal
      final zeroRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(200.0, cfg.baseGroundY + 50.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(200.0, cfg.baseGroundY + 45.0),
          width: 48.0,
          height: 36.0,
        ),
        dt: 0.04,
        maxVolumeToRemove: 0.0,
      );
      expect(zeroRes.validDig, isFalse);
      expect(zeroRes.removedVolume, 0.0);
      expect(terrain.modifiedSampleCount, 0);

      // Tiny partial capacity -> removedVolume strictly <= cap and matches store volume
      const smallCap = 7.5;
      final capRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(200.0, cfg.baseGroundY + 50.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(200.0, cfg.baseGroundY + 45.0),
          width: 48.0,
          height: 36.0,
        ),
        dt: 0.05,
        maxVolumeToRemove: smallCap,
      );
      expect(capRes.validDig, isTrue);
      expect(capRes.removedVolume, lessThanOrEqualTo(smallCap + 1e-6));
      expect(capRes.removedVolume, greaterThan(0.0));
      expect(
        capRes.removedVolume,
        closeTo(terrain.deformationStore.totalExcavatedVolume, 1e-6),
      );
    });

    testWidgets(
        'Multi-cycle Dig -> Carry -> Dump conserves total soil, matches dump delta, and blocks repeat-DUMP duplication',
        (WidgetTester tester) async {
      final game = await createHeadlessGame(
        bucketCapacity: 250.0,
        bucketDumpRate: 900.0,
      );
      final ex = game.world.excavator;
      final deposits = game.world.soilDepositStore;

      for (int cycle = 0; cycle < 3; cycle++) {
        // Move to fresh undisturbed dig site
        game.updateRigPose(diggingPose);
        game.setOperatorControl(OperatorControlAction.moveForward, true);
        for (int i = 0; i < 30; i++) {
          game.update(0.02);
        }
        game.setOperatorControl(OperatorControlAction.moveForward, false);

        // Dig until full (or 40 steps)
        game.setOperatorControl(OperatorControlAction.dig, true);
        for (int i = 0; i < 40; i++) {
          game.update(0.03);
        }
        game.setOperatorControl(OperatorControlAction.dig, false);

        final accountingAfterDig = game.world.getSoilAccounting();
        expect(accountingAfterDig.isConserved(tolerance: 1e-3), isTrue);
        expect(ex.bucketSoil.currentVolume, greaterThan(0.0));

        // Carry forward to distinct dump spot
        game.updateRigPose(
          const ExcavatorRigPose(
            cabinAngleDeg: 0.0,
            boomAngleDeg: -35.0,
            stickAngleDeg: 45.0,
            bucketAngleDeg: 10.0,
          ),
        );
        game.setOperatorControl(OperatorControlAction.moveForward, true);
        for (int i = 0; i < 25; i++) {
          game.update(0.02);
        }
        game.setOperatorControl(OperatorControlAction.moveForward, false);

        // Dump completely + verify removed-from-bucket == added-to-deposit
        final bucketBeforeDump = ex.bucketSoil.currentVolume;
        final depositBeforeDump = deposits.totalDepositedVolume;
        game.updateRigPose(dumpingPose);
        game.setOperatorControl(OperatorControlAction.dump, true);
        for (int i = 0; i < 30; i++) {
          game.update(0.03);
        }
        // Keep holding DUMP while already empty: zero duplication!
        for (int i = 0; i < 20; i++) {
          game.update(0.03);
          expect(game.world.lastDepositedVolumePerUpdate, 0.0);
        }
        game.setOperatorControl(OperatorControlAction.dump, false);

        final bucketRemoved = bucketBeforeDump - ex.bucketSoil.currentVolume;
        final depositAdded =
            deposits.totalDepositedVolume - depositBeforeDump;
        expect(bucketRemoved, closeTo(bucketBeforeDump, 1e-4));
        expect(depositAdded, closeTo(bucketRemoved, 1e-4));

        final accountingAfterDump = game.world.getSoilAccounting();
        expect(accountingAfterDump.bucketStoredVolume, closeTo(0.0, 1e-6));
        expect(accountingAfterDump.isConserved(tolerance: 1e-3), isTrue);
      }

      game.onDispose();
    });
  });

  group('Stage 15.3.1 SoilDepositStore 128-Pile Compaction & Determinism Tests',
      () {
    test('Exceeding 128 distinct deposits deterministically merges closest pairs with zero soil loss',
        () {
      final storeA = SoilDepositStore(
        maxDeposits: GameConstants.defaultMaxSoilDeposits,
        mergeDistance: GameConstants.defaultDepositMergeDistance,
      );
      final storeB = SoilDepositStore(
        maxDeposits: GameConstants.defaultMaxSoilDeposits,
        mergeDistance: GameConstants.defaultDepositMergeDistance,
      );

      double expectedTotal = 0.0;
      for (int i = 0; i < 165; i++) {
        // Space piles 80 units apart (> mergeDistance 36) so we exceed 128 distinct piles
        final x = (i.isEven ? i : -i) * 80.0;
        final vol = 40.0 + (i % 7) * 15.0;
        expectedTotal += vol;
        storeA.addDeposit(worldX: x, baseGroundY: 120.0, volume: vol);
        storeB.addDeposit(worldX: x, baseGroundY: 120.0, volume: vol);

        expect(
          storeA.activePileCount,
          lessThanOrEqualTo(GameConstants.defaultMaxSoilDeposits),
        );
        expect(storeA.totalDepositedVolume, closeTo(expectedTotal, 1e-6));
      }

      expect(storeA.activePileCount, GameConstants.defaultMaxSoilDeposits);
      expect(storeA.compactionCount, greaterThanOrEqualTo(35));
      expect(storeA.cumulativeAddedVolume, closeTo(expectedTotal, 1e-6));
      expect(storeA.totalDepositedVolume, closeTo(expectedTotal, 1e-6));

      // Verify identical deterministic pile layout across independent runs
      expect(storeA.deposits.length, storeB.deposits.length);
      for (int i = 0; i < storeA.deposits.length; i++) {
        expect(storeA.deposits[i].worldX, closeTo(storeB.deposits[i].worldX, 1e-9));
        expect(storeA.deposits[i].volume, closeTo(storeB.deposits[i].volume, 1e-9));
      }
    });
  });

  group('Stage 15.3.1 Terrain Region Archive, Pos/Neg Coords & Failure Handling',
      () {
    test('Reaching hot capacity at positive & negative coords spills cold regions and restores on return',
        () {
      const cfg = TerrainConfig(
        segmentWidth: 800.0,
        sampleSpacing: 8.0,
        retainBehindMargin: 1000.0,
        maxStoredDeformationSamples: 64,
      );
      final store = TerrainDeformationStore(
        sampleSpacing: cfg.sampleSpacing,
        maxDigDepth: cfg.maxDigDepth,
        maxStoredSamples: 64,
      );
      final terrain = TerrainComponent(config: cfg, deformationStore: store);

      final recordedDepths = <double, double>{};
      final testCoords = <double>[
        -8800.0,
        -6400.0,
        -2400.0,
        -800.0, // Exact negative segment boundary!
        -192.0,
        0.0,
        240.0,
        800.0, // Exact positive segment boundary!
        2400.0,
        6400.0,
        8800.0,
      ];

      for (final x in testCoords) {
        terrain.updateTerrainForViewport(
          cameraCenterX: x,
          viewportWidth: 1280.0,
          excavatorX: x,
          force: true,
        );
        for (int s = 0; s < 8; s++) {
          final res = terrain.digWithBucket(
            bucketTipWorld: Vector2(x, cfg.baseGroundY + 48.0),
            bucketCollisionBoundsWorld: Rect.fromCenter(
              center: Offset(x, cfg.baseGroundY + 42.0),
              width: 44.0,
              height: 32.0,
            ),
            dt: 0.04,
          );
          expect(res.validDig, isTrue);
        }
        recordedDepths[x] = terrain.getGroundHeightAt(x);
        expect(recordedDepths[x]!, greaterThan(cfg.baseGroundY + 8.0));
        expect(store.hotSampleCount, lessThanOrEqualTo(64));
      }

      expect(store.spillCount, greaterThan(0));
      expect(store.archivedRegionCount, greaterThan(0));
      expect(store.rejectedNewSampleCount, 0);

      // Revisit every positive, negative & boundary site across evicted segments
      for (final x in testCoords) {
        terrain.updateTerrainForViewport(
          cameraCenterX: x,
          viewportWidth: 1280.0,
          excavatorX: x,
          force: true,
        );
        expect(
          terrain.getGroundHeightAt(x),
          closeTo(recordedDepths[x]!, 1e-6),
        );
      }
      expect(store.restoreCount, greaterThan(0));
    });

    test('LocalFileTerrainRegionArchive batches async disk writes, handles failure safely, and restores cold trenches',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('stage15_3_1_disk_');
      final diskArchive = LocalFileTerrainRegionArchive(
        directory: tempDir,
        maxArchivedRegions: 64,
        maxArchiveBytes: 256 * 1024,
        flushBatchSize: 4,
      );
      addTearDown(() async {
        diskArchive.simulateWriteFailure = false;
        diskArchive.clear();
        await diskArchive.flushPending();
        if (await tempDir.exists()) {
          try {
            await tempDir.delete(recursive: true);
          } catch (_) {
            await Future<void>.delayed(const Duration(milliseconds: 25));
            if (await tempDir.exists()) {
              await tempDir.delete(recursive: true);
            }
          }
        }
      });
      const cfg = TerrainConfig(
        segmentWidth: 800.0,
        sampleSpacing: 16.0,
        maxStoredDeformationSamples: 64,
      );
      final store = TerrainDeformationStore(
        sampleSpacing: cfg.sampleSpacing,
        maxDigDepth: cfg.maxDigDepth,
        maxStoredSamples: 64,
        archiveBackend: diskArchive,
      );
      final terrain = TerrainComponent(config: cfg, deformationStore: store);

      // Dig early trench at X = -320, then dig far positive sites to trigger disk archive spills
      terrain.updateTerrainForViewport(
        cameraCenterX: -320.0,
        viewportWidth: 1280.0,
        excavatorX: -320.0,
        force: true,
      );
      for (int i = 0; i < 10; i++) {
        terrain.digWithBucket(
          bucketTipWorld: Vector2(-320.0, cfg.baseGroundY + 45.0),
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(-320.0, cfg.baseGroundY + 40.0),
            width: 44.0,
            height: 32.0,
          ),
          dt: 0.04,
        );
      }
      final earlyNegY = terrain.getGroundHeightAt(-320.0);
      final totalVolBeforeSpill = store.totalExcavatedVolume;

      for (double x = 1600.0; x <= 9600.0; x += 400.0) {
        terrain.updateTerrainForViewport(
          cameraCenterX: x,
          viewportWidth: 1280.0,
          excavatorX: x,
          force: true,
        );
        for (int i = 0; i < 6; i++) {
          terrain.digWithBucket(
            bucketTipWorld: Vector2(x, cfg.baseGroundY + 45.0),
            bucketCollisionBoundsWorld: Rect.fromCenter(
              center: Offset(x, cfg.baseGroundY + 40.0),
              width: 44.0,
              height: 32.0,
            ),
            dt: 0.04,
          );
        }
      }

      // Flush batched async disk writes explicitly
      await store.flushPendingArchiveWrites();
      expect(diskArchive.diskWriteCount, greaterThan(0));
      expect(diskArchive.pendingWriteCount, 0);
      expect(tempDir.listSync().isNotEmpty, isTrue);
      expect(store.totalExcavatedVolume, greaterThan(totalVolBeforeSpill));

      // Verify returning to X = -320 reads archived binary file & preserves exact depth & total volume
      final volumeBeforeRestore = store.totalExcavatedVolume;
      terrain.updateTerrainForViewport(
        cameraCenterX: -320.0,
        viewportWidth: 1280.0,
        excavatorX: -320.0,
        force: true,
      );
      expect(terrain.getGroundHeightAt(-320.0), closeTo(earlyNegY, 1e-6));
      expect(store.totalExcavatedVolume, closeTo(volumeBeforeRestore, 1e-6));

      // Verify simulated disk failure keeps pending data intact in memory without losing trenches
      diskArchive.simulateWriteFailure = true;
      for (double x = 8000.0; x <= 14000.0; x += 400.0) {
        terrain.updateTerrainForViewport(
          cameraCenterX: x,
          viewportWidth: 1280.0,
          excavatorX: x,
          force: true,
        );
        terrain.digWithBucket(
          bucketTipWorld: Vector2(x, cfg.baseGroundY + 45.0),
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(x, cfg.baseGroundY + 40.0),
            width: 44.0,
            height: 32.0,
          ),
          dt: 0.04,
        );
      }
      await store.flushPendingArchiveWrites();
      expect(diskArchive.failureCount, greaterThan(0));
      expect(diskArchive.pendingWriteCount, greaterThan(0));
      // Even after flush failure, returning to X = -320 still serves pending/in-flight data safely!
      expect(terrain.getGroundHeightAt(-320.0), closeTo(earlyNegY, 1e-6));
    });

    test('Secondary archive capacity hard cap preserves all existing trenches without silent loss',
        () {
      final tinyArchive = MemoryTerrainRegionArchive(
        maxArchivedRegions: 2,
        maxArchiveBytes: 4096,
      );
      final store = TerrainDeformationStore(
        sampleSpacing: 16.0,
        maxDigDepth: 110.0,
        maxStoredSamples: 64,
        archiveBackend: tinyArchive,
      );
      const cfg = TerrainConfig(
        segmentWidth: 800.0,
        sampleSpacing: 16.0,
        maxStoredDeformationSamples: 64,
      );
      final terrain = TerrainComponent(config: cfg, deformationStore: store);

      final keptPositions = <double>[];
      for (double x = 0.0; x <= 12000.0; x += 600.0) {
        terrain.updateTerrainForViewport(
          cameraCenterX: x,
          viewportWidth: 1280.0,
          excavatorX: x,
          force: true,
        );
        final res = terrain.digWithBucket(
          bucketTipWorld: Vector2(x, cfg.baseGroundY + 45.0),
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(x, cfg.baseGroundY + 40.0),
            width: 44.0,
            height: 32.0,
          ),
          dt: 0.04,
        );
        if (res.validDig) keptPositions.add(x);
      }

      // Archive hit explicit hard limit of 2 regions without deleting stored data
      expect(tinyArchive.archivedRegionCount, 2);
      expect(tinyArchive.failureCount, greaterThan(0));
      expect(store.rejectedNewSampleCount, greaterThan(0));
      expect(keptPositions.length, greaterThanOrEqualTo(3));

      // Early accepted trenches remain intact!
      expect(
        terrain.getGroundHeightAt(keptPositions.first),
        greaterThan(cfg.baseGroundY),
      );
    });

    testWidgets('Long-session repeated digging & dumping stays bounded in memory and 100% conserved',
        (WidgetTester tester) async {
      final archive = MemoryTerrainRegionArchive(maxArchivedRegions: 512);
      const cfg = TerrainConfig(
        segmentWidth: 800.0,
        sampleSpacing: 16.0,
        maxStoredDeformationSamples: 96,
      );
      final game = await createHeadlessGame(
        bucketCapacity: 350.0,
        bucketDumpRate: 1500.0,
        terrainConfig: cfg,
        archiveBackend: archive,
      );

      final ex = game.world.excavator;
      final store = game.world.deformationStore;

      // Run 8 alternating positive/negative excavation -> dump cycles triggering hot spills
      for (int cycle = 0; cycle < 8; cycle++) {
        game.updateRigPose(diggingPose);
        final forward = cycle.isEven;
        game.setOperatorControl(
          forward
              ? OperatorControlAction.moveForward
              : OperatorControlAction.moveReverse,
          true,
        );
        for (int i = 0; i < 65; i++) {
          game.update(0.03);
        }
        game.setOperatorControl(
          forward
              ? OperatorControlAction.moveForward
              : OperatorControlAction.moveReverse,
          false,
        );

        game.setOperatorControl(OperatorControlAction.dig, true);
        for (int i = 0; i < 45; i++) {
          game.update(0.03);
        }
        game.setOperatorControl(OperatorControlAction.dig, false);

        expect(store.hotSampleCount, lessThanOrEqualTo(96));
        expect(game.world.terrain.activeSegmentCount, lessThanOrEqualTo(cfg.maxRetainedSegments));
        expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-3), isTrue);

        game.updateRigPose(dumpingPose);
        game.setOperatorControl(OperatorControlAction.dump, true);
        for (int i = 0; i < 30; i++) {
          game.update(0.03);
        }
        game.setOperatorControl(OperatorControlAction.dump, false);

        expect(ex.bucketSoil.currentVolume, closeTo(0.0, 1e-4));
        expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-3), isTrue);
      }

      final finalLedger = game.world.getSoilAccounting();
      expect(finalLedger.totalExcavatedFromTerrain, greaterThan(300.0));
      expect(finalLedger.isConserved(tolerance: 1e-3), isTrue);

      game.onDispose();
    });
  });
}
