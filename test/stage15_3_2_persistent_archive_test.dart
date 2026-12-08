import 'dart:io';
import 'dart:typed_data';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_deformation_store.dart';
import 'package:construction_simulator/game/world/terrain/terrain_region_archive.dart';
import 'package:construction_simulator/main.dart';
import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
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

  Future<Directory> createTempDir(String prefix) async {
    return Directory.systemTemp.createTempSync(prefix);
  }

  Future<void> safeDeleteDir(Directory dir) async {
    if (!await dir.exists()) return;
    try {
      await dir.delete(recursive: true);
    } catch (_) {
      await Future<void>.delayed(const Duration(milliseconds: 30));
      if (await dir.exists()) {
        try {
          await dir.delete(recursive: true);
        } catch (_) {}
      }
    }
  }

  group('Stage 15.3.2 Persistent Terrain Archive & Restart Restoration', () {
    test('Empty archive startup initializes cleanly with zero errors', () async {
      final rootDir = await createTempDir('s1532_empty_');
      addTearDown(() => safeDeleteDir(rootDir));

      final archive = await resolveDefaultPersistentTerrainArchive(
        overrideRootDirectory: rootDir,
      );
      expect(archive, isNotNull);
      expect(archive!.isInitialized, isTrue);
      expect(archive.archivedRegionCount, 0);
      expect(archive.failureCount, 0);
      expect(
        Directory('${rootDir.path}${Platform.pathSeparator}terrain_archive')
            .existsSync(),
        isTrue,
      );

      // Without platform path channel in headless test, fallback returns null safely (no throw)
      final fallbackNull = await resolveDefaultPersistentTerrainArchive();
      expect(fallbackNull, isNull);
    });

    testWidgets(
        'Full app restart restores spilled cold regions, unspilled hot regions, and negative coordinates identically',
        (WidgetTester tester) async {
      final rootDir = await createTempDir('s1532_restart_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(rootDir)));

      const terrainCfg = TerrainConfig(
        segmentWidth: 800.0,
        sampleSpacing: 16.0,
        maxStoredDeformationSamples: 64,
      );

      // Session 1: Excavate across negative & positive world coords + force cold spills
      final archive1 = await tester.runAsync(
        () => resolveDefaultPersistentTerrainArchive(
          overrideRootDirectory: rootDir,
        ),
      );
      final game1 = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        terrainConfig: terrainCfg,
        terrainArchiveBackend: archive1,
        config: const GameConfig(
          showDebugOverlay: false,
          showOperatorControls: false,
          bucketCapacity: 10000.0,
          rigPose: diggingPose,
        ),
      );
      await tester.runAsync(() async {
        await game1.onLoad();
        await game1.world.onLoad();
      });

      final savedHeights = <double, double>{};
      final digSites = <double>[
        for (double x = -4800.0; x <= 4800.0; x += 640.0) x,
      ];
      for (final x in digSites) {
        game1.world.terrain.updateTerrainForViewport(
          cameraCenterX: x,
          viewportWidth: 1280.0,
          excavatorX: x,
          force: true,
        );
        for (int i = 0; i < 8; i++) {
          game1.world.terrain.digWithBucket(
            bucketTipWorld: Vector2(x, terrainCfg.baseGroundY + 50.0),
            bucketCollisionBoundsWorld: Rect.fromCenter(
              center: Offset(x, terrainCfg.baseGroundY + 45.0),
              width: 44.0,
              height: 32.0,
            ),
            dt: 0.04,
          );
        }
        savedHeights[x] = game1.world.terrain.getGroundHeightAt(x);
        expect(savedHeights[x]!, greaterThan(terrainCfg.baseGroundY + 6.0));
      }

      final totalVolSession1 = game1.world.deformationStore.totalExcavatedVolume;
      expect(game1.world.deformationStore.spillCount, greaterThan(0));
      expect(game1.world.deformationStore.dirtyHotRegionCount, greaterThan(0));

      // Flush archive and dispose first game instance (simulates process exit)
      await tester.runAsync(() async {
        await game1.saveAndFlushTerrainArchive();
        game1.onDispose();
        await archive1!.flushPending();
      });

      // Session 2: Fresh archive & ConstructionGame on same directory
      final archive2 = await tester.runAsync(
        () => resolveDefaultPersistentTerrainArchive(
          overrideRootDirectory: rootDir,
        ),
      );
      expect(archive2!.archivedRegionCount, greaterThan(0));
      expect(archive2.failureCount, 0);

      final game2 = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        terrainConfig: terrainCfg,
        terrainArchiveBackend: archive2,
        config: const GameConfig(
          showDebugOverlay: false,
          showOperatorControls: false,
          bucketCapacity: 10000.0,
          rigPose: diggingPose,
        ),
      );
      await tester.runAsync(() async {
        await game2.onLoad();
        await game2.world.onLoad();
      });

      // Total excavated volume matches Session 1 immediately on startup
      expect(
        game2.world.deformationStore.totalExcavatedVolume,
        closeTo(totalVolSession1, 1e-6),
      );

      // Verify every single positive, negative & boundary trench restored faithfully
      for (final x in digSites) {
        game2.world.terrain.updateTerrainForViewport(
          cameraCenterX: x,
          viewportWidth: 1280.0,
          excavatorX: x,
          force: true,
        );
        expect(
          game2.world.terrain.getGroundHeightAt(x),
          closeTo(savedHeights[x]!, 1e-6),
        );
      }

      await tester.runAsync(() async {
        game2.onDispose();
        await archive2.flushPending();
      });
    });

    test('Repeated save and restore across 3 restart cycles accumulates cleanly without loss',
        () async {
      final rootDir = await createTempDir('s1532_multicycle_');
      addTearDown(() => safeDeleteDir(rootDir));

      final expectedCoords = <double, double>{};
      final cycleCoords = [-640.0, 320.0, 2240.0];

      for (int cycle = 0; cycle < 3; cycle++) {
        final archive = await resolveDefaultPersistentTerrainArchive(
          overrideRootDirectory: rootDir,
        );
        final store = TerrainDeformationStore(
          sampleSpacing: 16.0,
          maxDigDepth: 110.0,
          maxStoredSamples: 64,
          archiveBackend: archive,
        );
        final x = cycleCoords[cycle];
        final idx = store.worldXToSampleIndex(x);
        store.addDepthAtIndex(idx, 22.0 + cycle * 11.0);
        expectedCoords[x] = 22.0 + cycle * 11.0;

        await store.flushPendingArchiveWrites();
      }

      // 4th startup verifies all 3 cycles' trenches coexist on disk cleanly
      final finalArchive = await resolveDefaultPersistentTerrainArchive(
        overrideRootDirectory: rootDir,
      );
      final finalStore = TerrainDeformationStore(
        sampleSpacing: 16.0,
        maxDigDepth: 110.0,
        maxStoredSamples: 64,
        archiveBackend: finalArchive,
      );
      for (final entry in expectedCoords.entries) {
        final idx = finalStore.worldXToSampleIndex(entry.key);
        expect(finalStore.getDepthDeltaAtIndex(idx), closeTo(entry.value, 1e-6));
      }
      await finalArchive!.flushPending();
    });

    test('Corrupted region files, incomplete .tmp files, and serialized concurrent writes handled safely',
        () async {
      final rootDir = await createTempDir('s1532_corrupt_');
      addTearDown(() => safeDeleteDir(rootDir));

      final archiveDir = Directory(
        '${rootDir.path}${Platform.pathSeparator}terrain_archive',
      )..createSync(recursive: true);

      // Save 10 valid regions rapidly to stress serialized queue & atomic rename
      final writer = LocalFileTerrainRegionArchive(
        directory: archiveDir,
        flushBatchSize: 3,
      );
      await writer.initialize();
      for (int reg = -5; reg < 5; reg++) {
        writer.saveRegion(
          ArchivedTerrainRegion.encode(
            regionIndex: reg,
            samples: {0: 14.0 + reg.abs(), 4: 28.5},
          ),
        );
      }
      await writer.flushPending();
      expect(writer.diskWriteCount, 10);

      // Inject 3 corrupted .bin files + 1 orphan .bin.tmp crash artifact
      File('${archiveDir.path}${Platform.pathSeparator}region_999.bin')
          .writeAsBytesSync(Uint8List.fromList([1, 2, 3, 4])); // truncated header
      File('${archiveDir.path}${Platform.pathSeparator}region_998.bin')
          .writeAsBytesSync(Uint8List(40)); // bad magic
      // Region payload index mismatch (payload says 123 inside region_997.bin)
      File('${archiveDir.path}${Platform.pathSeparator}region_997.bin')
          .writeAsBytesSync(
        ArchivedTerrainRegion.encode(regionIndex: 123, samples: {1: 12.0})
            .payload,
      );
      File('${archiveDir.path}${Platform.pathSeparator}region_0.bin.tmp')
          .writeAsBytesSync(Uint8List.fromList([9, 9, 9]));

      // Restart archive reader must skip corrupted files, purge .tmp, and preserve valid regions
      final reader = LocalFileTerrainRegionArchive(directory: archiveDir);
      await reader.initialize();

      expect(reader.corruptedFileCount, 3);
      expect(reader.failureCount, 3);
      expect(reader.archivedRegionCount, 10);
      expect(
        File('${archiveDir.path}${Platform.pathSeparator}region_0.bin.tmp')
            .existsSync(),
        isFalse,
      );
      for (int reg = -5; reg < 5; reg++) {
        final samples = reader.loadAndRemoveRegion(reg);
        expect(samples, isNotNull);
        expect(samples![0], closeTo(14.0 + reg.abs(), 1e-6));
        expect(samples[4], closeTo(28.5, 1e-6));
      }
    });

    test('Simulated disk write failure leaves pending data intact without creating torn files',
        () async {
      final rootDir = await createTempDir('s1532_fail_');
      addTearDown(() => safeDeleteDir(rootDir));

      final archiveDir = Directory(
        '${rootDir.path}${Platform.pathSeparator}terrain_archive',
      )..createSync(recursive: true);

      final archive = LocalFileTerrainRegionArchive(
        directory: archiveDir,
        simulateWriteFailure: true,
      );
      await archive.initialize();

      archive.queueCheckpoint(
        ArchivedTerrainRegion.encode(regionIndex: 2, samples: {3: 42.0}),
      );
      await archive.flushPending();
      expect(archive.failureCount, greaterThan(0));
      expect(archive.pendingWriteCount, 1);
      expect(
        File('${archiveDir.path}${Platform.pathSeparator}region_2.bin')
            .existsSync(),
        isFalse,
      );

      // Recovery: once write error clears, retry flush persists cleanly to disk
      archive.simulateWriteFailure = false;
      await archive.flushPending();
      expect(archive.pendingWriteCount, 0);
      expect(
        File('${archiveDir.path}${Platform.pathSeparator}region_2.bin')
            .existsSync(),
        isTrue,
      );
    });
  });

  group('Stage 15.3.2 Android Lifecycle, Controls & Runtime Preparation Checks',
      () {
    testWidgets(
        'App backgrounding flushes pending terrain changes, releases DIG, and restart restores UI scene cleanly',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final rootDir = await createTempDir('s1532_lifecycle_');
      addTearDown(() => tester.runAsync(() => safeDeleteDir(rootDir)));

      // Session 1 via real ConstructionSimulatorApp
      final archive1 = await tester.runAsync(
        () => resolveDefaultPersistentTerrainArchive(
          overrideRootDirectory: rootDir,
        ),
      );
      await tester.pumpWidget(
        ConstructionSimulatorApp(terrainArchiveBackend: archive1),
      );
      final game1 = tester
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;

      final digBtn = find.byKey(const ValueKey('op_btn_dig'));
      for (int i = 0;
          i < 160 && (!game1.world.isReady || digBtn.evaluate().isEmpty);
          i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game1.world.isReady, isTrue);

      // Lower bucket into ground and dig while holding touch on op_btn_dig
      game1.updateRigPose(diggingPose);
      final tipX = game1.world.excavator.computeBucketTipWorld().x;

      final pointer = TestPointer(1, PointerDeviceKind.touch);
      await tester.sendEventToBinding(pointer.down(tester.getCenter(digBtn)));
      for (int i = 0; i < 30; i++) {
        await tester.pump(const Duration(milliseconds: 20));
      }
      expect(game1.operatorInput.dig, isTrue);
      final dugGroundY = game1.world.terrain.getGroundHeightAt(tipX);
      expect(dugGroundY, greaterThan(125.0));

      // Simulate Android backgrounding (paused): releases DIG + triggers async disk flush!
      await tester.runAsync(() async {
        tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      });
      await tester.pump();
      expect(game1.operatorInput.dig, isFalse);

      await tester.runAsync(() async {
        await game1.saveAndFlushTerrainArchive();
      });

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() async {
        game1.onDispose();
        await archive1!.flushPending();
      });

      // Resume platform lifecycle before launching Session 2 (mirrors fresh Activity launch)
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      await tester.pump();

      // Session 2: Relaunch ConstructionSimulatorApp on same archive directory
      final archive2 = await tester.runAsync(
        () => resolveDefaultPersistentTerrainArchive(
          overrideRootDirectory: rootDir,
        ),
      );
      await tester.pumpWidget(
        ConstructionSimulatorApp(terrainArchiveBackend: archive2),
      );
      final game2 = tester
          .widget<GameWidget<ConstructionGame>>(
            find.byType(GameWidget<ConstructionGame>),
          )
          .game!;
      for (int i = 0; i < 160 && !game2.world.isReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game2.world.isReady, isTrue);
      expect(
        game2.world.terrain.getGroundHeightAt(tipX),
        closeTo(dugGroundY, 1e-6),
      );

      await tester.runAsync(() async {
        await game2.saveAndFlushTerrainArchive();
      });
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(() async {
        game2.onDispose();
        await archive2!.flushPending();
      });
    });

    test('AndroidManifest configures sensorLandscape and hardware acceleration', () {
      final manifest = File('android/app/src/main/AndroidManifest.xml')
          .readAsStringSync();
      expect(manifest, contains('android:screenOrientation="sensorLandscape"'));
      expect(manifest, contains('android:hardwareAccelerated="true"'));
    });
  });
}
