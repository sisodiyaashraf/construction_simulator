import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flame/cache.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 4.3 — Vehicle Asset Identity & Component Mapping Verification', () {
    test('all registered vehicle component PNGs exist on disk and preload into Flame Images cache', () async {
      final repo = GameAssetRepository();
      final images = Images();
      final loaded = await repo.preloadAssets(images);

      for (final def in repo.getAllDefinitions()) {
        expect(
          File(def.targetAssetPath).existsSync(),
          isTrue,
          reason: 'Missing asset file on disk for ${def.id}: ${def.targetAssetPath}',
        );
        expect(
          loaded.containsKey(def.id),
          isTrue,
          reason: 'Failed to preload ${def.id} (${def.targetAssetPath})',
        );
      }
    });

    test('no full-vehicle animation sheets, multi-frame strips, or misclassified mechanical fragments are assigned to primary parts', () {
      final repo = GameAssetRepository();

      final forbiddenSubstrings = <String, List<String>>{
        GameAssetRepository.idDumpTruckChassis: ['complete_dump_truck_gameplay_animations', 'dumptruck_chassis.png'],
        GameAssetRepository.idDumpTruckCab: ['complete_dump_truck_gameplay_animations', 'dumptruck_cab.png'],
        GameAssetRepository.idDumpTruckBed: ['complete_dump_truck_gameplay_animations', 'dumptruck_bed.png'],
        GameAssetRepository.idDumpTruckFrontWheel: ['complete_dump_truck_gameplay_animations', 'dumptruck_front_wheel.png'],
        GameAssetRepository.idDumpTruckRearWheel: ['complete_dump_truck_gameplay_animations', 'dumptruck_rear_wheel.png'],
        GameAssetRepository.idTelehandlerBoomBase: ['cutout_30.png'],
        GameAssetRepository.idTelehandlerFrontWheel: ['cutout_05.png'],
        GameAssetRepository.idTelehandlerRearWheel: ['cutout_05.png'],
        GameAssetRepository.idBackhoeChassis: ['steering_and_drivetrain_system_1_cutout_06.png'],
        GameAssetRepository.idBackhoeCab: ['operator_and_operator_animation_cutout_01.png', 'operator_animation_cutout_01.png'],
        GameAssetRepository.idBackhoeFrontBucket: ['quick_coupler'],
        GameAssetRepository.idBackhoeRearBoom: ['rear_excavator_assembly_cutout_01.png'],
        GameAssetRepository.idBackhoeRearBucket: ['interchangeable_attachment_system'],
        GameAssetRepository.idBackhoeStabilizer: ['stabilizer_and_outrigger_system_cutout_01.png'],
        GameAssetRepository.idLowboyWheel: ['axle_and_wheel_system_1_cutout_01.png'],
        GameAssetRepository.idCraneHookBlock: ['cutout_01.png'],
      };

      for (final entry in forbiddenSubstrings.entries) {
        final def = repo.getAsset(entry.key)!;
        for (final bad in entry.value) {
          expect(
            def.targetAssetPath.contains(bad),
            isFalse,
            reason: '${entry.key} still points to defective asset fragment "$bad": ${def.targetAssetPath}',
          );
        }
      }
    });

    test('Dump Truck components use Phase 12 approved lateral cabin, chassis, bed, and circular 1982x1982 wheels', () {
      final repo = GameAssetRepository();
      expect(repo.getAsset(GameAssetRepository.idDumpTruckChassis)!.width, 2192);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckChassis)!.height, 424);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckCab)!.width, 1284);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckCab)!.height, 1742);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckBed)!.width, 2450);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckBed)!.height, 899);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckFrontWheel)!.width, 1982);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckFrontWheel)!.height, 1982);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckRearWheel)!.width, 1982);
      expect(repo.getAsset(GameAssetRepository.idDumpTruckRearWheel)!.height, 1982);
    });

    test('all 19 Phase 13.1 Telehandler sprites are resolved isolated assets (no unresolved chassis/cab placeholders)', () {
      final repo = GameAssetRepository();
      expect(repo.unresolvedVehicleAssetIds, isEmpty);
      for (final id in GameAssetRepository.telehandlerAssetIds) {
        expect(
          repo.isResolvedIsolatedAsset(id),
          isTrue,
          reason: '$id must be a resolved isolated Phase 13.1 sprite',
        );
      }
    });

    test('every vehicle renders cleanly with loaded real isolated sprites onto a Canvas without errors', () async {
      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
      );
      await game.onLoad();
      await game.world.onLoad();

      // Verify Telehandler resolves all modular sprites cleanly from Phase 13.1 folders
      expect(game.world.telehandler.hasModularRig, isTrue);
      expect(
        game.world.telehandler.componentSprites?.containsKey(
          GameAssetRepository.idTelehandlerChassis,
        ),
        isTrue,
      );
      expect(
        game.world.telehandler.componentSprites?.containsKey(
          GameAssetRepository.idTelehandlerCab,
        ),
        isTrue,
      );
      expect(
        game.world.telehandler.componentSprites?.containsKey(
          GameAssetRepository.idTelehandlerBoomBase,
        ),
        isTrue,
      );

      for (final type in VehicleType.values) {
        game.world.vehicleManager.selectVehicle(type);
        final recorder = ui.PictureRecorder();
        final canvas = Canvas(recorder);
        game.world.vehicleManager.activeVehicleComponent.render(canvas);
        final picture = recorder.endRecording();
        expect(picture, isNotNull);
        picture.dispose();
      }
    });

    testWidgets('Mission-to-vehicle sync prevents wrong vehicle bleed in Operator Mode and allows full cycling only in Dev Debug Mode', (WidgetTester tester) async {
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
      game.campaignManager.unlockAllMissions();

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

      // Level 4 starts with Dump Truck; top pill toggles strictly Dump Truck <-> Excavator in Operator Mode
      expect(game.campaignManager.selectMission('dump_truck_site_04'), isTrue);
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);

      await tester.tap(find.byKey(const ValueKey('op_btn_vehicle_switch')));
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);

      await tester.tap(find.byKey(const ValueKey('op_btn_vehicle_switch')));
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);

      // Level 5 stays strictly Telehandler in Operator Mode
      expect(game.campaignManager.selectMission('telehandler_site_05'), isTrue);
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.telehandler);
      await tester.tap(find.byKey(const ValueKey('op_btn_vehicle_switch')));
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.telehandler);

      // Dev Debug Mode allows cycling, preserves non-excavator visibility cleanly across rebuilds,
      // and exiting Dev Debug Mode restores the mission vehicle
      game.toggleDeveloperMode();
      await tester.pump();
      expect(game.world.excavator.isVisible, isFalse);
      expect(game.world.telehandler.isVisible, isTrue);
      expect(
        identical(game.world.vehicleManager.excavator, game.world.excavator),
        isTrue,
      );
      await tester.tap(find.byKey(const ValueKey('op_btn_vehicle_switch')));
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.backhoeLoader);
      expect(game.world.excavator.isVisible, isFalse);
      expect(game.world.backhoeLoader.isVisible, isTrue);

      game.toggleDeveloperMode();
      await tester.pump();
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.telehandler);
      expect(game.world.telehandler.isVisible, isTrue);
    });
  });
}
