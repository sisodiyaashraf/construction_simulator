import 'dart:math' as math;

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

  test('drum rotates on fixed axis, syncs support rollers, and keeps brackets/cabin/chassis stationary', () {
    final truck = CementMixerComponent(componentSprites: sprites);
    final root = truck.assemblyRoot!;
    final initialDrumPos = root.drumPart!.position.clone();
    final initialCabinPos = root.rigidParts['cmx_cabin_body']!.position.clone();
    final initialRearSupportPos = root.rigidParts['cmx_drum_rear_support']!.position.clone();
    final initialRollerPos = root.supportRollers.first.position.clone();

    truck.setDrumState(CementMixerDrumState.mixing);
    for (int i = 0; i < 40; i++) {
      truck.update(1 / 60);
    }

    expect(root.drumPart!.drumPhaseRad, greaterThan(0.1));
    expect(root.drumPart!.position, equals(initialDrumPos));
    expect(root.rigidParts['cmx_cabin_body']!.position, equals(initialCabinPos));
    expect(root.rigidParts['cmx_cabin_body']!.angle, equals(0.0));
    expect(root.rigidParts['cmx_drum_rear_support']!.position, equals(initialRearSupportPos));
    expect(root.rigidParts['cmx_drum_rear_support']!.angle, equals(0.0));
    expect(root.supportRollers.length, equals(2));
    expect(root.supportRollers.first.position, equals(initialRollerPos));
    expect(
      root.supportRollers.first.rollerAngleRad,
      closeTo(truck.rearRollerAngleRad, 1e-6),
    );
  });

  test('wheels rotate only when vehicle moves and stay stationary when drum runs while parked', () {
    final truck = CementMixerComponent(componentSprites: sprites);
    truck.setDrumState(CementMixerDrumState.fast);
    for (int i = 0; i < 30; i++) {
      truck.update(1 / 60);
    }
    expect(truck.wheelAngleRad, equals(0.0));

    truck.input.driveForward = true;
    for (int i = 0; i < 30; i++) {
      truck.update(1 / 60);
    }
    expect(truck.wheelAngleRad, isNot(equals(0.0)));
  });

  test('chute hinge & hydraulic piston maintain pin-to-pin alignment during reverse unloading', () {
    final truck = CementMixerComponent(componentSprites: sprites);
    final chute = truck.assemblyRoot!.chuteAssembly;

    final started = truck.beginUnloading();
    expect(started, isTrue);

    for (int i = 0; i < 45; i++) {
      truck.update(1 / 60);
    }

    expect(truck.drumState, equals(CementMixerDrumState.reverseUnloading));
    expect(truck.chuteDeployRatio, greaterThan(0.9));
    expect(chute.chuteMainPart!.angle, lessThan(0.0));
    // Hydraulic barrel and piston must share the exact same pin-to-pin angle.
    expect(chute.hydBarrelPart!.angle, closeTo(chute.hydPistonPart!.angle, 1e-6));
    // Reverse unloading decreases drumPhaseRad (negative angular velocity).
    expect(truck.drumController.currentAngularVelocity, lessThan(0.0));
    expect(truck.concreteVolume, lessThan(8000.0));

    // Genuine stop halts angular velocity smoothly to 0.
    truck.stopDrum();
    for (int i = 0; i < 60; i++) {
      truck.update(1 / 60);
    }
    expect(truck.drumController.currentAngularVelocity, equals(0.0));
    final frozenPhase = truck.drumPhaseRad;
    truck.update(1 / 60);
    expect(truck.drumPhaseRad, closeTo(frozenPhase, 1e-9));
    expect(math.sin(frozenPhase).isFinite, isTrue);
  });
}
