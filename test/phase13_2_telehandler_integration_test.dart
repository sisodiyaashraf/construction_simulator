import 'dart:io';
import 'dart:typed_data';
import 'dart:ui' as ui;

import 'package:construction_simulator/core/config/game_config.dart';
import 'package:construction_simulator/core/constants/game_constants.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_component.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_geometry.dart';
import 'package:construction_simulator/game/components/vehicles/telehandler/telehandler_parts.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_scale_config.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:flame/cache.dart';
import 'package:flame/game.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';

String _sha256Hex(List<int> bytes) {
  const k = <int>[
    0x428a2f98, 0x71374491, 0xb5c0fbcf, 0xe9b5dba5, 0x3956c25b, 0x59f111f1, 0x923f82a4, 0xab1c5ed5,
    0xd807aa98, 0x12835b01, 0x243185be, 0x550c7dc3, 0x72be5d74, 0x80deb1fe, 0x9bdc06a7, 0xc19bf174,
    0xe49b69c1, 0xefbe4786, 0x0fc19dc6, 0x240ca1cc, 0x2de92c6f, 0x4a7484aa, 0x5cb0a9dc, 0x76f988da,
    0x983e5152, 0xa831c66d, 0xb00327c8, 0xbf597fc7, 0xc6e00bf3, 0xd5a79147, 0x06ca6351, 0x14292967,
    0x27b70a85, 0x2e1b2138, 0x4d2c6dfc, 0x53380d13, 0x650a7354, 0x766a0abb, 0x81c2c92e, 0x92722c85,
    0xa2bfe8a1, 0xa81a664b, 0xc24b8b70, 0xc76c51a3, 0xd192e819, 0xd6990624, 0xf40e3585, 0x106aa070,
    0x19a4c116, 0x1e376c08, 0x2748774c, 0x34b0bcb5, 0x391c0cb3, 0x4ed8aa4a, 0x5b9cca4f, 0x682e6ff3,
    0x748f82ee, 0x78a5636f, 0x84c87814, 0x8cc70208, 0x90befffa, 0xa4506ceb, 0xbef9a3f7, 0xc67178f2,
  ];
  int rrot(int x, int n) => ((x & 0xffffffff) >>> n) | ((x << (32 - n)) & 0xffffffff);
  final bitLen = bytes.length * 8;
  final padded = <int>[...bytes, 0x80];
  while ((padded.length + 8) % 64 != 0) {
    padded.add(0);
  }
  final lenBytes = ByteData(8)..setUint64(0, bitLen, Endian.big);
  for (int i = 0; i < 8; i++) {
    padded.add(lenBytes.getUint8(i));
  }
  var h0 = 0x6a09e667;
  var h1 = 0xbb67ae85;
  var h2 = 0x3c6ef372;
  var h3 = 0xa54ff53a;
  var h4 = 0x510e527f;
  var h5 = 0x9b05688c;
  var h6 = 0x1f83d9ab;
  var h7 = 0x5be0cd19;
  final w = List<int>.filled(64, 0);
  for (int i = 0; i < padded.length; i += 64) {
    for (int t = 0; t < 16; t++) {
      final j = i + t * 4;
      w[t] = (padded[j] << 24) | (padded[j + 1] << 16) | (padded[j + 2] << 8) | padded[j + 3];
    }
    for (int t = 16; t < 64; t++) {
      final s0 = rrot(w[t - 15], 7) ^ rrot(w[t - 15], 18) ^ ((w[t - 15] & 0xffffffff) >>> 3);
      final s1 = rrot(w[t - 2], 17) ^ rrot(w[t - 2], 19) ^ ((w[t - 2] & 0xffffffff) >>> 10);
      w[t] = (w[t - 16] + s0 + w[t - 7] + s1) & 0xffffffff;
    }
    var a = h0, b = h1, c = h2, d = h3, e = h4, f = h5, g = h6, h = h7;
    for (int t = 0; t < 64; t++) {
      final s1 = rrot(e, 6) ^ rrot(e, 11) ^ rrot(e, 25);
      final ch = (e & f) ^ ((~e) & g);
      final temp1 = (h + s1 + ch + k[t] + w[t]) & 0xffffffff;
      final s0 = rrot(a, 2) ^ rrot(a, 13) ^ rrot(a, 22);
      final maj = (a & b) ^ (a & c) ^ (b & c);
      final temp2 = (s0 + maj) & 0xffffffff;
      h = g;
      g = f;
      f = e;
      e = (d + temp1) & 0xffffffff;
      d = c;
      c = b;
      b = a;
      a = (temp1 + temp2) & 0xffffffff;
    }
    h0 = (h0 + a) & 0xffffffff;
    h1 = (h1 + b) & 0xffffffff;
    h2 = (h2 + c) & 0xffffffff;
    h3 = (h3 + d) & 0xffffffff;
    h4 = (h4 + e) & 0xffffffff;
    h5 = (h5 + f) & 0xffffffff;
    h6 = (h6 + g) & 0xffffffff;
    h7 = (h7 + h) & 0xffffffff;
  }
  return [h0, h1, h2, h3, h4, h5, h6, h7]
      .map((v) => v.toRadixString(16).padLeft(8, '0'))
      .join();
}

void _stepUpdate(dynamic component, double seconds) {
  final steps = (seconds / 0.1).round();
  for (var i = 0; i < steps; i++) {
    component.update(0.1);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 13.2 — Telehandler Asset Package, SHA-256 & Deferred Loading', () {
    test('All 19 approved Telehandler assets exist on disk, match SHA-256 metadata, and preload', () async {
      final repo = GameAssetRepository();
      expect(GameAssetRepository.telehandlerAssetIds.length, 19);

      final images = Images();
      final loaded = await repo.preloadAssets(
        images,
        includeAssetIds: GameAssetRepository.telehandlerAssetIds,
      );

      for (final id in GameAssetRepository.telehandlerAssetIds) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing asset definition for $id');
        expect(
          def!.targetAssetPath.contains('/components/'),
          isFalse,
          reason: '$id must not point to legacy components/ directory: ${def.targetAssetPath}',
        );
        expect(
          def.metadata['asset_identity_status'],
          'phase13_1_approved_sprite',
        );

        final file = File(def.targetAssetPath);
        expect(file.existsSync(), isTrue, reason: 'Missing file ${def.targetAssetPath}');

        final actualSha = _sha256Hex(file.readAsBytesSync());
        expect(actualSha, def.metadata['sha256'], reason: 'SHA-256 mismatch for $id');
        expect(loaded.containsKey(id), isTrue, reason: 'Failed to preload $id');
      }
    });

    test('Telehandler sprites are not preloaded when booting on Excavator, and load on demand for Level 5', () async {
      final game = ConstructionGame(
        autoPreload: true,
        deferSecondaryVehiclePreload: true,
        usePersistentArchive: false,
        missionConfig: MissionConfig.mission01Foundation(),
      );
      await game.onLoad();
      await game.world.onLoad();

      // Active Mission 1 -> Excavator visible, Telehandler sprites NOT preloaded
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);
      for (final id in GameAssetRepository.telehandlerAssetIds) {
        expect(
          game.assetRepository.isLoaded(game.images, id),
          isFalse,
          reason: '$id should stay deferred when Excavator mission is active',
        );
      }

      // Select Level 5 on demand -> decodes all 19 Telehandler sprites and mounts modular rig
      await game.world.ensureVehicleAssetsReady(VehicleType.telehandler);
      game.world.vehicleManager.selectVehicle(VehicleType.telehandler);

      for (final id in GameAssetRepository.telehandlerAssetIds) {
        expect(
          game.assetRepository.isLoaded(game.images, id),
          isTrue,
          reason: '$id should be loaded after selecting Telehandler Level 5',
        );
      }
      expect(game.world.telehandler.hasModularRig, isTrue);
      expect(game.world.telehandler.isVisible, isTrue);
      expect(game.world.excavator.isVisible, isFalse);
      expect(game.world.dumpTruck.isVisible, isFalse);
    });
  });

  group('Phase 13.2 — Modular Component Hierarchy, Alignment & Kinematics', () {
    test('TelehandlerComponent mounts complete 19-sprite child hierarchy with calibrated pivots & Z-order', () async {
      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
        missionConfig: MissionConfig.mission05TelehandlerSite(),
      );
      await game.onLoad();
      await game.world.onLoad();

      final th = game.world.telehandler;
      expect(th.hasModularRig, isTrue);
      expect(game.world.vehicleManager.activeVehicleType, VehicleType.telehandler);
      expect(th.isVisible, isTrue);
      expect(game.world.excavator.isVisible, isFalse);
      expect(game.world.dumpTruck.isVisible, isFalse);

      // Verify full Flame modular child component types
      expect(th.assemblyRoot, isA<TelehandlerAssemblyRoot>());
      expect(th.chassisPart, isA<TelehandlerChassisComponent>());
      expect(th.counterweightPart, isA<TelehandlerCounterweightComponent>());
      expect(th.rearLightsPart, isA<TelehandlerRearLightsComponent>());
      expect(th.exhaustPipePart, isA<TelehandlerExhaustPipeComponent>());
      expect(th.cabinPart, isA<TelehandlerCabinComponent>());
      expect(th.roofBeaconPart, isA<TelehandlerRoofBeaconComponent>());
      expect(th.outriggerPart, isA<TelehandlerOutriggerComponent>());
      expect(th.headlightsPart, isA<TelehandlerHeadlightsComponent>());
      expect(th.rearWheelPart, isA<TelehandlerRearWheelComponent>());
      expect(th.frontWheelPart, isA<TelehandlerFrontWheelComponent>());
      expect(th.rearMudguardPart, isA<TelehandlerRearMudguardComponent>());
      expect(th.frontMudguardPart, isA<TelehandlerFrontMudguardComponent>());
      expect(th.hydraulicPistonPart, isA<TelehandlerHydraulicPistonComponent>());
      expect(th.hydraulicCylinderPart, isA<TelehandlerHydraulicCylinderComponent>());
      expect(th.boomAssemblyPart, isA<TelehandlerBoomAssemblyComponent>());
      expect(th.innerBoomPart, isA<TelehandlerInnerBoomComponent>());
      expect(th.boomHeadPart, isA<TelehandlerBoomHeadComponent>());
      expect(th.boomBasePart, isA<TelehandlerBoomBaseComponent>());
      expect(th.forkCarriagePart, isA<TelehandlerForkCarriageComponent>());
      expect(th.forkPairPart, isA<TelehandlerForkPairComponent>());

      // Z-order layering checks
      expect(th.counterweightPart!.priority, lessThan(th.chassisPart!.priority));
      expect(th.exhaustPipePart!.priority, lessThan(th.chassisPart!.priority));
      expect(th.cabinPart!.priority, lessThan(th.chassisPart!.priority));
      expect(th.chassisPart!.priority, lessThan(th.frontWheelPart!.priority));
      expect(th.frontWheelPart!.priority, lessThan(th.frontMudguardPart!.priority));
      expect(th.hydraulicPistonPart!.priority, lessThan(th.hydraulicCylinderPart!.priority));
      expect(th.hydraulicCylinderPart!.priority, lessThan(th.boomAssemblyPart!.priority));
      expect(th.innerBoomPart!.priority, lessThan(th.boomBasePart!.priority));
      expect(th.boomHeadPart!.priority, lessThan(th.boomBasePart!.priority));
      expect(th.boomBasePart!.priority, lessThan(th.forkCarriagePart!.priority));

      // Verify wheel centers, opaque ground contact, and native circular aspect
      final expectedTyreWorldDia =
          VehicleScaleConfig.telehandler.frontWheelRadiusPx * 2.0; // 72.0 px
      for (final w in [th.rearWheelPart!, th.frontWheelPart!]) {
        expect(
          w.position.y + expectedTyreWorldDia * 0.5,
          closeTo(0.0, 1e-4),
        );
        final ratioDiff = (w.size.x / w.size.y) - (219.0 / 220.0);
        expect(ratioDiff.abs(), lessThan(1e-4));
      }

      // Inner boom must NOT stretch non-uniformly during full extension
      final restInnerSize = th.innerBoomPart!.size.clone();
      final restInnerPosX = th.innerBoomPart!.position.x;
      th.restoreKinematicState(pitchRad: 0.45, extensionRatio: 1.0, tiltRad: 0.20, outriggerRatio: 1.0);
      th.update(0.016);

      expect(th.innerBoomPart!.size.x, closeTo(restInnerSize.x, 1e-6));
      expect(th.innerBoomPart!.size.y, closeTo(restInnerSize.y, 1e-6));
      expect(
        th.innerBoomPart!.position.x - restInnerPosX,
        closeTo(
          TelehandlerGeometrySpec.maxBoomStrokeMasterPx *
              TelehandlerGeometrySpec.worldScale,
          1e-3,
        ),
      );

      // Boom head coupler stays attached to inner boom right flange
      expect(th.boomHeadPart!.position.x, closeTo(th.innerBoomPart!.position.x, 1e-6));
      expect(th.boomHeadPart!.position.y, closeTo(th.innerBoomPart!.position.y, 1e-6));

      // Hydraulic cylinder and piston share identical 2-pin aim angle while piston stays on clevis
      final expectedClevis = TelehandlerGeometrySpec.computeBoomClevisLocal(th.boomPitchRad);
      expect(th.hydraulicPistonPart!.position.x, closeTo(expectedClevis.x, 1e-4));
      expect(th.hydraulicPistonPart!.position.y, closeTo(expectedClevis.y, 1e-4));
      expect(
        th.hydraulicCylinderPart!.angle,
        closeTo(th.hydraulicPistonPart!.angle, 1e-6),
      );

      // Fork carriage & tilt: world angle = -forkTiltRad regardless of boom pitch
      final worldCarriageAngle =
          th.boomAssemblyPart!.angle + th.forkCarriagePart!.angle;
      expect(worldCarriageAngle, closeTo(-0.20, 1e-6));
      expect(
        th.forkPairPart!.position.x,
        closeTo(
          TelehandlerGeometrySpec.forkMountInCarriageMasterX *
              TelehandlerGeometrySpec.worldScale,
          1e-4,
        ),
      );
      expect(
        th.forkPairPart!.position.y,
        closeTo(
          TelehandlerGeometrySpec.forkMountInCarriageMasterY *
              TelehandlerGeometrySpec.worldScale,
          1e-4,
        ),
      );

      // Outrigger deploys strictly vertically onto ground line
      final restOutY = TelehandlerGeometrySpec.masterPoint(
        TelehandlerGeometrySpec.outriggerRestMasterX,
        TelehandlerGeometrySpec.outriggerRestMasterY,
      ).y;
      expect(
        th.outriggerPart!.position.y - restOutY,
        closeTo(
          TelehandlerGeometrySpec.outriggerDeployDropMasterPx *
              TelehandlerGeometrySpec.worldScale,
          1e-4,
        ),
      );

      // Render complete tree cleanly without errors
      th.showCalibrationOverlay = true;
      th.update(0.016);
      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      th.renderTree(canvas);
      final pic = recorder.endRecording();
      expect(pic, isNotNull);
      pic.dispose();
    });

    test('Telehandler brake and outrigger retraction work smoothly cleanly within limits', () {
      final th = TelehandlerComponent(position: Vector2(950.0, GameConstants.groundSurfaceY));
      th.isDrivingForward = true;
      _stepUpdate(th, 0.8);
      expect(th.linearVelocity, greaterThan(50.0));
      expect(th.wheelAngleRad, greaterThan(0.0));

      th.isDrivingForward = false;
      th.isBraking = true;
      _stepUpdate(th, 0.6);
      expect(th.linearVelocity, 0.0);

      th.isBraking = false;
      th.isDeployingOutriggers = true;
      _stepUpdate(th, 1.0);
      expect(th.isOutriggerDeployed, isTrue);
      th.isDeployingOutriggers = false;

      th.isRetractingOutriggers = true;
      _stepUpdate(th, 1.0);
      expect(th.outriggerDeployRatio, 0.0);
      expect(th.isOutriggerDeployed, isFalse);
    });
  });

  group('Phase 13.2 — Operator Controls & Live Visual Verification Captures', () {
    testWidgets(
      'Renders Level 5 Telehandler UI controls without stuck flags and captures visual screenshots',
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
          missionConfig: MissionConfig.mission05TelehandlerSite(),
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
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 50));
        final th = game.world.telehandler;
        expect(th.hasModularRig, isTrue);

        // Verify Telehandler mechanical drive + boom + fork + outrigger + interact controls
        const holdKeys = [
          ValueKey('th_btn_reverse'),
          ValueKey('th_btn_forward'),
          ValueKey('th_btn_brake'),
          ValueKey('th_btn_boom_up'),
          ValueKey('th_btn_boom_dn'),
          ValueKey('th_btn_boom_ext'),
          ValueKey('th_btn_boom_ret'),
          ValueKey('th_btn_fork_up'),
          ValueKey('th_btn_fork_dn'),
          ValueKey('th_btn_outrigger_deploy'),
          ValueKey('th_btn_outrigger_retract'),
        ];
        for (final key in holdKeys) {
          expect(find.byKey(key), findsOneWidget);
          final g = await tester.startGesture(tester.getCenter(find.byKey(key)));
          await tester.pump();
          game.update(0.1);
          await g.up();
          await tester.pump();
          expect(th.isDrivingForward, isFalse);
          expect(th.isDrivingReverse, isFalse);
          expect(th.isBraking, isFalse);
          expect(th.isRaisingBoom, isFalse);
          expect(th.isLoweringBoom, isFalse);
          expect(th.isExtendingBoom, isFalse);
          expect(th.isRetractingBoom, isFalse);
          expect(th.isTiltingForkUp, isFalse);
          expect(th.isTiltingForkDown, isFalse);
          expect(th.isDeployingOutriggers, isFalse);
          expect(th.isRetractingOutriggers, isFalse);
        }
        expect(find.byKey(const ValueKey('th_btn_interact')), findsOneWidget);

        // Position near depot for clean centered screenshots
        th.position.x = 640.0;
        th.restoreKinematicState(pitchRad: 0.0, extensionRatio: 0.0, tiltRad: 0.0, outriggerRatio: 0.0);
        game.camera.viewfinder.position = Vector2(640.0, game.camera.viewfinder.position.y);
        await tester.pump();

        final outDir = Directory('verification/phase13_2/screenshots');
        outDir.createSync(recursive: true);

        Future<void> snap(String filename) async {
          game.update(0.016);
          await tester.pump();
          await tester.runAsync(() async {
            final ro = boundaryKey.currentContext!.findRenderObject()!
                as RenderRepaintBoundary;
            final img = await ro.toImage(pixelRatio: 1.0);
            final bd = await img.toByteData(format: ui.ImageByteFormat.png);
            await File('${outDir.path}/$filename')
                .writeAsBytes(bd!.buffer.asUint8List());
          });
        }

        await snap('th_rest.png');

        th.restoreKinematicState(pitchRad: 0.45, extensionRatio: 0.85, tiltRad: 0.12, outriggerRatio: 1.0);
        await snap('th_articulated.png');

        th.showCalibrationOverlay = true;
        await snap('th_calibration_overlay.png');
        th.showCalibrationOverlay = false;

        // Verify zero overlap between bottom control pods and centered vehicle silhouette
        final fwdRect = tester.getRect(find.byKey(const ValueKey('th_btn_forward')));
        final extRect = tester.getRect(find.byKey(const ValueKey('th_btn_boom_ext')));
        expect(fwdRect.top, greaterThan(570.0));
        expect(extRect.top, greaterThan(570.0));
        expect(fwdRect.right, lessThan(420.0));
        expect(extRect.left, greaterThan(860.0));

        // Verify Excavator & Dump Truck remain cleanly unaffected
        game.campaignManager.unlockAllMissions();
        expect(game.campaignManager.selectMission('foundation_excavation_01'), isTrue);
        await tester.pump();
        expect(game.world.vehicleManager.activeVehicleType, VehicleType.excavator);
        expect(game.world.excavator.isVisible, isTrue);
        expect(game.world.telehandler.isVisible, isFalse);

        expect(game.campaignManager.selectMission('dump_truck_site_04'), isTrue);
        await tester.pump();
        expect(game.world.vehicleManager.activeVehicleType, VehicleType.dumpTruck);
        expect(game.world.dumpTruck.isVisible, isTrue);
        expect(game.world.telehandler.isVisible, isFalse);
      },
    );
  });
}
