import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 12.2 — Dump Truck Four-Part Replacement Integration', () {
    test('All 4 replacement assets resolve to details/ paths, match exact dimensions, and preload cleanly', () async {
      final repo = GameAssetRepository();
      final images = Images();
      final loaded = await repo.preloadAssets(images);

      expect(GameAssetRepository.idDumpTruckRearTandemMudguard, GameAssetRepository.idDumpTruckRearMudguard);

      final expected = <String, (String, int, int)>{
        GameAssetRepository.idDumpTruckFrontMudguard: (
          'assets/images/vehicles/dump_truck/details/dump_truck_front_mudguard.png',
          531,
          467,
        ),
        GameAssetRepository.idDumpTruckRearMudguard: (
          'assets/images/vehicles/dump_truck/details/dump_truck_rear_tandem_mudguard.png',
          886,
          332,
        ),
        GameAssetRepository.idDumpTruckExhaustStack: (
          'assets/images/vehicles/dump_truck/details/dump_truck_exhaust_stack.png',
          187,
          614,
        ),
        GameAssetRepository.idDumpTruckFuelTank: (
          'assets/images/vehicles/dump_truck/details/dump_truck_fuel_tank.png',
          543,
          309,
        ),
      };

      for (final entry in expected.entries) {
        final def = repo.getAsset(entry.key);
        expect(def, isNotNull);
        expect(def!.targetAssetPath, entry.value.$1);
        expect(def.width, entry.value.$2);
        expect(def.height, entry.value.$3);
        expect(def.metadata['asset_identity_status'], 'phase12_2_replacement_approved');
        expect(File(def.targetAssetPath).existsSync(), isTrue);

        final img = loaded[entry.key];
        expect(img, isNotNull);
        expect(img!.width, entry.value.$2);
        expect(img.height, entry.value.$3);
      }

      // Ensure old yellow mudguards in body/ are preserved untouched on disk while inactive in manifest
      expect(File('assets/images/vehicles/dump_truck/body/dump_truck_front_mudguard.png').existsSync(), isTrue);
      expect(File('assets/images/vehicles/dump_truck/body/dump_truck_rear_mudguard.png').existsSync(), isTrue);
      final manifestPaths = repo.getAllDefinitions().map((d) => d.targetAssetPath).toSet();
      expect(manifestPaths.contains('assets/images/vehicles/dump_truck/body/dump_truck_front_mudguard.png'), isFalse);
      expect(manifestPaths.contains('assets/images/vehicles/dump_truck/body/dump_truck_rear_mudguard.png'), isFalse);
    });

    testWidgets(
        'Mounts 4 replacement sprites in Level 4 gameplay and captures all 7 Phase 12.2 screenshots',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(1280, 720);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(() {
        tester.view.resetPhysicalSize();
        tester.view.resetDevicePixelRatio();
      });

      final boundaryKey = GlobalKey();
      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
        missionConfig: MissionConfig.mission04MultiObjectiveSite(),
        config: const GameConfig(
          showDebugOverlay: false,
          developerDebugMode: false,
          showOperatorControls: true,
          cameraFollowEnabled: false,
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
                },
                initialActiveOverlays: const [GameConstants.operatorOverlayKey],
              ),
            ),
          ),
        ),
      );

      for (int i = 0; i < 300 && !game.world.isReady; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 25)),
        );
        await tester.pump(const Duration(milliseconds: 16));
      }
      expect(game.world.isReady, isTrue);

      game.world.vehicleManager.selectVehicle(VehicleType.dumpTruck);
      final dt = game.world.dumpTruck;
      expect(dt.hasModularRig, isTrue);

      // Verify runtime components carry exact replacement dimensions (uncropped / unstretched)
      expect(dt.frontMudguardPart!.sprite!.image.width, 531);
      expect(dt.frontMudguardPart!.sprite!.image.height, 467);
      expect(dt.rearMudguardPart!.sprite!.image.width, 886);
      expect(dt.rearMudguardPart!.sprite!.image.height, 332);
      expect(dt.detailsPart!.exhaustStackSprite!.image.width, 187);
      expect(dt.detailsPart!.exhaustStackSprite!.image.height, 614);
      expect(dt.detailsPart!.fuelTankSprite!.image.width, 543);
      expect(dt.detailsPart!.fuelTankSprite!.image.height, 309);

      // Position truck on open flat road away from Level 4 loading-zone sign props
      dt.position.x = 640.0;
      dt.position.y = game.world.terrain.getTrackSupportHeightAt(640.0);

      final outDir = Directory('verification/phase12_2/screenshots');
      outDir.createSync(recursive: true);

      Future<void> capture(String filename) async {
        await tester.pump(const Duration(milliseconds: 16));
        await tester.runAsync(() async {
          final ro = boundaryKey.currentContext!.findRenderObject()!
              as RenderRepaintBoundary;
          final img = await ro.toImage(pixelRatio: 1.0);
          final byteData =
              await img.toByteData(format: ui.ImageByteFormat.png);
          File('${outDir.path}${Platform.pathSeparator}$filename')
              .writeAsBytesSync(byteData!.buffer.asUint8List());
          img.dispose();
        });
      }

      void focusCamera({required double dx, required double dy, required double zoom}) {
        game.camera.viewfinder.zoom = zoom;
        game.camera.viewfinder.position = Vector2(
          dt.position.x + dx,
          dt.position.y + dy,
        );
      }

      // 1. Full truck view
      focusCamera(dx: -5.0, dy: -70.0, zoom: 1.65);
      await capture('01_dump_truck_full.png');

      // 2. Front mudguard & front wheel/cabin alignment
      focusCamera(dx: 120.0, dy: -48.0, zoom: 3.4);
      await capture('02_front_mudguard_alignment.png');

      // 3. Rear tandem mudguard & twin wheels alignment
      focusCamera(dx: -92.0, dy: -36.0, zoom: 3.4);
      await capture('03_rear_tandem_mudguard_alignment.png');

      // 4. Exhaust stack mounting beside cabin
      focusCamera(dx: 105.0, dy: -98.0, zoom: 3.1);
      await capture('04_exhaust_stack_mounting.png');

      // 5. Fuel tank mounting underneath chassis rail
      focusCamera(dx: 0.0, dy: -42.0, zoom: 3.2);
      await capture('05_fuel_tank_mounting.png');

      // 6. Driving forward — verify stability of details & mudguards relative to chassis
      final exhaustChild = dt.detailsPart!.children
          .whereType<SpriteComponent>()
          .firstWhere((c) => c.sprite?.image.width == 187);
      final fuelChild = dt.detailsPart!.children
          .whereType<SpriteComponent>()
          .firstWhere((c) => c.sprite?.image.width == 543);
      final exhBefore = exhaustChild.position.clone();
      final fuelBefore = fuelChild.position.clone();
      final fmBefore = dt.frontMudguardPart!.position.clone();
      final rmBefore = dt.rearMudguardPart!.position.clone();

      dt.isDrivingForward = true;
      for (int i = 0; i < 40; i++) {
        await tester.pump(const Duration(milliseconds: 25));
      }
      dt.isDrivingForward = false;
      expect(dt.frontWheelAngleRad, greaterThan(1.0));
      expect(exhaustChild.position.x, closeTo(exhBefore.x, 1e-6));
      expect(fuelChild.position.x, closeTo(fuelBefore.x, 1e-6));
      expect(dt.frontMudguardPart!.position.x, closeTo(fmBefore.x, 1e-6));
      expect(dt.rearMudguardPart!.position.x, closeTo(rmBefore.x, 1e-6));

      focusCamera(dx: -5.0, dy: -70.0, zoom: 1.65);
      await capture('06_dump_truck_driving.png');

      // 7. Dump bed raised
      dt.loadCargo(6500.0, materialType: 'soil');
      dt.setBedAngle(0.75);
      focusCamera(dx: -15.0, dy: -105.0, zoom: 1.55);
      await capture('07_dump_truck_bed_raised.png');

      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      game.onDispose();
    });
  });
}
