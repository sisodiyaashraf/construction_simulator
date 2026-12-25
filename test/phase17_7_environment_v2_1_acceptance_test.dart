import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/environment/construction_backdrop.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/environment/construction_environment_config.dart';
import 'package:construction_simulator/game/environment/environment_decoration.dart';
import 'package:construction_simulator/game/environment/environment_parallax_controller.dart';
import 'package:construction_simulator/game/environment/environment_v2_1_catalog.dart';
import 'package:construction_simulator/game/environment/terrain_surface_profile.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_deformation_store.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _saveImagePng(ui.Image img, String outPath) async {
  final bd = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File(outPath);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bd!.buffer.asUint8List(), flush: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDir = 'verification/phase17_7';

  group('Phase 17.7 — Parallax, Terrain & Object Placement Acceptance', () {
    test('parallax layers remain continuous across slow, fast, long-distance & wrap transitions', () {
      final ctrl = EnvironmentParallaxController();
      const drawH = 680.0;

      // Slow & fast directional steps (left and right)
      for (final step in [-8.0, 8.0, -180.0, 180.0]) {
        for (final layer in ctrl.layers) {
          final tileW = ctrl.tileWidthForHeight(layer, drawH);
          final s0 = ctrl.wrapShift(
            layer: layer,
            cameraCenterX: 1200.0,
            tileWidth: tileW,
          );
          final s1 = ctrl.wrapShift(
            layer: layer,
            cameraCenterX: 1200.0 + step,
            tileWidth: tileW,
          );
          final expectedDelta =
              (step * ctrl.speedForLayer(layer)) % tileW;
          var actualDelta = (s1 - s0) % tileW;
          if (actualDelta < 0) actualDelta += tileW;
          var normExpected = expectedDelta < 0
              ? expectedDelta + tileW
              : expectedDelta;
          if ((actualDelta - normExpected).abs() > tileW * 0.5) {
            actualDelta = (actualDelta - tileW).abs();
            normExpected = (normExpected - tileW).abs();
          }
          expect(
            (actualDelta - normExpected).abs(),
            lessThan(1e-4),
            reason: 'Parallax jump in ${layer.id} for step=$step',
          );
        }
      }

      // Long-distance sweep and repeated wrapping (-50000 to +50000)
      for (double camX = -50000.0; camX <= 50000.0; camX += 4875.0) {
        for (final layer in ctrl.layers) {
          final spans = ctrl.visibleTileSpans(
            layer: layer,
            cameraCenterX: camX,
            worldOffsetX: 640.0,
            localLeft: camX - 900.0,
            localRight: camX + 900.0,
            topY: -120.0,
            drawHeight: drawH,
          );
          expect(spans, isNotEmpty);
          for (int i = 1; i < spans.length; i++) {
            expect(
              (spans[i].dstRect.left - spans[i - 1].dstRect.right).abs(),
              lessThan(1e-5),
            );
          }
        }
      }
    });

    test('terrain profiles stay aligned with collision surface across long camera sweeps', () async {
      final repo = GameAssetRepository();
      final images = Images();
      await repo.preloadEnvironmentV21CoreAssets(images);

      for (final profile in TerrainSurfaceProfile.all) {
        const cfg = TerrainConfig();
        final store = TerrainDeformationStore(
          sampleSpacing: cfg.sampleSpacing,
          maxDigDepth: cfg.maxDigDepth,
        );
        final terrain = TerrainComponent(
          config: cfg,
          deformationStore: store,
          surfaceProfileProvider: () => profile,
          terrainTextureResolver: (p) => repo.getEnvironmentGroundImage(images, p),
        );

        for (double camX = -4000.0; camX <= 12000.0; camX += 1600.0) {
          terrain.updateTerrainForViewport(
            cameraCenterX: camX,
            viewportWidth: 1600.0,
            excavatorX: camX,
          );
          final sorted = terrain.sortedSegmentIndices;
          expect(sorted.length, greaterThanOrEqualTo(3));
          for (int i = 1; i < sorted.length; i++) {
            final prev = terrain.segments[sorted[i - 1]]!;
            final cur = terrain.segments[sorted[i]]!;
            expect(cur.startX, prev.endX);
            expect(cur.startHeight, prev.endHeight);
          }
          // Collision height matches segment start height
          final firstSeg = terrain.segments[sorted.first]!;
          expect(
            GameConstants.groundSurfaceY +
                store.getDepthDeltaAtWorldX(firstSeg.startX),
            closeTo(firstSeg.startHeight, 1e-4),
          );
        }

        for (final seg in terrain.segments.values) {
          seg.dispose();
        }
      }
      images.clearCache();
    });

    test('performance & memory: measures preload, first render, 200-frame sweep & cache bounds', () async {
      final repo = GameAssetRepository();
      final images = Images();

      final loadSw = Stopwatch()..start();
      final firstCount = await repo.preloadEnvironmentV21CoreAssets(images);
      loadSw.stop();

      final cacheCountAfterLoad = images.keys.length;
      final dupLoadSw = Stopwatch()..start();
      await repo.preloadEnvironmentV21CoreAssets(images);
      dupLoadSw.stop();
      final cacheCountAfterDup = images.keys.length;

      expect(firstCount.length, EnvironmentV21Catalog.coreRuntimeAssetPaths.length);
      expect(cacheCountAfterDup, equals(cacheCountAfterLoad));

      final backdrop = ConstructionBackdrop(
        parallaxImages: repo.getParallaxImages(images),
      );
      backdrop.onGameResize(Vector2(1280, 720));

      final firstRenderSw = Stopwatch()..start();
      final rec0 = ui.PictureRecorder();
      final c0 = Canvas(rec0);
      backdrop.render(c0);
      final p0 = rec0.endRecording();
      firstRenderSw.stop();
      p0.dispose();

      // 200-frame camera sweep
      final frameTimesUs = <int>[];
      for (int f = 0; f < 200; f++) {
        backdrop.updateCameraSpan(-2000.0 + f * 75.0, 1280.0);
        final fSw = Stopwatch()..start();
        final rec = ui.PictureRecorder();
        final c = Canvas(rec);
        backdrop.render(c);
        final pic = rec.endRecording();
        fSw.stop();
        pic.dispose();
        frameTimesUs.add(fSw.elapsedMicroseconds);
      }

      final avgUs =
          frameTimesUs.reduce((a, b) => a + b) / frameTimesUs.length;
      final maxUs = frameTimesUs.reduce((a, b) => a > b ? a : b);
      final cacheCountAfterSweep = images.keys.length;

      expect(cacheCountAfterSweep, equals(cacheCountAfterLoad));
      // ignore: avoid_print
      print(
        'ENV_PERF loadMs=${loadSw.elapsedMilliseconds} dupMs=${dupLoadSw.elapsedMilliseconds} '
        'firstRenderUs=${firstRenderSw.elapsedMicroseconds} avgFrameUs=${avgUs.toStringAsFixed(1)} '
        'maxFrameUs=$maxUs cacheKeys=$cacheCountAfterSweep',
      );
      images.clearCache();
    });
  });

  group('Phase 17.7 — 8 Runtime Visual Evidence Previews', () {
    testWidgets('generates all 8 Phase 17.7 visual evidence PNGs', (tester) async {
      await tester.runAsync(() async {
        final repo = GameAssetRepository();
        final images = Images();
        await repo.preloadAssets(images);
        await repo.preloadEnvironmentV21CoreAssets(images);

        final parallaxImages = repo.getParallaxImages(images);
        final objectImages = repo.getEnvironmentObjectImages(images);

        Future<void> renderScene({
          required String filename,
          required double camX,
          required TerrainSurfaceProfile profile,
          required ConstructionEnvironmentType envType,
          PositionComponent? vehicle,
        }) async {
          const w = 1280;
          const h = 720;
          final rec = ui.PictureRecorder();
          final canvas = Canvas(rec);

          // 1. Parallax Backdrop
          final backdrop = ConstructionBackdrop(
            parallaxImages: parallaxImages,
          );
          backdrop.onGameResize(Vector2(w.toDouble(), h.toDouble()));
          backdrop.updateCameraSpan(camX, w.toDouble());

          canvas.save();
          canvas.translate(w * 0.5 - camX, h * 0.55);
          backdrop.renderTree(canvas);

          // 2. Deformable Terrain with V2.1 texture
          const cfg = TerrainConfig();
          final store = TerrainDeformationStore(
            sampleSpacing: cfg.sampleSpacing,
            maxDigDepth: cfg.maxDigDepth,
          );
          final terrain = TerrainComponent(
            config: cfg,
            deformationStore: store,
            surfaceProfileProvider: () => profile,
            terrainTextureResolver: (p) =>
                repo.getEnvironmentGroundImage(images, p),
          );
          terrain.updateTerrainForViewport(
            cameraCenterX: camX,
            viewportWidth: w.toDouble(),
            excavatorX: camX,
            force: true,
          );
          for (final idx in terrain.sortedSegmentIndices) {
            terrain.segments[idx]!.render(canvas);
          }

          // 3. Construction Objects & Vegetation
          final envCfg = ConstructionEnvironmentConfig.forType(envType);
          final layout = EnvironmentDecorationLayout(envCfg);
          final props = layout.decorationsForView(
            camX - 700,
            camX + 700,
            layer: DecorationLayer.siteProps,
          );
          for (final d in props) {
            if (d.kind == EnvironmentDecorationKind.vegetationTree) {
              final img = objectImages[
                  'assets/images/environment/vegetation/vegetation_tree_01.png'];
              if (img != null) {
                final spec = EnvironmentV21Catalog.worldObjects[
                    'assets/images/environment/vegetation/vegetation_tree_01.png']!;
                final dst = spec.destinationRectAt(
                  centerX: d.worldX,
                  groundY: GameConstants.groundSurfaceY,
                );
                canvas.drawImageRect(
                  img,
                  Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
                  dst,
                  Paint()..filterQuality = FilterQuality.medium,
                );
              }
            } else if (d.kind == EnvironmentDecorationKind.brickStack ||
                d.kind == EnvironmentDecorationKind.soilPile ||
                d.kind == EnvironmentDecorationKind.rubblePile) {
              final key = d.kind == EnvironmentDecorationKind.brickStack
                  ? 'assets/images/environment/piles/brick_pile_01.png'
                  : 'assets/images/environment/rocks/rock_cluster_01.png';
              final img = objectImages[key];
              final spec = EnvironmentV21Catalog.worldObjects[key];
              if (img != null && spec != null) {
                final dst = spec.destinationRectAt(
                  centerX: d.worldX,
                  groundY: GameConstants.groundSurfaceY,
                );
                canvas.drawImageRect(
                  img,
                  Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble()),
                  dst,
                  Paint()..filterQuality = FilterQuality.medium,
                );
              }
            }
          }

          // 4. Vehicle if provided
          if (vehicle != null) {
            vehicle.position = Vector2(camX, GameConstants.groundSurfaceY);
            vehicle.renderTree(canvas);
          }

          canvas.restore();
          final pic = rec.endRecording();
          final img = await pic.toImage(w, h);
          await _saveImagePng(img, '$outDir/$filename');
          img.dispose();
          pic.dispose();
          for (final seg in terrain.segments.values) {
            seg.dispose();
          }
        }

        // 1. Static complete environment
        await renderScene(
          filename: '01_static_complete_environment.png',
          camX: 0.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
        );
        // 2. Camera moving left
        await renderScene(
          filename: '02_camera_moving_left.png',
          camX: -1250.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
        );
        // 3. Camera moving right
        await renderScene(
          filename: '03_camera_moving_right.png',
          camX: 1650.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
        );
        // 4. Horizontal wrap (far world X)
        await renderScene(
          filename: '04_horizontal_wrap.png',
          camX: 9800.0,
          profile: TerrainSurfaceProfile.roadsideAsphalt,
          envType: ConstructionEnvironmentType.roadside,
        );
        // 5. Terrain and soil connection
        await renderScene(
          filename: '05_terrain_and_soil_connection.png',
          camX: 800.0,
          profile: TerrainSurfaceProfile.clearanceMixed,
          envType: ConstructionEnvironmentType.clearanceSite,
        );
        // 6. Construction objects and vegetation
        await renderScene(
          filename: '06_construction_objects_and_vegetation.png',
          camX: 400.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
        );

        // 7. Excavator driving through the environment
        final excSprites = repo.getComponentSprites(images);
        final excavator = ExcavatorComponent(componentSprites: excSprites);
        await excavator.onLoad();
        await renderScene(
          filename: '07_excavator_driving_environment.png',
          camX: 600.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
          vehicle: excavator,
        );

        // 8. Existing vehicle (Dump Truck) visually unaffected
        final dumpSprites = <String, Sprite>{};
        for (final id in GameAssetRepository.dumpTruckAssetIds) {
          final img = repo.getImage(images, id);
          if (img != null) {
            dumpSprites[id] = Sprite(img);
          }
        }
        final dumpTruck = DumpTruckComponent(componentSprites: dumpSprites);
        await dumpTruck.onLoad();
        await renderScene(
          filename: '08_other_vehicles_unaffected.png',
          camX: 1200.0,
          profile: TerrainSurfaceProfile.roadsideAsphalt,
          envType: ConstructionEnvironmentType.roadside,
          vehicle: dumpTruck,
        );

        images.clearCache();
      });
    });
  });
}
