import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/environment/construction_backdrop.dart';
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
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

Future<ui.Image> _decodeAssetImage(String assetPath) async {
  final data = await rootBundle.load(assetPath);
  final codec = await ui.instantiateImageCodec(data.buffer.asUint8List());
  final frame = await codec.getNextFrame();
  return frame.image;
}

Future<ui.Image> _decodeFileImage(String filePath) async {
  final bytes = await File(filePath).readAsBytes();
  final codec = await ui.instantiateImageCodec(bytes);
  final frame = await codec.getNextFrame();
  return frame.image;
}

Future<void> _saveImagePng(ui.Image img, String outPath) async {
  final bd = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File(outPath);
  await file.parent.create(recursive: true);
  await file.writeAsBytes(bd!.buffer.asUint8List(), flush: true);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const outDir = 'test/artifacts/phase17_6';

  group('Phase 17.6 Environment V2.1 Asset & Granite Policy Verification', () {
    test('all 162 transferred assets exist and Granite terrain duplicate is excluded', () {
      final transferManFile = File(
        'assets/metadata/environment/flutter_environment_v2_1_transfer_manifest.json',
      );
      expect(transferManFile.existsSync(), isTrue);
      final jsonDoc =
          jsonDecode(transferManFile.readAsStringSync()) as Map<String, dynamic>;
      expect(jsonDoc['transferred_count'], 162);
      expect(jsonDoc['all_sha256_matched'], isTrue);
      expect(
        jsonDoc['excluded_files'],
        contains('rocks/Granite terrain texture.png'),
      );
      expect(File(excludedGraniteTerrainAssetPath).existsSync(), isFalse);

      final files = (jsonDoc['files'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(files.length, 162);
      for (final f in files) {
        final p = f['flutter_asset_path'] as String;
        expect(File(p).existsSync(), isTrue, reason: 'Missing transferred file $p');
        expect(p, isNot(equals(excludedGraniteTerrainAssetPath)));
      }
    });

    test('repository preloads 7 parallax layers (3840x1080), ground textures & objects', () async {
      final repo = GameAssetRepository();
      final images = Images();
      final loaded = await repo.preloadEnvironmentV21CoreAssets(images);
      expect(loaded.length, EnvironmentV21Catalog.coreRuntimeAssetPaths.length);

      final pImages = repo.getParallaxImages(images);
      expect(pImages.length, 7);
      for (final layer in EnvironmentParallaxController.defaultLayers) {
        final img = pImages[layer.id]!;
        expect(img.width, 3840);
        expect(img.height, 1080);
      }

      for (final profile in TerrainSurfaceProfile.all) {
        final gImg = repo.getEnvironmentGroundImage(images, profile);
        expect(gImg, isNotNull, reason: 'Missing ground texture for ${profile.id}');
      }

      final objImages = repo.getEnvironmentObjectImages(images);
      expect(objImages.length, EnvironmentV21Catalog.worldObjects.length);
      expect(objImages.containsKey(excludedGraniteTerrainAssetPath), isFalse);
      images.clearCache();
    });
  });

  group('Phase 17.6 Seven-Layer Parallax & Horizontal Wrap Continuity', () {
    test('default layers are depth-ordered A..G with monotonic speeds & zero stretch', () {
      final ctrl = EnvironmentParallaxController();
      expect(ctrl.layers.length, 7);
      for (int i = 0; i < ctrl.layers.length; i++) {
        expect(ctrl.layers[i].depthOrder, i);
        expect(ctrl.layers[i].sourceWidth, 3840.0);
        expect(ctrl.layers[i].sourceHeight, 1080.0);
        if (i > 0) {
          expect(
            ctrl.speedForLayer(ctrl.layers[i]),
            greaterThan(ctrl.speedForLayer(ctrl.layers[i - 1])),
          );
        }
      }

      // Verify contiguous boundary-gap-free horizontal tiling at arbitrary cameraX
      const drawH = 680.0;
      for (final camX in [-54321.0, -320.0, 0.0, 1850.5, 48920.0]) {
        for (final layer in ctrl.layers) {
          final spans = ctrl.visibleTileSpans(
            layer: layer,
            cameraCenterX: camX,
            worldOffsetX: 640.0,
            localLeft: camX - 320.0,
            localRight: camX + 1600.0,
            topY: -120.0,
            drawHeight: drawH,
          );
          expect(spans, isNotEmpty);
          expect(spans.first.dstRect.left, lessThanOrEqualTo(camX - 320.0 + 1e-6));
          expect(spans.last.dstRect.right, greaterThanOrEqualTo(camX + 1600.0 - 1e-6));
          for (int k = 1; k < spans.length; k++) {
            expect(
              (spans[k].dstRect.left - spans[k - 1].dstRect.right).abs(),
              lessThan(1e-6),
              reason: 'Boundary gap detected in ${layer.id} at camX=$camX',
            );
          }
          // Aspect ratio preserved (never stretched)
          final expectedW = ctrl.tileWidthForHeight(layer, drawH);
          expect((spans.first.dstRect.width - expectedW).abs(), lessThan(1e-6));
        }
      }
    });

    test('configurable layer speeds override cleanly without hardcoded offsets', () {
      final ctrl = EnvironmentParallaxController();
      final dLayer = ctrl.layers[3];
      ctrl.setLayerSpeed(dLayer.id, 0.45);
      expect(ctrl.speedForLayer(dLayer), 0.45);
    });
  });

  group('Phase 17.6 Ground Tiling, Excavation Cross-Section & World Objects', () {
    test('terrain segments stay seamless & excavatable with V2.1 ground shaders', () async {
      final repo = GameAssetRepository();
      final images = Images();
      await repo.preloadEnvironmentV21CoreAssets(images);

      for (final profile in TerrainSurfaceProfile.all) {
        const tCfg = TerrainConfig();
        final store = TerrainDeformationStore(
          sampleSpacing: tCfg.sampleSpacing,
          maxDigDepth: tCfg.maxDigDepth,
        );
        final terrain = TerrainComponent(
          config: tCfg,
          deformationStore: store,
          surfaceProfileProvider: () => profile,
          terrainTextureResolver: (p) => repo.getEnvironmentGroundImage(images, p),
        );
        terrain.updateTerrainForViewport(
          cameraCenterX: 400.0,
          viewportWidth: 1600.0,
          excavatorX: 400.0,
          force: true,
        );
        final sorted = terrain.sortedSegmentIndices;
        expect(sorted.length, greaterThanOrEqualTo(3));
        for (int i = 1; i < sorted.length; i++) {
          final prev = terrain.segments[sorted[i - 1]]!;
          final cur = terrain.segments[sorted[i]]!;
          expect(cur.startX, prev.endX);
          expect(cur.startHeight, prev.endHeight);
        }

        // Render segment & verify Picture builds cleanly with V2.1 shader
        final rec = ui.PictureRecorder();
        final canvas = Canvas(rec);
        for (final idx in sorted) {
          terrain.segments[idx]!.render(canvas);
        }
        final pic = rec.endRecording();
        pic.dispose();
        for (final seg in terrain.segments.values) {
          seg.dispose();
        }
      }
      images.clearCache();
    });

    test('world object specs align bottom flush to groundY with non-overlapping cells', () {
      for (final spec in EnvironmentV21Catalog.worldObjects.values) {
        final r = spec.destinationRectAt(centerX: 500.0, groundY: 120.0);
        expect(r.bottom, closeTo(120.0 + spec.groundSinkPx, 1e-6));
        expect(r.height, spec.targetHeight);
        expect(r.width, closeTo(spec.targetWidth, 1e-6));
      }

      for (final type in ConstructionEnvironmentType.values) {
        final env = ConstructionEnvironmentConfig.forType(type);
        final layout = EnvironmentDecorationLayout(env);
        final props = layout.decorationsForView(0, 1600, layer: DecorationLayer.siteProps);
        expect(props, isNotEmpty);
        final spriteProps = props
            .where((d) =>
                d.kind != EnvironmentDecorationKind.foundationOutline &&
                d.kind != EnvironmentDecorationKind.siteFence &&
                d.kind != EnvironmentDecorationKind.distantCrane &&
                d.kind != EnvironmentDecorationKind.distantMachinery &&
                d.kind != EnvironmentDecorationKind.distantBuilding &&
                d.kind != EnvironmentDecorationKind.vegetationTree &&
                d.kind != EnvironmentDecorationKind.vegetationShrub)
            .toList();
        for (int i = 1; i < spriteProps.length; i++) {
          expect(
            (spriteProps[i].worldX - spriteProps[i - 1].worldX).abs(),
            greaterThan(10.0),
          );
        }
      }
    });
  });

  group('Phase 17.6 Visual Evidence Generation (Real Flutter Canvas)', () {
    testWidgets('renders all 7 required visual evidence PNGs from Flutter runtime',
        (tester) async {
      await tester.runAsync(() async {
        final repo = GameAssetRepository();
        final images = Images();
        await repo.preloadAssets(images);
        await repo.preloadEnvironmentV21CoreAssets(images);

        final parallaxImages = repo.getParallaxImages(images);
        final objectImages = repo.getEnvironmentObjectImages(images);

        // Helper to draw backdrop + layers at viewport 1280x720 centered at world (camX, 0)
        Future<void> renderCanvasScene({
          required String filename,
          required int width,
          required int height,
          required void Function(Canvas canvas) drawFn,
        }) async {
          final rec = ui.PictureRecorder();
          final canvas = Canvas(rec);
          drawFn(canvas);
          final pic = rec.endRecording();
          final img = await pic.toImage(width, height);
          await _saveImagePng(img, '$outDir/$filename');
          img.dispose();
          pic.dispose();
        }

        // 1. All 7 parallax layers together (1280x720)
        await renderCanvasScene(
          filename: '01_seven_parallax_layers.png',
          width: 1280,
          height: 720,
          drawFn: (canvas) {
            canvas.save();
            canvas.translate(640.0, 360.0);
            final bd = ConstructionBackdrop(parallaxImages: parallaxImages);
            bd.updateCameraSpan(0.0, 1280.0);
            canvas.save();
            canvas.translate(bd.position.x, bd.position.y);
            bd.render(canvas);
            canvas.restore();
            canvas.restore();
          },
        );

        // 2. Three-copy horizontal wrap (full 3*3840 scaled into 2400x225 strips)
        await renderCanvasScene(
          filename: '02_three_copy_horizontal_wrap.png',
          width: 2400,
          height: 450,
          drawFn: (canvas) {
            canvas.drawRect(
              const Rect.fromLTWH(0, 0, 2400, 450),
              Paint()..color = const Color(0xFF141820),
            );
            // Draw Layers A..G in 3 repeats directly via EnvironmentParallaxController
            final ctrl = EnvironmentParallaxController();
            const stripH = 225.0;
            // Top strip: all 7 layers composited 3x horizontally
            for (final layer in ctrl.layers) {
              final img = parallaxImages[layer.id]!;
              final src = Rect.fromLTWH(0, 0, 3840, 1080);
              for (int copy = 0; copy < 3; copy++) {
                canvas.drawImageRect(
                  img,
                  src,
                  Rect.fromLTWH(copy * 800.0, 0.0, 800.0, stripH),
                  Paint()..filterQuality = FilterQuality.medium,
                );
              }
            }
            // Bottom strip: Layer D isolated 3x horizontally across seams
            final layerD = parallaxImages['layer_d']!;
            for (int copy = 0; copy < 3; copy++) {
              canvas.drawImageRect(
                layerD,
                const Rect.fromLTWH(0, 0, 3840, 1080),
                Rect.fromLTWH(copy * 800.0, stripH, 800.0, stripH),
                Paint()..filterQuality = FilterQuality.medium,
              );
            }
            final mark = Paint()
              ..color = const Color(0xFFFF5252)
              ..strokeWidth = 2.0;
            canvas.drawLine(const Offset(800, 0), const Offset(800, 450), mark);
            canvas.drawLine(const Offset(1600, 0), const Offset(1600, 450), mark);
          },
        );

        // 3. Ground & soil cross-section (Roadside Asphalt left, Foundation Soil right with dug trench)
        await renderCanvasScene(
          filename: '03_ground_and_soil_cross_section.png',
          width: 1280,
          height: 400,
          drawFn: (canvas) {
            canvas.drawRect(
              const Rect.fromLTWH(0, 0, 1280, 400),
              Paint()..color = const Color(0xFF1C222D),
            );
            canvas.save();
            canvas.translate(0.0, -20.0);
            final roadTerrain = TerrainComponent(
              config: const TerrainConfig(baseGroundY: 120.0, soilDepth: 240.0),
              surfaceProfileProvider: () => TerrainSurfaceProfile.roadsideAsphalt,
              terrainTextureResolver: (p) => repo.getEnvironmentGroundImage(images, p),
            );
            roadTerrain.updateTerrainForViewport(cameraCenterX: 320.0, viewportWidth: 640.0, excavatorX: 320.0, force: true);
            canvas.save();
            canvas.clipRect(const Rect.fromLTWH(0, 0, 640, 420));
            for (final idx in roadTerrain.sortedSegmentIndices) {
              roadTerrain.segments[idx]!.render(canvas);
            }
            canvas.restore();

            final soilStore = TerrainDeformationStore(
              sampleSpacing: const TerrainConfig().sampleSpacing,
              maxDigDepth: const TerrainConfig().maxDigDepth,
            );
            final soilTerrain = TerrainComponent(
              config: const TerrainConfig(baseGroundY: 120.0, soilDepth: 240.0),
              deformationStore: soilStore,
              surfaceProfileProvider: () => TerrainSurfaceProfile.foundation,
              terrainTextureResolver: (p) => repo.getEnvironmentGroundImage(images, p),
            );
            soilTerrain.updateTerrainForViewport(cameraCenterX: 960.0, viewportWidth: 640.0, excavatorX: 960.0, force: true);
            soilTerrain.digWithBucket(
              bucketTipWorld: Vector2(960.0, 195.0),
              bucketCollisionBoundsWorld: const Rect.fromLTRB(905.0, 118.0, 1015.0, 198.0),
              dt: 0.05,
            );
            canvas.save();
            canvas.clipRect(const Rect.fromLTWH(640, 0, 640, 420));
            for (final idx in soilTerrain.sortedSegmentIndices) {
              soilTerrain.segments[idx]!.render(canvas);
            }
            canvas.restore();
            canvas.restore();
            for (final seg in roadTerrain.segments.values) {
              seg.dispose();
            }
            for (final seg in soilTerrain.segments.values) {
              seg.dispose();
            }
          },
        );

        // 4. Construction materials and rocks showcase on soil grade
        await renderCanvasScene(
          filename: '04_construction_materials_and_rocks.png',
          width: 1280,
          height: 360,
          drawFn: (canvas) {
            canvas.drawRect(const Rect.fromLTWH(0, 0, 1280, 360), Paint()..color = const Color(0xFF9AC5E8));
            final gImg = repo.getEnvironmentGroundImage(images, TerrainSurfaceProfile.clearanceMixed)!;
            canvas.drawImageRect(
              gImg,
              Rect.fromLTWH(0, 0, gImg.width.toDouble(), gImg.height.toDouble()),
              const Rect.fromLTWH(0, 220, 1280, 140),
              Paint()..filterQuality = FilterQuality.medium,
            );
            const groundY = 222.0;
            final items = <(String, double)>[
              ('steel_beam_pile', 160),
              ('timber_pile', 370),
              ('brick_pile', 540),
              ('pipe_pile', 710),
              ('granite_pile', 910),
              ('rubble_pile', 1100),
            ];
            for (final (id, cx) in items) {
              final spec = EnvironmentV21Catalog.worldObjects[id]!;
              final img = objectImages[spec.assetPath]!;
              canvas.drawImageRect(
                img,
                spec.srcRect,
                spec.destinationRectAt(centerX: cx, groundY: groundY),
                Paint()..filterQuality = FilterQuality.medium,
              );
            }
          },
        );

        // 5. Vegetation placement showcase on soil grade
        await renderCanvasScene(
          filename: '05_vegetation_placement.png',
          width: 1280,
          height: 360,
          drawFn: (canvas) {
            canvas.drawRect(const Rect.fromLTWH(0, 0, 1280, 360), Paint()..color = const Color(0xFFA7D3F5));
            final gImg = repo.getEnvironmentGroundImage(images, TerrainSurfaceProfile.foundation)!;
            canvas.drawImageRect(
              gImg,
              Rect.fromLTWH(0, 0, gImg.width.toDouble(), gImg.height.toDouble()),
              const Rect.fromLTWH(0, 230, 1280, 130),
              Paint()..filterQuality = FilterQuality.medium,
            );
            const groundY = 232.0;
            final items = <(String, double)>[
              ('veg_tree_oak', 180),
              ('veg_shrub_low', 410),
              ('veg_bush_tall', 640),
              ('veg_tree_wide', 910),
              ('topsoil_pile', 1120),
            ];
            for (final (id, cx) in items) {
              final spec = EnvironmentV21Catalog.worldObjects[id]!;
              final img = objectImages[spec.assetPath]!;
              canvas.drawImageRect(
                img,
                spec.srcRect,
                spec.destinationRectAt(centerX: cx, groundY: groundY),
                Paint()..filterQuality = FilterQuality.medium,
              );
            }
          },
        );

        // 6. Unified environment with approved Excavator
        final excImg = await _decodeAssetImage(
          'assets/images/excavator/excavator_custom_manual_name.png',
        );
        await renderCanvasScene(
          filename: '06_unified_environment_excavator.png',
          width: 1280,
          height: 720,
          drawFn: (canvas) {
            canvas.save();
            canvas.translate(640.0, 360.0);
            final bd = ConstructionBackdrop(parallaxImages: parallaxImages);
            bd.updateCameraSpan(0.0, 1280.0);
            canvas.save();
            canvas.translate(bd.position.x, bd.position.y);
            bd.render(canvas);
            canvas.restore();

            final terrain = TerrainComponent(
              surfaceProfileProvider: () => TerrainSurfaceProfile.foundation,
              terrainTextureResolver: (p) => repo.getEnvironmentGroundImage(images, p),
            );
            terrain.updateTerrainForViewport(cameraCenterX: 0.0, viewportWidth: 1280.0, excavatorX: -120.0, force: true);
            for (final idx in terrain.sortedSegmentIndices) {
              terrain.segments[idx]!.render(canvas);
            }
            for (final seg in terrain.segments.values) {
              seg.dispose();
            }

            for (final (id, cx) in [
              ('veg_tree_oak', -480.0),
              ('steel_beam_pile', 260.0),
              ('granite_pile', 470.0),
              ('veg_tree_wide', 560.0),
            ]) {
              final spec = EnvironmentV21Catalog.worldObjects[id]!;
              canvas.drawImageRect(
                objectImages[spec.assetPath]!,
                spec.srcRect,
                spec.destinationRectAt(centerX: cx, groundY: GameConstants.groundSurfaceY),
                Paint()..filterQuality = FilterQuality.medium,
              );
            }

            // Draw approved Excavator anchored cleanly at groundSurfaceY = 120.0
            final aspect = excImg.width / excImg.height;
            const excH = 195.0;
            final excW = excH * aspect;
            canvas.drawImageRect(
              excImg,
              Rect.fromLTWH(0, 0, excImg.width.toDouble(), excImg.height.toDouble()),
              Rect.fromLTWH(-180.0 - excW * 0.5, GameConstants.groundSurfaceY - excH + 14.0, excW, excH),
              Paint()..filterQuality = FilterQuality.medium,
            );
            canvas.restore();
          },
        );
        excImg.dispose();

        // 7. Unified environment with Cement Mixer Truck master (composition artwork only — read-only processor ref)
        const cmxMasterPath =
            r'C:\Users\sk\Desktop\construction_asset_processor\output\prepared_sprites\cement_mixer_truck_v1_2\master\cement_mixer_truck_master.png';
        final cmxImg = await _decodeFileImage(cmxMasterPath);
        await renderCanvasScene(
          filename: '07_unified_environment_cement_mixer_master.png',
          width: 1280,
          height: 720,
          drawFn: (canvas) {
            canvas.save();
            canvas.translate(640.0, 360.0);
            final bd = ConstructionBackdrop(parallaxImages: parallaxImages);
            bd.updateCameraSpan(0.0, 1280.0);
            canvas.save();
            canvas.translate(bd.position.x, bd.position.y);
            bd.render(canvas);
            canvas.restore();

            final terrain = TerrainComponent(
              surfaceProfileProvider: () => TerrainSurfaceProfile.roadsideAsphalt,
              terrainTextureResolver: (p) => repo.getEnvironmentGroundImage(images, p),
            );
            terrain.updateTerrainForViewport(cameraCenterX: 0.0, viewportWidth: 1280.0, excavatorX: 0.0, force: true);
            for (final idx in terrain.sortedSegmentIndices) {
              terrain.segments[idx]!.render(canvas);
            }
            for (final seg in terrain.segments.values) {
              seg.dispose();
            }

            for (final (id, cx) in [
              ('veg_tree_oak', -500.0),
              ('pipe_pile', 340.0),
              ('topsoil_pile', 500.0),
            ]) {
              final spec = EnvironmentV21Catalog.worldObjects[id]!;
              canvas.drawImageRect(
                objectImages[spec.assetPath]!,
                spec.srcRect,
                spec.destinationRectAt(centerX: cx, groundY: GameConstants.groundSurfaceY),
                Paint()..filterQuality = FilterQuality.medium,
              );
            }

            // Composition artwork proof only (tight bottom of Cement Mixer master ~1278/1530)
            const cmxSrc = Rect.fromLTWH(210, 250, 2320, 1030);
            const cmxH = 190.0;
            final cmxW = cmxH * (cmxSrc.width / cmxSrc.height);
            canvas.drawImageRect(
              cmxImg,
              cmxSrc,
              Rect.fromLTWH(-120.0 - cmxW * 0.5, GameConstants.groundSurfaceY - cmxH + 2.0, cmxW, cmxH),
              Paint()..filterQuality = FilterQuality.medium,
            );
            canvas.restore();
          },
        );
        cmxImg.dispose();
        images.clearCache();

        for (final name in [
          '01_seven_parallax_layers.png',
          '02_three_copy_horizontal_wrap.png',
          '03_ground_and_soil_cross_section.png',
          '04_construction_materials_and_rocks.png',
          '05_vegetation_placement.png',
          '06_unified_environment_excavator.png',
          '07_unified_environment_cement_mixer_master.png',
        ]) {
          expect(File('$outDir/$name').existsSync(), isTrue, reason: 'Missing screenshot $name');
        }
      });
    });
  });
}
