import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/game/components/ui/mechanical_console.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:construction_simulator/game/overlays/mission_hud_overlay.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 20.6A — Vehicle Map Icon Assets & Real-Time Map Tracking', () {
    test('1. All 5 vehicle map icon RGBA PNGs exist on disk and match registry', () async {
      const expected = {
        VehicleType.excavator:
            'assets/images/ui/map_icons/map_icon_excavator.png',
        VehicleType.dumpTruck:
            'assets/images/ui/map_icons/map_icon_dump_truck.png',
        VehicleType.telehandler:
            'assets/images/ui/map_icons/map_icon_telehandler.png',
        VehicleType.heavyHaul:
            'assets/images/ui/map_icons/map_icon_heavy_haul.png',
        VehicleType.mobileCrane:
            'assets/images/ui/map_icons/map_icon_mobile_crane.png',
      };

      for (final entry in expected.entries) {
        expect(VehicleMapIconRegistry.assetFor(entry.key), entry.value);
        final file = File(entry.value);
        expect(file.existsSync(), isTrue, reason: 'Missing ${entry.value}');
        final bytes = file.readAsBytesSync();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, 128);
        expect(frame.image.height, 128);
        frame.image.dispose();
        codec.dispose();
      }
    });

    testWidgets(
      '2-6 & 8-9. Live tracking follows worldX, right/left/stationary, heading, vehicle switch & mission change',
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

        // 2 & 5. Stationary -> marker stays stationary
        final startWorldX = game.world.excavator.position.x;
        final initialRect = tester.getRect(
          find.byKey(const ValueKey('panel02_vehicle_marker')),
        );
        for (int i = 0; i < 10; i++) {
          game.update(0.05);
        }
        await tester.pump();
        expect(game.world.excavator.position.x, closeTo(startWorldX, 0.01));
        expect(
          tester.getRect(find.byKey(const ValueKey('panel02_vehicle_marker'))).left,
          closeTo(initialRect.left, 0.01),
        );

        // 3 & 6. Drive right (+X) -> marker moves right & heading == 0.0 (scaleX == 1)
        game.operatorInput.moveForward = true;
        for (int i = 0; i < 30; i++) {
          game.update(0.05);
        }
        game.operatorInput.moveForward = false;
        await tester.pump();

        final rightWorldX = game.world.excavator.position.x;
        expect(rightWorldX, greaterThan(startWorldX + 20.0));
        final rightRect = tester.getRect(
          find.byKey(const ValueKey('panel02_vehicle_marker')),
        );
        expect(rightRect.center.dx, greaterThan(initialRect.center.dx));
        expect(game.mapTrackingNotifier.value.headingRadians, 0.0);

        // 4 & 6. Drive left (-X) -> marker moves left & heading == pi (flipped)
        game.operatorInput.moveReverse = true;
        for (int i = 0; i < 40; i++) {
          game.update(0.05);
        }
        await tester.pump();
        final leftWorldX = game.world.excavator.position.x;
        expect(leftWorldX, lessThan(rightWorldX - 20.0));
        final leftRect = tester.getRect(
          find.byKey(const ValueKey('panel02_vehicle_marker')),
        );
        expect(leftRect.center.dx, lessThan(rightRect.center.dx));
        expect(game.mapTrackingNotifier.value.headingRadians, closeTo(math.pi, 0.001));
        final markerTransform = tester.widget<Transform>(
          find.byKey(const ValueKey('panel02_vehicle_marker')),
        );
        expect(markerTransform.transform.storage[0], closeTo(-1.0, 0.001));

        // Release -> retains last valid heading (pi) while stationary
        game.operatorInput.moveReverse = false;
        for (int i = 0; i < 20; i++) {
          game.update(0.05);
        }
        await tester.pump();
        expect(game.mapTrackingNotifier.value.headingRadians, closeTo(math.pi, 0.001));

        // 8. Switching active vehicles switches icon asset
        for (final type in [
          VehicleType.dumpTruck,
          VehicleType.telehandler,
          VehicleType.heavyHaul,
          VehicleType.mobileCrane,
        ]) {
          game.world.vehicleManager.selectVehicle(type);
          game.update(0.016);
          await tester.pump();
          final img = tester.widget<Image>(
            find.descendant(
              of: find.byKey(const ValueKey('panel02_vehicle_marker')),
              matching: find.byType(Image),
            ),
          );
          expect(
            (img.image as AssetImage).assetName,
            VehicleMapIconRegistry.assetFor(type),
          );
        }

        // 9. Mission transitions reset stale heading and sync new vehicle/position
        game.campaignManager.unlockAllMissions();
        expect(
          game.campaignManager.selectMission(
            MissionConfig.mission04DumpTruckSite().missionId,
          ),
          isTrue,
        );
        game.update(0.016);
        await tester.pump();
        expect(game.mapTrackingNotifier.value.vehicleType, VehicleType.dumpTruck);
        expect(game.mapTrackingNotifier.value.headingRadians, 0.0);

        game.disposeSession();
      },
    );

    test('7. World-to-map mapping clamps cleanly at boundaries', () {
      final low = SideViewMiniMap.mapWorldToX(
        worldX: -50000.0,
        width: 240.0,
        excavationMinX: 600.0,
        excavationMaxX: 900.0,
        disposalMinX: 1400.0,
        disposalMaxX: 1700.0,
        paddingX: 13.0,
      );
      expect(low.markerX, closeTo(13.0, 0.001));

      final high = SideViewMiniMap.mapWorldToX(
        worldX: 50000.0,
        width: 240.0,
        excavationMinX: 600.0,
        excavationMaxX: 900.0,
        disposalMinX: 1400.0,
        disposalMaxX: 1700.0,
        paddingX: 13.0,
      );
      expect(high.markerX, closeTo(227.0, 0.001));
    });

    test('11. disposeSession disposes mapTrackingNotifier cleanly', () async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();
      game.disposeSession();
      expect(
        () => game.mapTrackingNotifier.addListener(() {}),
        throwsFlutterError,
      );
    });

    testWidgets(
      '10 & 12. Marker updates across all 6 resolutions & reduced-motion + PNG previews',
      (tester) async {
        final outDir = Directory('verification/stage20_6a');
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

        // 10 & 12. Reduced-motion + 6 resolutions + responsive PNG captures
        game.update(0.016);
        for (final (label, phys, dpr) in viewports) {
          tester.view.physicalSize = phys;
          tester.view.devicePixelRatio = dpr;
          final logical = Size(phys.width / dpr, phys.height / dpr);
          final boundaryKey = GlobalKey();

          await tester.pumpWidget(
            MaterialApp(
              debugShowCheckedModeBanner: false,
              home: MediaQuery(
                data: MediaQueryData(
                  size: logical,
                  devicePixelRatio: dpr,
                  disableAnimations: true,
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
          expect(
            find.byKey(const ValueKey('panel02_vehicle_marker')),
            findsOneWidget,
          );
          expect(tester.takeException(), isNull, reason: 'Overflow on $label');

          await tester.runAsync(() async {
            final ro = boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final img = await ro.toImage(pixelRatio: 1.0);
            final bd = await img.toByteData(format: ui.ImageByteFormat.png);
            await File('${outDir.path}/res_$label.png')
                .writeAsBytes(bd!.buffer.asUint8List());
          });
        }

        // Render RMX5110 previews for all 5 vehicles showing each map icon
        tester.view.physicalSize = const Size(2392, 1080);
        tester.view.devicePixelRatio = 3.0;
        const rmxLogical = Size(2392 / 3.0, 1080 / 3.0);

        for (final (type, slug) in [
          (VehicleType.excavator, 'excavator'),
          (VehicleType.dumpTruck, 'dump_truck'),
          (VehicleType.telehandler, 'telehandler'),
          (VehicleType.heavyHaul, 'heavy_haul'),
          (VehicleType.mobileCrane, 'mobile_crane'),
        ]) {
          game.world.vehicleManager.selectVehicle(type);
          game.update(0.016);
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
            await File('${outDir.path}/map_${slug}_rmx5110.png')
                .writeAsBytes(bd!.buffer.asUint8List());
          });
        }

        game.disposeSession();
      },
    );
  });
}
