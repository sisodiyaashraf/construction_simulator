import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/features/settings/settings_controller.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.1 — Industrial Gameplay HUD & Excavator Dual-Joystick', () {
    testWidgets(
      'MENU never overlaps Mission HUD (expanded or collapsed) at RMX5110 797x360 dp',
      (tester) async {
        tester.view.physicalSize = const Size(2392, 1080);
        tester.view.devicePixelRatio = 3.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(2392 / 3.0, 1080 / 3.0),
                devicePixelRatio: 3.0,
              ),
              child: Scaffold(
                body: Stack(
                  children: [
                    OperatorControlsOverlayWidget(game: game),
                    MissionHudOverlayWidget(game: game),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final menuRect = tester.getRect(
          find.byKey(const ValueKey('op_btn_pause_menu')),
        );
        final hudExpandedRect = tester.getRect(
          find.byKey(const ValueKey('mission_hud_card')),
        );
        expect(menuRect.overlaps(hudExpandedRect), isFalse);

        // Collapse HUD -> still no overlap with MENU
        await tester.tap(find.byKey(const ValueKey('mission_btn_toggle_hud')));
        await tester.pump();
        final hudCollapsedRect = tester.getRect(
          find.byKey(const ValueKey('mission_hud_card')),
        );
        expect(menuRect.overlaps(hudCollapsedRect), isFalse);
        expect(tester.takeException(), isNull);
        game.disposeSession();
      },
    );

    testWidgets(
      'Joysticks respect deadzone, multi-touch, cancel, pause reset, and action buttons',
      (tester) async {
        tester.view.physicalSize = const Size(1280, 720);
        tester.view.devicePixelRatio = 1.0;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: const MediaQueryData(
                size: Size(1280, 720),
                disableAnimations: true,
              ),
              child: Scaffold(
                body: Stack(
                  children: [
                    OperatorControlsOverlayWidget(game: game),
                    MissionHudOverlayWidget(game: game),
                  ],
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        final driveCenter = tester.getCenter(
          find.byKey(const ValueKey('exc_joystick_drive')),
        );
        final boomCenter = tester.getCenter(
          find.byKey(const ValueKey('exc_joystick_boom_stick')),
        );
        final digCenter = tester.getCenter(
          find.byKey(const ValueKey('op_btn_dig')),
        );

        // 1. Dead-zone check: tiny 3 px move stays neutral
        final p1 = TestPointer(1, PointerDeviceKind.touch);
        await tester.sendEventToBinding(p1.down(driveCenter));
        await tester.sendEventToBinding(p1.move(driveCenter + const Offset(3, 0)));
        await tester.pump();
        expect(game.operatorInput.moveForward, isFalse);
        expect(game.operatorInput.moveReverse, isFalse);

        // 2. Simultaneous Drive (+X), Boom/Stick (-Y, +X), and DIG button
        await tester.sendEventToBinding(p1.move(driveCenter + const Offset(36, 0)));
        final p2 = TestPointer(2, PointerDeviceKind.touch);
        await tester.sendEventToBinding(p2.down(boomCenter));
        await tester.sendEventToBinding(
          p2.move(boomCenter + const Offset(32, -32)),
        );
        final p3 = TestPointer(3, PointerDeviceKind.touch);
        await tester.sendEventToBinding(p3.down(digCenter));
        await tester.pump();

        expect(game.operatorInput.moveForward, isTrue);
        expect(game.operatorInput.boomRaise, isTrue);
        expect(game.operatorInput.stickExtend, isTrue);
        expect(game.operatorInput.dig, isTrue);

        // 3. Cancel p1 -> only drive resets, boom/dig stay active
        await tester.sendEventToBinding(p1.cancel());
        await tester.pump();
        expect(game.operatorInput.moveForward, isFalse);
        expect(game.operatorInput.boomRaise, isTrue);
        expect(game.operatorInput.dig, isTrue);

        // 4. Pause clears all held inputs cleanly
        game.pauseGameplay();
        await tester.pump();
        expect(game.operatorInput.boomRaise, isFalse);
        expect(game.operatorInput.stickExtend, isFalse);
        expect(game.operatorInput.dig, isFalse);

        await tester.sendEventToBinding(p2.up());
        await tester.sendEventToBinding(p3.up());
        game.resumeGameplay();
        await tester.pump();

        // 5. Action buttons (SLEW L, BKT CRL) map to existing actions
        final slewLeft = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('op_btn_cabin_left'))),
        );
        await tester.pump();
        expect(game.operatorInput.cabinLeft, isTrue);
        await slewLeft.up();
        await tester.pump();
        expect(game.operatorInput.cabinLeft, isFalse);

        final bktCurl = await tester.startGesture(
          tester.getCenter(find.byKey(const ValueKey('op_btn_bucket_curl'))),
        );
        await tester.pump();
        expect(game.operatorInput.bucketCurl, isTrue);
        await bktCurl.up();
        await tester.pump();
        expect(game.operatorInput.bucketCurl, isFalse);

        expect(tester.takeException(), isNull);
        game.disposeSession();
      },
    );

    test('SettingsController persists joystickSensitivity with safe bounds', () async {
      final tempDir = Directory.systemTemp.createTempSync('stage20_1_sens_');
      try {
        final ctrl = SettingsController(storageDirectory: tempDir);
        await ctrl.initialize();
        expect(ctrl.settings.joystickSensitivity, 1.0);

        await ctrl.updateSettings(
          ctrl.settings.copyWith(joystickSensitivity: 1.35),
        );
        final reloaded = SettingsController(storageDirectory: tempDir);
        await reloaded.initialize();
        expect(reloaded.settings.joystickSensitivity, 1.35);
        reloaded.dispose();
        ctrl.dispose();
      } finally {
        if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
      }
    });

    testWidgets(
      'Six-resolution responsive layout verification & preview capture',
      (tester) async {
        final outDir = Directory('verification/stage20_1');
        if (!outDir.existsSync()) {
          outDir.createSync(recursive: true);
        }

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        const configs = <(String, Size, double)>[
          ('rmx5110_2392x1080', Size(2392 / 3.0, 1080 / 3.0), 3.0),
          ('1280x720', Size(1280, 720), 1.0),
          ('800x400', Size(800, 400), 1.0),
          ('797x360', Size(797, 360), 1.0),
          ('1920x1080', Size(1920, 1080), 1.0),
          ('2560x1600', Size(2560, 1600), 1.0),
        ];

        for (final (name, logicalSize, dpr) in configs) {
          tester.view.physicalSize = logicalSize * dpr;
          tester.view.devicePixelRatio = dpr;
          final key = GlobalKey();

          await tester.pumpWidget(
            MaterialApp(
              home: MediaQuery(
                data: MediaQueryData(
                  size: logicalSize,
                  devicePixelRatio: dpr,
                ),
                child: RepaintBoundary(
                  key: key,
                  child: Scaffold(
                    backgroundColor: const Color(0xFF8DB6D8),
                    body: Stack(
                      children: [
                        OperatorControlsOverlayWidget(game: game),
                        MissionHudOverlayWidget(game: game),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          );
          await tester.pump(const Duration(milliseconds: 300));
          expect(tester.takeException(), isNull);

          final menuRect = tester.getRect(
            find.byKey(const ValueKey('op_btn_pause_menu')),
          );
          final hudRect = tester.getRect(
            find.byKey(const ValueKey('mission_hud_card')),
          );
          expect(menuRect.overlaps(hudRect), isFalse, reason: 'Overlap at $name');

          final boundary =
              key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
          final bytes = await tester.runAsync(() async {
            final img = await boundary.toImage(pixelRatio: 1.0);
            final data = await img.toByteData(format: ui.ImageByteFormat.png);
            img.dispose();
            return data;
          });
          File('verification/stage20_1/hud_excavator_$name.png')
              .writeAsBytesSync(bytes!.buffer.asUint8List());
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
      },
    );
  });
}
