import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer_v2/cement_mixer_v2_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer_v2/cement_mixer_v2_geometry.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _renderV2Pose(CementMixerV2Component truck, String outPath) async {
  const w = 1280.0;
  const h = 720.0;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
  canvas.drawRect(Rect.fromLTWH(0, 0, w, h), Paint()..color = const Color(0xFFE3F2FD));
  const groundY = h - 130.0;
  canvas.drawLine(
    const Offset(0, groundY),
    const Offset(w, groundY),
    Paint()
      ..color = const Color(0xFF388E3C)
      ..strokeWidth = 3.0,
  );
  canvas.save();
  canvas.translate(w * 0.5, groundY);
  canvas.scale(2.05);
  truck.position = Vector2.zero();
  truck.renderTree(canvas);
  canvas.restore();
  final pic = rec.endRecording();
  final img = await pic.toImage(w.toInt(), h.toInt());
  final bd = await img.toByteData(format: ui.ImageByteFormat.png);
  final f = File(outPath);
  f.parent.createSync(recursive: true);
  await f.writeAsBytes(bd!.buffer.asUint8List());
  pic.dispose();
  img.dispose();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameAssetRepository repo;
  late Images images;
  late Map<String, Sprite> sprites;
  late List<Sprite> drumFrames;

  setUpAll(() async {
    repo = GameAssetRepository();
    images = Images();
    await repo.preloadAssets(
      images,
      includeAssetIds: GameAssetRepository.cementMixerV2AssetIds,
    );
    sprites = {
      for (final id in GameAssetRepository.cementMixerV2AssetIds)
        id: Sprite(repo.getImage(images, id)!),
    };
    drumFrames = [
      for (int i = 0; i < 12; i++)
        sprites['cmx_v2_drum_frame_${i.toString().padLeft(2, '0')}']!,
    ];
  });

  tearDownAll(() {
    images.clearCache();
  });

  test('V2 loads all 26 assets, animates 12-frame drum + both rollers, and renders previews', () async {
    expect(sprites.length, equals(26));
    expect(drumFrames.length, equals(12));

    final truck = CementMixerV2Component(
      componentSprites: sprites,
      drumFrames: drumFrames,
    );
    final root = truck.assemblyRoot!;
    expect(root.wheels.length, equals(3));
    expect(root.drumPart, isNotNull);
    expect(root.rearRoller, isNotNull);
    expect(root.frontRoller, isNotNull);

    // Stopped state
    truck.restoreKinematicState(drumState: CementMixerDrumState.stopped, drumPhaseRad: 0.0, chuteDeployRatio: 0.0);
    await _renderV2Pose(truck, 'verification/cement_mixer_v2/01_v2_stopped.png');

    // Active mixing across frames
    truck.setDrumState(CementMixerDrumState.mixing);
    for (int i = 0; i < 60; i++) {
      truck.update(1 / 60);
    }
    expect(truck.animationController.currentFrameIndex, greaterThan(0));
    expect(
      (root.rearRoller!.angle - truck.animationController.rearRollerAngleRad).abs() %
          (2.0 * math.pi),
      closeTo(0.0, 1e-6),
    );
    expect(
      (root.frontRoller!.angle - truck.animationController.frontRollerAngleRad).abs() %
          (2.0 * math.pi),
      closeTo(0.0, 1e-6),
    );
    expect(root.rigidParts['cmx_v2_cabin']!.angle, equals(0.0));
    expect(root.rigidParts['cmx_v2_chassis_body']!.angle, equals(0.0));
    await _renderV2Pose(truck, 'verification/cement_mixer_v2/02_v2_mixing.png');

    // Reverse unloading & chute articulation
    expect(truck.beginUnloading(), isTrue);
    for (int i = 0; i < 90; i++) {
      truck.update(1 / 60);
    }
    expect(truck.animationController.currentAngularVelocity, lessThan(0.0));
    expect(truck.chuteDeployRatio, greaterThan(0.9));
    expect(
      root.chuteComponent.hydBarrelPart!.angle,
      closeTo(root.chuteComponent.hydPistonPart!.angle, 1e-6),
    );
    await _renderV2Pose(truck, 'verification/cement_mixer_v2/03_v2_reverse_unloading.png');

    // Seamless 0 <-> 2pi frame mapping
    truck.restoreKinematicState(drumState: CementMixerDrumState.mixing, drumPhaseRad: 2.0 * math.pi);
    expect(truck.animationController.currentFrameIndex, equals(0));
    expect(CementMixerV2GeometrySpec.rearRollerGearRatio, closeTo(170.0 / 22.0, 1e-6));
    expect(CementMixerV2GeometrySpec.frontRollerGearRatio, closeTo(122.0 / 20.0, 1e-6));
  });
}
