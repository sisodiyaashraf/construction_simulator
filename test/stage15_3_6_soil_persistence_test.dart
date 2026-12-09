import 'dart:convert';
import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_bucket_soil.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/soil_deposit.dart';
import 'package:construction_simulator/game/world/terrain/soil_state_archive.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_region_archive.dart';
import 'package:construction_simulator/game/world/terrain/world_state_archive.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/world_readiness.dart';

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
    required TerrainRegionArchiveBackend terrainBackend,
    required SoilStateArchiveBackend soilBackend,
    WorldStateArchiveBackend? worldBackend,
    double bucketCapacity = GameConstants.defaultBucketCapacity,
    TerrainConfig terrainConfig = const TerrainConfig(),
  }) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;

    final game = ConstructionGame(
      autoPreload: true,
      usePersistentArchive: false,
      terrainConfig: terrainConfig,
      terrainArchiveBackend: terrainBackend,
      soilStateArchiveBackend: soilBackend,
      worldStateArchiveBackend: worldBackend,
      config: GameConfig(
        showDebugOverlay: false,
        showOperatorControls: false,
        bucketCapacity: bucketCapacity,
      ),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: GameWidget(game: game)),
      ),
    );
    await pumpUntilWorldReady(tester, game);
    return game;
  }

  group(
    'Stage 15.3.6 Schema Serialization, Corruption & Backward Compatibility Tests',
    () {
      test(
        'Supports v2 checksummed serialization, v1 backward compatibility, and rejects tampering',
        () {
          const snap = SoilStateSnapshot(
            bucketVolume: 640.5,
            bucketCapacity: 2500.0,
            bucketCategory: SoilCategory.subsoil,
            deposits: [
              PersistedSoilDeposit(
                id: 'dep_7',
                worldX: 412.25,
                baseGroundY: 120.0,
                groundRelativeOffset: 0.0,
                volume: 1200.0,
                category: SoilCategory.mixed,
                visualSeed: 987654,
              ),
            ],
            nextDepositSeq: 8,
            cumulativeAddedVolume: 1200.0,
            totalCollectedTracked: 1840.5,
            totalDumpedTracked: 1200.0,
          );

          final encoded = snap.encodeJson();
          final decoded = SoilStateSnapshot.decodeJson(encoded);
          expect(decoded.schemaVersion, SoilStateSnapshot.currentSchemaVersion);
          expect(decoded.bucketVolume, closeTo(640.5, 1e-6));
          expect(decoded.bucketCapacity, 2500.0);
          expect(decoded.bucketCategory, SoilCategory.subsoil);
          expect(decoded.deposits.length, 1);
          expect(decoded.deposits.first.id, 'dep_7');
          expect(decoded.deposits.first.visualSeed, 987654);
          expect(decoded.deposits.first.worldX, closeTo(412.25, 1e-6));
          expect(decoded.deposits.first.volume, closeTo(1200.0, 1e-6));

          // Tampering with checksum must throw FormatException
          final map = jsonDecode(encoded) as Map<String, dynamic>;
          (map['bucket'] as Map<String, dynamic>)['current_volume'] = 999.0;
          expect(
            () => SoilStateSnapshot.decodeJson(jsonEncode(map)),
            throwsFormatException,
          );

          // Legacy schema_version 1 without checksum/id/visual_seed/accounting parses safely
          final legacyV1 = jsonEncode({
            'schema_version': 1,
            'bucket': {
              'current_volume': 320.0,
              'max_capacity': 1000.0,
              'category': 'topsoil',
            },
            'deposits': [
              {'world_x': 150.0, 'base_ground_y': 120.0, 'volume': 450.0},
            ],
          });
          final decodedV1 = SoilStateSnapshot.decodeJson(legacyV1);
          expect(decodedV1.schemaVersion, 1);
          expect(decodedV1.bucketVolume, closeTo(320.0, 1e-6));
          expect(decodedV1.bucketCategory, SoilCategory.topsoil);
          expect(decodedV1.deposits.length, 1);
          expect(decodedV1.deposits.first.id, 'dep_1');
          expect(decodedV1.deposits.first.volume, closeTo(450.0, 1e-6));
        },
      );

      test(
        'Atomic local archive recovers from orphan .tmp, corrupted JSON, and write failures',
        () async {
          final dir = await createTempDir('s1536_atomic_');
          addTearDown(() => safeDeleteDir(dir));

          final archive = LocalFileSoilStateArchive(directory: dir);
          await archive.initialize();

          const validSnap = SoilStateSnapshot(
            bucketVolume: 500.0,
            bucketCapacity: 2500.0,
            bucketCategory: SoilCategory.topsoil,
            deposits: [
              PersistedSoilDeposit(
                id: 'dep_1',
                worldX: 200.0,
                baseGroundY: 120.0,
                groundRelativeOffset: 0.0,
                volume: 300.0,
                category: SoilCategory.topsoil,
                visualSeed: 12345,
              ),
            ],
            nextDepositSeq: 2,
            cumulativeAddedVolume: 300.0,
            totalCollectedTracked: 800.0,
            totalDumpedTracked: 300.0,
          );

          archive.queueSave(validSnap);
          await archive.flushPending();
          expect(archive.diskWriteCount, 1);
          expect(archive.stateFile.existsSync(), isTrue);

          // Inject incomplete .tmp artifact alongside valid soil_state.json -> cleanup on startup
          archive.tempStateFile.writeAsStringSync(
            '{"schema_version":2,"partial":',
          );
          final archive2 = LocalFileSoilStateArchive(directory: dir);
          await archive2.initialize();
          expect(archive2.tempStateFile.existsSync(), isFalse);
          expect(archive2.corruptedCount, 0);
          expect(archive2.loadedSnapshot, isNotNull);
          expect(archive2.loadedSnapshot!.bucketVolume, closeTo(500.0, 1e-6));

          // Simulated write failure preserves previous valid state on disk & increments failureCount
          archive2.simulateWriteFailure = true;
          const newerSnap = SoilStateSnapshot(
            bucketVolume: 900.0,
            bucketCapacity: 2500.0,
            bucketCategory: SoilCategory.mixed,
            deposits: [],
            nextDepositSeq: 1,
            cumulativeAddedVolume: 0.0,
            totalCollectedTracked: 900.0,
            totalDumpedTracked: 0.0,
          );
          archive2.queueSave(newerSnap);
          await archive2.flushPending();
          expect(archive2.failureCount, greaterThan(0));
          expect(archive2.hasPendingWrite, isTrue);
          // Old valid file on disk remained atomic and intact!
          final diskAfterFail = SoilStateSnapshot.decodeJson(
            archive2.stateFile.readAsStringSync(),
          );
          expect(diskAfterFail.bucketVolume, closeTo(500.0, 1e-6));

          // Recover after write failure clears
          archive2.simulateWriteFailure = false;
          await archive2.flushPending();
          expect(archive2.hasPendingWrite, isFalse);
          final diskAfterRetry = SoilStateSnapshot.decodeJson(
            archive2.stateFile.readAsStringSync(),
          );
          expect(diskAfterRetry.bucketVolume, closeTo(900.0, 1e-6));

          // Corrupt disk file is safely caught on startup without throwing
          archive2.stateFile.writeAsStringSync('{corrupt_json');
          final archive3 = LocalFileSoilStateArchive(directory: dir);
          await archive3.initialize();
          expect(archive3.corruptedCount, 1);
          expect(archive3.failureCount, 1);
          expect(archive3.loadedSnapshot, isNull);
        },
      );
    },
  );

  group('Stage 15.3.6 End-to-End Restart, Multi-Deposit Cap & Conservation Tests', () {
    testWidgets('Dig -> Restart -> Restores bucket & Empty/Full bounds safely', (
      WidgetTester tester,
    ) async {
      final rootDir = await createTempDir('s1536_bucket_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(rootDir)));
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final terrain1 = await tester.runAsync(
        () => resolveDefaultPersistentTerrainArchive(
          overrideRootDirectory: rootDir,
        ),
      );
      final soil1 = await tester.runAsync(
        () => resolveDefaultPersistentSoilStateArchive(
          overrideDirectory: terrain1!.directory,
        ),
      );

      final game1 = await mountGame(
        tester,
        terrainBackend: terrain1!,
        soilBackend: soil1!,
      );
      final ex1 = game1.world.excavator;
      ex1.updatePose(
        const ExcavatorRigPose(
          boomAngleDeg: 15.0,
          stickAngleDeg: 75.0,
          bucketAngleDeg: 10.0,
        ),
      );
      game1.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 20; i++) {
        game1.update(0.03);
      }
      // Releasing DIG queues checkpoint automatically
      game1.setOperatorControl(OperatorControlAction.dig, false);

      final savedBucketVol = ex1.bucketSoil.currentVolume;
      expect(savedBucketVol, greaterThan(100.0));
      expect(game1.world.getSoilAccounting().isConserved(), isTrue);

      await tester.runAsync(() async {
        await game1.saveAndFlushAllState();
        game1.onDispose();
      });

      // Cold restart (Session 2)
      final terrain2 = await tester.runAsync(
        () => resolveDefaultPersistentTerrainArchive(
          overrideRootDirectory: rootDir,
        ),
      );
      final soil2 = await tester.runAsync(
        () => resolveDefaultPersistentSoilStateArchive(
          overrideDirectory: terrain2!.directory,
        ),
      );

      final game2 = await mountGame(
        tester,
        terrainBackend: terrain2!,
        soilBackend: soil2!,
      );
      expect(
        game2.world.excavator.bucketSoil.currentVolume,
        closeTo(savedBucketVol, 1e-6),
      );
      expect(game2.world.excavator.bucket.hasVisibleSoil, isTrue);
      expect(game2.world.getSoilAccounting().isConserved(), isTrue);

      // Test capacity clamping: restarting with smaller bucket capacity clamps safely <= maxCapacity
      await tester.runAsync(() async {
        game2.onDispose();
        await terrain2.flushPending();
        await soil2.flushPending();
      });
      final terrain3 = await tester.runAsync(
        () => resolveDefaultPersistentTerrainArchive(
          overrideRootDirectory: rootDir,
        ),
      );
      final soil3 = await tester.runAsync(
        () => resolveDefaultPersistentSoilStateArchive(
          overrideDirectory: terrain3!.directory,
        ),
      );
      final game3 = await mountGame(
        tester,
        terrainBackend: terrain3!,
        soilBackend: soil3!,
        bucketCapacity: 150.0,
      );
      expect(
        game3.world.excavator.bucketSoil.currentVolume,
        lessThanOrEqualTo(150.0),
      );
    });

    testWidgets(
      'Dig -> Partial dump -> Restart -> Repeated cycles survive camera move, eviction & keep exact conservation',
      (WidgetTester tester) async {
        final rootDir = await createTempDir('s1536_cycles_');
        addTearDown(() => tester.runAsync(() => safeDeleteDir(rootDir)));
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        const smallCacheCfg = TerrainConfig(
          segmentWidth: 800.0,
          maxStoredDeformationSamples: 128,
        );

        // Session 1: Dig -> dump some -> leave some in bucket -> flush & close
        final terrain1 = await tester.runAsync(
          () => resolveDefaultPersistentTerrainArchive(
            overrideRootDirectory: rootDir,
          ),
        );
        final soil1 = await tester.runAsync(
          () => resolveDefaultPersistentSoilStateArchive(
            overrideDirectory: terrain1!.directory,
          ),
        );
        final game1 = await mountGame(
          tester,
          terrainBackend: terrain1!,
          soilBackend: soil1!,
          terrainConfig: smallCacheCfg,
        );
        final ex1 = game1.world.excavator;

        // Trying to dump when bucket empty does not create zero-volume deposits or dirty state
        ex1.updatePose(
          const ExcavatorRigPose(
            boomAngleDeg: -35.0,
            stickAngleDeg: 60.0,
            bucketAngleDeg: -55.0,
          ),
        );
        game1.setOperatorControl(OperatorControlAction.dump, true);
        for (int i = 0; i < 10; i++) {
          game1.update(0.03);
        }
        game1.setOperatorControl(OperatorControlAction.dump, false);
        expect(game1.world.soilDepositStore.activePileCount, 0);

        // Dig into ground
        ex1.updatePose(
          const ExcavatorRigPose(
            boomAngleDeg: 15.0,
            stickAngleDeg: 75.0,
            bucketAngleDeg: 10.0,
          ),
        );
        game1.setOperatorControl(OperatorControlAction.dig, true);
        for (int i = 0; i < 35; i++) {
          game1.update(0.03);
        }
        game1.setOperatorControl(OperatorControlAction.dig, false);

        // Partially dump leaving non-zero soil in BOTH bucket & mound
        ex1.updatePose(
          const ExcavatorRigPose(
            boomAngleDeg: -45.0,
            stickAngleDeg: 60.0,
            bucketAngleDeg: -55.0,
          ),
        );
        game1.setOperatorControl(OperatorControlAction.dump, true);
        for (int i = 0; i < 6; i++) {
          game1.update(0.03);
        }
        game1.setOperatorControl(OperatorControlAction.dump, false);

        final s1Bucket = ex1.bucketSoil.currentVolume;
        final s1Deposited = game1.world.soilDepositStore.totalDepositedVolume;
        final s1Piles = game1.world.soilDepositStore.activePileCount;
        final s1FirstId = game1.world.soilDepositStore.deposits.first.id;
        final s1FirstSeed =
            game1.world.soilDepositStore.deposits.first.visualSeed;
        expect(s1Bucket, greaterThan(50.0));
        expect(s1Deposited, greaterThan(50.0));
        expect(s1Piles, 1);
        expect(
          game1.world.getSoilAccounting().isConserved(tolerance: 1e-2),
          isTrue,
        );

        await tester.runAsync(() async {
          await game1.saveAndFlushAllState();
          game1.onDispose();
        });

        // Session 2: Verify exact restoration of partial bucket + mound ID/seed,
        // drive far away (terrain eviction), verify deposit survives, then dump rest & flush
        final terrain2 = await tester.runAsync(
          () => resolveDefaultPersistentTerrainArchive(
            overrideRootDirectory: rootDir,
          ),
        );
        final soil2 = await tester.runAsync(
          () => resolveDefaultPersistentSoilStateArchive(
            overrideDirectory: terrain2!.directory,
          ),
        );
        final game2 = await mountGame(
          tester,
          terrainBackend: terrain2!,
          soilBackend: soil2!,
          terrainConfig: smallCacheCfg,
        );
        expect(
          game2.world.excavator.bucketSoil.currentVolume,
          closeTo(s1Bucket, 1e-6),
        );
        expect(
          game2.world.soilDepositStore.totalDepositedVolume,
          closeTo(s1Deposited, 1e-6),
        );
        expect(game2.world.soilDepositStore.activePileCount, s1Piles);
        expect(game2.world.soilDepositStore.deposits.first.id, s1FirstId);
        expect(
          game2.world.soilDepositStore.deposits.first.visualSeed,
          s1FirstSeed,
        );
        expect(
          game2.world.getSoilAccounting().isConserved(tolerance: 1e-2),
          isTrue,
        );

        // Move far away so origin terrain segment is evicted -> deposits persist in store
        game2.world.terrain.updateTerrainForViewport(
          cameraCenterX: 6000.0,
          viewportWidth: 1280.0,
          excavatorX: 6000.0,
        );
        expect(game2.world.soilDepositStore.activePileCount, 1);

        // Come back and dump remaining bucket load onto a second mound location
        game2.world.excavator.position.x = 500.0;
        game2.world.excavator.updatePose(
          const ExcavatorRigPose(
            boomAngleDeg: -45.0,
            stickAngleDeg: 60.0,
            bucketAngleDeg: -55.0,
          ),
        );
        game2.setOperatorControl(OperatorControlAction.dump, true);
        for (int i = 0; i < 40; i++) {
          game2.update(0.03);
        }
        game2.setOperatorControl(OperatorControlAction.dump, false);

        expect(game2.world.excavator.bucketSoil.isEmpty, isTrue);
        expect(game2.world.soilDepositStore.activePileCount, 2);
        final s2TotalDeposited =
            game2.world.soilDepositStore.totalDepositedVolume;
        expect(
          game2.world.getSoilAccounting().isConserved(tolerance: 1e-2),
          isTrue,
        );

        await tester.runAsync(() async {
          await game2.saveAndFlushAllState();
          game2.onDispose();
        });

        // Session 3: Repeated restart preserves both mounds with zero duplicate soil
        final terrain3 = await tester.runAsync(
          () => resolveDefaultPersistentTerrainArchive(
            overrideRootDirectory: rootDir,
          ),
        );
        final soil3 = await tester.runAsync(
          () => resolveDefaultPersistentSoilStateArchive(
            overrideDirectory: terrain3!.directory,
          ),
        );
        final game3 = await mountGame(
          tester,
          terrainBackend: terrain3!,
          soilBackend: soil3!,
          terrainConfig: smallCacheCfg,
        );
        expect(game3.world.excavator.bucketSoil.isEmpty, isTrue);
        expect(game3.world.soilDepositStore.activePileCount, 2);
        expect(
          game3.world.soilDepositStore.totalDepositedVolume,
          closeTo(s2TotalDeposited, 1e-6),
        );
        expect(
          game3.world.getSoilAccounting().isConserved(tolerance: 1e-2),
          isTrue,
        );
      },
    );

    test(
      'Respects 128-deposit cap & nearby merges cleanly without soil loss across serialization',
      () async {
        final store = SoilDepositStore();
        double expectedTotal = 0.0;

        // Add 140 spaced deposits triggering volume-conserving compaction at 128 limit
        for (int i = 0; i < 140; i++) {
          final vol = 100.0 + (i % 7) * 15.0;
          expectedTotal += vol;
          store.addDeposit(
            worldX: i * 120.0,
            baseGroundY: 120.0,
            volume: vol,
            category: i.isEven ? SoilCategory.topsoil : SoilCategory.subsoil,
          );
        }
        expect(store.activePileCount, lessThanOrEqualTo(128));
        expect(store.compactionCount, greaterThan(0));
        expect(store.totalDepositedVolume, closeTo(expectedTotal, 1e-6));

        // Merge nearby pour directly into closest mound
        store.addDeposit(worldX: 10.0, baseGroundY: 120.0, volume: 85.0);
        expectedTotal += 85.0;
        expect(store.totalDepositedVolume, closeTo(expectedTotal, 1e-6));

        // Serialize & restore into fresh SoilDepositStore via SoilStateSnapshot
        final dir = await createTempDir('s1536_cap128_');
        addTearDown(() => safeDeleteDir(dir));

        final archive1 = LocalFileSoilStateArchive(directory: dir);
        await archive1.initialize();
        archive1.queueSave(
          SoilStateSnapshot(
            bucketVolume: 2500.0,
            bucketCapacity: 2500.0,
            bucketCategory: SoilCategory.mixed,
            deposits: store.toPersistedDeposits(),
            nextDepositSeq: store.nextDepositSeq,
            cumulativeAddedVolume: store.cumulativeAddedVolume,
            totalCollectedTracked: expectedTotal + 2500.0,
            totalDumpedTracked: expectedTotal,
          ),
        );
        await archive1.flushPending();

        final archive2 = LocalFileSoilStateArchive(directory: dir);
        await archive2.initialize();
        final snap2 = archive2.loadedSnapshot!;
        final restoredStore = SoilDepositStore()
          ..restoreDeposits(
            deposits: snap2.deposits,
            nextDepositSeq: snap2.nextDepositSeq,
            cumulativeAddedVolume: snap2.cumulativeAddedVolume,
          );

        expect(restoredStore.activePileCount, store.activePileCount);
        expect(restoredStore.activePileCount, lessThanOrEqualTo(128));
        expect(
          restoredStore.totalDepositedVolume,
          closeTo(expectedTotal, 1e-6),
        );
        expect(restoredStore.deposits.first.id, store.deposits.first.id);
      },
    );
  });

  group('Stage 15.6 World readiness & archive synchronization', () {
    testWidgets(
      'World readiness signal waits for slow archive hydration instead of a fixed frame budget',
      (WidgetTester tester) async {
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final terrain = MemoryTerrainRegionArchive();
        final soil = MemorySoilStateArchive();
        await tester.runAsync(() async {
          await terrain.initialize();
          await soil.initialize();
        });

        // Hydration that outlasts the legacy 60 x 16ms pump budget, mimicking a
        // slow file-backed archive under parallel test load.
        final slowWorld = _DelayedWorldStateArchive(
          const Duration(milliseconds: 1500),
          seed: const WorldStateSnapshot(
            generation: 1,
            excavatorWorldX: 900.0,
            cameraX: 900.0,
          ),
        );

        final game = await mountGame(
          tester,
          terrainBackend: terrain,
          soilBackend: soil,
          worldBackend: slowWorld,
        );

        // Readiness implies the delayed archive hydrated before components mounted.
        expect(game.world.isReady, isTrue);
        await game.world.readyFuture; // Already completed by construction.
        expect(game.world.worldStateArchiveBackend.isInitialized, isTrue);
        expect(game.world.excavator.position.x, closeTo(900.0, 1e-6));
        expect(
          game.world.campaignManager.selectedMissionId,
          'foundation_excavation_01',
        );
      },
    );
  });
}

/// Test-only [WorldStateArchiveBackend] wrapper whose first hydration is delayed,
/// exercising the world-ready synchronization path without weakening assertions.
class _DelayedWorldStateArchive implements WorldStateArchiveBackend {
  _DelayedWorldStateArchive(this.delay, {WorldStateSnapshot? seed})
    : _delegate = MemoryWorldStateArchive() {
    if (seed != null) {
      _delegate.queueSave(seed);
    }
  }

  final Duration delay;
  final MemoryWorldStateArchive _delegate;

  @override
  bool get isInitialized => _delegate.isInitialized;
  @override
  bool get hasSavedState => _delegate.hasSavedState;
  @override
  bool get requiresResetRecovery => _delegate.requiresResetRecovery;
  @override
  int get activeGeneration => _delegate.activeGeneration;
  @override
  int get failureCount => _delegate.failureCount;
  @override
  int get corruptedCount => _delegate.corruptedCount;
  @override
  int get staleSaveRejectedCount => _delegate.staleSaveRejectedCount;
  @override
  String? get lastError => _delegate.lastError;
  @override
  WorldStateSnapshot? get loadedSnapshot => _delegate.loadedSnapshot;

  @override
  Future<void> initialize() async {
    await Future<void>.delayed(delay);
    await _delegate.initialize();
  }

  @override
  bool queueSave(WorldStateSnapshot snapshot) => _delegate.queueSave(snapshot);
  @override
  Future<bool> beginResetTransaction() => _delegate.beginResetTransaction();
  @override
  Future<bool> commitResetTransaction() => _delegate.commitResetTransaction();
  @override
  Future<void> flushPending() => _delegate.flushPending();
  @override
  void clear() => _delegate.clear();
}
