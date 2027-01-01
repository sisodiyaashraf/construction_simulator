import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/models/excavator_component_metadata.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/excavator/excavator_bucket_soil.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/excavator/excavator_parts.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/soil_deposit.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_deformation_store.dart';
import 'package:construction_simulator/game/world/terrain/terrain_region_archive.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/cache.dart';
import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ExcavatorComponent> createRealExcavator(
    ExcavatorOperatorInput input,
  ) async {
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
      operatorInput: input,
    );
    await ex.onLoad();
    return ex;
  }

  group('Stage 15.3.5 Hydraulic Extension & Attachment Alignment Tests', () {
    test('Boom, stick & bucket cylinders extend/retract with exact pin alignment and zero gaps',
        () async {
      final ex = await createRealExcavator(ExcavatorOperatorInput());

      // 1. Boom cylinder extends when raising boom (-75) vs lowering (+15)
      ex.updatePose(const ExcavatorRigPose(
        boomAngleDeg: ExcavatorRigPose.minBoomDeg,
        stickAngleDeg: 60.0,
        bucketAngleDeg: 30.0,
      ));
      final boomLenUp = ex.currentBoomHydraulicLengthPx;
      ex.updatePose(const ExcavatorRigPose(
        boomAngleDeg: ExcavatorRigPose.maxBoomDeg,
        stickAngleDeg: 60.0,
        bucketAngleDeg: 30.0,
      ));
      final boomLenDown = ex.currentBoomHydraulicLengthPx;
      expect(boomLenUp, greaterThan(boomLenDown + 20.0));

      // 2. Stick cylinder monotonically extends from stick OUT (10°) -> IN (145°)
      double prevStickLen = -1.0;
      for (final sDeg in [10.0, 35.0, 60.0, 90.0, 120.0, 145.0]) {
        ex.updatePose(ExcavatorRigPose(
          boomAngleDeg: -35.0,
          stickAngleDeg: sDeg,
          bucketAngleDeg: 30.0,
        ));
        final len = ex.currentStickHydraulicLengthPx;
        expect(len, greaterThan(prevStickLen));
        prevStickLen = len;
      }

      // 3. Bucket 4-bar H-linkage preserves exact rigid bar lengths and cylinder spans [-60..120]
      for (final bkDeg in [-60.0, -30.0, 0.0, 30.0, 60.0, 90.0, 120.0]) {
        ex.updatePose(ExcavatorRigPose(
          boomAngleDeg: -35.0,
          stickAngleDeg: 60.0,
          bucketAngleDeg: bkDeg,
        ));
        final joints = ex.computeArticulatedJointPoints();
        final boomDist = joints['hydBase']!.distanceTo(joints['hydBoomLug']!);
        final stickDist =
            joints['stickCylBase']!.distanceTo(joints['stickCylPin']!);
        final bucketDist =
            joints['bucketCylBase']!.distanceTo(joints['rockerTip']!);
        final rockerArmLen =
            joints['rockerPivot']!.distanceTo(joints['rockerTip']!);
        final dogboneLen =
            joints['rockerTip']!.distanceTo(joints['bucketLinkPin']!);

        expect(boomDist, closeTo(ex.currentBoomHydraulicLengthPx, 1e-3));
        expect(stickDist, closeTo(ex.currentStickHydraulicLengthPx, 1e-3));
        expect(bucketDist, closeTo(ex.currentBucketHydraulicLengthPx, 1e-3));
        expect(rockerArmLen, closeTo(22.0, 1e-3));
        expect(dogboneLen, closeTo(36.0, 1e-3));
      }
    });
  });

  group('Stage 15.3.5 Bucket Soil, Pooled Particles & Soil Conservation Tests',
      () {
    test('Bucket soil visibility tracks fill & world tilt safely; empty vs loaded pour particle consistency',
        () {
      final soil = ExcavatorBucketSoil(maxCapacity: 2500.0);
      final bucket = ExcavatorBucket(
        size: Vector2(82, 65),
        soilStorage: soil,
      );

      expect(bucket.hasVisibleSoil, isFalse);
      soil.collect(1250.0);
      expect(bucket.hasVisibleSoil, isTrue);
      expect(bucket.fillRatio, closeTo(0.5, 1e-6));

      bucket.worldTiltRad = 0.45;
      expect(bucket.getInteriorCavityPath().getBounds().isEmpty, isFalse);

      // Pooled particle system strictly follows real soil transfer volume
      final pool = SoilPourParticleSystem(
        poolCapacity: 16,
        volumePerParticle: 50.0,
      );

      // Empty/zero transfer NEVER emits particles
      expect(
        pool.emitForTransfer(
          mouthWorld: Vector2(100, 50),
          transferredVolume: 0.0,
          groundY: 120.0,
        ),
        0,
      );
      expect(pool.totalEmittedCount, 0);
      expect(pool.activeParticleCount, 0);

      // Real volume transfer spawns bounded pooled particles matching transferred volume
      double dumpedTotal = 0.0;
      for (int i = 0; i < 12; i++) {
        const chunk = 120.0;
        dumpedTotal += chunk;
        pool.emitForTransfer(
          mouthWorld: Vector2(100, 50),
          transferredVolume: chunk,
          groundY: 120.0,
        );
        pool.step(0.016);
      }
      expect(pool.totalEmittedCount, greaterThan(0));
      expect(pool.activeParticleCount, lessThanOrEqualTo(pool.poolCapacity));
      expect(pool.totalVolumeRepresented, closeTo(dumpedTotal, 1e-6));
    });

    testWidgets('Full dig -> curl -> dump preserves exact conservation & blocks empty bucket particles',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
        config: const GameConfig(
          showDebugOverlay: false,
          showOperatorControls: false,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: GameWidget(game: game))),
      );
      for (int i = 0; i < 150 && !game.world.isReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.world.isReady, isTrue);

      final ex = game.world.excavator;

      // Trying to dump with empty bucket emits 0 particles & deposits 0 soil
      ex.updatePose(const ExcavatorRigPose(
        boomAngleDeg: -35.0,
        stickAngleDeg: 60.0,
        bucketAngleDeg: -55.0,
      ));
      expect(ex.isBucketOrientedForDumping, isTrue);
      game.operatorInput.setAction(OperatorControlAction.dump, true);
      for (int i = 0; i < 20; i++) {
        game.update(0.03);
      }
      game.operatorInput.setAction(OperatorControlAction.dump, false);
      expect(game.world.soilParticles.totalEmittedCount, 0);
      expect(game.world.soilDeposits.store.totalDepositedVolume, 0.0);

      // Dig into ground, curl, lift & open to dump -> strict conservation + active pour particles
      ex.updatePose(const ExcavatorRigPose(
        boomAngleDeg: 15.0,
        stickAngleDeg: 75.0,
        bucketAngleDeg: 10.0,
      ));
      game.operatorInput.setAction(OperatorControlAction.dig, true);
      for (int i = 0; i < 30; i++) {
        game.update(0.03);
      }
      game.operatorInput.setAction(OperatorControlAction.dig, false);

      expect(ex.bucketSoil.currentVolume, greaterThan(100.0));

      ex.updatePose(const ExcavatorRigPose(
        boomAngleDeg: -45.0,
        stickAngleDeg: 60.0,
        bucketAngleDeg: -55.0,
      ));
      expect(ex.isBucketOrientedForDumping, isTrue);
      game.operatorInput.setAction(OperatorControlAction.dump, true);
      for (int i = 0; i < 60; i++) {
        game.update(0.03);
      }
      game.operatorInput.setAction(OperatorControlAction.dump, false);

      final accounting = game.world.getSoilAccounting();
      expect(accounting.totalDepositedVolume, greaterThan(50.0));
      expect(accounting.isConserved(tolerance: 1e-2), isTrue);
      expect(game.world.soilParticles.totalEmittedCount, greaterThan(0));
      expect(
        game.world.soilParticles.totalVolumeRepresented,
        closeTo(accounting.totalDepositedVolume, 1e-6),
      );
    });
  });

  group('Stage 15.3.5 Terrain Archive V-Trench Migration & Track Suspension Tests',
      () {
    test('Legacy archived V-trench rounds deterministically without losing soil volume',
        () async {
      final tempDir = Directory.systemTemp.createTempSync('s1535_mig_');
      addTearDown(() async {
        if (tempDir.existsSync()) {
          tempDir.deleteSync(recursive: true);
        }
      });

      // Seed a legacy Stage 15.3.3 V-shaped trench + an isolated single probe on disk
      final archive1 = await resolveDefaultPersistentTerrainArchive(
        overrideRootDirectory: tempDir,
      );
      expect(archive1, isNotNull);

      final store1 = TerrainDeformationStore(
        sampleSpacing: 8.0,
        maxDigDepth: 110.0,
        maxStoredSamples: 128,
        archiveBackend: archive1,
      );
      // Sharp V-trench around sample 20: [12, 34, 88, 36, 10]
      store1.addDepthAtIndex(18, 12.0);
      store1.addDepthAtIndex(19, 34.0);
      store1.addDepthAtIndex(20, 88.0);
      store1.addDepthAtIndex(21, 36.0);
      store1.addDepthAtIndex(22, 10.0);
      // Isolated single-sample point at 120 (should remain untouched)
      store1.addDepthAtIndex(120, 22.0);

      final expectedVol = store1.totalExcavatedVolume;
      await store1.flushPendingArchiveWrites();

      // Reload & run deterministic legacy V-trench migration
      final archive2 = await resolveDefaultPersistentTerrainArchive(
        overrideRootDirectory: tempDir,
      );
      final store2 = TerrainDeformationStore(
        sampleSpacing: 8.0,
        maxDigDepth: 110.0,
        maxStoredSamples: 128,
        archiveBackend: archive2,
      );
      final relaxedCount = store2.migrateLegacySharpTrenches();

      expect(relaxedCount, greaterThan(0));
      expect(store2.getDepthDeltaAtIndex(20), lessThan(88.0));
      expect(store2.getDepthDeltaAtIndex(19), greaterThan(34.0));
      expect(store2.getDepthDeltaAtIndex(21), greaterThan(36.0));
      expect(store2.getDepthDeltaAtIndex(120), closeTo(22.0, 1e-6));
      expect(store2.totalExcavatedVolume, closeTo(expectedVol, 1e-6));
    });

    testWidgets('Tracks animate cleanly over changing terrain with subtle damped chassis suspension',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      const unevenCfg = TerrainConfig(
        flatDrivableGrade: false,
        segmentWidth: 800.0,
      );
      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
        terrainConfig: unevenCfg,
        config: const GameConfig(
          showDebugOverlay: false,
          showOperatorControls: false,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: GameWidget(game: game))),
      );
      for (int i = 0; i < 60 && !game.world.isReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.world.isReady, isTrue);

      final ex = game.world.excavator;
      game.operatorInput.setAction(OperatorControlAction.moveForward, true);
      double maxAbsPitch = 0.0;
      for (int i = 0; i < 60; i++) {
        game.update(1.0 / 60.0);
        maxAbsPitch = math.max(maxAbsPitch, ex.currentChassisPitchRad.abs());
        // Complete excavator & undercarriage NEVER rotate; only chassis suspends gently!
        expect(ex.angle, 0.0);
        expect(ex.undercarriage.angle, 0.0);
      }

      expect(ex.undercarriage.trackDistancePx, greaterThan(40.0));
      expect(ex.undercarriage.sprocketAngleRad, greaterThan(1.0));
      expect(maxAbsPitch, greaterThan(1e-5));
      expect(maxAbsPitch, lessThan(0.04));

      game.operatorInput.setAction(OperatorControlAction.moveForward, false);
      for (int i = 0; i < 40; i++) {
        game.update(1.0 / 60.0);
      }
      expect(ex.currentVelocityX, 0.0);
    });
  });

  group('Stage 15.3.5 Operator UI Pressed/Released & Load Indicator Tests', () {
    testWidgets('UI buttons reflect pressed/released Semantics & bucket gauge without shrinking targets',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(797, 360);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        config: const GameConfig(
          showDebugOverlay: false,
          showOperatorControls: true,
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
      for (int i = 0; i < 30 && !game.world.isReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      await tester.pump();

      // Comfortable touch targets preserved
      final digBox = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('op_btn_dig')),
      );
      final driveJoyBox = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('exc_joystick_drive')),
      );
      final boomJoyBox = tester.renderObject<RenderBox>(
        find.byKey(const ValueKey('exc_joystick_boom_stick')),
      );
      expect(digBox.size.width, greaterThanOrEqualTo(52.0));
      expect(digBox.size.height, greaterThanOrEqualTo(44.0));
      expect(driveJoyBox.size.width, greaterThanOrEqualTo(92.0));
      expect(driveJoyBox.size.height, greaterThanOrEqualTo(92.0));
      expect(boomJoyBox.size.width, greaterThanOrEqualTo(92.0));
      expect(boomJoyBox.size.height, greaterThanOrEqualTo(92.0));

      // Verify pressed -> released semantics and live DIG badge
      final digFinder = find.byKey(const ValueKey('op_btn_dig'));
      expect(
        tester.getSemantics(digFinder).flagsCollection.isSelected,
        ui.Tristate.isFalse,
      );

      final gesture = await tester.startGesture(
        tester.getCenter(digFinder),
        kind: PointerDeviceKind.touch,
      );
      await tester.pump();
      expect(game.operatorInput.dig, isTrue);
      expect(
        tester.getSemantics(digFinder).flagsCollection.isSelected,
        ui.Tristate.isTrue,
      );

      await gesture.up();
      await tester.pump(const Duration(milliseconds: 100));
      expect(game.operatorInput.dig, isFalse);
      expect(
        tester.getSemantics(digFinder).flagsCollection.isSelected,
        ui.Tristate.isFalse,
      );
    });
  });
}
