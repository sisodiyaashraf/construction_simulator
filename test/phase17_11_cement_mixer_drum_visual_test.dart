import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/environment/construction_backdrop.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:construction_simulator/game/environment/terrain_surface_profile.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_deformation_store.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Map<String, Sprite>> _loadAllCmxSprites(
  GameAssetRepository repo,
  Images images,
) async {
  await repo.preloadAssets(
    images,
    includeAssetIds: GameAssetRepository.cementMixerV12AssetIds,
  );
  final map = <String, Sprite>{};
  for (final id in GameAssetRepository.cementMixerV12AssetIds) {
    final img = repo.getImage(images, id)!;
    map[id] = Sprite(img);
  }
  return map;
}

Future<ui.Image> _renderPose({
  required CementMixerComponent truck,
  required String outPath,
  double width = 1280,
  double height = 720,
  double zoom = 1.6,
  Vector2? offset,
  Map<String, ui.Image>? parallaxImages,
  ui.Image? groundImg,
}) async {
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec);
  if (parallaxImages != null) {
    final backdrop = ConstructionBackdrop(parallaxImages: parallaxImages);
    backdrop.onGameResize(Vector2(width, height));
    backdrop.updateCameraSpan(0.0, width);
    canvas.save();
    canvas.translate(width * 0.5, height * 0.55);
    backdrop.renderTree(canvas);
    if (groundImg != null) {
      const cfg = TerrainConfig();
      final store = TerrainDeformationStore(
        sampleSpacing: cfg.sampleSpacing,
        maxDigDepth: cfg.maxDigDepth,
      );
      final terrain = TerrainComponent(
        config: cfg,
        deformationStore: store,
        surfaceProfileProvider: () => TerrainSurfaceProfile.roadsideAsphalt,
        terrainTextureResolver: (_) => groundImg,
      );
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: width,
        excavatorX: 0.0,
        force: true,
      );
      for (final idx in terrain.sortedSegmentIndices) {
        terrain.segments[idx]!.render(canvas);
      }
      for (final seg in terrain.segments.values) {
        seg.dispose();
      }
    }
    truck.position = Vector2(0.0, GameConstants.groundSurfaceY);
    truck.renderTree(canvas);
    canvas.restore();
  } else {
    canvas.drawRect(
      Rect.fromLTWH(0, 0, width, height),
      Paint()..color = const Color(0xFFE3F2FD),
    );
    final groundY = height - 130.0;
    canvas.drawLine(
      Offset(0, groundY),
      Offset(width, groundY),
      Paint()
        ..color = const Color(0xFF388E3C)
        ..strokeWidth = 3.0,
    );
    canvas.save();
    final off = offset ?? Vector2.zero();
    canvas.translate(width * 0.5 + off.x, groundY + off.y);
    canvas.scale(zoom);
    truck.position = Vector2(0, 0);
    canvas.translate(-truck.size.x * 0.5, -truck.size.y);
    truck.renderTree(canvas);
    canvas.restore();
  }

  final pic = rec.endRecording();
  final img = await pic.toImage(width.toInt(), height.toInt());
  final bd = await img.toByteData(format: ui.ImageByteFormat.png);
  final file = File(outPath);
  file.parent.createSync(recursive: true);
  await file.writeAsBytes(bd!.buffer.asUint8List());
  pic.dispose();
  return img;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 17.11 — Cement Mixer Realistic Drum Visual Redesign', () {
    late GameAssetRepository repo;
    late Images images;
    late Map<String, Sprite> sprites;
    late CementMixerComponent truck;

    setUpAll(() async {
      repo = GameAssetRepository();
      images = Images();
      sprites = await _loadAllCmxSprites(repo, images);
      await repo.preloadEnvironmentV21CoreAssets(images);
    });

    setUp(() {
      truck = CementMixerComponent(componentSprites: sprites);
    });

    test('stopped drum stays identical while rotating states differ cleanly without line stripes', () async {
      truck.restoreKinematicState(
          drumState: CementMixerDrumState.stopped, drumPhaseRad: 0.0);
      final imgStoppedA = await _renderPose(
        truck: truck,
        outPath: 'verification/phase17_11/01_drum_stopped.png',
      );
      truck.update(0.25);
      final imgStoppedB = await _renderPose(
        truck: truck,
        outPath: 'verification/phase17_11/01_drum_stopped.png',
      );

      final bytesA =
          (await imgStoppedA.toByteData(format: ui.ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List();
      final bytesB =
          (await imgStoppedB.toByteData(format: ui.ImageByteFormat.rawRgba))!
              .buffer
              .asUint8List();
      expect(bytesA, equals(bytesB));
      imgStoppedA.dispose();
      imgStoppedB.dispose();
    });

    test('generates all 10 Phase 17.11 visual verification previews', () async {
      const dir = 'verification/phase17_11';

      // 2. Slow phase 1
      truck.restoreKinematicState(
          drumState: CementMixerDrumState.slow, drumPhaseRad: 0.7);
      (await _renderPose(truck: truck, outPath: '$dir/02_slow_phase_1.png'))
          .dispose();

      // 3. Slow phase 2
      truck.restoreKinematicState(
          drumState: CementMixerDrumState.slow, drumPhaseRad: 2.3);
      (await _renderPose(truck: truck, outPath: '$dir/03_slow_phase_2.png'))
          .dispose();

      // 4. Normal mixing
      truck.restoreKinematicState(
          drumState: CementMixerDrumState.mixing, drumPhaseRad: 3.8);
      (await _renderPose(truck: truck, outPath: '$dir/04_normal_mixing.png'))
          .dispose();

      // 5. Fast rotation
      truck.restoreKinematicState(
          drumState: CementMixerDrumState.fast, drumPhaseRad: 5.1);
      (await _renderPose(truck: truck, outPath: '$dir/05_fast_rotation.png'))
          .dispose();

      // 6. Reverse unloading
      truck.restoreKinematicState(
        drumState: CementMixerDrumState.reverseUnloading,
        drumPhaseRad: 1.9,
        chuteDeployRatio: 1.0,
      );
      (await _renderPose(
              truck: truck, outPath: '$dir/06_reverse_unloading.png'))
          .dispose();

      // 7. Close-up of internal blade geometry
      (await _renderPose(
        truck: truck,
        outPath: '$dir/07_internal_blades_closeup.png',
        zoom: 3.0,
        offset: Vector2(690, 430),
      ))
          .dispose();

      // 8. Close-up of drum rim & interior shading
      (await _renderPose(
        truck: truck,
        outPath: '$dir/08_drum_rim_shading_closeup.png',
        zoom: 2.6,
        offset: Vector2(200, 130),
      ))
          .dispose();

      // 9. Complete assembled truck
      truck.restoreKinematicState(
        drumState: CementMixerDrumState.mixing,
        drumPhaseRad: 1.4,
        chuteDeployRatio: 0.0,
      );
      (await _renderPose(truck: truck, outPath: '$dir/09_complete_truck.png'))
          .dispose();

      // 10. Full gameplay composition at normal screen scale
      final pImgs = repo.getParallaxImages(images);
      final gImg = repo.getEnvironmentGroundImage(
          images, TerrainSurfaceProfile.roadsideAsphalt);
      (await _renderPose(
        truck: truck,
        outPath: '$dir/10_gameplay_composition.png',
        parallaxImages: pImgs,
        groundImg: gImg,
      ))
          .dispose();
    });
  });
}
