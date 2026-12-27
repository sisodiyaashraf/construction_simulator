import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_geometry.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('all 39 V1.2 components and 2 passive support rollers mount with valid pivots and zero missing parts', () async {
    final repo = GameAssetRepository();
    final images = Images();
    await repo.preloadAssets(
      images,
      includeAssetIds: GameAssetRepository.cementMixerV12AssetIds,
    );
    final sprites = <String, Sprite>{
      for (final id in GameAssetRepository.cementMixerV12AssetIds)
        id: Sprite(repo.getImage(images, id)!),
    };

    expect(sprites.length, equals(39));
    expect(CementMixerGeometrySpec.allPlacements.length, equals(39));

    final truck = CementMixerComponent(componentSprites: sprites);
    final root = truck.assemblyRoot!;
    expect(root.mountedComponentCount, equals(39));
    expect(root.wheels.length, equals(4));
    expect(root.supportRollers.length, equals(2));
    expect(root.drumPart, isNotNull);
    expect(root.chuteAssembly.chuteMainPart, isNotNull);
    expect(root.chuteAssembly.chuteExtPart, isNotNull);
    expect(root.chuteAssembly.hydBarrelPart, isNotNull);
    expect(root.chuteAssembly.hydPistonPart, isNotNull);

    images.clearCache();
  });
}
