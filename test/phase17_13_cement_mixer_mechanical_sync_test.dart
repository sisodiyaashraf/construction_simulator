import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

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

  test('Defect A: single rear support roller sits behind rear support frame and syncs passively', () {
    final truck = CementMixerComponent(componentSprites: sprites);
    final root = truck.assemblyRoot!;

    expect(root.supportRollers.length, equals(2));
    final roller = root.rearSupportRoller;
    final rearSupport = root.rigidParts['cmx_drum_rear_support']!;
    // Roller priority (21) is strictly behind rear support frame (22) and ahead of drum (18).
    expect(roller.priority, lessThan(rearSupport.priority));
    expect(roller.priority, greaterThan(root.drumPart!.priority));

    truck.setDrumState(CementMixerDrumState.mixing);
    for (int i = 0; i < 30; i++) {
      truck.update(1 / 60);
    }
    expect(roller.rollerAngleRad, closeTo(truck.rearRollerAngleRad, 1e-6));
    expect(rearSupport.angle, equals(0.0));
  });

  test('Phase 17.16 cleanup: front support roller rotates cleanly without decorative drive hub', () {
    final truck = CementMixerComponent(componentSprites: sprites);
    final root = truck.assemblyRoot!;

    truck.setDrumState(CementMixerDrumState.fast);
    for (int i = 0; i < 40; i++) {
      truck.update(1 / 60);
    }
    expect(root.frontSupportRoller.rollerAngleRad, closeTo(truck.frontRollerAngleRad, 1e-6));

    truck.beginUnloading();
    for (int i = 0; i < 90; i++) {
      truck.update(1 / 60);
    }
    expect(truck.drumController.currentAngularVelocity, lessThan(0.0));

    truck.stopDrum();
    for (int i = 0; i < 60; i++) {
      truck.update(1 / 60);
    }
    expect(truck.drumController.currentAngularVelocity, equals(0.0));
  });
}
