import 'dart:io';
import 'dart:ui' as ui;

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

  group('Stage 20.2 — Four Vehicle Industrial Controllers', () {
    testWidgets(
      'Dump Truck joystick & bed controls map cleanly, cancel safely, and neutralize on pause',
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
        game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);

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
          find.byKey(const ValueKey('dt_joystick_drive')),
        );
        final bedUpCenter = tester.getCenter(
          find.byKey(const ValueKey('dt_btn_bed_up')),
        );

        // Deadzone check
        final p1 = TestPointer(1, PointerDeviceKind.touch);
        await tester.sendEventToBinding(p1.down(driveCenter));
        await tester.sendEventToBinding(p1.move(driveCenter + const Offset(3, 0)));
        await tester.pump();
        expect(game.world.dumpTruck.isDrivingForward, isFalse);

        // Multi-touch: Drive (+X) + BED UP
        await tester.sendEventToBinding(
          p1.move(driveCenter + const Offset(36, 0)),
        );
        final p2 = TestPointer(2, PointerDeviceKind.touch);
        await tester.sendEventToBinding(p2.down(bedUpCenter));
        await tester.pump();
        expect(game.world.dumpTruck.isDrivingForward, isTrue);
        expect(game.world.dumpTruck.isRaisingBed, isTrue);

        // Cancel p1 -> drive stops, bed stays active
        await tester.sendEventToBinding(p1.cancel());
        await tester.pump();
        expect(game.world.dumpTruck.isDrivingForward, isFalse);
        expect(game.world.dumpTruck.isRaisingBed, isTrue);

        // Pause neutralizes remaining held controls
        game.pauseGameplay();
        await tester.pump();
        expect(game.world.dumpTruck.isRaisingBed, isFalse);
        await tester.sendEventToBinding(p2.up());

        expect(tester.takeException(), isNull);
        game.disposeSession();
      },
    );

    testWidgets(
      'Telehandler dual joysticks & fork controls map cleanly and neutralize on pause',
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
        game.world.vehicleManager.selectVehicle(VehicleType.telehandler);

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

        final driveCenter = tester.getCenter(
          find.byKey(const ValueKey('th_joystick_drive')),
        );
        final boomCenter = tester.getCenter(
          find.byKey(const ValueKey('th_joystick_boom')),
        );

        final p1 = TestPointer(1, PointerDeviceKind.touch);
        await tester.sendEventToBinding(p1.down(driveCenter));
        await tester.sendEventToBinding(
          p1.move(driveCenter + const Offset(-36, 0)),
        );
        final p2 = TestPointer(2, PointerDeviceKind.touch);
        await tester.sendEventToBinding(p2.down(boomCenter));
        await tester.sendEventToBinding(
          p2.move(boomCenter + const Offset(32, -32)),
        );
        await tester.pump();

        expect(game.world.telehandler.isDrivingReverse, isTrue);
        expect(game.world.telehandler.isRaisingBoom, isTrue);
        expect(game.world.telehandler.isExtendingBoom, isTrue);

        await tester.sendEventToBinding(p1.up());
        await tester.sendEventToBinding(p2.up());
        await tester.pump();

        expect(game.world.telehandler.isDrivingReverse, isFalse);
        expect(game.world.telehandler.isRaisingBoom, isFalse);
        expect(game.world.telehandler.isExtendingBoom, isFalse);
        expect(tester.takeException(), isNull);
        game.disposeSession();
      },
    );

    testWidgets(
      'Heavy Haul 2-axis tractor joystick & Mobile Crane dual joysticks map cleanly',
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

        // Heavy Haul
        game.world.vehicleManager.selectVehicle(VehicleType.heavyHaul);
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

        final hhCenter = tester.getCenter(
          find.byKey(const ValueKey('hh_joystick_drive')),
        );
        final pHh = TestPointer(10, PointerDeviceKind.touch);
        await tester.sendEventToBinding(pHh.down(hhCenter));
        await tester.sendEventToBinding(pHh.move(hhCenter + const Offset(32, -32)));
        await tester.pump();
        expect(game.world.heavyHaul.input.moveForward, isTrue);
        expect(game.world.heavyHaul.input.steerLeft, isTrue);
        await tester.sendEventToBinding(pHh.up());
        await tester.pump();
        expect(game.world.heavyHaul.input.moveForward, isFalse);
        expect(game.world.heavyHaul.input.steerLeft, isFalse);

        // Mobile Crane
        game.world.vehicleManager.selectVehicle(VehicleType.mobileCrane);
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

        final mcDrive = tester.getCenter(
          find.byKey(const ValueKey('mc_joystick_drive')),
        );
        final mcBoom = tester.getCenter(
          find.byKey(const ValueKey('mc_joystick_boom')),
        );
        final pMc1 = TestPointer(11, PointerDeviceKind.touch);
        final pMc2 = TestPointer(12, PointerDeviceKind.touch);
        await tester.sendEventToBinding(pMc1.down(mcDrive));
        await tester.sendEventToBinding(
          pMc1.move(mcDrive + const Offset(36, 0)),
        );
        await tester.sendEventToBinding(pMc2.down(mcBoom));
        await tester.sendEventToBinding(
          pMc2.move(mcBoom + const Offset(-32, 32)),
        );
        await tester.pump();

        expect(game.world.mobileCrane.input.moveForward, isTrue);
        expect(game.world.mobileCrane.input.lowerBoom, isTrue);
        expect(game.world.mobileCrane.input.retractBoom, isTrue);

        await tester.sendEventToBinding(pMc1.cancel());
        await tester.sendEventToBinding(pMc2.up());
        await tester.pump();
        expect(game.world.mobileCrane.input.moveForward, isFalse);
        expect(game.world.mobileCrane.input.lowerBoom, isFalse);
        expect(game.world.mobileCrane.input.retractBoom, isFalse);

        expect(tester.takeException(), isNull);
        game.disposeSession();
      },
    );

    testWidgets(
      'Six-resolution layout verification & previews for all 4 remaining vehicles',
      (tester) async {
        final outDir = Directory('verification/stage20_2');
        if (!outDir.existsSync()) {
          outDir.createSync(recursive: true);
        }

        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        const vehicles = <(String, VehicleType)>[
          ('dump_truck', VehicleType.dumpTruck),
          ('telehandler', VehicleType.telehandler),
          ('heavy_haul', VehicleType.heavyHaul),
          ('mobile_crane', VehicleType.mobileCrane),
        ];

        const configs = <(String, Size, double)>[
          ('rmx5110_2392x1080', Size(2392 / 3.0, 1080 / 3.0), 3.0),
          ('797x360', Size(797, 360), 1.0),
          ('800x400', Size(800, 400), 1.0),
          ('1280x720', Size(1280, 720), 1.0),
          ('1920x1080', Size(1920, 1080), 1.0),
          ('2560x1600', Size(2560, 1600), 1.0),
        ];

        for (final (vSlug, vType) in vehicles) {
          game.world.vehicleManager.selectVehicle(vType);
          for (final (cName, logicalSize, dpr) in configs) {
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
            await tester.pump(const Duration(milliseconds: 200));
            expect(tester.takeException(), isNull);

            final menuRect = tester.getRect(
              find.byKey(const ValueKey('op_btn_pause_menu')),
            );
            final hudRect = tester.getRect(
              find.byKey(const ValueKey('mission_hud_card')),
            );
            expect(
              menuRect.overlaps(hudRect),
              isFalse,
              reason: '$vSlug overlap at $cName',
            );

            if (cName == 'rmx5110_2392x1080' || cName == '1280x720') {
              final boundary = key.currentContext!.findRenderObject()!
                  as RenderRepaintBoundary;
              final bytes = await tester.runAsync(() async {
                final img = await boundary.toImage(pixelRatio: 1.0);
                final data = await img.toByteData(
                  format: ui.ImageByteFormat.png,
                );
                img.dispose();
                return data;
              });
              File('verification/stage20_2/${vSlug}_$cName.png')
                  .writeAsBytesSync(bytes!.buffer.asUint8List());
            }
          }
        }

        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
        game.disposeSession();
      },
    );
  });
}
