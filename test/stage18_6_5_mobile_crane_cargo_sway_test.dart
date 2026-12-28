import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physical_state.dart';
import 'package:construction_simulator/game/components/construction_object/physics/object_physical_interaction_state.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

void _step(MobileCraneComponent crane, double seconds, {double dt = 1.0 / 60.0}) {
  final steps = (seconds / dt).round();
  for (var i = 0; i < steps; i++) {
    crane.update(dt);
  }
}

ConstructionObjectPhysicalState _makeBeam() {
  return const ConstructionObjectPhysicalState(
    id: 'steel_beam_01',
    type: 'steelBeam',
    worldX: 1000.0,
    groundY: 120.0,
    width: 120.0,
    height: 32.0,
    interactionState: ObjectPhysicalInteractionState.carried,
  );
}

Future<void> _renderCranePreview(
  MobileCraneComponent crane,
  String filename,
) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder, const Rect.fromLTWH(0, 0, 1200, 620));
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 1200, 620),
    Paint()..color = const Color(0xFF9AC0F5),
  );
  canvas.drawRect(
    const Rect.fromLTWH(0, 500, 1200, 120),
    Paint()..color = const Color(0xFF5D4037),
  );
  canvas.save();
  canvas.translate(420.0, 500.0);
  canvas.scale(0.85, 0.85);
  canvas.translate(-crane.position.x, -crane.position.y);
  canvas.translate(
    crane.position.x - crane.size.x * 0.5,
    crane.position.y - crane.size.y,
  );
  crane.renderTree(canvas);
  canvas.restore();

  final picture = recorder.endRecording();
  final image = await picture.toImage(1200, 620);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File('verification/stage18_6_5/$filename');
  file.parent.createSync(recursive: true);
  file.writeAsBytesSync(bytes!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Stage 18.6.5 — Mobile Crane Suspended Cargo Sway', () {
    test('1–7. Stationary rest, acceleration response, Fwd->Rev transition, settling & limits', () {
      final crane = MobileCraneComponent(position: Vector2(1000, 120));
      crane.restoreKinematicState(cableLen: 100.0, cargo: _makeBeam());

      // 1. Starts with zero artificial oscillation when stationary
      _step(crane, 0.5);
      expect(crane.cargoSwayAngleRad, 0.0);
      expect(crane.cargoSwayAngularVelRad, 0.0);

      // 2. Acceleration produces restrained negative lag sway
      crane.input.moveForward = true;
      _step(crane, 0.25);
      expect(crane.cargoSwayAngleRad, lessThan(0.0));
      expect(crane.cargoSwayAngleRad.abs(), lessThanOrEqualTo(MobileCraneComponent.maxCargoSwayAngleRad));
      expect(crane.cargoSwayAngularVelRad.abs(), lessThanOrEqualTo(MobileCraneComponent.maxCargoSwayAngularVelRad));

      // 3. Forward -> Reverse transition produces controlled response within bounds
      _step(crane, 0.8);
      crane.input.moveForward = false;
      crane.input.moveReverse = true;
      for (var i = 0; i < 60; i++) {
        crane.update(1.0 / 60.0);
        expect(crane.cargoSwayAngleRad.abs(), lessThanOrEqualTo(MobileCraneComponent.maxCargoSwayAngleRad + 1e-9));
        expect(crane.cargoSwayAngularVelRad.abs(), lessThanOrEqualTo(MobileCraneComponent.maxCargoSwayAngularVelRad + 1e-9));
      }

      // 4 & 5. Deceleration & stationary crane cause sway to decay cleanly
      crane.input.moveReverse = false;
      crane.input.brake = true;
      _step(crane, 1.0);
      expect(crane.linearVelocity, 0.0);
      final swayAfterStop = crane.cargoSwayAngleRad.abs();
      _step(crane, 2.5);
      expect(crane.cargoSwayAngleRad.abs(), lessThanOrEqualTo(swayAfterStop));
      expect(crane.cargoSwayAngleRad.abs(), lessThan(0.01));
    });

    test('8–11. Attached during lifting/lowering, release resets sway, repeated cycles bounded', () {
      final crane = MobileCraneComponent(position: Vector2(1000, 120));
      crane.restoreKinematicState(cableLen: 120.0, cargo: _makeBeam());

      // 8 & 9. Lifting and lowering while moving keeps cargo attached & sway bounded
      crane.input.moveForward = true;
      crane.input.raiseHook = true;
      _step(crane, 0.4);
      expect(crane.isCarryingCargo, isTrue);
      expect(crane.cableLengthPx, lessThan(120.0));
      expect(crane.computeHookTipWorld().x.isFinite, isTrue);

      crane.input.raiseHook = false;
      crane.input.lowerHook = true;
      _step(crane, 0.4);
      expect(crane.isCarryingCargo, isTrue);
      expect(crane.cableLengthPx, greaterThan(100.0));
      crane.input.lowerHook = false;

      // 11. Repeated Fwd <-> Rev cycles do not accumulate unbounded sway
      for (var c = 0; c < 6; c++) {
        crane.input.moveForward = true;
        crane.input.moveReverse = false;
        _step(crane, 0.3);
        crane.input.moveForward = false;
        crane.input.moveReverse = true;
        _step(crane, 0.3);
        expect(crane.cargoSwayAngleRad.abs(), lessThanOrEqualTo(MobileCraneComponent.maxCargoSwayAngleRad + 1e-9));
      }

      // 10 & 14. Release resets sway cleanly
      crane.input.moveReverse = false;
      crane.suspendedCargo = null;
      crane.update(1.0 / 60.0);
      expect(crane.cargoSwayAngleRad, 0.0);
      expect(crane.cargoSwayAngularVelRad, 0.0);
    });

    test('12. Zero, negative, NaN, infinity, and large frame-spike dt remain safe', () {
      final crane = MobileCraneComponent(position: Vector2(1000, 120));
      crane.restoreKinematicState(cableLen: 100.0, cargo: _makeBeam());

      crane.input.moveForward = true;
      crane.update(0.0);
      crane.update(-0.5);
      crane.update(double.nan);
      crane.update(double.infinity);
      crane.update(5.0); // Clamped to 0.1s

      expect(crane.cargoSwayAngleRad.isFinite, isTrue);
      expect(crane.cargoSwayAngularVelRad.isFinite, isTrue);
      expect(crane.cargoSwayAngleRad.abs(), lessThanOrEqualTo(MobileCraneComponent.maxCargoSwayAngleRad));
    });

    testWidgets('13. Pause/resume and restart do not produce unexpected oscillation', (tester) async {
      final game = ConstructionGame(
        autoPreload: false,
        usePersistentArchive: false,
      );
      await game.world.onLoad();

      game.world.vehicleManager.selectVehicle(VehicleType.mobileCrane);
      game.world.mobileCrane.restoreKinematicState(cableLen: 100.0, cargo: _makeBeam());
      game.world.mobileCrane.input.moveForward = true;
      _step(game.world.mobileCrane, 0.2);
      final swayBeforePause = game.world.mobileCrane.cargoSwayAngleRad;

      game.pauseGameplay();
      game.update(0.1);
      expect(game.world.mobileCrane.cargoSwayAngleRad, swayBeforePause);

      game.resumeGameplay();
      await tester.runAsync(() => game.resetWorldSafely());
      expect(game.world.mobileCrane.cargoSwayAngleRad, 0.0);
      expect(game.world.mobileCrane.cargoSwayAngularVelRad, 0.0);
      expect(game.world.mobileCrane.suspendedCargo, isNull);

      game.disposeSession();
    });

    test('Visual verification: render Mobile Crane V6.1.5 previews across cargo sway states', () async {
      final repo = GameAssetRepository();
      final images = Images();
      await repo.preloadAssets(
        images,
        includeAssetIds: GameAssetRepository.mobileCraneV611AssetIds,
      );
      final sprites = <String, Sprite>{};
      for (final id in GameAssetRepository.mobileCraneV611AssetIds) {
        final def = repo.getAsset(id)!;
        final key = def.sourceFilename.replaceAll('.png', '');
        final img = repo.getImage(images, id)!;
        sprites[key] = Sprite(img);
      }

      final crane = MobileCraneComponent(
        position: Vector2(450, 390),
        componentSprites: sprites,
      );

      // 1. Stationary suspended cargo
      crane.restoreKinematicState(pitchRad: 0.35, extensionRatio: 0.5, cableLen: 110.0, cargo: _makeBeam());
      _step(crane, 0.2);
      await _renderCranePreview(crane, '01_stationary_cargo.png');

      // 2. Swinging under acceleration
      crane.input.moveForward = true;
      _step(crane, 0.25);
      await _renderCranePreview(crane, '02_swinging_acceleration.png');

      // 3. Settling after braking
      crane.input.moveForward = false;
      crane.input.brake = true;
      _step(crane, 2.5);
      await _renderCranePreview(crane, '03_settled_after_stop.png');

      // 4. Lowering & released
      crane.input.brake = false;
      crane.input.lowerHook = true;
      _step(crane, 0.4);
      await _renderCranePreview(crane, '04_lowering_cargo.png');

      crane.input.lowerHook = false;
      crane.suspendedCargo = null;
      crane.update(1.0 / 60.0);
      await _renderCranePreview(crane, '05_cargo_released.png');
    });
  });
}
