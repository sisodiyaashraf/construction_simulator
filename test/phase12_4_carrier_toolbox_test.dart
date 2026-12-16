import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/dump_truck/dump_truck_parts.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_scale_config.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:flame/cache.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('Phase 12.4 — Dump Truck Spare Tyre Carrier & Utility Toolbox Integration', () {
    test('Registers, validates, and preloads both approved assets without changing Phase 12.3 baseline', () async {
      final repo = GameAssetRepository();
      final images = Images();
      final loaded = await repo.preloadAssets(images);

      expect(
        GameAssetRepository.dumpTruckAssetIds,
        containsAll([
          GameAssetRepository.idDumpTruckSpareTireCarrier,
          GameAssetRepository.idDumpTruckUtilityToolbox,
        ]),
      );

      final carrierDef = repo.getAsset(GameAssetRepository.idDumpTruckSpareTireCarrier)!;
      expect(
        carrierDef.targetAssetPath,
        'assets/images/vehicles/dump_truck/details/dump_truck_spare_tire_carrier.png',
      );
      expect(carrierDef.width, 1369);
      expect(carrierDef.height, 2151);
      expect(File(carrierDef.targetAssetPath).existsSync(), isTrue);
      expect(loaded[GameAssetRepository.idDumpTruckSpareTireCarrier]?.width, 1369);
      expect(loaded[GameAssetRepository.idDumpTruckSpareTireCarrier]?.height, 2151);

      final toolboxDef = repo.getAsset(GameAssetRepository.idDumpTruckUtilityToolbox)!;
      expect(
        toolboxDef.targetAssetPath,
        'assets/images/vehicles/dump_truck/details/dump_truck_utility_toolbox.png',
      );
      expect(toolboxDef.width, 1608);
      expect(toolboxDef.height, 720);
      expect(File(toolboxDef.targetAssetPath).existsSync(), isTrue);
      expect(loaded[GameAssetRepository.idDumpTruckUtilityToolbox]?.width, 1608);
      expect(loaded[GameAssetRepository.idDumpTruckUtilityToolbox]?.height, 720);

      // Verify neither preview image nor contact sheet is registered as runtime asset
      final allPaths = repo.getAllDefinitions().map((d) => d.targetAssetPath).toList();
      expect(allPaths.any((p) => p.contains('_preview')), isFalse);
      expect(allPaths.any((p) => p.contains('contact_sheet')), isFalse);

      // Verify Phase 12.3 constants & wheel geometry remain untouched
      expect(DumpTruckGeometrySpec.worldScale, closeTo(0.172, 1e-9));
      expect(
        VehicleScaleConfig.dumpTruck.axleOffsetsX,
        orderedEquals(const [-127.108, -58.308, 125.388]),
      );
      expect(DumpTruckGeometrySpec.fuelTankMasterScale, closeTo(0.55, 1e-6));
      expect(DumpTruckGeometrySpec.exhaustMasterX, closeTo(DumpTruckGeometrySpec.cabinMasterX - 64.0, 1e-6));
      expect(DumpTruckGeometrySpec.bedHingeMasterX, closeTo(DumpTruckGeometrySpec.chassisMasterX + 146.0, 1e-6));
      expect(DumpTruckGeometrySpec.bedHingeMasterY, closeTo(DumpTruckGeometrySpec.chassisMasterY + 102.0, 1e-6));
    });

    testWidgets(
      'Mounts carrier and toolbox onto chassis, preserves toolbox aspect & bed independence, and captures screenshots',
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

        final carrier = dt.spareTireCarrierPart;
        final toolbox = dt.utilityToolboxPart;
        expect(carrier, isA<DumpTruckSpareTireCarrierComponent>());
        expect(toolbox, isA<DumpTruckUtilityToolboxComponent>());

        // Mounted directly onto chassis assembly root (NOT inside dumpBedPart)
        expect(carrier!.parent, equals(dt.assemblyRoot));
        expect(toolbox!.parent, equals(dt.assemblyRoot));
        expect(dt.dumpBedPart!.children.contains(carrier), isFalse);
        expect(dt.dumpBedPart!.children.contains(toolbox), isFalse);

        // Render priority ordering
        expect(carrier.priority, greaterThan(dt.chassisPart!.priority));
        expect(carrier.priority, lessThan(dt.dumpBedPart!.priority));
        expect(carrier.priority, lessThanOrEqualTo(dt.hoistPart!.priority));
        expect(toolbox.priority, greaterThan(dt.chassisPart!.priority));
        expect(toolbox.priority, lessThan(dt.cabinPart!.priority));

        // Anchors & uniform aspect ratios (especially 1608:720 toolbox — unstretched!)
        expect(carrier.anchor.x, closeTo(0.30, 1e-6));
        expect(carrier.anchor.y, closeTo(0.96, 1e-6));
        expect(toolbox.anchor.x, closeTo(0.50, 1e-6));
        expect(toolbox.anchor.y, closeTo(0.04, 1e-6));

        expect(carrier.sprite!.image.width, 1369);
        expect(carrier.sprite!.image.height, 2151);
        expect(toolbox.sprite!.image.width, 1608);
        expect(toolbox.sprite!.image.height, 720);
        expect(carrier.size.x / carrier.size.y, closeTo(1369.0 / 2151.0, 1e-5));
        expect(toolbox.size.x / toolbox.size.y, closeTo(1608.0 / 720.0, 1e-5));

        final carrierRestPos = carrier.position.clone();
        final toolboxRestPos = toolbox.position.clone();

        // Position truck on open flat road away from Level 4 sign props
        dt.position.x = 640.0;
        dt.position.y = game.world.terrain.getTrackSupportHeightAt(640.0);

        final outDir = Directory('verification/phase12_4/screenshots');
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

        // 1. Resting position (full truck)
        focusCamera(dx: -5.0, dy: -70.0, zoom: 1.65);
        await capture('01_rest_full_truck.png');

        // 2. Spare tyre + carrier rack close-up behind exhaust & canopy
        focusCamera(dx: 70.0, dy: -102.0, zoom: 3.3);
        await capture('02_spare_tire_carrier_closeup.png');

        // 3. Utility toolbox close-up between fuel tank & front mudflap
        focusCamera(dx: 55.0, dy: -46.0, zoom: 3.4);
        await capture('03_toolbox_closeup.png');

        // 4. Driving forward — stays attached without drifting or rotating
        final xStart = dt.position.x;
        dt.isDrivingForward = true;
        for (int i = 0; i < 36; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }
        dt.isDrivingForward = false;
        expect(dt.position.x, greaterThan(xStart + 20.0));
        expect(carrier.position.x, closeTo(carrierRestPos.x, 1e-6));
        expect(carrier.position.y, closeTo(carrierRestPos.y, 1e-6));
        expect(carrier.angle, closeTo(0.0, 1e-6));
        expect(toolbox.position.x, closeTo(toolboxRestPos.x, 1e-6));
        expect(toolbox.position.y, closeTo(toolboxRestPos.y, 1e-6));
        expect(toolbox.angle, closeTo(0.0, 1e-6));

        focusCamera(dx: -5.0, dy: -70.0, zoom: 1.65);
        await capture('04_driving_forward.png');

        // 5. Reversing — brake to stop, then reverse and confirm attachment stability
        dt.isBraking = true;
        for (int i = 0; i < 30; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }
        dt.isBraking = false;
        final xBeforeRev = dt.position.x;
        dt.isDrivingReverse = true;
        for (int i = 0; i < 48; i++) {
          await tester.pump(const Duration(milliseconds: 25));
        }
        dt.isDrivingReverse = false;
        expect(dt.position.x, lessThan(xBeforeRev - 20.0));
        expect(carrier.position.x, closeTo(carrierRestPos.x, 1e-6));
        expect(carrier.position.y, closeTo(carrierRestPos.y, 1e-6));
        expect(carrier.angle, closeTo(0.0, 1e-6));
        expect(toolbox.position.x, closeTo(toolboxRestPos.x, 1e-6));
        expect(toolbox.position.y, closeTo(toolboxRestPos.y, 1e-6));
        expect(toolbox.angle, closeTo(0.0, 1e-6));

        focusCamera(dx: -5.0, dy: -70.0, zoom: 1.65);
        await capture('05_reversing.png');

        // 6 & 7. Cargo bed raised ~43 deg — neither carrier nor toolbox tilts with bed
        dt.loadCargo(6500.0, materialType: 'soil');
        dt.setBedAngle(0.75);
        await tester.pump(const Duration(milliseconds: 16));

        expect(dt.dumpBedPart!.angle, closeTo(-0.75, 1e-6));
        expect(carrier.angle, closeTo(0.0, 1e-6));
        expect(toolbox.angle, closeTo(0.0, 1e-6));
        expect(carrier.position.x, closeTo(carrierRestPos.x, 1e-6));
        expect(carrier.position.y, closeTo(carrierRestPos.y, 1e-6));
        expect(toolbox.position.x, closeTo(toolboxRestPos.x, 1e-6));
        expect(toolbox.position.y, closeTo(toolboxRestPos.y, 1e-6));

        focusCamera(dx: -15.0, dy: -105.0, zoom: 1.55);
        await capture('06_bed_raised_43deg.png');

        focusCamera(dx: 55.0, dy: -85.0, zoom: 2.8);
        await capture('07_bed_raised_carrier_hoist_closeup.png');

        // 8. Cargo bed lowered back to 0°
        dt.setBedAngle(0.0);
        await tester.pump(const Duration(milliseconds: 16));
        expect(dt.dumpBedPart!.angle, closeTo(0.0, 1e-6));
        expect(carrier.angle, closeTo(0.0, 1e-6));
        expect(toolbox.angle, closeTo(0.0, 1e-6));

        focusCamera(dx: -5.0, dy: -70.0, zoom: 1.65);
        await capture('08_bed_lowered_again.png');

        await tester.pumpWidget(const SizedBox.shrink());
        await tester.pump();
        game.onDispose();
      },
    );
  });
}
