import 'package:flame/cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Dump Truck assets load into Flame cache properly', () async {
    final repo = GameAssetRepository();
    final images = Images();
    final loaded = await repo.preloadAssets(images);

    print('Preloaded count: ${loaded.length}');
    print('isLoaded chassis: ${repo.isLoaded(images, GameAssetRepository.idDumpTruckChassis)}');
    print('isLoaded cab: ${repo.isLoaded(images, GameAssetRepository.idDumpTruckCab)}');
    print('isLoaded bed: ${repo.isLoaded(images, GameAssetRepository.idDumpTruckBed)}');
    print('isLoaded front wheel: ${repo.isLoaded(images, GameAssetRepository.idDumpTruckFrontWheel)}');
    print('isLoaded rear wheel: ${repo.isLoaded(images, GameAssetRepository.idDumpTruckRearWheel)}');

    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckChassis), isTrue);
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckCab), isTrue);
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckBed), isTrue);
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckFrontWheel), isTrue);
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckRearWheel), isTrue);
  });
}
