import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/environment/construction_backdrop.dart';
import 'package:construction_simulator/game/components/environment/ground_component.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/construction_world.dart';
import 'package:flame/camera.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('ConstructionGame and World Stage 14 Integration Tests', () {
    test('Game initializes with world and fixed resolution camera', () async {
      final game = ConstructionGame();
      await game.onLoad();

      expect(game.world, isA<ConstructionWorld>());
      expect(game.camera, isNotNull);
      expect(game.camera.viewport, isA<FixedResolutionViewport>());

      final viewport = game.camera.viewport as FixedResolutionViewport;
      expect(viewport.resolution.x, 1280.0);
      expect(viewport.resolution.y, 720.0);
      game.onDispose();
    });

    test('World loads real backdrop & transparent excavator with ground contact',
        () async {
      final game = ConstructionGame();
      await game.onLoad();

      final world = game.world;
      await world.onLoad();

      expect(world.backdrop, isA<ConstructionBackdrop>());
      expect(world.ground, isA<GroundComponent>());
      expect(world.excavator, isA<ExcavatorComponent>());

      // Real assets preloaded into Flame image cache
      expect(
        game.assetRepository
            .isLoaded(game.images, 'excavator_full_illustration'),
        isTrue,
      );
      expect(
        game.assetRepository
            .isLoaded(game.images, 'construction_site_backdrop'),
        isTrue,
      );
      expect(
        game.assetRepository.getComponentSprites(game.images).hasAllEightComponents,
        isTrue,
      );

      // Verify real articulated excavator is active and grounded flush on groundSurfaceY
      expect(world.excavator.isUsingRealComponents, isTrue);
      expect(world.excavator.isUsingRealVisual, isTrue);
      expect(world.excavator.position.y, GameConstants.groundSurfaceY);
      expect(world.backdrop.isFullPanoramicScene, isTrue);

      game.onDispose();
    });

    test('Rig pose updates and resets cleanly without rebuilding world',
        () async {
      final game = ConstructionGame(autoPreload: false);
      await game.onLoad();
      await game.world.onLoad();

      game.updateRigPose(
        const ExcavatorRigPose(
          cabinAngleDeg: 5.0,
          boomAngleDeg: -50.0,
          stickAngleDeg: 80.0,
          bucketAngleDeg: 45.0,
        ),
      );

      expect(game.config.rigPose.boomAngleDeg, -50.0);
      expect(game.world.excavator.rigPose.boomAngleDeg, -50.0);

      game.resetRigPose();
      expect(game.config.rigPose, const ExcavatorRigPose.defaultPose());
      expect(game.world.excavator.rigPose, const ExcavatorRigPose.defaultPose());

      game.onDispose();
    });
  });
}
