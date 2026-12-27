import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/ui/operator_controls_overlay.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_v5_geometry.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_v5_parts.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void _stepUpdate(dynamic component, double seconds) {
  final steps = (seconds / 0.1).round();
  for (var i = 0; i < steps; i++) {
    component.update(0.1);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 16.5.0 — Mobile Crane V5 Asset Registration & Deferred Loading', () {
    test('all 38 Mobile Crane V5 assets are registered, exist on disk, and preload cleanly', () async {
      final repo = GameAssetRepository();
      expect(GameAssetRepository.mobileCraneAssetIds.length, 38);

      final images = Images();
      final loaded = await repo.preloadAssets(
        images,
        includeAssetIds: GameAssetRepository.mobileCraneAssetIds,
      );

      for (final id in GameAssetRepository.mobileCraneAssetIds) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing V5 definition for $id');
        expect(
          def!.targetAssetPath,
          startsWith('assets/images/vehicles/mobile_crane_v5/components/v5_'),
        );
        expect(File(def.targetAssetPath).existsSync(), isTrue);
        expect(loaded.containsKey(id), isTrue, reason: 'Failed to preload $id');
      }

      // Ensure zero legacy mobile_crane/components paths remain in repository
      for (final def in repo.getAllDefinitions()) {
        expect(
          def.targetAssetPath.contains('assets/images/vehicles/mobile_crane/components/'),
          isFalse,
          reason: 'Legacy mobile_crane path must not be registered: ${def.targetAssetPath}',
        );
      }
    });

    test('Level 8 defers V5 assets on Level 1 boot and loads on demand when selected', () async {
      final game = ConstructionGame(
        autoPreload: true,
        deferSecondaryVehiclePreload: true,
        usePersistentArchive: false,
      );
      await game.onLoad();
      await game.world.onLoad();

      // Default Level 1 should not preload V5 crane assets
      expect(
        game.assetRepository.isLoaded(
          game.images,
          GameAssetRepository.idCraneV5CarrierChassis,
        ),
        isFalse,
      );
      expect(game.world.mobileCrane.hasModularRig, isFalse);

      // Selecting Level 8 loads V5 assets and mounts exclusively mobileCrane
      game.campaignManager.unlockAllMissions();
      expect(game.campaignManager.selectMission('mobile_crane_site_08'), isTrue);
      await game.world.ensureVehicleAssetsReady(VehicleType.mobileCrane);
      game.update(0.016);

      expect(game.world.mobileCrane.hasModularRig, isTrue);
      expect(game.world.mobileCrane.parent, equals(game.world));
      expect(game.world.mobileCrane.isVisible, isTrue);
      expect(game.world.excavator.parent, isNull);
      expect(game.world.dumpTruck.parent, isNull);
      expect(game.world.telehandler.parent, isNull);
      expect(game.world.backhoeLoader.parent, isNull);
      expect(game.world.heavyHaul.parent, isNull);
    });
  });

  group('Phase 16.5.0 — Modular V5 Hierarchy, Kinematics & Mechanical Limits', () {
    late Map<String, Sprite> v5Sprites;

    setUpAll(() async {
      final repo = GameAssetRepository();
      final images = Images();
      await repo.preloadAssets(
        images,
        includeAssetIds: GameAssetRepository.mobileCraneAssetIds,
      );
      v5Sprites = <String, Sprite>{};
      for (final id in GameAssetRepository.mobileCraneAssetIds) {
        final def = repo.getAsset(id)!;
        final img = repo.getImage(images, id)!;
        final key = def.sourceFilename.replaceAll('.png', '');
        v5Sprites[key] = Sprite(img);
      }
    });

    test('Carrier mounts 5 wheels and 4 outriggers; wheels rotate while slewing keeps carrier still', () {
      final crane = MobileCraneComponent(
        position: Vector2(1000.0, 472.0),
        componentSprites: v5Sprites,
      );

      expect(crane.hasModularRig, isTrue);
      final root = crane.children.whereType<MobileCraneV5AssemblyRoot>().single;
      final carrier = root.children.whereType<MobileCraneV5CarrierGroup>().single;
      final upper = root.children.whereType<MobileCraneV5UpperStructureGroup>().single;

      expect(carrier.wheels.length, 5);
      expect(carrier.outriggers.length, 4);

      // Drive forward rotates all 5 wheels proportionally
      crane.input.moveForward = true;
      _stepUpdate(crane, 0.8);
      expect(crane.position.x, greaterThan(1000.0));
      expect(crane.wheelAngleRad, greaterThan(0.0));
      for (final w in carrier.wheels) {
        final diff = ((w.angle - crane.wheelAngleRad) % (2 * 3.141592653589793)).abs();
        expect(diff < 1e-5 || (2 * 3.141592653589793 - diff) < 1e-5, isTrue);
      }

      // Brake stops motion cleanly
      crane.input.moveForward = false;
      crane.input.brake = true;
      _stepUpdate(crane, 1.5);
      expect(crane.linearVelocity, 0.0);

      // Slewing upper structure moves upperDeck without moving carrier or wheels
      final chassisX = carrier.position.x;
      final wheelAngleBefore = carrier.wheels.first.angle;
      crane.input.brake = false;
      crane.input.rotateRight = true;
      _stepUpdate(crane, 1.0);
      expect(upper.upperDeck.position.x, isNot(0.0));
      expect(carrier.position.x, equals(chassisX));
      expect(carrier.wheels.first.angle, equals(wheelAngleBefore));
    });

    test('Boom pitch, telescopic extension, luffing hydraulics, winch & outriggers stay connected and clamped', () {
      final crane = MobileCraneComponent(
        position: Vector2(1000.0, 472.0),
        componentSprites: v5Sprites,
      );

      final root = crane.children.whereType<MobileCraneV5AssemblyRoot>().single;
      final carrier = root.children.whereType<MobileCraneV5CarrierGroup>().single;
      final upper = root.children.whereType<MobileCraneV5UpperStructureGroup>().single;

      final sec1Start = upper.boomGroup.section1!.position.x;
      final sec2Start = upper.boomGroup.section2!.position.x;
      final sec3Start = upper.boomGroup.section3!.position.x;
      final headStart = upper.boomGroup.boomHead!.position.x;

      // Raise & extend boom to maximum clamped limits
      crane.input.raiseBoom = true;
      crane.input.extendBoom = true;
      _stepUpdate(crane, 5.0);

      expect(crane.boomPitchRad, closeTo(1.10, 1e-6));
      expect(crane.boomExtensionRatio, closeTo(1.0, 1e-6));
      expect(upper.boomGroup.angle, closeTo(-1.10, 1e-6));
      expect(upper.boomGroup.section1!.position.x, greaterThan(sec1Start));
      expect(upper.boomGroup.section2!.position.x, greaterThan(sec2Start));
      expect(upper.boomGroup.section3!.position.x, greaterThan(sec3Start));
      expect(upper.boomGroup.boomHead!.position.x, greaterThan(headStart));

      // Hydraulic clevis pin and piston rod remain attached to boom lug
      expect(upper.luffingPiston!.position, upper.clevisPin!.position);
      expect(upper.luffingBarrel!.angle, closeTo(upper.luffingPiston!.angle, 1e-6));

      // Lower winch hook & verify winch drum, pulleys & hook block follow
      final hookBeforeLower = crane.computeHookTipWorld();
      final drumStart = upper.winchDrum!.angle;
      crane.input.lowerHook = true;
      _stepUpdate(crane, 5.0);
      expect(crane.cableLengthPx, closeTo(MobileCraneComponent.maxCableLengthPx, 1e-6));
      expect(upper.winchDrum!.angle, isNot(equals(drumStart)));
      expect(crane.computeHookTipWorld().y, greaterThan(hookBeforeLower.y + 100.0));

      // Deploy & retract outriggers; verify beam slide, leg drop & auto-clear flags
      crane.input.deployOutriggers = true;
      _stepUpdate(crane, 2.0);
      expect(crane.outriggerDeployRatio, 1.0);
      expect(crane.input.deployOutriggers, isFalse);
      expect(carrier.outriggers.first.currentLegDropWorldY, greaterThan(5.0));

      crane.input.retractOutriggers = true;
      _stepUpdate(crane, 2.0);
      expect(crane.outriggerDeployRatio, 0.0);
      expect(crane.input.retractOutriggers, isFalse);
      expect(carrier.outriggers.first.currentLegDropWorldY, closeTo(0.0, 1e-6));
    });

    test('Generates runtime Flame V5 assembly preview PNG from mounted V5 components', () async {
      final crane = MobileCraneComponent(
        position: Vector2(280.0, 290.0),
        componentSprites: v5Sprites,
      );
      crane.restoreKinematicState(
        pitchRad: MobileCraneV5GeometrySpec.boomReferenceAngleRad,
        extensionRatio: 0.25,
        cableLen: 55.0,
        outriggerRatio: 1.0,
      );
      crane.onGameResize(Vector2(640, 360));

      final recorder = ui.PictureRecorder();
      final canvas = Canvas(recorder);
      canvas.drawRect(
        const Rect.fromLTWH(0, 0, 640, 360),
        Paint()..color = const Color(0xFFEAF2F8),
      );
      canvas.drawLine(
        const Offset(0, 290),
        const Offset(640, 290),
        Paint()
          ..color = const Color(0xFF455A64)
          ..strokeWidth = 2.0,
      );
      crane.renderTree(canvas);
      final picture = recorder.endRecording();
      final image = await picture.toImage(640, 360);
      final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
      picture.dispose();
      image.dispose();

      final outFile = File(
        'verification/phase16_5_0/mobile_crane_v5_runtime_assembly_preview.png',
      );
      outFile.parent.createSync(recursive: true);
      outFile.writeAsBytesSync(byteData!.buffer.asUint8List());
      expect(outFile.existsSync(), isTrue);
      expect(outFile.lengthSync(), greaterThan(10000));
    });
  });

  group('Phase 16.5.0 — Controls Overlay Integration', () {
    testWidgets('Mobile Crane control pad renders BRAKE and all crane operation buttons', (WidgetTester tester) async {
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
      expect(game.campaignManager.selectMission('mobile_crane_site_08'), isTrue);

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

      expect(find.byKey(const ValueKey('mc_btn_reverse')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_forward')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_brake')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_stab')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_rot_l')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_rot_r')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_boom_up')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_boom_dn')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_boom_ext')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_boom_ret')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_hook_dn')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_hook_up')), findsOneWidget);
      expect(find.byKey(const ValueKey('mc_btn_hook_cargo')), findsOneWidget);
    });
  });
}
