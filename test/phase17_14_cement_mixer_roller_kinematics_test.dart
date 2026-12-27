import 'dart:math' as math;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_component.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_drum_state.dart';
import 'package:construction_simulator/game/components/vehicles/cement_mixer/cement_mixer_geometry.dart';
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

  test('rear & front cylindrical rollers use measured R_t / R_r contact ratios and opposite rotation', () {
    expect(
      CementMixerGeometrySpec.rearRollerGearRatio,
      closeTo(198.0 / 27.0, 1e-6),
    );
    expect(
      CementMixerGeometrySpec.frontRollerGearRatio,
      closeTo(134.0 / 25.0, 1e-6),
    );

    final truck = CementMixerComponent(componentSprites: sprites);
    final root = truck.assemblyRoot!;
    final rearSupport = root.rigidParts['cmx_drum_rear_support']!;
    final frontSupport = root.rigidParts['cmx_drum_front_support']!;

    // Verify independent axle pivots and stationary support frames.
    expect(root.rearSupportRoller.position, isNot(equals(root.frontSupportRoller.position)));
    expect(rearSupport.angle, equals(0.0));
    expect(frontSupport.angle, equals(0.0));

    // Forward mixing: drum omega_d > 0 => both rollers integrate in negative direction.
    truck.setDrumState(CementMixerDrumState.mixing);
    double expectedRear = 0.0;
    double expectedFront = 0.0;
    for (int i = 0; i < 20; i++) {
      truck.update(1 / 60);
      final omegaD = truck.drumController.currentAngularVelocity;
      expectedRear = (expectedRear -
              omegaD * CementMixerGeometrySpec.rearRollerGearRatio * (1 / 60)) %
          (2.0 * math.pi);
      if (expectedRear < 0) expectedRear += 2.0 * math.pi;
      expectedFront = (expectedFront -
              omegaD * CementMixerGeometrySpec.frontRollerGearRatio * (1 / 60)) %
          (2.0 * math.pi);
      if (expectedFront < 0) expectedFront += 2.0 * math.pi;
    }

    expect(truck.rearRollerAngleRad, closeTo(expectedRear, 1e-5));
    expect(truck.frontRollerAngleRad, closeTo(expectedFront, 1e-5));
    expect(root.rearSupportRoller.rollerAngleRad, closeTo(truck.rearRollerAngleRad, 1e-6));
    expect(root.frontSupportRoller.rollerAngleRad, closeTo(truck.frontRollerAngleRad, 1e-6));
    expect(rearSupport.angle, equals(0.0));
    expect(frontSupport.angle, equals(0.0));
  });

  test('both rollers reverse during reverseUnloading and halt completely when drum stops', () {
    final truck = CementMixerComponent(componentSprites: sprites);

    // Reverse unloading: omega_d < 0 => roller angular velocity > 0.
    expect(truck.beginUnloading(), isTrue);
    for (int i = 0; i < 45; i++) {
      truck.update(1 / 60);
    }
    expect(truck.drumController.currentAngularVelocity, lessThan(0.0));
    final prevRear = truck.rearRollerAngleRad;
    final prevFront = truck.frontRollerAngleRad;
    truck.update(1 / 60);
    final dRear = (truck.rearRollerAngleRad - prevRear + 2.0 * math.pi) % (2.0 * math.pi);
    final dFront = (truck.frontRollerAngleRad - prevFront + 2.0 * math.pi) % (2.0 * math.pi);
    expect(dRear, greaterThan(0.0));
    expect(dRear, lessThan(math.pi));
    expect(dFront, greaterThan(0.0));
    expect(dFront, lessThan(math.pi));

    // Stop drum -> both rollers halt completely.
    truck.stopDrum();
    for (int i = 0; i < 60; i++) {
      truck.update(1 / 60);
    }
    expect(truck.drumController.currentAngularVelocity, equals(0.0));
    final frozenRear = truck.rearRollerAngleRad;
    final frozenFront = truck.frontRollerAngleRad;
    truck.update(1 / 60);
    expect(truck.rearRollerAngleRad, closeTo(frozenRear, 1e-9));
    expect(truck.frontRollerAngleRad, closeTo(frozenFront, 1e-9));
  });
}
