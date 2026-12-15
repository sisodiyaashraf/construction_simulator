import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/models/excavator_component_metadata.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/excavator/excavator_bucket_soil.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/debug_overlay.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/soil_deposit.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_deformation_store.dart';
import 'package:construction_simulator/main.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/cache.dart';
import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 15.3 Bucket Soil Storage & Volume Accounting Unit Tests', () {
    test('Empty bucket starts at zero volume and supports configurable capacity',
        () {
      final defaultBucket = ExcavatorBucketSoil();
      expect(defaultBucket.currentVolume, 0.0);
      expect(defaultBucket.maxCapacity, GameConstants.defaultBucketCapacity);
      expect(defaultBucket.fillRatio, 0.0);
      expect(defaultBucket.fillPercentage, 0.0);
      expect(defaultBucket.isEmpty, isTrue);
      expect(defaultBucket.isFull, isFalse);

      final customBucket = ExcavatorBucketSoil(maxCapacity: 400.0);
      expect(customBucket.currentVolume, 0.0);
      expect(customBucket.maxCapacity, 400.0);
      expect(customBucket.remainingCapacity, 400.0);

      customBucket.setCapacity(250.0);
      expect(customBucket.maxCapacity, 250.0);
    });

    test('Partial, full, clamped, and negative-safe bucket soil operations', () {
      final bucket = ExcavatorBucketSoil(maxCapacity: 100.0);

      // Partial collect
      final added1 = bucket.collect(35.0);
      expect(added1, closeTo(35.0, 1e-6));
      expect(bucket.currentVolume, closeTo(35.0, 1e-6));
      expect(bucket.fillRatio, closeTo(0.35, 1e-6));
      expect(bucket.fillPercentage, closeTo(35.0, 1e-6));
      expect(bucket.remainingCapacity, closeTo(65.0, 1e-6));

      // Overflow beyond remaining capacity clamps cleanly and returns actual collected
      final added2 = bucket.collect(120.0);
      expect(added2, closeTo(65.0, 1e-6));
      expect(bucket.currentVolume, closeTo(100.0, 1e-6));
      expect(bucket.fillPercentage, closeTo(100.0, 1e-6));
      expect(bucket.isFull, isTrue);

      // Full bucket stops collecting
      final added3 = bucket.collect(50.0);
      expect(added3, 0.0);
      expect(bucket.currentVolume, closeTo(100.0, 1e-6));

      // Negative/NaN/zero collects are ignored
      expect(bucket.collect(-10.0), 0.0);
      expect(bucket.collect(double.nan), 0.0);
      expect(bucket.currentVolume, closeTo(100.0, 1e-6));

      // Removing more than stored never becomes negative
      final removed1 = bucket.remove(40.0);
      expect(removed1, closeTo(40.0, 1e-6));
      expect(bucket.currentVolume, closeTo(60.0, 1e-6));

      final removed2 = bucket.remove(500.0);
      expect(removed2, closeTo(60.0, 1e-6));
      expect(bucket.currentVolume, 0.0);
      expect(bucket.isEmpty, isTrue);

      expect(bucket.remove(10.0), 0.0);
      expect(bucket.currentVolume, 0.0);
    });

    test(
        'TerrainDigResult removedVolume matches exact TerrainDeformationStore delta without double counting',
        () {
      const cfg = TerrainConfig(
        sampleSpacing: 8.0,
        maxDigDepth: 40.0,
        digRatePerSecond: 80.0,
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

      // Above terrain: zero removed volume
      final airRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(200.0, cfg.baseGroundY - 30.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(200.0, cfg.baseGroundY - 30.0),
          width: 40.0,
          height: 30.0,
        ),
        dt: 0.016,
      );
      expect(airRes.validDig, isFalse);
      expect(airRes.removedVolume, 0.0);
      expect(airRes.modifiedSampleCount, 0);

      // Dig down until reaching maxDigDepth -> sum of removedVolume == totalExcavatedVolume
      double sumRemoved = 0.0;
      for (int i = 0; i < 60; i++) {
        final res = terrain.digWithBucket(
          bucketTipWorld: Vector2(200.0, cfg.baseGroundY + 120.0),
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(200.0, cfg.baseGroundY + 115.0),
            width: 48.0,
            height: 36.0,
          ),
          dt: 0.04,
        );
        sumRemoved += res.removedVolume;
      }
      expect(sumRemoved, greaterThan(0.0));
      expect(
        sumRemoved,
        closeTo(terrain.deformationStore.totalExcavatedVolume, 1e-6),
      );

      // Repeating dig at already-maxed spot adds ZERO volume (no double counting)
      final repeatRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(200.0, cfg.baseGroundY + 120.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(200.0, cfg.baseGroundY + 115.0),
          width: 48.0,
          height: 36.0,
        ),
        dt: 0.04,
      );
      expect(repeatRes.removedVolume, 0.0);
      expect(repeatRes.validDig, isFalse);
    });

    test(
        'Stage 15.3.1 TerrainDeformationStore spills cold regions so new terrain stays excavatable and old trenches persist',
        () {
      const cfg = TerrainConfig(
        segmentWidth: 800.0,
        sampleSpacing: 16.0,
        retainBehindMargin: 1000.0,
        maxStoredDeformationSamples: 64,
      );
      final store = TerrainDeformationStore(
        sampleSpacing: cfg.sampleSpacing,
        maxDigDepth: cfg.maxDigDepth,
        maxStoredSamples: 64,
      );
      final terrain = TerrainComponent(config: cfg, deformationStore: store);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );

      // Excavate a trench near X = 192
      for (int i = 0; i < 15; i++) {
        terrain.digWithBucket(
          bucketTipWorld: Vector2(192.0, cfg.baseGroundY + 50.0),
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(192.0, cfg.baseGroundY + 45.0),
            width: 48.0,
            height: 36.0,
          ),
          dt: 0.04,
        );
      }
      final originalTrenchY = terrain.getGroundHeightAt(192.0);
      expect(originalTrenchY, greaterThan(cfg.baseGroundY + 10.0));

      // Dig extensively far away at X = 4000..7000 past hot sample limit (64)
      for (double x = 4000.0; x <= 7000.0; x += 48.0) {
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
            width: 48.0,
            height: 36.0,
          ),
          dt: 0.04,
        );
      }
      expect(store.hotSampleCount, lessThanOrEqualTo(64));
      expect(store.spillCount, greaterThan(0));
      expect(store.archivedSampleCount, greaterThan(0));

      // New terrain past hot limit REMAINS excavatable!
      terrain.updateTerrainForViewport(
        cameraCenterX: 9600.0,
        viewportWidth: 1280.0,
        excavatorX: 9600.0,
        force: true,
      );
      final overLimitRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(9600.0, cfg.baseGroundY + 45.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(9600.0, cfg.baseGroundY + 40.0),
          width: 48.0,
          height: 36.0,
        ),
        dt: 0.04,
      );
      expect(overLimitRes.removedVolume, greaterThan(0.0));
      expect(store.hotSampleCount, lessThanOrEqualTo(64));
      expect(store.rejectedNewSampleCount, 0);

      // Return back to X = 0 after Segment 0 was evicted -> original trench restores identically!
      expect(terrain.segments.containsKey(0), isFalse);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );
      expect(terrain.segments.containsKey(0), isTrue);
      expect(
        terrain.getGroundHeightAt(192.0),
        closeTo(originalTrenchY, 1e-6),
      );
    });
  });

  group('Stage 15.3 Bucket Visual Interior, Transform & SoilDeposit Unit Tests',
      () {
    test(
        'Bucket fill renders only when non-empty, stays inside interior bounds, and follows bucket transforms',
        () async {
      final repo = GameAssetRepository();
      final images = Images();
      await repo.preloadAssets(images);
      final manifest = ExcavatorComponentsManifest.parseJson(
        File(GameAssetRepository.componentManifestAssetPath).readAsStringSync(),
      );
      final sprites = repo.getComponentSprites(images);

      final soil = ExcavatorBucketSoil(maxCapacity: 500.0);
      final excavator = ExcavatorComponent(
        realVisualSprite: sprites.fallbackIllustration,
        componentSprites: sprites,
        manifest: manifest,
        bucketSoil: soil,
      );
      await excavator.onLoad();

      // At zero fill, no soil is visible
      expect(excavator.bucket.hasVisibleSoil, isFalse);
      expect(excavator.bucket.fillRatio, 0.0);

      // Interior cavity bounds sit strictly within bucket sprite dimensions
      final cavityBounds = excavator.bucket.getInteriorCavityBoundsLocal();
      expect(cavityBounds.left, greaterThanOrEqualTo(0.0));
      expect(cavityBounds.top, greaterThanOrEqualTo(0.0));
      expect(cavityBounds.right, lessThanOrEqualTo(excavator.bucket.size.x));
      expect(cavityBounds.bottom, lessThanOrEqualTo(excavator.bucket.size.y));

      // Partial fill shows soil & updates monotonically up to 1.0
      soil.collect(250.0);
      expect(excavator.bucket.hasVisibleSoil, isTrue);
      expect(excavator.bucket.fillRatio, closeTo(0.5, 1e-6));

      soil.collect(400.0); // Clamped to 500
      expect(excavator.bucket.fillRatio, 1.0);

      // Rotating the bucket transforms interior cavity world coordinates along with it
      final cavityCenterLocal = Vector2(
        cavityBounds.center.dx,
        cavityBounds.center.dy,
      );
      final beforeWorld =
          excavator.bucketLocalToWorldCoords(cavityCenterLocal);
      excavator.updatePose(
        excavator.rigPose.copyWith(bucketAngleDeg: -45.0),
      );
      final afterRotateWorld =
          excavator.bucketLocalToWorldCoords(cavityCenterLocal);
      expect(beforeWorld.distanceTo(afterRotateWorld), greaterThan(5.0));

      // Moving excavator translates interior cavity identically
      excavator.position.x += 120.0;
      final afterMoveWorld =
          excavator.bucketLocalToWorldCoords(cavityCenterLocal);
      expect(afterMoveWorld.x, closeTo(afterRotateWorld.x + 120.0, 1e-4));
      expect(afterMoveWorld.y, closeTo(afterRotateWorld.y, 1e-4));

      // Render bucket into Picture at 0%, 50%, 100% without errors
      for (final vol in [0.0, 250.0, 500.0]) {
        soil.clear();
        if (vol > 0) soil.collect(vol);
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec);
        excavator.bucket.render(canvas);
        rec.endRecording().dispose();
      }

      images.clearCache();
    });

    test('SoilDepositStore merges nearby piles, enforces bounds, and conserves total volume',
        () {
      final store = SoilDepositStore(maxDeposits: 4, mergeDistance: 30.0);

      // Two pours within mergeDistance merge into one pile conserving volume
      store.addDeposit(worldX: 100.0, baseGroundY: 120.0, volume: 200.0);
      store.addDeposit(worldX: 118.0, baseGroundY: 120.0, volume: 300.0);
      expect(store.activePileCount, 1);
      expect(store.totalDepositedVolume, closeTo(500.0, 1e-6));
      expect(store.deposits.first.worldX, closeTo(110.8, 1e-2));
      expect(store.deposits.first.height, greaterThan(0.0));
      expect(store.deposits.first.peakY, lessThan(120.0));

      // Separate pours beyond mergeDistance create distinct piles up to maxDeposits
      store.addDeposit(worldX: 300.0, baseGroundY: 120.0, volume: 150.0);
      store.addDeposit(worldX: 500.0, baseGroundY: 120.0, volume: 150.0);
      store.addDeposit(worldX: 700.0, baseGroundY: 120.0, volume: 150.0);
      expect(store.activePileCount, 4);
      expect(store.totalDepositedVolume, closeTo(950.0, 1e-6));

      // Adding a 5th distant pile triggers bounded compaction without losing ANY volume!
      store.addDeposit(worldX: 950.0, baseGroundY: 120.0, volume: 250.0);
      expect(store.activePileCount, lessThanOrEqualTo(4));
      expect(store.totalDepositedVolume, closeTo(1200.0, 1e-6));
    });
  });

  group('Stage 15.3 Dig -> Carry -> Dump Integration & Input Safety Tests', () {
    testWidgets(
        'Full cycle: DIG collects removed soil, carrying preserves load, DUMP requires orientation & creates persistent deposit',
        (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: false,
          cameraFollowEnabled: true,
          bucketCapacity: 1200.0,
          bucketDumpRate: 1800.0,
          rigPose: ExcavatorRigPose(
            cabinAngleDeg: 0.0,
            boomAngleDeg: 15.0,
            stickAngleDeg: 75.0,
            bucketAngleDeg: -35.0,
          ),
        ),
      );
      await game.onLoad();
      await game.world.onLoad();

      final ex = game.world.excavator;
      final terrain = game.world.terrain;
      final deposits = game.world.soilDepositStore;

      // 1. Starts empty
      expect(ex.bucketSoil.currentVolume, 0.0);
      expect(deposits.activePileCount, 0);

      // 2. Contact without DIG collects zero
      for (int i = 0; i < 15; i++) {
        game.update(0.016);
      }
      expect(ex.bucketSoil.currentVolume, 0.0);

      // 3. Dig with DIG held -> soil collected matches terrain excavated volume (up to capacity)
      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 35; i++) {
        game.update(0.016);
      }
      game.setOperatorControl(OperatorControlAction.dig, false);

      final collectedVolume = ex.bucketSoil.currentVolume;
      expect(collectedVolume, greaterThan(50.0));
      expect(collectedVolume, lessThanOrEqualTo(1200.0));
      expect(
        collectedVolume,
        closeTo(terrain.deformationStore.totalExcavatedVolume, 1e-4),
      );

      // 4. Lift boom & curl bucket to upright carry orientation (procedural mode)
      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: -45.0,
          stickAngleDeg: 45.0,
          bucketAngleDeg: 10.0, // Mouth tilted upward in procedural mode
        ),
      );
      expect(ex.isBucketOrientedForDumping, isFalse);

      // Rotating into upright carry does NOT auto-dump; even holding DUMP while curled does NOT dump
      game.setOperatorControl(OperatorControlAction.dump, true);
      for (int i = 0; i < 15; i++) {
        game.update(0.016);
      }
      expect(ex.bucketSoil.currentVolume, closeTo(collectedVolume, 1e-6));
      expect(deposits.activePileCount, 0);
      game.setOperatorControl(OperatorControlAction.dump, false);

      // Carry while driving forward -> load remains intact
      game.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 40; i++) {
        game.update(0.016);
      }
      game.setOperatorControl(OperatorControlAction.moveForward, false);
      expect(ex.bucketSoil.currentVolume, closeTo(collectedVolume, 1e-6));

      // 5. Tilt bucket toward dumping orientation (without DUMP held -> no auto-dump!)
      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: -10.0,
          stickAngleDeg: 70.0,
          bucketAngleDeg: 100.0,
        ),
      );
      expect(ex.isBucketOrientedForDumping, isTrue);
      for (int i = 0; i < 10; i++) {
        game.update(0.016);
      }
      expect(ex.bucketSoil.currentVolume, closeTo(collectedVolume, 1e-6));
      expect(deposits.activePileCount, 0);

      // 6. Hold DUMP partway, then release -> stops dumping mid-unload & conserves volume
      game.setOperatorControl(OperatorControlAction.dump, true);
      game.update(0.04);
      game.update(0.04);
      game.setOperatorControl(OperatorControlAction.dump, false);

      final midBucketVol = ex.bucketSoil.currentVolume;
      expect(midBucketVol, lessThan(collectedVolume));
      expect(midBucketVol, greaterThan(0.0));
      expect(
        midBucketVol + deposits.totalDepositedVolume,
        closeTo(collectedVolume, 1e-4),
      );

      // Advancing frames after DUMP released dumps zero additional soil
      for (int i = 0; i < 15; i++) {
        game.update(0.016);
      }
      expect(ex.bucketSoil.currentVolume, closeTo(midBucketVol, 1e-6));

      // 7. Hold DUMP until completely empty, then keep holding -> cannot duplicate soil
      game.setOperatorControl(OperatorControlAction.dump, true);
      for (int i = 0; i < 60; i++) {
        game.update(0.04);
      }
      game.setOperatorControl(OperatorControlAction.dump, false);
      expect(ex.bucketSoil.currentVolume, 0.0);
      expect(deposits.totalDepositedVolume, closeTo(collectedVolume, 1e-4));
      expect(deposits.activePileCount, greaterThanOrEqualTo(1));

      // 8. Drive far away (evicting local terrain segments) and return -> pile persists!
      final pileX = deposits.deposits.first.worldX;
      final pileVol = deposits.deposits.first.volume;
      terrain.updateTerrainForViewport(
        cameraCenterX: 6000.0,
        viewportWidth: 1280.0,
        excavatorX: 6000.0,
        force: true,
      );
      expect(deposits.totalDepositedVolume, closeTo(collectedVolume, 1e-4));

      terrain.updateTerrainForViewport(
        cameraCenterX: pileX,
        viewportWidth: 1280.0,
        excavatorX: pileX,
        force: true,
      );
      expect(deposits.deposits.first.worldX, closeTo(pileX, 1e-6));
      expect(deposits.deposits.first.volume, closeTo(pileVol, 1e-6));

      // 9. Prevent dumping when bucket mouth is underground
      ex.bucketSoil.collect(200.0);
      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: 15.0,
          stickAngleDeg: 75.0,
          bucketAngleDeg: -20.0,
        ),
      );
      final dischargeUnder = ex.computeBucketDischargeWorld();
      expect(
        dischargeUnder.y,
        greaterThanOrEqualTo(terrain.getGroundHeightAt(dischargeUnder.x)),
      );
      game.setOperatorControl(OperatorControlAction.dump, true);
      game.update(0.04);
      game.setOperatorControl(OperatorControlAction.dump, false);
      expect(ex.bucketSoil.currentVolume, closeTo(200.0, 1e-6));

      game.onDispose();
    });

    test('Real 8-component excavator enforces upright carry vs open dump orientation',
        () async {
      final repo = GameAssetRepository();
      final images = Images();
      await repo.preloadAssets(images);
      final manifest = ExcavatorComponentsManifest.parseJson(
        File(GameAssetRepository.componentManifestAssetPath).readAsStringSync(),
      );
      final sprites = repo.getComponentSprites(images);
      final ex = ExcavatorComponent(
        realVisualSprite: sprites.fallbackIllustration,
        componentSprites: sprites,
        manifest: manifest,
      );
      await ex.onLoad();
      expect(ex.isUsingRealComponents, isTrue);

      // Curled upright carry pose -> NOT oriented for dumping
      ex.updatePose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: -35.0,
          stickAngleDeg: 65.0,
          bucketAngleDeg: 75.0,
        ),
      );
      expect(ex.isBucketOrientedForDumping, isFalse);

      // Opened dump pose -> oriented downward for dumping
      ex.updatePose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: -35.0,
          stickAngleDeg: 65.0,
          bucketAngleDeg: -35.0,
        ),
      );
      expect(ex.isBucketOrientedForDumping, isTrue);

      images.clearCache();
    });

    testWidgets(
        'DUMP & DIG buttons stay independent, cancel cleanly, respect compact layout, and Dev Debug shows/hides soil telemetry',
        (WidgetTester tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = ConstructionGame(
        autoPreload: false,
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameWidget<ConstructionGame>(
              game: game,
              overlayBuilderMap: {
                GameConstants.operatorOverlayKey: (context, g) =>
                    OperatorControlsOverlayWidget(game: g),
                GameConstants.debugOverlayKey: (context, g) =>
                    DebugOverlayWidget(game: g),
              },
              initialActiveOverlays: const [GameConstants.operatorOverlayKey],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final digFinder = find.byKey(const ValueKey('op_btn_dig'));
      final dumpFinder = find.byKey(const ValueKey('op_btn_dump'));
      expect(digFinder, findsOneWidget);
      expect(dumpFinder, findsOneWidget);

      // Operator Mode keeps soil diagnostics hidden
      expect(find.textContaining('Bucket:'), findsNothing);
      expect(find.textContaining('Piles:'), findsNothing);

      // DUMP hold -> release
      final p1 = TestPointer(1, PointerDeviceKind.touch);
      await tester.sendEventToBinding(p1.down(tester.getCenter(dumpFinder)));
      await tester.pump();
      expect(game.operatorInput.dump, isTrue);
      expect(game.operatorInput.dig, isFalse);

      await tester.sendEventToBinding(p1.up());
      await tester.pump();
      expect(game.operatorInput.dump, isFalse);

      // Pointer cancel on DUMP
      final p2 = TestPointer(2, PointerDeviceKind.touch);
      await tester.sendEventToBinding(p2.down(tester.getCenter(dumpFinder)));
      await tester.pump();
      expect(game.operatorInput.dump, isTrue);

      await tester.sendEventToBinding(p2.cancel());
      await tester.pump();
      expect(game.operatorInput.dump, isFalse);

      // Both DIG & DUMP held -> releaseAllInputs clears both
      final p3 = TestPointer(3, PointerDeviceKind.touch);
      final p4 = TestPointer(4, PointerDeviceKind.touch);
      await tester.sendEventToBinding(p3.down(tester.getCenter(digFinder)));
      await tester.sendEventToBinding(p4.down(tester.getCenter(dumpFinder)));
      await tester.pump();
      expect(game.operatorInput.dig, isTrue);
      expect(game.operatorInput.dump, isTrue);

      game.releaseAllInputs();
      await tester.pump();
      expect(game.operatorInput.dig, isFalse);
      expect(game.operatorInput.dump, isFalse);

      // Compact 800x400 Android landscape fits with zero overflow
      tester.view.physicalSize = const Size(800, 400);
      await tester.pump();
      expect(tester.takeException(), isNull);
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view.physicalSize = const Size(1280, 720);
      await tester.pump();

      // Developer Debug Mode reveals soil diagnostics & Show Soil toggle
      game.toggleDeveloperMode();
      await tester.pump();
      expect(find.textContaining('Bucket:'), findsOneWidget);
      expect(find.textContaining('Piles:'), findsOneWidget);
      expect(find.text('Show Soil'), findsOneWidget);

      await tester.tap(find.text('Show Soil'));
      await tester.pump();
      expect(game.config.showSoilDebug, isTrue);
      expect(game.world.soilDeposits.showDebug, isTrue);

      // Returning to Operator Mode hides diagnostics cleanly
      game.toggleDeveloperMode();
      await tester.pump();
      expect(game.config.showSoilDebug, isFalse);
      expect(find.textContaining('Bucket:'), findsNothing);

      game.onDispose();
    });

    testWidgets('App lifecycle pause clears held DUMP input',
        (WidgetTester tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const ConstructionSimulatorApp());
      final gameWidget = tester.widget<GameWidget<ConstructionGame>>(
        find.byType(GameWidget<ConstructionGame>),
      );
      final game = gameWidget.game!;

      final dumpFinder = find.byKey(const ValueKey('op_btn_dump'));
      for (int i = 0;
          i < 300 && (!game.world.isReady || dumpFinder.evaluate().isEmpty);
          i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.world.isReady, isTrue);

      final gesture = await tester.startGesture(tester.getCenter(dumpFinder));
      await tester.pump();
      expect(game.operatorInput.dump, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(game.operatorInput.dump, isFalse);

      game.onDispose();
    });

    testWidgets(
        'Renders 1280x720 Stage 15.3 screenshots: empty, partial, full bucket, soil dumping, and dev debug',
        (WidgetTester tester) async {
      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final boundaryKey = GlobalKey();
      final game = ConstructionGame(
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: true,
          cameraFollowEnabled: true,
          bucketCapacity: 1400.0,
          bucketDumpRate: 1400.0,
          rigPose: ExcavatorRigPose(
            cabinAngleDeg: 0.0,
            boomAngleDeg: -35.0,
            stickAngleDeg: 65.0,
            bucketAngleDeg: 75.0,
          ),
        ),
      );
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      await tester.runAsync(
        () => game.assetRepository.preloadAssets(game.images),
      );

      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          home: Scaffold(
            body: RepaintBoundary(
              key: boundaryKey,
              child: GameWidget<ConstructionGame>(
                game: game,
                overlayBuilderMap: {
                  GameConstants.operatorOverlayKey: (context, g) =>
                      OperatorControlsOverlayWidget(game: g),
                  GameConstants.debugOverlayKey: (context, g) =>
                      DebugOverlayWidget(game: g),
                },
                initialActiveOverlays: const [GameConstants.operatorOverlayKey],
              ),
            ),
          ),
        ),
      );

      for (int i = 0; i < 300 && !game.world.isReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      expect(game.world.isReady, isTrue);
      expect(game.world.excavator.isUsingRealComponents, isTrue);

      final outDir = Directory(
        r'C:\Users\sk\.gemini\antigravity-cli\brain\0b094f4a-0eff-4c7a-bba9-651e026a8acc\scratch\flutter_renders',
      );
      outDir.createSync(recursive: true);

      Future<void> capture(String filename) async {
        await tester.pump();
        await tester.runAsync(() async {
          final ro = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final img = await ro.toImage(pixelRatio: 1.0);
          final byteData =
              await img.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}${Platform.pathSeparator}$filename')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
        });
      }

      // 1. Empty bucket (0%)
      expect(game.world.excavator.bucketSoil.fillPercentage, 0.0);
      await capture('stage15_3_bucket_empty.png');

      // 2. Lower bucket and dig partially (~30-55%)
      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: 15.0,
          stickAngleDeg: 82.0,
          bucketAngleDeg: 15.0,
        ),
      );
      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 10; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      game.setOperatorControl(OperatorControlAction.dig, false);

      // Raise & curl bucket to inspect partial fill clearly
      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: -35.0,
          stickAngleDeg: 65.0,
          bucketAngleDeg: 75.0,
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(game.world.excavator.bucketSoil.fillRatio, greaterThan(0.15));
      expect(game.world.excavator.bucketSoil.fillRatio, lessThan(0.70));
      await capture('stage15_3_bucket_partial.png');

      // 3. Dig more until bucket reaches 100% capacity
      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: 15.0,
          stickAngleDeg: 105.0,
          bucketAngleDeg: 25.0,
        ),
      );
      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 65; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      game.setOperatorControl(OperatorControlAction.dig, false);

      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: -35.0,
          stickAngleDeg: 65.0,
          bucketAngleDeg: 75.0,
        ),
      );
      await tester.pump(const Duration(milliseconds: 16));
      expect(game.world.excavator.bucketSoil.isFull, isTrue);
      await capture('stage15_3_bucket_full.png');

      // 4. Drive forward slightly, open bucket to dumping orientation, and hold DUMP
      game.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 55; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      game.setOperatorControl(OperatorControlAction.moveForward, false);

      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: -35.0,
          stickAngleDeg: 65.0,
          bucketAngleDeg: -35.0,
        ),
      );
      game.setOperatorControl(OperatorControlAction.dump, true);
      for (int i = 0; i < 45; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      game.setOperatorControl(OperatorControlAction.dump, false);
      await tester.pump(const Duration(milliseconds: 16));
      expect(game.world.soilDepositStore.activePileCount, greaterThanOrEqualTo(1));
      expect(game.world.soilDepositStore.totalDepositedVolume, greaterThan(500.0));
      await capture('stage15_3_soil_dumping.png');

      // 5. Developer Debug Mode with soil & digging diagnostics visible
      game.updateConfig(
        game.config.copyWith(
          developerDebugMode: true,
          showDebugOverlay: true,
          showSoilDebug: true,
          showDiggingDebug: true,
          showBucketTipMarker: true,
        ),
      );
      for (int i = 0; i < 8; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      await capture('stage15_3_developer_debug.png');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      game.onDispose();
    });
  });
}
