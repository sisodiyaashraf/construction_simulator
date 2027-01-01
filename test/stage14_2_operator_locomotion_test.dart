import 'dart:io';
import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/models/excavator_component_metadata.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/cache.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ExcavatorComponent> createRealExcavator(
    ExcavatorOperatorInput input, {
    double moveSpeed = 140.0,
    double acceleration = 420.0,
    double deceleration = 560.0,
    double minWorldX = -480.0,
    double maxWorldX = 480.0,
  }) async {
    final repo = GameAssetRepository();
    final images = Images();
    await repo.preloadAssets(images);
    final manifest = ExcavatorComponentsManifest.parseJson(
      File(GameAssetRepository.componentManifestAssetPath).readAsStringSync(),
    );
    final sprites = repo.getComponentSprites(images);
    final excavator = ExcavatorComponent(
      realVisualSprite: sprites.fallbackIllustration,
      componentSprites: sprites,
      manifest: manifest,
      operatorInput: input,
      moveSpeed: moveSpeed,
      acceleration: acceleration,
      deceleration: deceleration,
      minWorldX: minWorldX,
      maxWorldX: maxWorldX,
    );
    await excavator.onLoad();
    return excavator;
  }

  group('Stage 14.2 Locomotion, Grounding & Camera Follow Tests', () {
    test('Forward & reverse locomotion accelerates, decelerates, stops & stays grounded',
        () async {
      final input = ExcavatorOperatorInput();
      final ex = await createRealExcavator(input);

      expect(ex.position.x, 0.0);
      expect(ex.position.y, GameConstants.groundSurfaceY);
      expect(ex.currentVelocityX, 0.0);

      // 1. Forward hold accelerates smoothly up to moveSpeed
      input.setAction(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 30; i++) {
        ex.update(1.0 / 60.0);
      }
      expect(ex.position.x, greaterThan(10.0));
      expect(ex.currentVelocityX, closeTo(140.0, 1.0));
      expect(ex.position.y, GameConstants.groundSurfaceY);
      expect(ex.isMoving, isTrue);

      // 2. Release decelerates smoothly back to zero
      input.setAction(OperatorControlAction.moveForward, false);
      final xAtRelease = ex.position.x;
      for (int i = 0; i < 30; i++) {
        ex.update(1.0 / 60.0);
      }
      expect(ex.position.x, greaterThan(xAtRelease));
      expect(ex.currentVelocityX, 0.0);
      expect(ex.isMoving, isFalse);

      // Verify zero drift after stop
      final stoppedX = ex.position.x;
      ex.update(0.1);
      expect(ex.position.x, stoppedX);

      // 3. Reverse movement moves negative X and stays grounded
      input.setAction(OperatorControlAction.moveReverse, true);
      for (int i = 0; i < 90; i++) {
        ex.update(1.0 / 60.0);
      }
      expect(ex.position.x, lessThan(0.0));
      expect(ex.currentVelocityX, closeTo(-105.0, 1.0));
      expect(ex.position.y, GameConstants.groundSurfaceY);

      // 4. Respects configured world boundaries cleanly
      for (int i = 0; i < 300; i++) {
        ex.update(1.0 / 60.0);
      }
      expect(ex.position.x, -480.0);
      expect(ex.currentVelocityX, 0.0);
    });

    test('Frame-rate independence between 60 FPS and 30 FPS locomotion',
        () async {
      final input60 = ExcavatorOperatorInput()
        ..setAction(OperatorControlAction.moveForward, true);
      final input30 = ExcavatorOperatorInput()
        ..setAction(OperatorControlAction.moveForward, true);

      final ex60 = await createRealExcavator(input60);
      final ex30 = await createRealExcavator(input30);

      // Both run for exactly 1.0 second at cruise after acceleration
      for (int i = 0; i < 60; i++) {
        ex60.update(1.0 / 60.0);
      }
      for (int i = 0; i < 30; i++) {
        ex30.update(1.0 / 30.0);
      }
      expect((ex60.position.x - ex30.position.x).abs(), lessThan(4.0));
    });

    testWidgets('Camera horizontally follows excavator smoothly and can be disabled',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final game = ConstructionGame(
        autoPreload: false,
        config: const GameConfig(cameraFollowEnabled: true),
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
      expect(game.camera.viewfinder.position.x, 0.0);

      game.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 60; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.world.excavator.position.x, greaterThan(50.0));
      expect(game.camera.viewfinder.position.x, greaterThan(20.0));
      expect(
        game.camera.viewfinder.position.x,
        lessThanOrEqualTo(GameConstants.cameraMaxX),
      );

      // Toggle follow OFF returns camera to origin
      game.updateConfig(game.config.copyWith(cameraFollowEnabled: false));
      for (int i = 0; i < 90; i++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.camera.viewfinder.position.x, closeTo(0.0, 0.5));
      game.onDispose();
    });
  });

  group('Stage 14.2 Joint Operator Input, Bucket Tip & Reach Tests', () {
    test('Cabin, boom, stick and bucket respond smoothly to operator controls',
        () async {
      final input = ExcavatorOperatorInput();
      final ex = await createRealExcavator(input);
      final startPose = ex.rigPose;

      input.setAction(OperatorControlAction.cabinRight, true);
      ex.update(0.25);
      expect(ex.rigPose.cabinAngleDeg, greaterThan(startPose.cabinAngleDeg));
      input.resetAll();

      input.setAction(OperatorControlAction.boomRaise, true);
      ex.update(0.25);
      expect(ex.rigPose.boomAngleDeg, lessThan(startPose.boomAngleDeg));
      input.resetAll();

      input.setAction(OperatorControlAction.stickRetract, true);
      ex.update(0.25);
      expect(ex.rigPose.stickAngleDeg, greaterThan(startPose.stickAngleDeg));
      input.resetAll();

      input.setAction(OperatorControlAction.bucketCurl, true);
      ex.update(0.25);
      expect(ex.rigPose.bucketAngleDeg, greaterThan(startPose.bucketAngleDeg));
      input.resetAll();
    });

    test('Bucket tip, collision boundary and reach envelope update accurately',
        () async {
      final input = ExcavatorOperatorInput();
      final ex = await createRealExcavator(input);

      final tipInitial = ex.computeBucketTipWorld();
      final boxInitial = ex.computeBucketCollisionBoundsWorld();
      expect(boxInitial.center.dx, closeTo(tipInitial.x, 1e-4));
      expect(boxInitial.center.dy, closeTo(tipInitial.y, 1e-4));
      expect(boxInitial.width, GameConstants.defaultBucketCollisionRadius * 2);

      // Articulating boom moves bucket tip in world space
      ex.updatePose(
        ex.rigPose.copyWith(
          boomAngleDeg: -65.0,
          stickAngleDeg: 30.0,
          bucketAngleDeg: 0.0,
        ),
      );
      final tipRaised = ex.computeBucketTipWorld();
      final boxRaised = ex.computeBucketCollisionBoundsWorld();
      expect(tipRaised.y, lessThan(tipInitial.y));
      expect(boxRaised.center.dy, closeTo(tipRaised.y, 1e-4));

      // Moving excavator translates both bucket tip and reach envelope identically
      final reachBefore = ex.computeReachEnvelopeWorldPoints();
      expect(reachBefore.length, greaterThanOrEqualTo(30));

      input.setAction(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 30; i++) {
        ex.update(1.0 / 60.0);
      }
      final deltaX = ex.position.x;
      final tipMoved = ex.computeBucketTipWorld();
      final reachAfter = ex.computeReachEnvelopeWorldPoints();
      expect(tipMoved.x, closeTo(tipRaised.x + deltaX, 1e-3));
      expect(reachAfter.first.x, closeTo(reachBefore.first.x + deltaX, 1e-3));
    });
  });

  group('Stage 14.2 Touch Release, Layout & Operator/Debug Mode Widget Tests',
      () {
    testWidgets(
        'Hold buttons drive input while pressed, stop immediately on pointer cancel/release, and mode toggle switches cleanly',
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
      await game.onLoad();
      await game.world.onLoad();

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Stack(
              children: [
                OperatorControlsOverlayWidget(game: game),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(find.byKey(const ValueKey('exc_joystick_drive')), findsOneWidget);
      expect(find.byKey(const ValueKey('exc_joystick_boom_stick')), findsOneWidget);
      expect(find.byKey(const ValueKey('op_btn_mode_toggle')), findsOneWidget);
      expect(find.text('OPERATOR'), findsOneWidget);
      expect(game.config.developerDebugMode, isFalse);

      // Press and drag Drive Joystick right (+X) using TestGesture -> moveForward
      final driveCenter =
          tester.getCenter(find.byKey(const ValueKey('exc_joystick_drive')));
      final gesture = await tester.startGesture(driveCenter);
      await gesture.moveBy(const Offset(36, 0));
      await tester.pump();
      expect(game.operatorInput.moveForward, isTrue);

      // Simulate finger sliding far away then cancelling -> must still release cleanly!
      await gesture.moveTo(const Offset(500, 100));
      await gesture.cancel();
      await tester.pump();
      expect(game.operatorInput.moveForward, isFalse);

      // Hold Boom/Stick Joystick up (-Y) and release normally -> boomRaise
      final boomCenter = tester.getCenter(
        find.byKey(const ValueKey('exc_joystick_boom_stick')),
      );
      final boomGesture = await tester.startGesture(boomCenter);
      await boomGesture.moveBy(const Offset(0, -36));
      await tester.pump();
      expect(game.operatorInput.boomRaise, isTrue);
      await boomGesture.up();
      await tester.pump();
      expect(game.operatorInput.boomRaise, isFalse);

      // Toggle Operator -> Dev Debug mode
      await tester.tap(find.byKey(const ValueKey('op_btn_mode_toggle')));
      await tester.pump();
      expect(game.config.developerDebugMode, isTrue);
      expect(game.config.showDebugOverlay, isTrue);
      expect(find.text('DEV DEBUG'), findsOneWidget);

      // Verify compact 800x400 Android landscape fits cleanly without RenderFlex overflow
      tester.view.physicalSize = const Size(800, 400);
      await tester.pump();
      expect(tester.takeException(), isNull);

      game.onDispose();
    });
  });
}
