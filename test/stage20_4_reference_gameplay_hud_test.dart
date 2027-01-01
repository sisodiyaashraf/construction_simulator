import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/game/components/ui/mechanical_console.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.4 — Reference-Faithful Four-Panel Industrial HUD & Console', () {
    testWidgets(
      'All 4 panels render cleanly for all 5 active vehicles without overlap at RMX5110',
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

        const vehicles = [
          (VehicleType.excavator, 'op_btn_forward', 'op_btn_dig'),
          (VehicleType.dumpTruck, 'dt_btn_forward', 'dt_btn_bed_up'),
          (VehicleType.telehandler, 'th_btn_forward', 'th_btn_boom_up'),
          (VehicleType.heavyHaul, 'hh_btn_forward', 'hh_btn_ramp_dn'),
          (VehicleType.mobileCrane, 'mc_btn_forward', 'mc_btn_boom_up'),
        ];

        for (final (type, driveKey, actionKey) in vehicles) {
          game.world.vehicleManager.selectVehicle(type);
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

          expect(find.byType(ChamferedConsoleFrame), findsWidgets);
          expect(find.byKey(const ValueKey('mission_hud_card')), findsOneWidget);
          expect(find.byKey(const ValueKey('panel02_side_map')), findsOneWidget);
          expect(find.byKey(ValueKey(driveKey)), findsOneWidget);
          expect(find.byKey(ValueKey(actionKey)), findsOneWidget);

          final menuRect = tester.getRect(
            find.byKey(const ValueKey('op_btn_pause_menu')),
          );
          final panel01Rect = tester.getRect(
            find.byKey(const ValueKey('mission_hud_card')),
          );
          final panel02Rect = tester.getRect(
            find.byKey(const ValueKey('mission_hud_top_status')),
          );
          final driveRect = tester.getRect(find.byKey(ValueKey(driveKey)));
          final actionRect = tester.getRect(find.byKey(ValueKey(actionKey)));

          expect(menuRect.overlaps(panel01Rect), isFalse);
          expect(menuRect.overlaps(panel02Rect), isFalse);
          expect(panel01Rect.overlaps(driveRect), isFalse);
          expect(driveRect.overlaps(actionRect), isFalse);
          expect(tester.takeException(), isNull);
        }

        game.disposeSession();
      },
    );

    testWidgets(
      'MechanicalHoldButton supports multi-touch, cancel, and pause neutralization',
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
        game.world.vehicleManager.selectVehicle(VehicleType.excavator);

        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              body: Stack(
                children: [
                  OperatorControlsOverlayWidget(game: game),
                  MissionHudOverlayWidget(game: game),
                ],
              ),
            ),
          ),
        );
        await tester.pump();

        final p1 = TestPointer(1, PointerDeviceKind.touch);
        final p2 = TestPointer(2, PointerDeviceKind.touch);
        await tester.sendEventToBinding(
          p1.down(tester.getCenter(find.byKey(const ValueKey('op_btn_forward')))),
        );
        await tester.sendEventToBinding(
          p2.down(tester.getCenter(find.byKey(const ValueKey('op_btn_boom_up')))),
        );
        await tester.pump();

        expect(game.operatorInput.moveForward, isTrue);
        expect(game.operatorInput.boomRaise, isTrue);

        await tester.sendEventToBinding(p1.cancel());
        await tester.pump();
        expect(game.operatorInput.moveForward, isFalse);
        expect(game.operatorInput.boomRaise, isTrue);

        game.pauseGameplay();
        await tester.pump();
        expect(game.operatorInput.boomRaise, isFalse);
        await tester.sendEventToBinding(p2.up());
        expect(tester.takeException(), isNull);
        game.disposeSession();
      },
    );

    testWidgets(
      'Six-resolution layout verification & Stage 20.4 PNG previews',
      (tester) async {
        final outDir = Directory('verification/stage20_4');
        outDir.createSync(recursive: true);

        const viewports = [
          ('797x360', Size(797, 360), 1.0),
          ('800x400', Size(800, 400), 1.0),
          ('1280x720', Size(1280, 720), 1.0),
          ('1920x1080', Size(1920, 1080), 1.0),
          ('rmx5110_2392x1080', Size(2392, 1080), 3.0),
          ('2560x1600', Size(2560, 1600), 1.0),
        ];

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        for (final (label, phys, dpr) in viewports) {
          tester.view.physicalSize = phys;
          tester.view.devicePixelRatio = dpr;
          final logical = Size(phys.width / dpr, phys.height / dpr);

          game.world.vehicleManager.selectVehicle(VehicleType.excavator);
          final boundaryKey = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              home: MediaQuery(
                data: MediaQueryData(size: logical, devicePixelRatio: dpr),
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: Scaffold(
                    backgroundColor: const Color(0xFF10151C),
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
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 320));
          expect(tester.takeException(), isNull, reason: 'Overflow on $label');

          if (label == 'rmx5110_2392x1080' || label == '1280x720') {
            await tester.runAsync(() async {
              final ro = boundaryKey.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
              final img = await ro.toImage(pixelRatio: 1.0);
              final bd = await img.toByteData(format: ui.ImageByteFormat.png);
              await File('${outDir.path}/excavator_$label.png')
                  .writeAsBytes(bd!.buffer.asUint8List());
            });
          }
        }

        // Capture all remaining 4 vehicles at RMX5110
        tester.view.physicalSize = const Size(2392, 1080);
        tester.view.devicePixelRatio = 3.0;
        const rmxLogical = Size(2392 / 3.0, 1080 / 3.0);

        for (final (type, slug) in [
          (VehicleType.dumpTruck, 'dump_truck'),
          (VehicleType.telehandler, 'telehandler'),
          (VehicleType.heavyHaul, 'heavy_haul'),
          (VehicleType.mobileCrane, 'mobile_crane'),
        ]) {
          game.world.vehicleManager.selectVehicle(type);
          final boundaryKey = GlobalKey();
          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              home: MediaQuery(
                data: const MediaQueryData(
                  size: rmxLogical,
                  devicePixelRatio: 3.0,
                ),
                child: RepaintBoundary(
                  key: boundaryKey,
                  child: Scaffold(
                    backgroundColor: const Color(0xFF10151C),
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
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 320));
          expect(tester.takeException(), isNull, reason: 'Overflow on $slug');

          await tester.runAsync(() async {
            final ro = boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final img = await ro.toImage(pixelRatio: 1.0);
            final bd = await img.toByteData(format: ui.ImageByteFormat.png);
            await File('${outDir.path}/${slug}_rmx5110_2392x1080.png')
                .writeAsBytes(bd!.buffer.asUint8List());
          });
        }

        // Also capture collapsed Panel 01 at RMX5110
        game.world.vehicleManager.selectVehicle(VehicleType.excavator);
        final collapsedKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            debugShowCheckedModeBanner: false,
            home: MediaQuery(
              data: const MediaQueryData(
                size: rmxLogical,
                devicePixelRatio: 3.0,
              ),
              child: RepaintBoundary(
                key: collapsedKey,
                child: Scaffold(
                  backgroundColor: const Color(0xFF10151C),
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
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 320));
        await tester.tap(find.byKey(const ValueKey('mission_btn_toggle_hud')));
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 320));
        expect(tester.takeException(), isNull);
        await tester.runAsync(() async {
          final ro = collapsedKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final img = await ro.toImage(pixelRatio: 1.0);
          final bd = await img.toByteData(format: ui.ImageByteFormat.png);
          await File('${outDir.path}/excavator_collapsed_rmx5110.png')
              .writeAsBytes(bd!.buffer.asUint8List());
        });

        game.disposeSession();
      },
    );
  });
}
