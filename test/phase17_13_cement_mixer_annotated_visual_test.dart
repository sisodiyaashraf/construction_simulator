import 'dart:io';
import 'dart:typed_data';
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

Future<Map<String, Sprite>> _loadAllV12Sprites(
  GameAssetRepository repo,
  Images images,
) async {
  await repo.preloadAssets(
    images,
    includeAssetIds: GameAssetRepository.cementMixerV12AssetIds,
  );
  return {
    for (final id in GameAssetRepository.cementMixerV12AssetIds)
      id: Sprite(repo.getImage(images, id)!),
  };
}

Future<Uint8List> _renderPose({
  required CementMixerComponent truck,
  required String outPath,
  double zoom = 2.05,
  Vector2? offset,
  Map<String, ui.Image>? parallaxImages,
  ui.Image? groundImg,
}) async {
  const width = 1280.0;
  const height = 720.0;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, const Rect.fromLTWH(0, 0, width, height));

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
    truck.renderTree(canvas);
    canvas.restore();
  }

  final pic = rec.endRecording();
  final img = await pic.toImage(width.toInt(), height.toInt());
  final bd = await img.toByteData(format: ui.ImageByteFormat.png);
  final bytes = bd!.buffer.asUint8List();
  final file = File(outPath);
  file.parent.createSync(recursive: true);
  await file.writeAsBytes(bytes);
  pic.dispose();
  img.dispose();
  return bytes;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameAssetRepository repo;
  late Images images;
  late Images envImages;
  late Map<String, Sprite> sprites;
  late Map<String, ui.Image> parallaxImages;
  ui.Image? groundImg;

  setUpAll(() async {
    repo = GameAssetRepository();
    images = Images();
    envImages = Images();
    sprites = await _loadAllV12Sprites(repo, images);
    await repo.preloadEnvironmentV21CoreAssets(envImages);
    parallaxImages = repo.getParallaxImages(envImages);
    groundImg = repo.getEnvironmentGroundImage(
      envImages,
      TerrainSurfaceProfile.roadsideAsphalt,
    );
  });

  tearDownAll(() {
    images.clearCache();
    envImages.clearCache();
  });

  test('generates all 10 Phase 17.13 annotated defect correction previews', () async {
    final truck = CementMixerComponent(componentSprites: sprites);
    const dir = 'verification/phase17_13';

    // 1. Full truck with both annotated regions corrected
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 1.2,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/01_full_truck_corrected.png',
    );

    // 2. Rear-left mechanism close-up (Defect A)
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 1.4,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/02_rear_left_mechanism_closeup.png',
      zoom: 3.8,
      offset: Vector2(460, 150),
    );

    // 3. Front-side orange/yellow component close-up (Defect B)
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 2.1,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/03_front_side_drive_closeup.png',
      zoom: 4.0,
      offset: Vector2(-140, 170),
    );

    // 4. Drum stopped
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.stopped,
      drumPhaseRad: 0.0,
      chuteDeployRatio: 0.0,
    );
    final stoppedBytes = await _renderPose(
      truck: truck,
      outPath: '$dir/04_drum_stopped.png',
    );

    // 5. Slow rotation
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.slow,
      drumPhaseRad: 0.9,
      chuteDeployRatio: 0.0,
    );
    final slowBytes = await _renderPose(
      truck: truck,
      outPath: '$dir/05_drum_slow.png',
    );

    // 6. Normal mixing
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 2.2,
      chuteDeployRatio: 0.0,
    );
    final mixingBytes = await _renderPose(
      truck: truck,
      outPath: '$dir/06_drum_mixing.png',
    );

    // 7. Fast rotation
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.fast,
      drumPhaseRad: 3.8,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/07_drum_fast.png',
    );

    // 8. Reverse unloading
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.reverseUnloading,
      drumPhaseRad: 5.0,
      chuteDeployRatio: 1.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/08_reverse_unloading.png',
    );

    // 9. All moving components at a common animation phase
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 2.6,
      chuteDeployRatio: 0.5,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/09_common_animation_phase.png',
    );

    // 10. Full truck at actual gameplay scale
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 1.8,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/10_gameplay_scale.png',
      parallaxImages: parallaxImages,
      groundImg: groundImg,
    );

    expect(stoppedBytes, isNot(equals(slowBytes)));
    expect(slowBytes, isNot(equals(mixingBytes)));
    for (int i = 1; i <= 10; i++) {
      final matches = Directory(dir)
          .listSync()
          .where((e) => e.path.contains('${i.toString().padLeft(2, '0')}_'));
      expect(matches, isNotEmpty);
    }
  });
}
