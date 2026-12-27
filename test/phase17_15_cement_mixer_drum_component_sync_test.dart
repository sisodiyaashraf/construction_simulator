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

  test('drum silhouette/center stay locked while drum, rollers, drive hub, and chute stay synchronized', () {
    final truck = CementMixerComponent(componentSprites: sprites);
    final root = truck.assemblyRoot!;
    final drum = root.drumPart!;

    final initPos = drum.position.clone();
    final initSize = drum.size.clone();
    final initCabinPos = root.rigidParts['cmx_cabin_body']!.position.clone();
    final initChassisPos = root.rigidParts['cmx_chassis_frame']!.position.clone();

    // Forward mixing
    truck.setDrumState(CementMixerDrumState.mixing);
    for (int i = 0; i < 40; i++) {
      truck.update(1 / 60);
    }

    expect(drum.position, equals(initPos));
    expect(drum.size, equals(initSize));
    expect(drum.angle, equals(0.0));
    expect(drum.drumPhaseRad, equals(truck.drumPhaseRad));
    expect(root.rearSupportRoller.rollerAngleRad, closeTo(truck.rearRollerAngleRad, 1e-6));
    expect(root.frontSupportRoller.rollerAngleRad, closeTo(truck.frontRollerAngleRad, 1e-6));
    expect(root.rigidParts['cmx_cabin_body']!.position, equals(initCabinPos));
    expect(root.rigidParts['cmx_chassis_frame']!.position, equals(initChassisPos));

    // Reverse unloading
    expect(truck.beginUnloading(), isTrue);
    for (int i = 0; i < 90; i++) {
      truck.update(1 / 60);
    }
    expect(truck.drumController.currentAngularVelocity, lessThan(0.0));
    expect(truck.chuteDeployRatio, greaterThan(0.9));
    expect(
      root.chuteAssembly.hydBarrelPart!.angle,
      closeTo(root.chuteAssembly.hydPistonPart!.angle, 1e-6),
    );
  });
}
