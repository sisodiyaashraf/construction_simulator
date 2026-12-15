import 'package:flame/cache.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Dump Truck assets load into Flame cache properly', () async {
    final repo = GameAssetRepository();
    final images = Images();
    final loaded = await repo.preloadAssets(images);

    expect(loaded.length, greaterThan(0));
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckChassis), isTrue);
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckCab), isTrue);
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckBed), isTrue);
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckFrontWheel), isTrue);
    expect(repo.isLoaded(images, GameAssetRepository.idDumpTruckRearWheel), isTrue);
  });
}
