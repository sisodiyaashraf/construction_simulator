import 'dart:io';
import 'dart:math' as math;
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

  test('generates all 17 Phase 17.16 silver drum previews and verifies silver metallic colour', () async {
    final truck = CementMixerComponent(componentSprites: sprites);
    const dir = 'verification/phase17_16';

    // 1. Silver drum stopped
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.stopped,
      drumPhaseRad: 0.0,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(truck: truck, outPath: '$dir/01_silver_drum_stopped.png');

    // 2..8. Rotational phases 0, 45, 90, 135, 180, 270, 315 degrees
    final degs = [0, 45, 90, 135, 180, 270, 315];
    final phaseBytes = <Uint8List>[];
    for (int i = 0; i < degs.length; i++) {
      truck.restoreKinematicState(
        drumState: CementMixerDrumState.mixing,
        drumPhaseRad: degs[i] * math.pi / 180.0,
        chuteDeployRatio: 0.0,
      );
      final idxStr = (i + 2).toString().padLeft(2, '0');
      phaseBytes.add(await _renderPose(
        truck: truck,
        outPath: '$dir/${idxStr}_silver_phase_${degs[i]}deg.png',
        zoom: 2.9,
        offset: Vector2(80, 130),
      ));
    }

    // 9. Rear roller without fan/blade
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 0.7,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/09_rear_roller_no_fan.png',
      zoom: 4.2,
      offset: Vector2(520, 175),
    );

    // 10. Front support roller rotating
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 1.5,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/10_front_roller_rotating.png',
      zoom: 4.2,
      offset: Vector2(-110, 170),
    );

    // 11. Rear support roller rotating
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 2.2,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/11_rear_roller_rotating.png',
      zoom: 4.2,
      offset: Vector2(520, 175),
    );

    // 12. Both rollers and complete drum rotating together
    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 1.2,
      chuteDeployRatio: 0.0,
    );
    await _renderPose(
      truck: truck,
      outPath: '$dir/12_both_rollers_and_drum.png',
      zoom: 2.8,
      offset: Vector2(140, 140),
    );

    // 13..16. Slow, Mixing, Fast, Reverse unloading
    truck.restoreKinematicState(drumState: CementMixerDrumState.slow, drumPhaseRad: 0.8, chuteDeployRatio: 0.0);
    await _renderPose(truck: truck, outPath: '$dir/13_truck_slow.png');
    truck.restoreKinematicState(drumState: CementMixerDrumState.mixing, drumPhaseRad: 2.0, chuteDeployRatio: 0.0);
    await _renderPose(truck: truck, outPath: '$dir/14_truck_mixing.png');
    truck.restoreKinematicState(drumState: CementMixerDrumState.fast, drumPhaseRad: 3.7, chuteDeployRatio: 0.0);
    await _renderPose(truck: truck, outPath: '$dir/15_truck_fast.png');
    truck.restoreKinematicState(drumState: CementMixerDrumState.reverseUnloading, drumPhaseRad: 5.0, chuteDeployRatio: 1.0);
    await _renderPose(truck: truck, outPath: '$dir/16_truck_reverse_unloading.png');

    // 17. Full truck at normal gameplay scale
    truck.restoreKinematicState(drumState: CementMixerDrumState.mixing, drumPhaseRad: 1.6, chuteDeployRatio: 0.0);
    await _renderPose(
      truck: truck,
      outPath: '$dir/17_full_gameplay_scale.png',
      parallaxImages: parallaxImages,
      groundImg: groundImg,
    );

    // Verify silver metallic drum center pixel is neutral silver (R ~ G ~ B, not yellow-orange).
    final drumRec = ui.PictureRecorder();
    final drumCanvas = Canvas(drumRec, const Rect.fromLTWH(0, 0, 200, 120));
    truck.assemblyRoot!.drumPart!.render(drumCanvas);
    final drumPic = drumRec.endRecording();
    final drumImg = await drumPic.toImage(200, 120);
    final drumRgba = (await drumImg.toByteData(format: ui.ImageByteFormat.rawRgba))!.buffer.asUint8List();
    final idx = (55 * 200 + 95) * 4;
    final r = drumRgba[idx];
    final g = drumRgba[idx + 1];
    final b = drumRgba[idx + 2];
    expect((r - b).abs(), lessThan(28), reason: 'Drum center must be neutral silver, got RGB($r,$g,$b)');
    drumPic.dispose();
    drumImg.dispose();

    for (int i = 1; i < phaseBytes.length; i++) {
      expect(phaseBytes[i], isNot(equals(phaseBytes[i - 1])));
    }
    for (int i = 1; i <= 17; i++) {
      final matches = Directory(dir)
          .listSync()
          .where((e) => e.path.contains('${i.toString().padLeft(2, '0')}_'));
      expect(matches, isNotEmpty);
    }
  });
}
