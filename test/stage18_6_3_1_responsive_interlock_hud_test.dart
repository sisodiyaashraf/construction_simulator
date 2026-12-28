import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

class _HudViewportCase {
  const _HudViewportCase({
    required this.name,
    required this.slug,
    required this.size,
    required this.devicePixelRatio,
    required this.textScale,
    required this.vehicle,
    required this.expectedWarning,
  });

  final String name;
  final String slug;
  final Size size;
  final double devicePixelRatio;
  final double textScale;
  final VehicleType vehicle;
  final String expectedWarning;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const cases = <_HudViewportCase>[
    _HudViewportCase(
      name: 'Target device 2392x1080 (Dump Truck bed warning)',
      slug: '01_2392x1080_dump_truck_bed',
      size: Size(2392, 1080),
      devicePixelRatio: 1.0,
      textScale: 1.0,
      vehicle: VehicleType.dumpTruck,
      expectedWarning: 'LOWER DUMP BED BEFORE DRIVING',
    ),
    _HudViewportCase(
      name: 'Standard HD 1280x720 (Telehandler outrigger warning)',
      slug: '02_1280x720_telehandler_outrigger',
      size: Size(1280, 720),
      devicePixelRatio: 1.5,
      textScale: 1.0,
      vehicle: VehicleType.telehandler,
      expectedWarning: 'RETRACT OUTRIGGERS BEFORE DRIVING',
    ),
    _HudViewportCase(
      name: 'Compact 800x400 (Mobile Crane outrigger warning)',
      slug: '03_800x400_mobile_crane_outrigger',
      size: Size(800, 400),
      devicePixelRatio: 2.0,
      textScale: 1.0,
      vehicle: VehicleType.mobileCrane,
      expectedWarning: 'RETRACT OUTRIGGERS BEFORE DRIVING',
    ),
    _HudViewportCase(
      name: 'Very compact 797x360 (Heavy Haul ramp warning)',
      slug: '04_797x360_heavy_haul_ramps',
      size: Size(797, 360),
      devicePixelRatio: 3.0,
      textScale: 1.0,
      vehicle: VehicleType.heavyHaul,
      expectedWarning: 'RAISE RAMPS BEFORE MOVING',
    ),
    _HudViewportCase(
      name: 'Full HD 1920x1080 (Heavy Haul cargo warning)',
      slug: '05_1920x1080_heavy_haul_cargo',
      size: Size(1920, 1080),
      devicePixelRatio: 2.0,
      textScale: 1.0,
      vehicle: VehicleType.heavyHaul,
      expectedWarning: 'SECURE CARGO BEFORE MOVING',
    ),
    _HudViewportCase(
      name: 'Tablet landscape 2560x1600 (Dump Truck bed warning, 1.35x text)',
      slug: '06_2560x1600_tablet_large_text',
      size: Size(2560, 1600),
      devicePixelRatio: 2.0,
      textScale: 1.35,
      vehicle: VehicleType.dumpTruck,
      expectedWarning: 'LOWER DUMP BED BEFORE DRIVING',
    ),
    _HudViewportCase(
      name: 'Very compact 797x360 with 1.35x enlarged text (Mobile Crane)',
      slug: '07_797x360_large_text_crane',
      size: Size(797, 360),
      devicePixelRatio: 3.0,
      textScale: 1.35,
      vehicle: VehicleType.mobileCrane,
      expectedWarning: 'RETRACT OUTRIGGERS BEFORE DRIVING',
    ),
  ];

  void activateWarning(ConstructionGame game, _HudViewportCase c) {
    game.world.vehicleManager.selectVehicle(c.vehicle);
    switch (c.vehicle) {
      case VehicleType.dumpTruck:
        game.world.dumpTruck.setBedAngle(0.45);
        game.world.dumpTruck.isDrivingForward = true;
      case VehicleType.telehandler:
        game.world.telehandler.restoreKinematicState(
          pitchRad: 0.0,
          extensionRatio: 0.0,
          outriggerRatio: 0.8,
        );
        game.world.telehandler.isDrivingForward = true;
      case VehicleType.mobileCrane:
        game.world.mobileCrane.restoreKinematicState(outriggerRatio: 0.8);
        game.world.mobileCrane.input.moveForward = true;
      case VehicleType.heavyHaul:
        if (c.expectedWarning == 'RAISE RAMPS BEFORE MOVING') {
          game.world.heavyHaul.restoreKinematicState(
            rampRatio: 0.6,
            cargoLoaded: true,
            cargoSecured: false,
          );
        } else {
          game.world.heavyHaul.restoreKinematicState(
            rampRatio: 0.0,
            cargoLoaded: true,
            cargoSecured: false,
          );
        }
        game.world.heavyHaul.input.moveForward = true;
      case VehicleType.excavator:
      case VehicleType.backhoeLoader:
      case VehicleType.cementMixer:
        break;
    }
    game.update(0.05);
  }

  void clearWarning(ConstructionGame game, _HudViewportCase c) {
    switch (c.vehicle) {
      case VehicleType.dumpTruck:
        game.world.dumpTruck.setBedAngle(0.0);
        game.world.dumpTruck.isDrivingForward = false;
      case VehicleType.telehandler:
        game.world.telehandler.restoreKinematicState(
          pitchRad: 0.0,
          extensionRatio: 0.0,
          outriggerRatio: 0.0,
        );
        game.world.telehandler.isDrivingForward = false;
      case VehicleType.mobileCrane:
        game.world.mobileCrane.restoreKinematicState(outriggerRatio: 0.0);
        game.world.mobileCrane.input.moveForward = false;
      case VehicleType.heavyHaul:
        game.world.heavyHaul.restoreKinematicState(
          rampRatio: 0.0,
          cargoLoaded: true,
          cargoSecured: true,
        );
        game.world.heavyHaul.input.moveForward = false;
      case VehicleType.excavator:
      case VehicleType.backhoeLoader:
      case VehicleType.cementMixer:
        break;
    }
    game.update(0.05);
  }

  group('Stage 18.6.3.1 — Responsive Interlock HUD Verification', () {
    for (final c in cases) {
      testWidgets(c.name, (tester) async {
        final game = ConstructionGame(
          autoPreload: false,
          usePersistentArchive: false,
        );
        await game.world.onLoad();

        tester.view.physicalSize = c.size * c.devicePixelRatio;
        tester.view.devicePixelRatio = c.devicePixelRatio;
        addTearDown(() {
          tester.view.resetPhysicalSize();
          tester.view.resetDevicePixelRatio();
        });

        final boundaryKey = GlobalKey();
        await tester.pumpWidget(
          MaterialApp(
            home: MediaQuery(
              data: MediaQueryData(
                size: c.size,
                devicePixelRatio: c.devicePixelRatio,
                textScaler: TextScaler.linear(c.textScale),
              ),
              child: Scaffold(
                body: RepaintBoundary(
                  key: boundaryKey,
                  child: Stack(
                    children: [
                      Container(color: const Color(0xFF8AB4F8)),
                      MissionHudOverlayWidget(game: game),
                      OperatorControlsOverlayWidget(game: game),
                    ],
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pump();

        activateWarning(game, c);
        await tester.pump();

        expect(tester.takeException(), isNull);
        final pillFinder = find.byKey(const ValueKey('interlock_warning_pill'));
        expect(pillFinder, findsOneWidget);
        expect(find.text(c.expectedWarning), findsOneWidget);

        // Verify bounds & zero overlap with Mission HUD and Pause button (top bar)
        final pillRect = tester.getRect(pillFinder);
        final pauseRect = tester.getRect(find.byKey(const ValueKey('op_btn_pause')));
        final missionHudRect = tester.getRect(find.byType(MissionHudOverlayWidget));

        expect(pillRect.left, greaterThanOrEqualTo(0.0));
        expect(pillRect.right, lessThanOrEqualTo(c.size.width));
        expect(pillRect.top, greaterThanOrEqualTo(pauseRect.bottom - 0.5));
        expect(pillRect.overlaps(missionHudRect), isFalse);
        expect(pillRect.overlaps(pauseRect), isFalse);

        // Capture warning-visible screenshot
        final boundary = boundaryKey.currentContext!.findRenderObject()!
            as RenderRepaintBoundary;
        final visibleBytes = await tester.runAsync(() async {
          final img = await boundary.toImage(pixelRatio: 1.0);
          return img.toByteData(format: ui.ImageByteFormat.png);
        });
        final visibleFile = File(
          'verification/stage18_6_3_1/${c.slug}_visible.png',
        );
        visibleFile.parent.createSync(recursive: true);
        visibleFile.writeAsBytesSync(visibleBytes!.buffer.asUint8List());
        expect(visibleFile.existsSync(), isTrue);

        // Clear condition -> warning disappears cleanly
        clearWarning(game, c);
        await tester.pump();
        expect(pillFinder, findsNothing);

        if (c.slug == '04_797x360_heavy_haul_ramps') {
          final clearedBytes = await tester.runAsync(() async {
            final img = await boundary.toImage(pixelRatio: 1.0);
            return img.toByteData(format: ui.ImageByteFormat.png);
          });
          final clearedFile = File(
            'verification/stage18_6_3_1/${c.slug}_cleared.png',
          );
          clearedFile.writeAsBytesSync(clearedBytes!.buffer.asUint8List());
          expect(clearedFile.existsSync(), isTrue);
        }

        game.disposeSession();
      });
    }

    testWidgets('Braking suppresses warning and resetWorldSafely clears active warning', (tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);
      game.world.dumpTruck.setBedAngle(0.45);
      game.world.dumpTruck.isDrivingForward = true;
      game.update(0.05);
      expect(game.interlockWarningNotifier.value, 'LOWER DUMP BED BEFORE DRIVING');

      // Braking suppresses drive warning
      game.world.dumpTruck.isBraking = true;
      game.update(0.05);
      expect(game.interlockWarningNotifier.value, isNull);

      // Releasing brake re-displays warning
      game.world.dumpTruck.isBraking = false;
      game.update(0.05);
      expect(game.interlockWarningNotifier.value, 'LOWER DUMP BED BEFORE DRIVING');

      // Reset world clears warning cleanly
      await tester.runAsync(() => game.resetWorldSafely());
      expect(game.interlockWarningNotifier.value, isNull);

      game.disposeSession();
    });
  });
}
