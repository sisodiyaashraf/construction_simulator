import 'dart:io';

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/models/excavator_component_metadata.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/world/terrain/terrain_component.dart';
import 'package:construction_simulator/game/world/terrain/terrain_config.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/cache.dart';
import 'package:flame/game.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  Future<ExcavatorComponent> createRealExcavator(
    ExcavatorOperatorInput input, {
    double moveSpeed = GameConstants.defaultMoveSpeed,
  }) async {
    final repo = GameAssetRepository();
    final images = Images();
    await repo.preloadAssets(images);
    final manifest = ExcavatorComponentsManifest.parseJson(
      File(GameAssetRepository.componentManifestAssetPath).readAsStringSync(),
    );
    final sprites = repo.getComponentSprites(images);
    final ex = ExcavatorComponent(
      realVisualSprite: sprites.fallbackIllustration,
      componentSprites: sprites,
      manifest: manifest,
      operatorInput: input,
      moveSpeed: moveSpeed,
    );
    await ex.onLoad();
    return ex;
  }

  group('Stage 15.3.4 Track & Wheel Animation Tests', () {
    test('FWD advances track & sprockets; REV reverses them; stopping halts motion',
        () async {
      final input = ExcavatorOperatorInput();
      final ex = await createRealExcavator(input);

      expect(ex.undercarriage.trackDistancePx, 0.0);
      expect(ex.undercarriage.sprocketAngleRad, 0.0);
      expect(ex.undercarriage.rollerAngleRad, 0.0);
      expect(ex.undercarriage.currentBeltSpeedPx, 0.0);

      final startPose = ex.rigPose;

      // Forward motion
      input.setAction(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 30; i++) {
        ex.update(1.0 / 60.0);
      }
      final fwdDist = ex.undercarriage.trackDistancePx;
      final fwdSprocket = ex.undercarriage.sprocketAngleRad;
      final fwdRoller = ex.undercarriage.rollerAngleRad;
      expect(fwdDist, greaterThan(20.0));
      expect(fwdSprocket, greaterThan(0.5));
      expect(fwdRoller, greaterThan(1.0));
      expect(ex.undercarriage.currentBeltSpeedPx, greaterThan(50.0));
      // Track animation never alters cabin/boom/stick/bucket joint angles
      expect(ex.rigPose, startPose);

      // Release -> decelerates to complete halt, then belt speed & distance stay locked
      input.setAction(OperatorControlAction.moveForward, false);
      for (int i = 0; i < 60; i++) {
        ex.update(1.0 / 60.0);
      }
      expect(ex.currentVelocityX, 0.0);
      expect(ex.undercarriage.currentBeltSpeedPx, 0.0);
      final stoppedDist = ex.undercarriage.trackDistancePx;
      final stoppedSprocket = ex.undercarriage.sprocketAngleRad;
      for (int i = 0; i < 20; i++) {
        ex.update(1.0 / 60.0);
      }
      expect(ex.undercarriage.trackDistancePx, stoppedDist);
      expect(ex.undercarriage.sprocketAngleRad, stoppedSprocket);

      // Reverse moves belt & sprockets in opposite direction
      input.setAction(OperatorControlAction.moveReverse, true);
      for (int i = 0; i < 45; i++) {
        ex.update(1.0 / 60.0);
      }
      expect(ex.undercarriage.trackDistancePx, lessThan(stoppedDist - 30.0));
      expect(ex.undercarriage.sprocketAngleRad, lessThan(stoppedSprocket - 0.8));
      expect(ex.undercarriage.currentBeltSpeedPx, lessThan(-50.0));
      expect(ex.rigPose, startPose);
    });

    test('Track belt animation speed responds proportionally to vehicle speed',
        () async {
      final slowInput = ExcavatorOperatorInput()
        ..setAction(OperatorControlAction.moveForward, true);
      final fastInput = ExcavatorOperatorInput()
        ..setAction(OperatorControlAction.moveForward, true);

      final slowEx = await createRealExcavator(slowInput, moveSpeed: 90.0);
      final fastEx = await createRealExcavator(fastInput, moveSpeed: 220.0);

      for (int i = 0; i < 60; i++) {
        slowEx.update(1.0 / 60.0);
        fastEx.update(1.0 / 60.0);
      }

      expect(
        fastEx.undercarriage.currentBeltSpeedPx,
        greaterThan(slowEx.undercarriage.currentBeltSpeedPx * 1.8),
      );
      expect(
        fastEx.undercarriage.trackDistancePx,
        greaterThan(slowEx.undercarriage.trackDistancePx * 1.8),
      );
    });
  });

  group('Stage 15.3.4 Natural Rounded Digging, Stroke & Capacity Tests', () {
    test('Rounded bucket excavation forms smooth curved U-trench without sharp spikes',
        () {
      const cfg = TerrainConfig(
        sampleSpacing: 8.0,
        maxDigDepth: 95.0,
        deformationRadius: 46.0,
        maxSamplesPerUpdate: 20,
      );
      final terrain = TerrainComponent(config: cfg);
      terrain.updateTerrainForViewport(
        cameraCenterX: 0.0,
        viewportWidth: 1280.0,
        excavatorX: 0.0,
        force: true,
      );

      // Bucket outside soil -> zero removal
      final airRes = terrain.digWithBucket(
        bucketTipWorld: Vector2(200.0, cfg.baseGroundY - 25.0),
        bucketCollisionBoundsWorld: Rect.fromCenter(
          center: Offset(200.0, cfg.baseGroundY - 30.0),
          width: 40.0,
          height: 30.0,
        ),
        dt: 0.02,
      );
      expect(airRes.validDig, isFalse);
      expect(airRes.removedVolume, 0.0);

      // Sweeping horizontal digging stroke produces wide smooth rounded bowl
      Vector2? prevTip;
      double totalRemoved = 0.0;
      for (int i = 0; i < 24; i++) {
        final tip = Vector2(220.0 - i * 3.0, cfg.baseGroundY + 38.0);
        final res = terrain.digWithBucket(
          bucketTipWorld: tip,
          previousBucketTipWorld: prevTip,
          bucketCollisionBoundsWorld: Rect.fromCenter(
            center: Offset(tip.x, tip.y - 6.0),
            width: 36.0,
            height: 28.0,
          ),
          dt: 0.03,
          curlDeltaDeg: 1.5,
        );
        totalRemoved += res.removedVolume;
        prevTip = tip;
      }

      expect(totalRemoved, greaterThan(500.0));

      // Verify smooth neighbor transitions across trench (no jagged vertical cliffs)
      double maxStepSlope = 0.0;
      int excavatedWidthSamples = 0;
      for (double x = 100.0; x < 280.0; x += cfg.sampleSpacing) {
        final h0 = terrain.getGroundHeightAt(x);
        final h1 = terrain.getGroundHeightAt(x + cfg.sampleSpacing);
        if (h0 > cfg.baseGroundY + 2.0) excavatedWidthSamples++;
        final diff = (h1 - h0).abs();
        if (diff > maxStepSlope) maxStepSlope = diff;
      }
      expect(excavatedWidthSamples, greaterThanOrEqualTo(12));
      expect(maxStepSlope, lessThanOrEqualTo(cfg.sampleSpacing * 1.15));
    });

    testWidgets(
        'Bucket curling & stroke dig progressively, cap at remaining capacity, stop at full, and conserve soil',
        (WidgetTester tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
        config: const GameConfig(
          showDebugOverlay: false,
          showOperatorControls: false,
          bucketCapacity: 320.0,
          bucketDumpRate: 1200.0,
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
      await tester.runAsync(() => game.world.excavator.onLoad());

      final ex = game.world.excavator;
      final terrain = game.world.terrain;

      // Penetration alone without DIG removes zero soil
      for (int i = 0; i < 15; i++) {
        game.update(0.02);
      }
      expect(ex.bucketSoil.currentVolume, 0.0);
      expect(terrain.deformationStore.totalExcavatedVolume, 0.0);

      // Progressive stroke + curl fills empty bucket without exceeding capacity
      game.setOperatorControl(OperatorControlAction.dig, true);
      game.setOperatorControl(OperatorControlAction.bucketCurl, true);
      game.setOperatorControl(OperatorControlAction.stickRetract, true);

      double prevVol = 0.0;
      int progressSteps = 0;
      for (int i = 0; i < 60 && !ex.bucketSoil.isFull; i++) {
        game.update(0.025);
        if (ex.bucketSoil.currentVolume > prevVol) {
          progressSteps++;
          prevVol = ex.bucketSoil.currentVolume;
        }
        expect(ex.bucketSoil.currentVolume, lessThanOrEqualTo(320.0 + 1e-6));
        expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-3), isTrue);
      }
      expect(progressSteps, greaterThanOrEqualTo(2));
      expect(ex.bucketSoil.isFull, isTrue);

      // Full bucket stops digging completely even on untouched terrain
      game.setOperatorControl(OperatorControlAction.bucketCurl, false);
      game.setOperatorControl(OperatorControlAction.stickRetract, false);
      game.setOperatorControl(OperatorControlAction.moveForward, true);
      for (int i = 0; i < 30; i++) {
        game.update(0.02);
      }
      game.setOperatorControl(OperatorControlAction.moveForward, false);

      final excavatedAtFull = terrain.deformationStore.totalExcavatedVolume;
      for (int i = 0; i < 20; i++) {
        game.update(0.02);
        expect(game.world.lastRemovedVolumePerUpdate, 0.0);
      }
      expect(
        terrain.deformationStore.totalExcavatedVolume,
        closeTo(excavatedAtFull, 1e-9),
      );
      expect(game.world.getSoilAccounting().isConserved(tolerance: 1e-3), isTrue);

      game.onDispose();
    });
  });

  group('Stage 15.3.4 Compact Operator UI Layout & SafeArea Tests', () {
    for (final screenSize in const [
      Size(1280, 720), // Standard 16:9
      Size(797, 360), // RMX5110 20:9 logical dp
      Size(800, 400), // Compact landscape
    ]) {
      testWidgets(
          'All operator controls fit within SafeArea without overlap on ${screenSize.width.toInt()}x${screenSize.height.toInt()}',
          (WidgetTester tester) async {
        tester.view.physicalSize = screenSize;
        tester.view.devicePixelRatio = 1.0;
        tester.view.padding = const FakeViewPadding(left: 24, right: 16);
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
          tester.view.resetPadding();
        });

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
          config: const GameConfig(
            showDebugOverlay: false,
            showOperatorControls: true,
          ),
        );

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

        const controlKeys = [
          'op_btn_reset_pose',
          'op_btn_cam_follow',
          'op_btn_mode_toggle',
          'exc_joystick_drive',
          'exc_joystick_boom_stick',
          'op_btn_dig',
          'op_btn_dump',
          'op_btn_cabin_left',
          'op_btn_cabin_right',
          'op_btn_bucket_open',
          'op_btn_bucket_curl',
        ];

        final rects = <String, Rect>{};
        for (final keyName in controlKeys) {
          final finder = find.byKey(ValueKey(keyName));
          expect(finder, findsOneWidget, reason: 'Missing $keyName');
          final rect = tester.getRect(finder);
          // Safe area bounds check
          expect(rect.left, greaterThanOrEqualTo(24.0 - 0.5));
          expect(rect.right, lessThanOrEqualTo(screenSize.width - 16.0 + 0.5));
          expect(rect.top, greaterThanOrEqualTo(0.0));
          expect(rect.bottom, lessThanOrEqualTo(screenSize.height + 0.5));
          rects[keyName] = rect;
        }

        // Pairwise zero-overlap check
        final keys = rects.keys.toList();
        for (int i = 0; i < keys.length; i++) {
          for (int j = i + 1; j < keys.length; j++) {
            final a = rects[keys[i]]!;
            final b = rects[keys[j]]!;
            expect(
              a.overlaps(b),
              isFalse,
              reason: '${keys[i]} overlapped ${keys[j]} on $screenSize',
            );
          }
        }

        // Center playable window between Drive joystick and DIG must stay unobstructed
        final fwdRight = rects['exc_joystick_drive']!.right;
        final digLeft = rects['op_btn_dig']!.left;
        expect(digLeft - fwdRight, greaterThan(220.0));

        // Multi-touch pointer safety: hold Drive (+X) + Boom (-Y) simultaneously & cancel one
        final p1 = TestPointer(1, PointerDeviceKind.touch);
        final p2 = TestPointer(2, PointerDeviceKind.touch);
        await tester.sendEventToBinding(p1.down(rects['exc_joystick_drive']!.center));
        await tester.sendEventToBinding(
          p1.move(rects['exc_joystick_drive']!.center + const Offset(36, 0)),
        );
        await tester.sendEventToBinding(
          p2.down(rects['exc_joystick_boom_stick']!.center),
        );
        await tester.sendEventToBinding(
          p2.move(rects['exc_joystick_boom_stick']!.center + const Offset(0, -36)),
        );
        await tester.pump();
        expect(game.operatorInput.moveForward, isTrue);
        expect(game.operatorInput.boomRaise, isTrue);

        await tester.sendEventToBinding(p1.cancel());
        await tester.pump();
        expect(game.operatorInput.moveForward, isFalse);
        expect(game.operatorInput.boomRaise, isTrue);

        await tester.sendEventToBinding(p2.up());
        await tester.pump();
        expect(game.operatorInput.boomRaise, isFalse);

        game.onDispose();
      });
    }
  });
}
