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

  group('Phase 16.6.3.5 — Mobile Crane V6.1.5 Continuous Wire Rope', () {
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
      MobileCraneV611WinchCableAndHook.enableContinuousWireRope = true;
      crane = MobileCraneComponent(componentSprites: sprites);
    });

    test('single continuous cable route connects rear pulley -> boom tip -> hanger across extension, luffing, and hoisting', () {
      expect(MobileCraneV611WinchCableAndHook.enableContinuousWireRope, isTrue);
      final upper = crane.v611UpperGroup!;
      final winch = upper.winchCableAndHook;

      // Retracted at 17.24 deg
      crane.restoreKinematicState(
        pitchRad: 17.24 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 60.0,
      );
      final ptsRetracted = winch.computeCableWaypoints();
      expect(ptsRetracted.length, equals(4));
      expect(ptsRetracted[3], equals(winch.hookBlockPart!.position));
      expect(ptsRetracted[2].x, closeTo(ptsRetracted[3].x, 1e-4));

      // Extended 100% at 34 deg, lowered hook
      crane.restoreKinematicState(
        pitchRad: 34.0 * math.pi / 180.0,
        extensionRatio: 1.0,
        cableLen: 150.0,
      );
      final ptsExtended = winch.computeCableWaypoints();
      expect(ptsExtended[0].x, closeTo(ptsRetracted[0].x, 3.0));
      expect(ptsExtended[1].x, greaterThan(ptsRetracted[1].x));
      expect(ptsExtended[3], equals(winch.hookBlockPart!.position));
      expect(ptsExtended[3].y - ptsExtended[2].y, closeTo(150.0, 1e-3));
      expect(ptsExtended[2].x, closeTo(ptsExtended[3].x, 1e-4));
    });

    test('exactly ONE vertical cable strand descends between boom-tip pulley and yellow hanger (no duplicate strands)', () async {
      crane.restoreKinematicState(
        pitchRad: 25.0 * math.pi / 180.0,
        extensionRatio: 0.75,
        cableLen: 150.0,
      );
      final img = await _renderPose(
        crane: crane,
        outPath:
            'verification/phase16_6_3_5/07_hanger_cable_attachment_closeup.png',
        width: 1400,
        height: 900,
        zoom: 1.85,
        focusOffset: Vector2(-500, 380),
      );
      final rgba = (await img.toByteData(format: ui.ImageByteFormat.rawRgba))!;
      final bytes = rgba.buffer.asUint8List();

      // Count contiguous dark cable runs on scanline y=340 (between boom tip & hanger)
      int runs = 0;
      bool inRun = false;
      for (int x = 150; x <= 500; x++) {
        final idx = (340 * 1400 + x) * 4;
        final isBg = bytes[idx] == 0xE3 &&
            bytes[idx + 1] == 0xF2 &&
            bytes[idx + 2] == 0xFD;
        if (!isBg && !inRun) {
          runs++;
          inRun = true;
        } else if (isBg) {
          inRun = false;
        }
      }
      expect(runs, equals(1));
    });

    test('generates all 10 Phase 16.6.3.5 visual verification previews', () async {
      // 1. Boom fully retracted
      crane.restoreKinematicState(
        pitchRad: 17.24 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 80.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_5/01_boom_retracted.png',
      );

      // 2. Boom intermediate extension
      crane.restoreKinematicState(
        pitchRad: 22.0 * math.pi / 180.0,
        extensionRatio: 0.5,
        cableLen: 110.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_5/02_boom_intermediate.png',
      );

      // 3. Boom fully extended
      crane.restoreKinematicState(
        pitchRad: 25.0 * math.pi / 180.0,
        extensionRatio: 1.0,
        cableLen: 130.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_5/03_boom_extended.png',
        focusOffset: Vector2(-80, 0),
      );

      // 4. Rear circular pulley and cable connection close-up
      crane.restoreKinematicState(
        pitchRad: 17.24 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 80.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_5/04_rear_pulley_cable_closeup.png',
        zoom: 2.5,
        focusOffset: Vector2(820, 560),
      );

      // 5. Cable routing along the crane stick
      crane.restoreKinematicState(
        pitchRad: 22.0 * math.pi / 180.0,
        extensionRatio: 0.6,
        cableLen: 100.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_5/05_cable_along_boom_stick.png',
        zoom: 1.65,
        focusOffset: Vector2(120, 380),
      );

      // 6. Boom-tip pulley and cable routing close-up
      crane.restoreKinematicState(
        pitchRad: 22.0 * math.pi / 180.0,
        extensionRatio: 0.5,
        cableLen: 130.0,
      );
      await _renderPose(
        crane: crane,
        outPath:
            'verification/phase16_6_3_5/06_boom_tip_pulley_cable_closeup.png',
        zoom: 2.3,
        focusOffset: Vector2(-420, 500),
      );

      // 8. Hook fully lowered
      crane.restoreKinematicState(
        pitchRad: 25.0 * math.pi / 180.0,
        extensionRatio: 0.5,
        cableLen: 160.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_5/08_hook_lowered.png',
      );

      // 9. Hook raised
      crane.restoreKinematicState(
        pitchRad: 25.0 * math.pi / 180.0,
        extensionRatio: 0.5,
        cableLen: 30.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_5/09_hook_raised.png',
      );

      // 10. Boom raised to 50 deg
      crane.restoreKinematicState(
        pitchRad: 50.0 * math.pi / 180.0,
        extensionRatio: 0.4,
        cableLen: 120.0,
      );
      await _renderPose(
        crane: crane,
        outPath: 'verification/phase16_6_3_5/10_boom_raised_50_deg.png',
        zoom: 0.85,
        focusOffset: Vector2(0, 40),
      );
    });
  });
}
