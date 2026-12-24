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

Future<Map<String, Sprite>> _loadV614Sprites(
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
  double width = 1600,
  double height = 900,
  double zoom = 0.95,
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

  group('Phase 16.6.3.3.1 — Targeted Boom-Tip Vertical Rope Removal', () {
    late GameAssetRepository repo;
    late Images images;
    late Map<String, Sprite> sprites;
    late MobileCraneComponent crane;

    setUpAll(() async {
      repo = GameAssetRepository();
      images = Images();
      sprites = await _loadV614Sprites(repo, images);
    });

    setUp(() {
      MobileCraneV611WinchCableAndHook.enableContinuousWireRope = false;
      crane = MobileCraneComponent(componentSprites: sprites);
    });

    tearDown(() {
      MobileCraneV611WinchCableAndHook.enableContinuousWireRope = true;
    });

    test('100% boom extension has zero vertical rope strands and preserves both circular details and hook', () async {
      final upper = crane.v611UpperGroup!;
      final boom = upper.boomGroup;
      final winch = upper.winchCableAndHook;

      expect(boom.tipPulley, isNotNull);
      expect(boom.lowerPulley, isNotNull);
      expect(upper.rearPulley, isNotNull);
      expect(winch.hookBlockPart, isNotNull);
      expect(winch.liftingHookPart, isNotNull);

      crane.restoreKinematicState(
        pitchRad: 25.0 * math.pi / 180.0,
        extensionRatio: 1.0,
        cableLen: 140.0,
      );

      await _renderPose(
        crane: crane,
        outPath:
            'verification/phase16_6_3_3_1/01_full_crane_100_pct_boom_no_vertical_rope.png',
        width: 1600,
        height: 900,
        zoom: 0.95,
        focusOffset: Vector2(-80, 0),
      );

      final closeupImg = await _renderPose(
        crane: crane,
        outPath:
            'verification/phase16_6_3_3_1/02_boom_tip_and_hanger_closeup_no_vertical_rope.png',
        width: 1400,
        height: 900,
        zoom: 1.85,
        focusOffset: Vector2(-560, 420),
      );

      final rgba =
          (await closeupImg.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final bytes = rgba.buffer.asUint8List();

      // Verify the entire vertical gap band between boom-tip pulley and yellow hanger
      // is pure background (#E3F2FD) with 0 non-background rope pixels.
      int nonBgPixels = 0;
      for (int y = 430; y <= 500; y++) {
        for (int x = 600; x <= 950; x++) {
          final idx = (y * 1400 + x) * 4;
          if (bytes[idx] != 0xE3 ||
              bytes[idx + 1] != 0xF2 ||
              bytes[idx + 2] != 0xFD) {
            nonBgPixels++;
          }
        }
      }
      expect(nonBgPixels, equals(0));
    });
  });
}
