import 'dart:io';
import 'dart:ui' as ui;
import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:construction_simulator/game/components/ui/debug_overlay.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/systems/input/excavator_operator_input.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  testWidgets(
      'Renders 1280x720 landscape Operator Mode & Developer Debug Mode across infinite terrain boundary',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final boundaryKey = GlobalKey();
    final game = ConstructionGame(
      config: const GameConfig(
        showDebugOverlay: false,
        developerDebugMode: false,
        showOperatorControls: true,
        cameraFollowEnabled: true,
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: RepaintBoundary(
            key: boundaryKey,
            child: GameWidget<ConstructionGame>(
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
      ),
    );

    // Wait for async asset preloading, manifest parsing & world mount
    for (int i = 0; i < 180 && !game.world.isReady; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(game.world.isReady, isTrue);
    expect(game.world.excavator.isUsingRealComponents, isTrue);

    final outDir = Directory(
      r'C:\Users\sk\.gemini\antigravity\brain\1f765353-5eba-4020-85b8-54bc34eab778\scratch\flutter_renders',
    );
    outDir.createSync(recursive: true);

    Future<void> capture(String filename) async {
      await tester.pump();
      await tester.runAsync(() async {
        final ro =
            boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await ro.toImage(pixelRatio: 1.0);
        final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${outDir.path}${Platform.pathSeparator}$filename')
            .writeAsBytesSync(byteData!.buffer.asUint8List());
      });
    }

    // Drive forward across Segment #0 -> Segment #1 boundary (~X = +900) so screenshot proves zero horizontal seams
    game.setOperatorControl(OperatorControlAction.moveForward, true);
    for (int i = 0; i < 420; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    game.setOperatorControl(OperatorControlAction.moveForward, false);
    for (int i = 0; i < 45; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }

    // 1. Stage 15.1 Operator Mode across extended continuous terrain (no debug HUD)
    await capture('stage15_1_terrain_operator_mode.png');

    // 2. Switch to Developer Debug Mode with Terrain Segment boundaries, Pivots, Hydraulics, Tip & Reach Envelope
    game.updateConfig(
      game.config.copyWith(
        developerDebugMode: true,
        showDebugOverlay: true,
        showTerrainDebug: true,
        showDebugPivots: true,
        showHydraulicMarkers: true,
        showBucketTipMarker: true,
        showBucketCollisionBounds: true,
        showReachEnvelope: true,
        showGroundContact: true,
        showRiggingDebugInfo: true,
        rigPose: const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: -50.0,
          stickAngleDeg: 85.0,
          bucketAngleDeg: 55.0,
        ),
      ),
    );
    await capture('stage15_1_terrain_developer_debug.png');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    game.onDispose();
  });

  testWidgets(
      'Renders 1280x720 Stage 15.2 before-digging, after-digging Operator Mode, and Digging Developer Debug Mode',
      (WidgetTester tester) async {
    tester.view.physicalSize = const Size(1280, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(() {
      tester.view.resetPhysicalSize();
      tester.view.resetDevicePixelRatio();
    });

    final boundaryKey = GlobalKey();
    final game = ConstructionGame(
      config: const GameConfig(
        showDebugOverlay: false,
        developerDebugMode: false,
        showOperatorControls: true,
        cameraFollowEnabled: true,
        rigPose: ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: 15.0,
          stickAngleDeg: 82.0,
          bucketAngleDeg: 15.0,
        ),
      ),
    );

    await tester.pumpWidget(
      MaterialApp(
        debugShowCheckedModeBanner: false,
        home: Scaffold(
          body: RepaintBoundary(
            key: boundaryKey,
            child: GameWidget<ConstructionGame>(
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
      ),
    );

    for (int i = 0; i < 180 && !game.world.isReady; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 25)),
      );
      await tester.pump(const Duration(milliseconds: 16));
    }
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 50));

    expect(game.world.isReady, isTrue);
    expect(game.world.excavator.isUsingRealComponents, isTrue);

    final outDir = Directory(
      r'C:\Users\sk\.gemini\antigravity\brain\1f765353-5eba-4020-85b8-54bc34eab778\scratch\flutter_renders',
    );
    outDir.createSync(recursive: true);

    Future<void> capture(String filename) async {
      await tester.pump();
      await tester.runAsync(() async {
        final ro =
            boundaryKey.currentContext!.findRenderObject()! as RenderRepaintBoundary;
        final img = await ro.toImage(pixelRatio: 1.0);
        final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
        File('${outDir.path}${Platform.pathSeparator}$filename')
            .writeAsBytesSync(byteData!.buffer.asUint8List());
      });
    }

    // 1. Before-digging baseline screenshot (bucket lowered over undisturbed flat grade)
    await capture('stage15_2_before_dig.png');

    // 2. Hold DIG while sweeping bucket through soil into a smooth curved trench
    game.setOperatorControl(OperatorControlAction.dig, true);
    for (int i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    game.setOperatorControl(OperatorControlAction.stickRetract, true);
    for (int i = 0; i < 36; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    game.setOperatorControl(OperatorControlAction.stickRetract, false);
    game.setOperatorControl(OperatorControlAction.bucketCurl, true);
    for (int i = 0; i < 24; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    game.setOperatorControl(OperatorControlAction.bucketCurl, false);
    game.setOperatorControl(OperatorControlAction.dig, false);

    // Raise boom slightly so excavated trench is completely unobstructed in Operator Mode
    game.setOperatorControl(OperatorControlAction.boomRaise, true);
    for (int i = 0; i < 22; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    game.setOperatorControl(OperatorControlAction.boomRaise, false);
    await tester.pump(const Duration(milliseconds: 16));

    // 3. After-digging Operator Mode screenshot
    await capture('stage15_2_after_dig_operator.png');

    // 4. Developer Debug Mode screenshot showing Bucket Tip, Collision Bounds, Deformation Radius & Modified Samples
    game.updateConfig(
      game.config.copyWith(
        developerDebugMode: true,
        showDebugOverlay: true,
        showTerrainDebug: true,
        showDiggingDebug: true,
        showBucketTipMarker: true,
        showBucketCollisionBounds: true,
        showDebugPivots: true,
        showGroundContact: true,
      ),
    );
    for (int i = 0; i < 8; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await capture('stage15_2_dig_developer_debug.png');

    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    game.onDispose();
  });
}
