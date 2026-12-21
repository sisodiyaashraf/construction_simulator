import 'dart:io';
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_v5_geometry.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_v5_parts.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<void> _renderPosePreview({
  required MobileCraneComponent crane,
  required String filename,
  required String caption,
}) async {
  crane.onGameResize(Vector2(760, 440));
  final recorder = ui.PictureRecorder();
  final canvas = Canvas(recorder);
  canvas.drawRect(
    const Rect.fromLTWH(0, 0, 760, 440),
    Paint()..color = const Color(0xFFEAF2F8),
  );
  canvas.drawLine(
    Offset(0, crane.position.y),
    Offset(760, crane.position.y),
    Paint()
      ..color = const Color(0xFF37474F)
      ..strokeWidth = 2.0,
  );
  crane.renderTree(canvas);

  final tp = TextPainter(
    text: TextSpan(
      text: caption,
      style: const TextStyle(
        color: Color(0xFF102027),
        fontSize: 13,
        fontWeight: FontWeight.bold,
        fontFamily: 'monospace',
      ),
    ),
    textDirection: TextDirection.ltr,
  )..layout();
  tp.paint(canvas, const Offset(14, 12));

  final picture = recorder.endRecording();
  final image = await picture.toImage(760, 440);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
  picture.dispose();
  image.dispose();

  final out = File('verification/phase16_5_1/$filename');
  out.parent.createSync(recursive: true);
  out.writeAsBytesSync(bytes!.buffer.asUint8List());
  expect(out.existsSync(), isTrue);
  expect(out.lengthSync(), greaterThan(10000));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Phase 16.5.1 — Preservation, Visual Previews & Mechanical Readiness', () {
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
        v5Sprites[def.sourceFilename.replaceAll('.png', '')] = Sprite(img);
      }
    });

    test('Level 8 mission preserves exact 6 objective IDs and 4000 coin reward', () {
      final m8 = MissionConfig.mission08MobileCraneSite();
      expect(m8.missionNumber, 8);
      expect(m8.missionId, 'mobile_crane_site_08');
      expect(m8.rewardCoins, 4000);
      expect(
        m8.objectives.map((o) => o.id).toList(),
        equals([
          'm8_obj_1_position_site',
          'm8_obj_2_deploy_outriggers',
          'm8_obj_3_slew_lower_hook',
          'm8_obj_4_attach_load',
          'm8_obj_5_transport_beam',
          'm8_obj_6_place_erection',
        ]),
      );
    });

    test('Generates 6 runtime Flame previews across all required V5 configurations', () async {
      final crane = MobileCraneComponent(
        position: Vector2(300.0, 380.0),
        componentSprites: v5Sprites,
      );

      // 1. Normal driving configuration
      crane.restoreKinematicState(
        slewRad: 0.0,
        pitchRad: 0.15,
        extensionRatio: 0.0,
        cableLen: 35.0,
        outriggerRatio: 0.0,
      );
      await _renderPosePreview(
        crane: crane,
        filename: '01_normal_driving.png',
        caption: '1. NORMAL DRIVING (Outriggers: 0% | Boom: 8.6 deg | Ext: 0%)',
      );

      // 2. Outriggers fully deployed
      crane.restoreKinematicState(
        slewRad: 0.0,
        pitchRad: MobileCraneV5GeometrySpec.boomReferenceAngleRad,
        extensionRatio: 0.0,
        cableLen: 40.0,
        outriggerRatio: 1.0,
      );
      await _renderPosePreview(
        crane: crane,
        filename: '02_outriggers_deployed.png',
        caption: '2. OUTRIGGERS DEPLOYED (4x Assemblies: 100% | Ground Contact)',
      );

      // 3. Boom raised (verifies hydraulic barrel + stage + piston connection)
      crane.restoreKinematicState(
        slewRad: 0.0,
        pitchRad: 0.85,
        extensionRatio: 0.0,
        cableLen: 45.0,
        outriggerRatio: 1.0,
      );
      await _renderPosePreview(
        crane: crane,
        filename: '03_boom_raised.png',
        caption: '3. BOOM RAISED (Pitch: 48.7 deg | Luffing Hydraulics Connected)',
      );

      // 4. Boom telescopically extended
      crane.restoreKinematicState(
        slewRad: 0.0,
        pitchRad: 0.35,
        extensionRatio: 1.0,
        cableLen: 45.0,
        outriggerRatio: 1.0,
      );
      await _renderPosePreview(
        crane: crane,
        filename: '04_boom_extended.png',
        caption: '4. BOOM EXTENDED (3x Telescopic Sections: 100%)',
      );

      // 5. Upper structure rotated
      crane.restoreKinematicState(
        slewRad: 1.15,
        pitchRad: 0.30,
        extensionRatio: 0.30,
        cableLen: 50.0,
        outriggerRatio: 1.0,
      );
      await _renderPosePreview(
        crane: crane,
        filename: '05_upper_rotated.png',
        caption: '5. UPPER STRUCTURE SLEWED (Slew: +65.9 deg | Carrier Still)',
      );

      // 6. Hook lowered
      crane.restoreKinematicState(
        slewRad: 0.0,
        pitchRad: MobileCraneV5GeometrySpec.boomReferenceAngleRad,
        extensionRatio: 0.25,
        cableLen: 150.0,
        outriggerRatio: 1.0,
      );
      await _renderPosePreview(
        crane: crane,
        filename: '06_hook_lowered.png',
        caption: '6. HOOK LOWERED (Cable: 150 px | Pulley Route Connected)',
      );
    });

    test('Mechanical limits and non-detachment hold across full articulation sweep', () {
      final crane = MobileCraneComponent(
        position: Vector2(500.0, 472.0),
        componentSprites: v5Sprites,
      );
      final root = crane.children.whereType<MobileCraneV5AssemblyRoot>().single;
      final carrier = root.children.whereType<MobileCraneV5CarrierGroup>().single;
      final upper = root.children.whereType<MobileCraneV5UpperStructureGroup>().single;

      // Sweep pitch min -> max
      for (final pitch in [0.10, 0.30, 0.55, 0.85, 1.10]) {
        crane.restoreKinematicState(pitchRad: pitch, extensionRatio: 0.5);
        expect(upper.luffingPiston!.position, upper.clevisPin!.position);
        expect(upper.luffingBarrel!.angle, closeTo(upper.luffingPiston!.angle, 1e-6));
      }

      // Sweep slew min -> max: carrier and wheels must stay fixed
      final cx = carrier.position.x;
      for (final slew in [-1.2, -0.5, 0.0, 0.5, 1.2]) {
        crane.restoreKinematicState(slewRad: slew);
        expect(carrier.position.x, equals(cx));
      }

      // Clamping checks beyond limits
      crane.restoreKinematicState(
        slewRad: 9.0,
        pitchRad: 9.0,
        extensionRatio: 9.0,
        cableLen: 999.0,
        outriggerRatio: 9.0,
      );
      expect(crane.superstructureRotationRad, 1.2);
      expect(crane.boomPitchRad, 1.10);
      expect(crane.boomExtensionRatio, 1.0);
      expect(crane.cableLengthPx, MobileCraneComponent.maxCableLengthPx);
      expect(crane.outriggerDeployRatio, 1.0);
    });
  });
}
