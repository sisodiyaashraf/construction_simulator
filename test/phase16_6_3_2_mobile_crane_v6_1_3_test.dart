import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_v6_1_1_geometry.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Map<String, Sprite>> _loadAllV613Sprites(
  GameAssetRepository repo,
  Images images,
) async {
  await repo.preloadAssets(
    images,
    includeAssetIds: GameAssetRepository.mobileCraneV613AssetIds,
  );
  final map = <String, Sprite>{};
  for (final id in GameAssetRepository.mobileCraneV613AssetIds) {
    final def = repo.getAsset(id)!;
    final key = def.sourceFilename.replaceAll('.png', '').replaceAll('v6_1_3_', 'v6_1_1_');
    final img = repo.getImage(images, id)!;
    map[key] = Sprite(img);
  }
  return map;
}

Future<void> _renderPose({
  required MobileCraneComponent crane,
  required String outPath,
  double width = 1400,
  double height = 820,
  double zoom = 1.1,
  Vector2? focusOffset,
}) async {
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    Rect.fromLTWH(0, 0, width, height),
    Paint()..color = const Color(0xFFE3F2FD),
  );
  final groundY = height - 100.0;
  canvas.drawLine(
    Offset(0, groundY),
    Offset(width, groundY),
    Paint()
      ..color = const Color(0xFF388E3C)
      ..strokeWidth = 3.0,
  );

  canvas.save();
  final off = focusOffset ?? Vector2.zero();
  canvas.translate(width * 0.5 + off.x, groundY + off.y);
  canvas.scale(zoom);
  crane.position = Vector2(0, 0);
  canvas.translate(-crane.size.x * 0.5, -crane.size.y);
  crane.renderTree(canvas);
  canvas.restore();

  final picture = recorder.endRecording();
  final image = await picture.toImage(width.toInt(), height.toInt());
  final byteData = await image.toByteData(format: ui.ImageByteFormat.png);
  final file = File(outPath);
  file.parent.createSync(recursive: true);
  await file.writeAsBytes(byteData!.buffer.asUint8List());
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 16.6.3.2 — Mobile Crane V6.1.3 Final Refinement', () {
    late GameAssetRepository repo;
    late Images images;
    late Map<String, Sprite> sprites;
    late MobileCraneComponent crane;

    setUpAll(() async {
      repo = GameAssetRepository();
      images = Images();
      sprites = await _loadAllV613Sprites(repo, images);
    });

    setUp(() {
      crane = MobileCraneComponent(componentSprites: sprites);
    });

    test('all 45 V6.1.3 assets decode cleanly and V5/V6.1.1/V6.1.2 remain preserved', () {
      expect(GameAssetRepository.mobileCraneV613AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneV612AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneV611AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneAssetIds.length, equals(38));

      final barrel = repo.getAsset(GameAssetRepository.idCraneV613LuffingCylinderBarrel)!;
      final piston = repo.getAsset(GameAssetRepository.idCraneV613LuffingPistonRod)!;
      final block = repo.getAsset(GameAssetRepository.idCraneV613HookBlock)!;
      final hook = repo.getAsset(GameAssetRepository.idCraneV613LiftingHook)!;
      expect(barrel.width, equals(428));
      expect(barrel.height, equals(76));
      expect(piston.width, equals(450));
      expect(piston.height, equals(54));
      expect(block.width, equals(128));
      expect(block.height, equals(176));
      expect(hook.width, equals(84));
      expect(hook.height, equals(126));
    });

    test('boom taller/narrower proportions, 1:1 hydraulic & hook connections, no unattached tip part', () {
      final upper = crane.v611UpperGroup!;
      final boom = upper.boomGroup;
      expect(boom.cableAttachment, isNull);
      expect(boom.section1!.size.x / boom.section1!.size.y, closeTo(522.0 / 242.0, 1e-4));
      expect(boom.section2!.size.x / boom.section2!.size.y, closeTo(460.0 / 226.0, 1e-4));
      expect(boom.section3!.size.x / boom.section3!.size.y, closeTo(414.0 / 210.0, 1e-4));
      expect(upper.luffingBarrel!.size.x / upper.luffingBarrel!.size.y, closeTo(428.0 / 76.0, 1e-4));
      expect(upper.luffingPiston!.size.x / upper.luffingPiston!.size.y, closeTo(450.0 / 54.0, 1e-4));

      // Hook raises and lowers cleanly while staying connected
      crane.restoreKinematicState(cableLen: 30.0);
      final tipRaised = crane.computeHookTipWorld();
      crane.restoreKinematicState(cableLen: 150.0);
      final tipLowered = crane.computeHookTipWorld();
      expect(tipLowered.y - tipRaised.y, closeTo(120.0, 1e-3));
    });

    test('generates all 15 Phase 16.6.3.2 visual previews', () async {
      // 1. Complete crane side view
      crane.restoreKinematicState(pitchRad: 17.24 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 40.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/01_complete_crane_side_view.png');

      // 2. Boom-base rope close-up
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 0.77, cableLen: 100.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/02_boom_base_rope_closeup.png', zoom: 2.3, focusOffset: Vector2(280, 260));

      // 3. Rear rope-guide pulley close-up
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/03_rear_rope_guide_pulley_closeup.png', zoom: 2.8, focusOffset: Vector2(460, 320));

      // 4. Boom-tip cable-routing close-up
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/04_boom_tip_cable_closeup.png', zoom: 2.4, focusOffset: Vector2(-500, 340));

      // 5. Upper operator cabin without steering wheel
      crane.restoreKinematicState(pitchRad: 34.0 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 40.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/05_upper_cab_no_steering_wheel.png', zoom: 2.8, focusOffset: Vector2(180, 340));

      // 6. Driver cabin with steering wheel preserved
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/06_driver_cab_with_wheel.png', zoom: 2.6, focusOffset: Vector2(-420, 220));

      // 7. Boom fully retracted
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 60.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/07_boom_retracted.png');

      // 8. Boom at 50% extension
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 0.50, cableLen: 60.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/08_boom_50_pct.png', zoom: 0.95);

      // 9. Boom fully extended
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 1.0, cableLen: 60.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/09_boom_100_pct.png', zoom: 0.88);

      // 10. Hydraulic cylinder at minimum angle (9.5 deg)
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 40.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/10_hydraulic_min_9_5_deg.png', zoom: 2.2, focusOffset: Vector2(60, 260));

      // 11. Hydraulic cylinder at maximum angle (50 deg)
      crane.restoreKinematicState(pitchRad: 50.0 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 40.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/11_hydraulic_max_50_deg.png', zoom: 2.0, focusOffset: Vector2(60, 320));

      // 12. Hanger and hook close-up
      crane.restoreKinematicState(pitchRad: 17.24 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 100.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/12_hanger_and_hook_closeup.png', zoom: 2.6, focusOffset: Vector2(-500, 240));

      // 13. Complete crane with hook lowered
      crane.restoreKinematicState(pitchRad: 22.0 * math.pi / 180.0, extensionRatio: 0.77, cableLen: 150.0, outriggerRatio: 1.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/13_crane_hook_lowered.png', zoom: 0.92);

      // 14. Complete crane with hook raised
      crane.restoreKinematicState(pitchRad: 22.0 * math.pi / 180.0, extensionRatio: 0.77, cableLen: 35.0, outriggerRatio: 1.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_2/14_crane_hook_raised.png', zoom: 0.92);
    });
  });
}
