import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_component.dart';
import 'package:construction_simulator/game/components/vehicles/mobile_crane/mobile_crane_v6_1_1_geometry.dart';
import 'package:construction_simulator/game/components/vehicles/vehicle_type.dart';
import 'package:construction_simulator/game/construction_game.dart';
import 'package:construction_simulator/game/missions/mission_config.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

Future<Map<String, Sprite>> _loadAllV611Sprites(
  GameAssetRepository repo,
  Images images,
) async {
  await repo.preloadAssets(
    images,
    includeAssetIds: GameAssetRepository.mobileCraneV611AssetIds,
  );
  final map = <String, Sprite>{};
  for (final id in GameAssetRepository.mobileCraneV611AssetIds) {
    final def = repo.getAsset(id)!;
    final key = def.sourceFilename.replaceAll('.png', '');
    final img = repo.getImage(images, id)!;
    map[key] = Sprite(img);
  }
  return map;
}

Future<void> _renderCranePoseToPng({
  required MobileCraneComponent crane,
  required String outPath,
  double width = 1400,
  double height = 820,
  double zoom = 1.15,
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

  group('Phase 16.6.2 — Mobile Crane V6.1.1 Asset Registration & Deferred Load',
      () {
    test('all 45 V6.1.1 assets exist on disk, decode cleanly, and preserve V5',
        () async {
      expect(GameAssetRepository.mobileCraneV611AssetIds.length, equals(45));
      expect(GameAssetRepository.mobileCraneAssetIds.length, equals(38));

      final repo = GameAssetRepository();
      final images = Images();
      await repo.preloadAssets(
        images,
        includeAssetIds: GameAssetRepository.mobileCraneV611AssetIds,
      );

      for (final id in GameAssetRepository.mobileCraneV611AssetIds) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing definition for $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue,
            reason: 'Missing file ${def.targetAssetPath}');
        final img = repo.getImage(images, id);
        expect(img, isNotNull, reason: 'Failed decoding $id');
        expect(img!.width, equals(def.width));
        expect(img.height, equals(def.height));
      }
    });

    test('Level 1 defers V6.1.1 assets and Level 8 loads them on demand',
        () async {
      final game = ConstructionGame(
        autoPreload: true,
        deferSecondaryVehiclePreload: true,
        usePersistentArchive: false,
      );
      await game.onLoad();
      await game.world.onLoad();
      expect(
        game.assetRepository.isLoaded(
          game.images,
          GameAssetRepository.idCraneV611CarrierChassis,
        ),
        isFalse,
      );

      await game.world.ensureVehicleAssetsReady(VehicleType.mobileCrane);
      expect(
        game.assetRepository.isLoaded(
          game.images,
          GameAssetRepository.idCraneV611CarrierChassis,
        ),
        isTrue,
      );
      expect(game.world.mobileCrane.isUsingV611Rig, isTrue);
    });

    test('measures startup registration, startup decode, Level 8 on-demand decode & cache reuse',
        () async {
      final regWatch = Stopwatch()..start();
      final repo = GameAssetRepository();
      final regCount = repo.getAllDefinitions().length;
      regWatch.stop();
      expect(regCount, equals(163));

      final game = ConstructionGame(
        autoPreload: true,
        usePersistentArchive: false,
      );
      game.images.clearCache();
      final startupWatch = Stopwatch()..start();
      await game.onLoad();
      await game.world.onLoad();
      startupWatch.stop();

      final startupDecodedCount = game.images.keys.length;
      expect(
        game.assetRepository.isLoaded(
          game.images,
          GameAssetRepository.idCraneV611CarrierChassis,
        ),
        isFalse,
      );

      final onDemandWatch = Stopwatch()..start();
      await game.world.ensureVehicleAssetsReady(VehicleType.mobileCrane);
      onDemandWatch.stop();

      final afterL8Count = game.images.keys.length;
      final v611DecodedCount = afterL8Count - startupDecodedCount;
      expect(v611DecodedCount, equals(45));

      // Second call must reuse cached images with 0 additional decodes
      await game.world.ensureVehicleAssetsReady(VehicleType.mobileCrane);
      expect(game.images.keys.length, equals(afterL8Count));

      // ignore: avoid_print
      print(
        'PERF_METRICS regMs=${regWatch.elapsedMilliseconds} '
        'startupMs=${startupWatch.elapsedMilliseconds} '
        'startupDecoded=$startupDecodedCount '
        'v611OnDemandMs=${onDemandWatch.elapsedMilliseconds} '
        'v611Decoded=$v611DecodedCount '
        'dupAfterSecondCall=${game.images.keys.length - afterL8Count}',
      );
    });
  });

  group('Phase 16.6.2 — V6.1.1 Assembly, Cabin/Hydraulics, Boom, Pulleys & Outriggers',
      () {
    late GameAssetRepository repo;
    late Images images;
    late Map<String, Sprite> sprites;
    late MobileCraneComponent crane;

    setUpAll(() async {
      repo = GameAssetRepository();
      images = Images();
      sprites = await _loadAllV611Sprites(repo, images);
    });

    setUp(() {
      crane = MobileCraneComponent(componentSprites: sprites);
    });

    test('hierarchy, 5 wheels, distinct cabins, and Layer 7-9 ordering', () {
      expect(crane.hasModularRig, isTrue);
      expect(crane.isUsingV611Rig, isTrue);
      final carrier = crane.v611CarrierGroup!;
      final upper = crane.v611UpperGroup!;

      expect(carrier.wheels.length, equals(5));
      expect(carrier.driverCabin, isNotNull);
      expect(upper.upperCabFrame, isNotNull);
      expect(upper.upperCabGlass, isNotNull);
      expect(upper.luffingBarrel, isNotNull);
      expect(upper.luffingPiston, isNotNull);
      expect(upper.clevisPin, isNotNull);

      // Layer 7 hydraulic behind Layer 8 cab frame behind Layer 9 cab glass
      expect(upper.luffingBarrel!.priority, lessThan(upper.upperCabFrame!.priority));
      expect(upper.luffingPiston!.priority, lessThan(upper.upperCabFrame!.priority));
      expect(upper.upperCabFrame!.priority, lessThan(upper.upperCabGlass!.priority));
    });

    test('luffing hydraulic continuity across 9.5, 17.24, 34.0, and 50.0 deg', () {
      final upper = crane.v611UpperGroup!;
      final basePin = MobileCraneV611GeometrySpec.masterPoint(
        MobileCraneV611GeometrySpec.luffingBasePinMasterX,
        MobileCraneV611GeometrySpec.luffingBasePinMasterY,
      );

      for (final deg in [9.5, 17.24, 25.0, 34.0, 42.0, 50.0]) {
        final rad = deg * math.pi / 180.0;
        crane.restoreKinematicState(pitchRad: rad);
        final expectedLug = MobileCraneV611GeometrySpec.boomLugInUpperLocal(rad);

        expect(upper.luffingBarrel!.position.x, closeTo(basePin.x, 1e-4));
        expect(upper.luffingBarrel!.position.y, closeTo(basePin.y, 1e-4));
        expect(upper.luffingPiston!.position.x, closeTo(expectedLug.x, 1e-4));
        expect(upper.luffingPiston!.position.y, closeTo(expectedLug.y, 1e-4));
        expect(upper.clevisPin!.position.x, closeTo(expectedLug.x, 1e-4));
        expect(upper.clevisPin!.position.y, closeTo(expectedLug.y, 1e-4));
        expect(
          upper.luffingBarrel!.angle,
          closeTo(upper.luffingPiston!.angle, 1e-5),
        );
      }
    });

    test('telescopic boom extension (+660 px master) & independent pulley rotation',
        () {
      final upper = crane.v611UpperGroup!;
      crane.restoreKinematicState(
        pitchRad: 17.24 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 40.0,
      );
      final tipAngle0 = upper.boomGroup.tipPulley!.angle;
      final lowerAngle0 = upper.boomGroup.lowerPulley!.angle;
      final rearAngle0 = upper.rearPulley!.angle;
      final drumAngle0 = upper.winchDrum!.angle;
      final headX0 = upper.boomGroup.boomHead!.position.x;

      crane.restoreKinematicState(
        pitchRad: 17.24 * math.pi / 180.0,
        extensionRatio: 0.2,
        cableLen: 55.0,
      );
      expect(upper.boomGroup.tipPulley!.angle, isNot(closeTo(tipAngle0, 1e-2)));
      expect(upper.boomGroup.lowerPulley!.angle, isNot(closeTo(lowerAngle0, 1e-2)));
      expect(upper.rearPulley!.angle, isNot(closeTo(rearAngle0, 1e-2)));
      expect(upper.winchDrum!.angle, isNot(closeTo(drumAngle0, 1e-2)));

      crane.restoreKinematicState(
        pitchRad: 17.24 * math.pi / 180.0,
        extensionRatio: 1.0,
        cableLen: 120.0,
      );
      final headX1 = upper.boomGroup.boomHead!.position.x;
      expect(
        headX1 - headX0,
        closeTo(
          MobileCraneV611GeometrySpec.totalMaxStrokeMasterPx *
              MobileCraneV611GeometrySpec.worldScale,
          1e-3,
        ),
      );
    });

    test('outriggers: stowed beam hidden, rear slides -52px, mid-front housing fixed',
        () {
      final carrier = crane.v611CarrierGroup!;
      final rear = carrier.nearRearOutrigger!;
      final mid = carrier.nearMidOutrigger!;
      final midHousingX0 = mid.housingPart.position.x;

      crane.restoreKinematicState(outriggerRatio: 0.0);
      expect(rear.isBeamVisible, isFalse);
      expect(rear.currentBeamOffsetWorldX, closeTo(0.0, 1e-4));
      expect(rear.currentLegDropWorldY, closeTo(0.0, 1e-4));
      expect(mid.currentLegDropWorldY, closeTo(0.0, 1e-4));

      crane.restoreKinematicState(outriggerRatio: 1.0);
      expect(rear.isBeamVisible, isTrue);
      expect(
        rear.currentBeamOffsetWorldX,
        closeTo(
          -52.0 * MobileCraneV611GeometrySpec.worldScale,
          1e-3,
        ),
      );
      expect(
        rear.currentLegDropWorldY,
        closeTo(
          68.0 * MobileCraneV611GeometrySpec.worldScale,
          1e-3,
        ),
      );
      expect(mid.housingPart.position.x, closeTo(midHousingX0, 1e-4));
      expect(
        mid.currentLegDropWorldY,
        closeTo(
          68.0 * MobileCraneV611GeometrySpec.worldScale,
          1e-3,
        ),
      );
    });

    test('Stage K visual previews render cleanly across all key poses', () async {
      crane.restoreKinematicState(
        pitchRad: 17.24 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 40.0,
        outriggerRatio: 0.0,
      );
      await _renderCranePoseToPng(
        crane: crane,
        outPath: 'verification/phase16_6_2/01_complete_crane_side_view.png',
      );

      crane.restoreKinematicState(
        pitchRad: 9.5 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 40.0,
        outriggerRatio: 0.0,
      );
      await _renderCranePoseToPng(
        crane: crane,
        outPath: 'verification/phase16_6_2/02_hydraulics_min_9_5_deg.png',
      );

      crane.restoreKinematicState(
        pitchRad: 34.0 * math.pi / 180.0,
        extensionRatio: 0.45,
        cableLen: 75.0,
        outriggerRatio: 1.0,
      );
      await _renderCranePoseToPng(
        crane: crane,
        outPath: 'verification/phase16_6_2/03_hydraulics_mid_34_deg.png',
      );

      crane.restoreKinematicState(
        pitchRad: 50.0 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 40.0,
        outriggerRatio: 1.0,
      );
      await _renderCranePoseToPng(
        crane: crane,
        outPath: 'verification/phase16_6_2/04_hydraulics_max_50_deg.png',
      );

      crane.restoreKinematicState(
        pitchRad: 28.0 * math.pi / 180.0,
        extensionRatio: 1.0,
        cableLen: 120.0,
        outriggerRatio: 1.0,
      );
      await _renderCranePoseToPng(
        crane: crane,
        outPath:
            'verification/phase16_6_2/05_boom_extended_outriggers_deployed.png',
        zoom: 0.92,
      );

      crane.restoreKinematicState(
        pitchRad: 34.0 * math.pi / 180.0,
        extensionRatio: 0.0,
        cableLen: 40.0,
        outriggerRatio: 0.0,
      );
      await _renderCranePoseToPng(
        crane: crane,
        outPath: 'verification/phase16_6_2/06_cab_hydraulic_closeup.png',
        zoom: 2.3,
        focusOffset: Vector2(90, 260),
      );
    });
  });

  group('Phase 16.6.2 — Level 8 Preservation', () {
    test('Level 8 mission ID, 6 objectives, and 4000 coin reward preserved', () {
      final m8 = MissionConfig.mission08MobileCraneSite();
      expect(m8.missionId, equals('mobile_crane_site_08'));
      expect(m8.missionNumber, equals(8));
      expect(m8.rewardCoins, equals(4000));
      expect(
        m8.customObjectives?.map((o) => o.id).toList(),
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
  });
}
