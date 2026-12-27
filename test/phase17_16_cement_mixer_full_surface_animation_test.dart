import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Uint8List> _renderDrumOnly(CementMixerComponent truck) async {
  const w = 220.0;
  const h = 140.0;
  final rec = ui.PictureRecorder();
  final canvas = Canvas(rec, const Rect.fromLTWH(0, 0, w, h));
  truck.assemblyRoot!.drumPart!.render(canvas);
  final pic = rec.endRecording();
  final img = await pic.toImage(w.toInt(), h.toInt());
  final bd = await img.toByteData(format: ui.ImageByteFormat.rawRgba);
  final out = bd!.buffer.asUint8List();
  pic.dispose();
  img.dispose();
  return out;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late GameAssetRepository repo;
  late Images images;
  late Map<String, Sprite> sprites;

  setUpAll(() async {
    repo = GameAssetRepository();
    images = Images();
    await repo.preloadAssets(
      images,
      includeAssetIds: GameAssetRepository.cementMixerV12AssetIds,
    );
    sprites = {
      for (final id in GameAssetRepository.cementMixerV12AssetIds)
        id: Sprite(repo.getImage(images, id)!),
    };
  });

  tearDownAll(() {
    images.clearCache();
  });

  test('full silver drum surface animates across all phases and loops seamlessly 0 <-> 360 deg', () async {
    final truck = CementMixerComponent(componentSprites: sprites);

    truck.restoreKinematicState(
      drumState: CementMixerDrumState.stopped,
      drumPhaseRad: 0.0,
    );
    final stoppedA = await _renderDrumOnly(truck);
    truck.update(0.3);
    final stoppedB = await _renderDrumOnly(truck);
    expect(stoppedB, equals(stoppedA));

    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 0.0,
    );
    final phase0 = await _renderDrumOnly(truck);

    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: math.pi * 0.5,
    );
    final phase90 = await _renderDrumOnly(truck);
    expect(phase90, isNot(equals(phase0)));

    truck.restoreKinematicState(
      drumState: CementMixerDrumState.mixing,
      drumPhaseRad: 2.0 * math.pi,
    );
    final phase360 = await _renderDrumOnly(truck);
    expect(phase360, equals(phase0));
  });
}
