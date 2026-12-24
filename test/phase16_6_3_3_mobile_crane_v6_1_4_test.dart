import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_v6_1_1_parts.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Map<String, Sprite>> _loadAllV614Sprites(
  GameAssetRepository repo,
  Images images,
) async {
  await repo.preloadAssets(
    images,
    includeAssetIds: GameAssetRepository.mobileCraneV614AssetIds,
  );
  final map = <String, Sprite>{};
  for (final id in GameAssetRepository.mobileCraneV614AssetIds) {
    final def = repo.getAsset(id)!;
    final key =
        def.sourceFilename.replaceAll('.png', '').replaceAll('v6_1_4_', 'v6_1_1_');
    final img = repo.getImage(images, id)!;
    map[key] = Sprite(img);
  }
  return map;
}

Future<ui.Image> _renderPose({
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
  return image;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 16.6.3.3 — Mobile Crane V6.1.4 Vertical Rope Removal', () {
    late GameAssetRepository repo;
    late Images images;
    late Map<String, Sprite> sprites;
    late MobileCraneComponent crane;

    setUpAll(() async {
      repo = GameAssetRepository();
      images = Images();
      sprites = await _loadAllV614Sprites(repo, images);
    });

    setUp(() {
      MobileCraneV611WinchCableAndHook.enableContinuousWireRope = false;
      crane = MobileCraneComponent(componentSprites: sprites);
    });

    tearDown(() {
      MobileCraneV611WinchCableAndHook.enableContinuousWireRope = true;
    });

    test('all 45 V6.1.4 assets decode cleanly and V5/V6.1.1/V6.1.2/V6.1.3 remain preserved', () {
      expect(GameAssetRepository.mobileCraneV614AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneV613AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneV612AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneV611AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneAssetIds.length, equals(38));

      final boomTipPulley =
          repo.getAsset(GameAssetRepository.idCraneV614BoomTipPulley)!;
      final rearPulley =
          repo.getAsset(GameAssetRepository.idCraneV614RearRopeGuidePulley)!;
      final block = repo.getAsset(GameAssetRepository.idCraneV614HookBlock)!;
      final hook = repo.getAsset(GameAssetRepository.idCraneV614LiftingHook)!;
      expect(boomTipPulley.targetAssetPath, contains('mobile_crane_v6_1_4'));
      expect(rearPulley.targetAssetPath, contains('mobile_crane_v6_1_4'));
      expect(block.width, equals(128));
      expect(block.height, equals(176));
      expect(hook.width, equals(84));
      expect(hook.height, equals(126));
    });

    test('vertical rope strands are completely removed while circular pulleys and hook remain preserved', () async {
      final upper = crane.v611UpperGroup!;
      final boom = upper.boomGroup;
      final winch = upper.winchCableAndHook;

      // Circular pulleys and yellow hanger/hook remain mounted; coiled vertical winchDrum is removed
      expect(boom.tipPulley, isNotNull);
      expect(boom.lowerPulley, isNotNull);
      expect(upper.rearPulley, isNotNull);
      expect(upper.winchDrum, isNull);
      expect(winch.hookBlockPart, isNotNull);
      expect(winch.liftingHookPart, isNotNull);

      // Render hanger & hook lowered at 150px and verify zero dark vertical rope pixels
      // in the horizontal band strictly between boom-head lower pulley and hook block top.
      crane.restoreKinematicState(
        pitchRad: 25.0 * math.pi / 180.0,
        extensionRatio: 0.75,
        cableLen: 150.0,
      );
      final img = await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_3/04_hanger_and_hook_no_vertical_ropes.png',
        width: 1400,
        height: 820,
        zoom: 1.5,
        focusOffset: Vector2(-360, 260),
      );
      final rgba = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final bytes = rgba.buffer.asUint8List();

      // Sample horizontal scanline y=340 across x=800..1150 (gap between boom tip & hook block)
      // Must be pure background (0xE3, 0xF2, 0xFD) with no dark vertical cable pixels.
      int nonBgPixels = 0;
      for (int x = 800; x <= 1150; x++) {
        final idx = (340 * 1400 + x) * 4;
        final r = bytes[idx];
        final g = bytes[idx + 1];
        final b = bytes[idx + 2];
        if (r != 0xE3 || g != 0xF2 || b != 0xFD) {
          nonBgPixels++;
        }
      }
      expect(nonBgPixels, equals(0));
    });

    test('generates all Phase 16.6.3.3 visual verification previews', () async {
      // 1. Complete crane at 100% boom extension
      crane.restoreKinematicState(
        pitchRad: 25.0 * math.pi / 180.0,
        extensionRatio: 1.0,
        cableLen: 120.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_3/01_crane_boom_100_pct.png',
        width: 1600,
        height: 900,
        zoom: 0.95,
        focusOffset: Vector2(-80, 0),
      );

      // 2. Close-up of boom tip and circular pulley detail
      crane.restoreKinematicState(
        pitchRad: 20.0 * math.pi / 180.0,
        extensionRatio: 0.5,
        cableLen: 140.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_3/02_boom_tip_circular_pulley_closeup.png',
        zoom: 2.2,
        focusOffset: Vector2(-380, 480),
      );

      // 3. Close-up of rear counterweight and its circular rope detail
      crane.restoreKinematicState(
        pitchRad: 17.24 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 80.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_3/03_counterweight_circular_rope_closeup.png',
        zoom: 2.4,
        focusOffset: Vector2(820, 560),
      );

      // 5. Full crane with all requested details visible
      crane.restoreKinematicState(
        pitchRad: 22.0 * math.pi / 180.0,
        extensionRatio: 0.35,
        cableLen: 110.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_3/05_full_crane_all_details.png',
        zoom: 1.05,
      );
    });
  });
}
