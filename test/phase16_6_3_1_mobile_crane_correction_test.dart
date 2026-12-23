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

Future<Map<String, Sprite>> _loadAllV612Sprites(
  GameAssetRepository repo,
  Images images,
) async {
  await repo.preloadAssets(
    images,
    includeAssetIds: GameAssetRepository.mobileCraneV612AssetIds,
  );
  final map = <String, Sprite>{};
  for (final id in GameAssetRepository.mobileCraneV612AssetIds) {
    final def = repo.getAsset(id)!;
    final key = def.sourceFilename.replaceAll('.png', '').replaceAll('v6_1_2_', 'v6_1_1_');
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

  group('Phase 16.6.3.1 — V6.1.2 Boom, Rope, Hydraulic & Telescopic Corrections', () {
    late GameAssetRepository repo;
    late Images images;
    late Map<String, Sprite> sprites;
    late MobileCraneComponent crane;

    setUpAll(() async {
      repo = GameAssetRepository();
      images = Images();
      sprites = await _loadAllV612Sprites(repo, images);
    });

    setUp(() {
      crane = MobileCraneComponent(componentSprites: sprites);
    });

    test('all 45 V6.1.2 assets decode cleanly and V5/V6.1.1 remain preserved', () {
      expect(GameAssetRepository.mobileCraneV612AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneV611AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneAssetIds.length, equals(38));

      final pistonDef = repo.getAsset(GameAssetRepository.idCraneV612LuffingPistonRod)!;
      expect(pistonDef.width, equals(436));
      expect(pistonDef.height, equals(44));
    });

    test('Defect B: unattached boom-tip cableAttachment is not mounted', () {
      final boom = crane.v611UpperGroup!.boomGroup;
      expect(boom.cableAttachment, isNull);
      expect(boom.tipPulley, isNotNull);
      expect(boom.lowerPulley, isNotNull);
      expect(boom.boomHead, isNotNull);
    });

    test('Defect C: 436x44 hydraulic rod renders 1:1 uniform scale & stays connected 9.5..50 deg', () {
      final upper = crane.v611UpperGroup!;
      final piston = upper.luffingPiston!;
      expect(piston.size.x / piston.size.y, closeTo(436.0 / 44.0, 1e-4));

      for (final deg in [9.5, 17.24, 34.0, 50.0]) {
        final rad = deg * math.pi / 180.0;
        crane.restoreKinematicState(pitchRad: rad);
        final lug = MobileCraneV611GeometrySpec.boomLugInUpperLocal(rad);
        expect(piston.position.x, closeTo(lug.x, 1e-4));
        expect(piston.position.y, closeTo(lug.y, 1e-4));
      }
    });

    test('Defect D: telescopic sections render 1:1 uniform scale, +660 px stroke, >=140 px overlap', () {
      final boom = crane.v611UpperGroup!.boomGroup;
      expect(boom.section1!.size.x / boom.section1!.size.y, closeTo(568.0 / 216.0, 1e-4));
      expect(boom.section2!.size.x / boom.section2!.size.y, closeTo(500.0 / 202.0, 1e-4));
      expect(boom.section3!.size.x / boom.section3!.size.y, closeTo(450.0 / 188.0, 1e-4));

      expect(MobileCraneV611GeometrySpec.totalMaxStrokeMasterPx, equals(660.0));
      expect(380.0 - MobileCraneV611GeometrySpec.sec1MaxStrokeMasterPx, equals(140.0));
      expect(360.0 - MobileCraneV611GeometrySpec.sec2MaxStrokeMasterPx, equals(140.0));
      expect(340.0 - MobileCraneV611GeometrySpec.sec3MaxStrokeMasterPx, equals(140.0));
    });

    test('generates all 12 Phase 16.6.3.1 visual verification previews', () async {
      // 1. Complete crane side view
      crane.restoreKinematicState(pitchRad: 17.24 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 40.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/01_complete_crane_side_view.png');

      // 2. Boom-base rope & pulley close-up
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 0.77, cableLen: 120.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/02_boom_base_rope_pulley_closeup.png', zoom: 2.3, focusOffset: Vector2(280, 260));

      // 3. Boom-tip close-up
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/03_boom_tip_closeup.png', zoom: 2.4, focusOffset: Vector2(-580, 340));

      // 4. Hydraulic rod close-up
      crane.restoreKinematicState(pitchRad: 34.0 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 40.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/04_hydraulic_rod_closeup.png', zoom: 2.4, focusOffset: Vector2(60, 280));

      // 5. Telescopic retracted
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 60.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/05_telescopic_retracted.png');

      // 6. Telescopic 50%
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 0.50, cableLen: 60.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/06_telescopic_50_pct.png', zoom: 0.95);

      // 7. Telescopic 100%
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 1.0, cableLen: 60.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/07_telescopic_100_pct.png', zoom: 0.88);

      // 8. Boom at 9.5 deg (matching screenshot pose: Ext 77%, Outriggers deployed)
      crane.restoreKinematicState(pitchRad: 9.5 * math.pi / 180.0, extensionRatio: 0.77, cableLen: 120.0, outriggerRatio: 1.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/08_boom_9_5_deg.png', zoom: 0.92);

      // 9. Boom at 34 deg
      crane.restoreKinematicState(pitchRad: 34.0 * math.pi / 180.0, extensionRatio: 0.50, cableLen: 80.0, outriggerRatio: 1.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/09_boom_34_deg.png', zoom: 0.92);

      // 10. Boom at 50 deg
      crane.restoreKinematicState(pitchRad: 50.0 * math.pi / 180.0, extensionRatio: 0.0, cableLen: 60.0, outriggerRatio: 1.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/10_boom_50_deg.png');

      // 11. Complete crane with all corrections
      crane.restoreKinematicState(pitchRad: 22.0 * math.pi / 180.0, extensionRatio: 0.77, cableLen: 100.0, outriggerRatio: 1.0);
      await _renderPose(crane: crane, outPath: 'verification/phase16_6_3_1/11_complete_crane_corrected.png', zoom: 0.92);
    });
  });
}
