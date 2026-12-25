import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/environment/construction_backdrop.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_component.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/environment/construction_environment_config.dart';
import 'package:construction_simulator/game/environment/environment_decoration.dart';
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

  const outDir = 'verification/phase17_7_1';

  group('Phase 17.7.1 — Object Density, Spacing & Duplicate Control', () {
    test('density presets enforce max visible counts, spacing & deterministic layout', () {
      final env = ConstructionEnvironmentConfig.forType(
        ConstructionEnvironmentType.foundationSite,
      );
      final sparse = EnvironmentDecorationLayout(
        env,
        densityConfig: EnvironmentDensityConfig.sparse,
      );
      final moderate = EnvironmentDecorationLayout(
        env,
        densityConfig: EnvironmentDensityConfig.moderate,
      );
      final moderate2 = EnvironmentDecorationLayout(
        env,
        densityConfig: EnvironmentDensityConfig.moderate,
      );

      for (int cell = -4; cell <= 8; cell++) {
        final sp = sparse.decorationsInCell(cell);
        final md = moderate.decorationsInCell(cell);
        final md2 = moderate2.decorationsInCell(cell);
        expect(md, equals(md2));

        final spProps = sp
            .where((d) =>
                d.layer == DecorationLayer.siteProps &&
                d.kind != EnvironmentDecorationKind.foundationOutline &&
                d.kind != EnvironmentDecorationKind.siteFence)
            .toList();
        final mdProps = md
            .where((d) =>
                d.layer == DecorationLayer.siteProps &&
                d.kind != EnvironmentDecorationKind.foundationOutline &&
                d.kind != EnvironmentDecorationKind.siteFence)
            .toList();

        expect(spProps.length, lessThanOrEqualTo(EnvironmentDensityConfig.sparse.maxSitePropsPerCell));
        expect(mdProps.length, lessThanOrEqualTo(EnvironmentDensityConfig.moderate.maxSitePropsPerCell));

        // No duplicate adjacent prop kinds in the same cell
        for (int i = 1; i < mdProps.length; i++) {
          expect(mdProps[i].kind, isNot(equals(mdProps[i - 1].kind)));
        }
      }
    });
  });

  group('Phase 17.7.1 — 10 Required Visual Previews', () {
    testWidgets('generates all 10 Phase 17.7.1 visual previews', (tester) async {
      await tester.runAsync(() async {
        final repo = GameAssetRepository();
        final images = Images();
        await repo.preloadAssets(images);
        await repo.preloadEnvironmentV21CoreAssets(images);
        await repo.preloadAssets(
          images,
          includeAssetIds: GameAssetRepository.mobileCraneV614AssetIds,
        );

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

          final backdrop = ConstructionBackdrop(parallaxImages: parallaxImages);
          backdrop.onGameResize(Vector2(w.toDouble(), h.toDouble()));
          backdrop.updateCameraSpan(camX, w.toDouble());

          canvas.save();
          canvas.translate(w * 0.5 - camX, h * 0.55);
          backdrop.renderTree(canvas);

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

          final envCfg = ConstructionEnvironmentConfig.forType(envType);
          final layout = EnvironmentDecorationLayout(envCfg);
          final props = layout.decorationsForView(
            camX - 700,
            camX + 700,
            layer: DecorationLayer.siteProps,
          );
          for (final d in props) {
            String? key;
            if (d.kind == EnvironmentDecorationKind.vegetationTree) {
              key = 'assets/images/environment/vegetation/vegetation_tree_01.png';
            } else if (d.kind == EnvironmentDecorationKind.brickStack) {
              key = 'assets/images/environment/piles/brick_pile_01.png';
            } else if (d.kind == EnvironmentDecorationKind.soilPile ||
                d.kind == EnvironmentDecorationKind.rubblePile) {
              key = 'assets/images/environment/rocks/rock_cluster_01.png';
            }
            if (key != null) {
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

        await renderScene(
          filename: '01_sparse_clouds.png',
          camX: 0.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
        );
        await renderScene(
          filename: '02_controlled_crane_skyline.png',
          camX: 600.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
        );
        await renderScene(
          filename: '03_buildings_no_repetition.png',
          camX: 1900.0,
          profile: TerrainSurfaceProfile.roadsideAsphalt,
          envType: ConstructionEnvironmentType.roadside,
        );
        await renderScene(
          filename: '04_balanced_ground_materials.png',
          camX: 400.0,
          profile: TerrainSurfaceProfile.clearanceMixed,
          envType: ConstructionEnvironmentType.clearanceSite,
        );
        await renderScene(
          filename: '05_vegetation_natural_spacing.png',
          camX: 800.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
        );

        final excSprites = repo.getComponentSprites(images);
        final excavator = ExcavatorComponent(componentSprites: excSprites);
        await excavator.onLoad();
        await renderScene(
          filename: '06_excavator_revised_env.png',
          camX: 600.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
          vehicle: excavator,
        );

        final dumpSprites = <String, Sprite>{};
        for (final id in GameAssetRepository.dumpTruckAssetIds) {
          final img = repo.getImage(images, id);
          if (img != null) dumpSprites[id] = Sprite(img);
        }
        final dumpTruck = DumpTruckComponent(componentSprites: dumpSprites);
        await dumpTruck.onLoad();
        await renderScene(
          filename: '07_dumptruck_heavyhaul_revised_env.png',
          camX: 1200.0,
          profile: TerrainSurfaceProfile.roadsideAsphalt,
          envType: ConstructionEnvironmentType.roadside,
          vehicle: dumpTruck,
        );

        final craneSprites = <String, Sprite>{};
        for (final id in GameAssetRepository.mobileCraneV614AssetIds) {
          final def = repo.getAsset(id)!;
          final key = def.sourceFilename
              .replaceAll('.png', '')
              .replaceAll('v6_1_4_', 'v6_1_1_');
          final img = repo.getImage(images, id);
          if (img != null) craneSprites[key] = Sprite(img);
        }
        final crane = MobileCraneComponent(componentSprites: craneSprites);
        await renderScene(
          filename: '08_mobile_crane_revised_env.png',
          camX: 900.0,
          profile: TerrainSurfaceProfile.roadsideAsphalt,
          envType: ConstructionEnvironmentType.roadside,
          vehicle: crane,
        );

        await renderScene(
          filename: '09_camera_sweep_no_clusters.png',
          camX: -1400.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
        );
        await renderScene(
          filename: '10_gameplay_composition_vehicle_focus.png',
          camX: 0.0,
          profile: TerrainSurfaceProfile.foundation,
          envType: ConstructionEnvironmentType.foundationSite,
          vehicle: excavator,
        );

        images.clearCache();
      });
    });
  });
}
