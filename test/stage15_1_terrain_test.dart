import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_generator.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 15.1 Infinite Side-View Terrain Unit Tests', () {
    test('Initial terrain generation covers viewport + margins with no duplicates',
        () {
      const cfg = TerrainConfig(segmentWidth: 800.0);
      final terrain = TerrainComponent(config: cfg);

      final res = terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );

      expect(res.addedIndices, isNotEmpty);
      expect(terrain.coversRangeContinuously(-640.0, 640.0), isTrue);
      expect(
        terrain.coversRangeContinuously(
          -640.0 - cfg.generateAheadMargin,
          640.0 + cfg.generateAheadMargin,
        ),
        isTrue,
      );

      // Verify sorted unique indices & no duplicate calls on stationary camera
      final indices = terrain.sortedSegmentIndices;
      expect(indices.length, indices.toSet().length);
      for (int i = 1; i < indices.length; i++) {
        expect(indices[i], indices[i - 1] + 1);
      }

      final secondRes = terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
      );
      expect(secondRes.addedIndices, isEmpty);
      expect(secondRes.removedIndices, isEmpty);
    });

    test('Adjacent segment boundaries share identical surface & strata heights (pos & neg)',
        () {
      const gen = TerrainGenerator(
        config: TerrainConfig(segmentWidth: 800.0, flatDrivableGrade: false),
      );

      for (int idx = -5; idx <= 5; idx++) {
        final left = gen.createSegment(idx);
        final right = gen.createSegment(idx + 1);
        expect(left.endX, right.startX);
        expect(left.endHeight, closeTo(right.startHeight, 1e-9));
        expect(
          left.topsoilStrataHeights.last,
          closeTo(right.topsoilStrataHeights.first, 1e-9),
        );
        expect(
          left.subsoilStrataHeights.last,
          closeTo(right.subsoilStrataHeights.first, 1e-9),
        );
      }
    });

    test('Deterministic generation with identical seed produces identical geometry & details',
        () {
      const genA = TerrainGenerator(config: TerrainConfig(seed: 12345));
      const genB = TerrainGenerator(config: TerrainConfig(seed: 12345));

      for (final idx in [-3, 0, 4]) {
        final segA = genA.createSegment(idx);
        final segB = genB.createSegment(idx);
        expect(segA.surfaceHeights, segB.surfaceHeights);
        expect(segA.topsoilStrataHeights, segB.topsoilStrataHeights);
        expect(segA.subsoilStrataHeights, segB.subsoilStrataHeights);
        expect(segA.details.length, segB.details.length);
        for (int j = 0; j < segA.details.length; j++) {
          expect(segA.details[j].worldX, segB.details[j].worldX);
          expect(segA.details[j].worldY, segB.details[j].worldY);
        }
      }
    });

    test('Forward & reverse camera movement generates ahead and safely evicts distant segments',
        () {
      const cfg = TerrainConfig(
        segmentWidth: 800.0,
        generateAheadMargin: 800.0,
        retainBehindMargin: 1200.0,
        maxRetainedSegments: 10,
      );
      final terrain = TerrainComponent(config: cfg);

      // Start at origin
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );
      expect(terrain.segments.containsKey(-1), isTrue);

      // Move far forward (+X = 5000) -> new positive segments generated, distant negative segments evicted
      terrain.updateTerrainForViewport(
        cameraCenterX: 5000.0,
        viewportWidth: 1280.0,
        excavatorX: 5000.0,
      );
      expect(terrain.coversRangeContinuously(5000.0 - 640.0, 5000.0 + 640.0), isTrue);
      expect(terrain.segments.containsKey(-1), isFalse);
      expect(terrain.totalEvictedCount, greaterThan(0));
      expect(terrain.activeSegmentCount, lessThanOrEqualTo(cfg.maxRetainedSegments));

      // Move far reverse (-X = -4200) -> negative segments generated seamlessly, far positive evicted
      terrain.updateTerrainForViewport(
        cameraCenterX: -4200.0,
        viewportWidth: 1280.0,
        excavatorX: -4200.0,
      );
      expect(terrain.coversRangeContinuously(-4200.0 - 640.0, -4200.0 + 640.0), isTrue);
      expect(terrain.segments.containsKey(6), isFalse);
      expect(terrain.activeSegmentCount, lessThanOrEqualTo(cfg.maxRetainedSegments));
    });

    test('Never removes the segment underneath the excavator even when camera is far away',
        () {
      const cfg = TerrainConfig(segmentWidth: 800.0, retainBehindMargin: 800.0);
      final terrain = TerrainComponent(config: cfg);

      terrain.updateTerrainForViewport(
        cameraCenterX: 4000.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0, // Excavator remains at segment #0 while camera looks at X=4000
        force: true,
      );
      expect(terrain.segments.containsKey(0), isTrue);
      expect(terrain.coversRangeContinuously(4000.0 - 640.0, 4000.0 + 640.0), isTrue);
    });
  });

  group('Stage 15.1 World, Camera & Excavator Integration Tests', () {
    testWidgets(
        'Follow camera & continuous terrain traverse beyond single-screen bounds preserving alignment and bucket tip',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = ConstructionGame(
        autoPreload: false,
        config: const GameConfig(
          cameraFollowEnabled: true,
          showDebugOverlay: false,
          developerDebugMode: false,
        ),
      );
      await tester.pumpWidget(
        MaterialApp(home: Scaffold(body: GameWidget(game: game))),
      );
      for (int i = 0; i < 40 && !game.world.isReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 10)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }

      final startTip = game.world.excavator.computeBucketTipWorld();
      expect(game.world.terrain.coversRangeContinuously(-640.0, 640.0), isTrue);
      expect(game.world.excavator.position.y, GameConstants.groundSurfaceY);

      // Drive forward well beyond old 480 limit across segment boundaries
      game.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 360; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      game.setOperatorControl(OperatorControlAction.moveForward, false);

      final forwardX = game.world.excavator.position.x;
      expect(forwardX, greaterThan(700.0));
      expect(game.world.excavator.position.y, GameConstants.groundSurfaceY);
      expect(
        game.world.excavator.position.y,
        game.world.terrain.getGroundHeightAt(forwardX),
      );

      // Follow camera tracks past old 240 clamp and terrain remains gap-free in viewport
      final camX = game.camera.viewfinder.position.x;
      expect(camX, greaterThan(400.0));
      expect(
        game.world.terrain.coversRangeContinuously(camX - 640.0, camX + 640.0),
        isTrue,
      );

      // Bucket tip translates identically by horizontal movement delta
      final movedTip = game.world.excavator.computeBucketTipWorld();
      expect(movedTip.x, closeTo(startTip.x + forwardX, 1e-3));
      expect(movedTip.y, closeTo(startTip.y, 1e-3));

      // Fixed camera mode anchors camera back at 0 while keeping excavator terrain intact
      game.updateConfig(game.config.copyWith(cameraFollowEnabled: false));
      for (int i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.camera.viewfinder.position.x, closeTo(0.0, 1.0));
      final exSeg = game.world.terrain.generator.segmentIndexForX(forwardX);
      expect(game.world.terrain.segments.containsKey(exSeg), isTrue);

      game.onDispose();
    });

    testWidgets('Developer terrain diagnostics remain hidden in Operator Mode and toggle cleanly',
        (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showTerrainDebug: false,
        ),
      );
      await game.onLoad();
      await game.world.onLoad();

      expect(game.world.terrain.showSegmentDebug, isFalse);

      game.toggleDeveloperMode();
      expect(game.config.developerDebugMode, isTrue);

      game.updateConfig(game.config.copyWith(showTerrainDebug: true));
      expect(game.world.terrain.showSegmentDebug, isTrue);

      // Switching back to Operator Mode disables terrain debug overlays cleanly
      game.toggleDeveloperMode();
      expect(game.config.developerDebugMode, isFalse);
      expect(game.config.showTerrainDebug, isFalse);
      expect(game.world.terrain.showSegmentDebug, isFalse);

      game.onDispose();
    });
  });
}
