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

  test('cleanup: only 39 V1.2 parts + 2 silver support rollers mount, no drive hub, brackets stationary', () {
    final truck = CementMixerComponent(componentSprites: sprites);
    final root = truck.assemblyRoot!;

    expect(root.mountedComponentCount, equals(39));
    expect(root.supportRollers.length, equals(2));

    final rearSupport = root.rigidParts['cmx_drum_rear_support']!;
    final frontSupport = root.rigidParts['cmx_drum_front_support']!;
    final waterTank = root.rigidParts['cmx_water_tank']!;

    truck.setDrumState(CementMixerDrumState.mixing);
    for (int i = 0; i < 40; i++) {
      truck.update(1 / 60);
    }

    expect(root.rearSupportRoller.rollerAngleRad, closeTo(truck.rearRollerAngleRad, 1e-6));
    expect(root.frontSupportRoller.rollerAngleRad, closeTo(truck.frontRollerAngleRad, 1e-6));
    expect(rearSupport.angle, equals(0.0));
    expect(frontSupport.angle, equals(0.0));
    expect(waterTank.angle, equals(0.0));

    // Reverse unloading & chute articulation remain intact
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
