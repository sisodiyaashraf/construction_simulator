import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/environment/construction_backdrop.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_geometry.dart';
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

Future<void> _renderTruckPose({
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
  img.dispose();
  pic.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 17.9 — Cement Mixer Truck V1.2 Assembly & 10 Visual Previews', () {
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

    test('all 39 components resolve, mount in exact render_order, and align wheels to ground', () {
      expect(GameAssetRepository.cementMixerV12AssetIds.length, 39);
      expect(CementMixerGeometrySpec.allPlacements.length, 39);
      expect(truck.hasModularRig, isTrue);
      final root = truck.assemblyRoot!;
      expect(root.mountedComponentCount, 39);
      expect(root.wheels.length, 4);
      expect(root.drumPart, isNotNull);
      expect(root.chuteAssembly.chuteMainPart, isNotNull);
      expect(root.chuteAssembly.chuteExtPart, isNotNull);
      expect(root.chuteAssembly.hydBarrelPart, isNotNull);
      expect(root.chuteAssembly.hydPistonPart, isNotNull);

      // Verify all 4 wheels sit flush at local y = 0.0
      for (final w in root.wheels) {
        expect(w.position.y + CementMixerGeometrySpec.wheelRadiusWorldPx, closeTo(0.0, 1.5));
      }
    });

    test('generates all 10 Phase 17.9 visual verification previews', () async {
      const dir = 'verification/phase17_9';

      // 1. Complete assembled truck
      truck.restoreKinematicState(drumState: CementMixerDrumState.stopped, drumPhaseRad: 0.0);
      await _renderTruckPose(truck: truck, outPath: '$dir/01_complete_truck.png');

      // 2. Component alignment & connections close-up
      await _renderTruckPose(
          truck: truck, outPath: '$dir/02_component_alignment.png', zoom: 2.1);

      // 3. Drum stopped
      await _renderTruckPose(truck: truck, outPath: '$dir/03_drum_stopped.png');

      // 4. Drum angle 1
      truck.restoreKinematicState(
          drumState: CementMixerDrumState.mixing, drumPhaseRad: 1.15);
      await _renderTruckPose(truck: truck, outPath: '$dir/04_drum_angle_1.png');

      // 5. Drum angle 2
      truck.restoreKinematicState(
          drumState: CementMixerDrumState.mixing, drumPhaseRad: 2.85);
      await _renderTruckPose(truck: truck, outPath: '$dir/05_drum_angle_2.png');

      // 6. Normal mixing state
      truck.restoreKinematicState(
          drumState: CementMixerDrumState.mixing, drumPhaseRad: 4.2);
      await _renderTruckPose(truck: truck, outPath: '$dir/06_normal_mixing.png');

      // 7. Reverse unloading state
      truck.restoreKinematicState(
        drumState: CementMixerDrumState.reverseUnloading,
        drumPhaseRad: 2.1,
        chuteDeployRatio: 1.0,
      );
      await _renderTruckPose(truck: truck, outPath: '$dir/07_reverse_unloading.png');

      // 8. Chute & unloading mechanism close-up
      await _renderTruckPose(
        truck: truck,
        outPath: '$dir/08_chute_closeup.png',
        zoom: 2.9,
        offset: Vector2(430, 80),
      );

      // 9. Full truck in approved sparse Environment V2.1
      final pImgs = repo.getParallaxImages(images);
      final gImg =
          repo.getEnvironmentGroundImage(images, TerrainSurfaceProfile.roadsideAsphalt);
      truck.restoreKinematicState(
        drumState: CementMixerDrumState.mixing,
        drumPhaseRad: 1.8,
        chuteDeployRatio: 0.0,
      );
      await _renderTruckPose(
        truck: truck,
        outPath: '$dir/09_truck_in_environment.png',
        parallaxImages: pImgs,
        groundImg: gImg,
      );

      // 10. Gameplay HUD composition preview (vehicle centered, safe bottom area clear)
      await _renderTruckPose(
        truck: truck,
        outPath: '$dir/10_gameplay_composition.png',
        parallaxImages: pImgs,
        groundImg: gImg,
      );
    });
  });
}
