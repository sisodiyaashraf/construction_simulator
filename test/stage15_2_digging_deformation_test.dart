import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/debug_overlay.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/game/world/terrain/terrain_deformation_store.dart';
import 'package:construction_simulator/main.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 15.2 TerrainDeformationStore & Digging Unit Tests', () {
    test('Default terrain is flat and undisturbed before digging', () {
      const cfg = TerrainConfig();
      final terrain = TerrainComponent(config: cfg);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );

      expect(terrain.modifiedSampleCount, 0);
      expect(terrain.maxRecordedDigDepth, 0.0);
      for (double x = -800.0; x <= 800.0; x += 32.0) {
        expect(terrain.getGroundHeightAt(x), cfg.baseGroundY);
      }
    });

    test('Bucket strictly above soil does not deform terrain even when digging',
        () {
      const cfg = TerrainConfig();
      final terrain = TerrainComponent(config: cfg);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );

      final result = terrain.digWithBucket(
        bucketTipWorld: Vector2(180.0, cfg.baseGroundY - 25.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(180.0, cfg.baseGroundY - 35.0),
          width: 44.0,
          height: 24.0,
        ),
        dt: 0.016,
      );

      expect(result.didDeform, isFalse);
      expect(result.modifiedSamples, 0);
      expect(terrain.modifiedSampleCount, 0);
      expect(terrain.getGroundHeightAt(180.0), cfg.baseGroundY);
    });

    test('Penetrating soil deforms only localized region and clamps depth & dt spikes',
        () {
      const cfg = TerrainConfig(
        sampleSpacing: 16.0,
        maxDigDepth: 95.0,
        digRatePerSecond: 80.0,
        maxDeformationPerUpdate: 6.0,
        deformationRadius: 26.0,
      );
      final terrain = TerrainComponent(config: cfg);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );

      // Extreme dt spike (10.0s) must clamp to <= maxDeformationPerUpdate in one call.
      final singleSpike = terrain.digWithBucket(
        bucketTipWorld: Vector2(192.0, cfg.baseGroundY + 180.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(192.0, cfg.baseGroundY + 170.0),
          width: 48.0,
          height: 36.0,
        ),
        dt: 10.0,
      );
      expect(singleSpike.didDeform, isTrue);
      final afterSpikeDepth =
          terrain.getGroundHeightAt(192.0) - cfg.baseGroundY;
      expect(afterSpikeDepth, greaterThan(0.0));
      expect(afterSpikeDepth, lessThanOrEqualTo(cfg.maxDeformationPerUpdate + 1e-6));

      // Localized deformation: terrain well outside radius stays flat.
      expect(terrain.getGroundHeightAt(192.0 + 96.0), cfg.baseGroundY);
      expect(terrain.getGroundHeightAt(192.0 - 96.0), cfg.baseGroundY);

      // Prolonged digging respects maxDigDepth clamp and never exceeds soil floor.
      for (int i = 0; i < 120; i++) {
        terrain.digWithBucket(
          bucketTipWorld: Vector2(192.0, cfg.baseGroundY + 300.0),
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(192.0, cfg.baseGroundY + 290.0),
            width: 48.0,
            height: 36.0,
          ),
          dt: 0.05,
        );
      }
      final clampedDepth = terrain.getGroundHeightAt(192.0) - cfg.baseGroundY;
      expect(clampedDepth, lessThanOrEqualTo(cfg.maxDigDepth + 1e-6));
      expect(clampedDepth, greaterThan(cfg.maxDigDepth * 0.85));
      expect(
        cfg.soilDepth - clampedDepth,
        greaterThanOrEqualTo(cfg.soilDepth - cfg.maxDigDepth - 1e-6),
      );
    });

    test('Adjacent segment boundary deformation stays continuous at +800 and -800 and negative X',
        () {
      const cfg = TerrainConfig(segmentWidth: 800.0, sampleSpacing: 16.0);
      final terrain = TerrainComponent(config: cfg);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 2600.0,
        excavatorX: 0.0,
        force: true,
      );

      // Dig directly across Segment 0 / Segment 1 seam (+800.0)
      for (int i = 0; i < 12; i++) {
        terrain.digWithBucket(
          bucketTipWorld: Vector2(800.0, cfg.baseGroundY + 45.0),
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(800.0, cfg.baseGroundY + 38.0),
            width: 48.0,
            height: 36.0,
          ),
          dt: 0.04,
        );
      }
      final seg0 = terrain.segments[0]!;
      final seg1 = terrain.segments[1]!;
      expect(seg0.endHeight, greaterThan(cfg.baseGroundY + 8.0));
      expect(seg0.endHeight, closeTo(seg1.startHeight, 1e-9));

      // Dig directly across Segment -1 / Segment 0 seam (0.0) and negative -800.0 + interior -224.0
      for (final negX in [-800.0, -224.0]) {
        for (int i = 0; i < 10; i++) {
          terrain.digWithBucket(
            bucketTipWorld: Vector2(negX, cfg.baseGroundY + 40.0),
            bucketCollisionBoundsWorld: Rect.fromCenter(
              center: Offset(negX, cfg.baseGroundY + 35.0),
              width: 46.0,
              height: 34.0,
            ),
            dt: 0.04,
          );
        }
      }
      final segNeg2 = terrain.segments[-2]!;
      final segNeg1 = terrain.segments[-1]!;
      expect(segNeg2.endHeight, greaterThan(cfg.baseGroundY + 8.0));
      expect(segNeg2.endHeight, closeTo(segNeg1.startHeight, 1e-9));
      expect(
        terrain.getGroundHeightAt(-224.0),
        greaterThan(cfg.baseGroundY + 8.0),
      );
    });

    test('Deformation persists through segment eviction & regeneration', () {
      const cfg = TerrainConfig(
        segmentWidth: 800.0,
        sampleSpacing: 16.0,
        retainBehindMargin: 1200.0,
      );
      final store = TerrainDeformationStore(
        sampleSpacing: cfg.sampleSpacing,
        maxDigDepth: cfg.maxDigDepth,
      );
      final terrain = TerrainComponent(config: cfg, deformationStore: store);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );

      for (int i = 0; i < 15; i++) {
        terrain.digWithBucket(
          bucketTipWorld: Vector2(192.0, cfg.baseGroundY + 52.0),
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(192.0, cfg.baseGroundY + 44.0),
            width: 48.0,
            height: 36.0,
          ),
          dt: 0.04,
        );
      }
      final depthBeforeEviction = terrain.getGroundHeightAt(192.0);
      expect(depthBeforeEviction, greaterThan(cfg.baseGroundY + 12.0));

      // Move far away so Segment 0 is evicted from active segments
      terrain.updateTerrainForViewport(
        cameraCenterX: 5200.0,
        viewportWidth: 1280.0,
        excavatorX: 5200.0,
        force: true,
      );
      expect(terrain.segments.containsKey(0), isFalse);

      // Return back to X = 0: Segment 0 must regenerate with identical crater depth
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );
      expect(terrain.segments.containsKey(0), isTrue);
      expect(
        terrain.getGroundHeightAt(192.0),
        closeTo(depthBeforeEviction, 1e-9),
      );
    });

    test('Selective Picture invalidation updates ONLY affected segments', () {
      const cfg = TerrainConfig(segmentWidth: 800.0, sampleSpacing: 16.0);
      final terrain = TerrainComponent(config: cfg);
      terrain.updateTerrainForViewport(
        cameraCenterX: 800.0,
        viewportWidth: 2400.0,
        excavatorX: 800.0,
        force: true,
      );

      // Warm Picture caches on all retained segments (-1, 0, 1, 2, ...)
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      for (final seg in terrain.segments.values) {
        seg.render(canvas);
        expect(seg.hasCachedPicture, isTrue);
      }
      recorder.endRecording().dispose();

      // Dig strictly inside Segment 0 (far from boundaries 0 and 800)
      final res = terrain.digWithBucket(
        bucketTipWorld: Vector2(320.0, cfg.baseGroundY + 40.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(320.0, cfg.baseGroundY + 34.0),
          width: 44.0,
          height: 30.0,
        ),
        dt: 0.04,
      );

      expect(res.didDeform, isTrue);
      expect(res.invalidatedSegmentCount, 1);
      expect(terrain.segments[0]!.hasCachedPicture, isFalse);
      // Untouched neighbors keep cached pictures without re-recording
      expect(terrain.segments[-1]!.hasCachedPicture, isTrue);
      expect(terrain.segments[1]!.hasCachedPicture, isTrue);
      expect(terrain.segments[2]!.hasCachedPicture, isTrue);
    });
  });

  group('Stage 15.2 Excavator Digging Integration & Operator UI Safety Tests',
      () {
    testWidgets(
        'Bucket contact without DIG held causes zero change; holding DIG deforms terrain smoothly & preserves controls',
        (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: false,
          cameraFollowEnabled: true,
          rigPose: ExcavatorRigPose(
            cabinAngleDeg: 0.0,
            boomAngleDeg: 15.0,
            stickAngleDeg: 75.0,
            bucketAngleDeg: -35.0,
          ),
        ),
      );
      await game.onLoad();
      await game.world.onLoad();

      // Confirm bucket genuinely penetrates soil at this pose
      final tip = game.world.excavator.computeBucketTipWorld();
      final bounds = game.world.excavator.computeBucketCollisionBoundsWorld();
      final groundY = game.world.terrain.getGroundHeightAt(tip.x);
      expect(bounds.bottom, greaterThan(groundY));

      // 1. Run frames while intersecting soil WITHOUT DIG pressed -> ZERO deformation
      for (int i = 0; i < 30; i++) {
        game.update(0.016);
      }
      expect(game.world.terrain.modifiedSampleCount, 0);
      expect(game.world.terrain.getGroundHeightAt(tip.x), groundY);

      // 2. Press and hold DIG while intersecting soil -> terrain deforms
      game.setOperatorControl(OperatorControlAction.dig, true);
      for (int i = 0; i < 40; i++) {
        game.update(0.016);
      }
      expect(game.world.terrain.modifiedSampleCount, greaterThan(0));
      final dugY = game.world.terrain.getGroundHeightAt(tip.x);
      expect(dugY, greaterThan(groundY + 5.0));

      // 3. Releasing DIG immediately halts further deformation
      game.setOperatorControl(OperatorControlAction.dig, false);
      final lockedSampleCount = game.world.terrain.modifiedSampleCount;
      final lockedDepth = game.world.terrain.maxRecordedDigDepth;
      for (int i = 0; i < 20; i++) {
        game.update(0.016);
      }
      expect(game.world.terrain.modifiedSampleCount, lockedSampleCount);
      expect(game.world.terrain.maxRecordedDigDepth, lockedDepth);

      // 4. Existing locomotion, joint limits, and track support alignment remain intact
      final xBefore = game.world.excavator.position.x;
      game.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 20; i++) {
        game.update(0.016);
      }
      game.setOperatorControl(OperatorControlAction.moveForward, false);
      expect(game.world.excavator.position.x, greaterThan(xBefore + 10.0));
      expect(game.world.excavator.position.y, GameConstants.groundSurfaceY);

      game.onDispose();
    });

    testWidgets(
        'Operator DIG hold button supports press, release, pointer cancel, app focus loss, and Dev Debug toggles',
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
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: true,
        ),
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: GameWidget<ConstructionGame>(
              game: game,
              overlayBuilderMap: {
                GameConstants.operatorOverlayKey: (context, g) =>
                    OperatorControlsOverlayWidget(game: g),
                GameConstants.debugOverlayKey: (context, g) =>
                    DebugOverlayWidget(game: g),
              },
              initialActiveOverlays: const [GameConstants.operatorOverlayKey],
            ),
          ),
        ),
      );
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 50));

      final digBtnFinder = find.byKey(const ValueKey('op_btn_dig'));
      expect(digBtnFinder, findsOneWidget);
      final center = tester.getCenter(digBtnFinder);

      // 1. Hold -> Release
      final pointer1 = TestPointer(1, PointerDeviceKind.touch);
      await tester.sendEventToBinding(pointer1.down(center));
      await tester.pump();
      expect(game.operatorInput.dig, isTrue);

      await tester.sendEventToBinding(pointer1.up());
      await tester.pump();
      expect(game.operatorInput.dig, isFalse);

      // 2. Pointer cancel while held stops digging cleanly
      final pointer2 = TestPointer(2, PointerDeviceKind.touch);
      await tester.sendEventToBinding(pointer2.down(center));
      await tester.pump();
      expect(game.operatorInput.dig, isTrue);

      await tester.sendEventToBinding(pointer2.cancel());
      await tester.pump();
      expect(game.operatorInput.dig, isFalse);

      // 3. Explicit releaseAllInputs() stops digging immediately
      final pointer3 = TestPointer(3, PointerDeviceKind.touch);
      await tester.sendEventToBinding(pointer3.down(center));
      await tester.pump();
      expect(game.operatorInput.dig, isTrue);

      game.releaseAllInputs();
      await tester.pump();
      expect(game.operatorInput.dig, isFalse);

      // 4. Developer Mode exposes Show Dig toggle & hides it when returning to Operator Mode
      expect(game.config.showDiggingDebug, isFalse);
      game.toggleDeveloperMode();
      await tester.pump();
      expect(game.config.developerDebugMode, isTrue);
      expect(find.text('Show Dig'), findsOneWidget);

      await tester.tap(find.text('Show Dig'));
      await tester.pump();
      expect(game.config.showDiggingDebug, isTrue);
      expect(game.world.terrain.showDiggingDebug, isTrue);
      expect(game.world.excavator.showDeformationRadius, isTrue);

      game.toggleDeveloperMode();
      await tester.pump();
      expect(game.config.developerDebugMode, isFalse);
      expect(game.config.showDiggingDebug, isFalse);

      game.onDispose();
    });

    testWidgets('App lifecycle pause stops held DIG input via ConstructionSimulatorApp',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      await tester.pumpWidget(const ConstructionSimulatorApp());
      final gameWidget = tester.widget<GameWidget<ConstructionGame>>(
        find.byType(GameWidget<ConstructionGame>),
      );
      final game = gameWidget.game!;

      final digBtnFinder = find.byKey(const ValueKey('op_btn_dig'));
      for (int i = 0;
          i < 160 && (!game.world.isReady || digBtnFinder.evaluate().isEmpty);
          i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.world.isReady, isTrue);
      expect(digBtnFinder, findsOneWidget);

      final pointer = TestPointer(10, PointerDeviceKind.touch);
      await tester.sendEventToBinding(
        pointer.down(tester.getCenter(digBtnFinder)),
      );
      await tester.pump();
      expect(game.operatorInput.dig, isTrue);

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await tester.pump();
      expect(game.operatorInput.dig, isFalse);

      game.onDispose();
    });
  });
}
