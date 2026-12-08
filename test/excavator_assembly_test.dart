import 'dart:io';
import 'dart:math' as math;
import 'package:construction_simulator/data/models/excavator_component_metadata.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/excavator/excavator_component.dart';
import 'package:construction_simulator/game/components/excavator/excavator_parts.dart';
import 'package:construction_simulator/game/components/excavator/excavator_pivot_config.dart';
import 'package:construction_simulator/game/components/excavator/excavator_rig_pose.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Excavator Visual Assembly & Rigging Hierarchy Tests', () {
    test('ExcavatorComponent establishes parent-child mechanical hierarchy',
        () async {
      final excavator = ExcavatorComponent();
      await excavator.onLoad();

      expect(excavator.undercarriage, isA<ExcavatorUndercarriage>());
      expect(excavator.chassis, isA<ExcavatorChassis>());
      expect(excavator.cabin, isA<ExcavatorCabin>());
      expect(excavator.boom, isA<ExcavatorBoom>());
      expect(excavator.hydraulicCylinder, isA<ExcavatorHydraulicCylinder>());
      expect(excavator.stick, isA<ExcavatorStick>());
      expect(excavator.bucket, isA<ExcavatorBucket>());

      // Verify parent-child hierarchy:
      // Root -> Undercarriage -> Chassis -> (Cabin, Boom, HydraulicCylinder)
      // Boom -> Stick -> Bucket
      expect(excavator.children, contains(excavator.undercarriage));
      expect(excavator.undercarriage.children, contains(excavator.chassis));
      expect(excavator.chassis.children, contains(excavator.cabin));
      expect(excavator.chassis.children, contains(excavator.boom));
      expect(
          excavator.chassis.children, contains(excavator.hydraulicCylinder));
      expect(excavator.boom.children, contains(excavator.stick));
      expect(excavator.stick.children, contains(excavator.bucket));
    });

    test('Modular subcomponents adhere to correct layered draw order priorities',
        () async {
      final excavator = ExcavatorComponent();
      await excavator.onLoad();

      expect(excavator.undercarriage.priority, 1);
      expect(excavator.chassis.priority, 2);
      expect(excavator.cabin.priority, 3);
      expect(excavator.boom.priority, 4);
      expect(excavator.hydraulicCylinder.priority, 5);
      expect(excavator.stick.priority, 6);
      expect(excavator.bucket.priority, 7);
    });

    test('ExcavatorComponent anchors at bottom center for flush ground contact',
        () {
      final excavator = ExcavatorComponent(
        position: Vector2(0, 120),
        size: Vector2(400, 218),
      );

      expect(excavator.anchor, Anchor.bottomCenter);
      expect(excavator.position.y, 120.0);
    });

    test('Default excavator pose matches calibrated rest angles', () async {
      const defaultPose = ExcavatorRigPose.defaultPose();
      expect(defaultPose.cabinAngleDeg, 0.0);
      expect(defaultPose.boomAngleDeg, -35.0);
      expect(defaultPose.stickAngleDeg, 60.0);
      expect(defaultPose.bucketAngleDeg, 30.0);

      final excavator = ExcavatorComponent();
      await excavator.onLoad();
      expect(excavator.rigPose, defaultPose);
      expect(
          excavator.boom.angle, closeTo(-35.0 * math.pi / 180.0, 1e-6));
      expect(
          excavator.stick.angle, closeTo(60.0 * math.pi / 180.0, 1e-6));
      expect(
          excavator.bucket.angle, closeTo(30.0 * math.pi / 180.0, 1e-6));
    });

    test('Forward kinematics propagates parent-child transforms accurately',
        () {
      const pivots = ExcavatorPivotConfig();
      const pose = ExcavatorRigPose(
        cabinAngleDeg: 0.0,
        boomAngleDeg: 0.0,
        stickAngleDeg: 90.0,
        bucketAngleDeg: 0.0,
      );
      final rootSize = Vector2(400, 218);

      final fk = ExcavatorForwardKinematics.compute(
        rootSize: rootSize,
        pivots: pivots,
        pose: pose,
        boomLength: 100.0,
        stickLength: 50.0,
      );

      // Boom at 0 deg extends purely +X by 100px
      expect(fk.stickJoint.x, closeTo(fk.boomJoint.x + 100.0, 1e-4));
      expect(fk.stickJoint.y, closeTo(fk.boomJoint.y, 1e-4));

      // Stick at +90 deg relative to boom extends purely +Y by 50px
      expect(fk.bucketJoint.x, closeTo(fk.stickJoint.x, 1e-4));
      expect(fk.bucketJoint.y, closeTo(fk.stickJoint.y + 50.0, 1e-4));

      expect(fk.boomWorldAngleRad, closeTo(0.0, 1e-6));
      expect(fk.stickWorldAngleRad, closeTo(math.pi / 2, 1e-6));
      expect(fk.bucketWorldAngleRad, closeTo(math.pi / 2, 1e-6));
    });

    test('updatePose updates modular joint transforms within clamped limits',
        () async {
      final excavator = ExcavatorComponent(useModularPartsOnly: true);
      await excavator.onLoad();

      excavator.updatePose(
        const ExcavatorRigPose(
          cabinAngleDeg: 10.0,
          boomAngleDeg: -200.0, // Should clamp to minBoomDeg (-75)
          stickAngleDeg: 90.0,
          bucketAngleDeg: 45.0,
        ),
      );

      expect(excavator.rigPose.boomAngleDeg, ExcavatorRigPose.minBoomDeg);
      expect(excavator.chassis.angle, closeTo(10.0 * math.pi / 180.0, 1e-6));
      expect(
        excavator.boom.angle,
        closeTo(ExcavatorRigPose.minBoomDeg * math.pi / 180.0, 1e-6),
      );
      expect(excavator.stick.angle, closeTo(90.0 * math.pi / 180.0, 1e-6));
      expect(excavator.bucket.angle, closeTo(45.0 * math.pi / 180.0, 1e-6));
    });

    test('Fallback to modular components when real visual sprite is absent',
        () async {
      final excavator = ExcavatorComponent(realVisualSprite: null);
      await excavator.onLoad();

      expect(excavator.isUsingRealVisual, isFalse);
      expect(excavator.isUsingRealComponents, isFalse);
    });

    test(
        'Assembles real 8-component excavator with verified metadata pivots and articulation',
        () async {
      final repo = GameAssetRepository();
      final images = Images();
      await repo.preloadAssets(images);
      final manifest = ExcavatorComponentsManifest.parseJson(
        File(GameAssetRepository.componentManifestAssetPath).readAsStringSync(),
      );
      final spriteSet = repo.getComponentSprites(images);

      final excavator = ExcavatorComponent(
        realVisualSprite: spriteSet.fallbackIllustration,
        componentSprites: spriteSet,
        manifest: manifest,
      );
      await excavator.onLoad();

      expect(excavator.isUsingRealComponents, isTrue);
      expect(excavator.isUsingRealVisual, isTrue);
      expect(excavator.undercarriage.sprite, isNotNull);
      expect(excavator.chassis.sprite, isNotNull);
      expect(excavator.cabin.sprite, isNotNull);
      expect(excavator.boom.sprite, isNotNull);
      expect(excavator.stick.sprite, isNotNull);
      expect(excavator.bucket.sprite, isNotNull);
      expect(excavator.hydraulicCylinder.barrelSprite, isNotNull);
      expect(excavator.hydraulicCylinder.pistonRodSprite, isNotNull);

      // Aspect ratios match source PNGs strictly (no arbitrary stretching)
      final ucMeta = manifest['undercarriage']!;
      expect(
        excavator.undercarriage.size.x / excavator.undercarriage.size.y,
        closeTo(ucMeta.aspectRatio, 1e-4),
      );
      final boomMeta = manifest['boom']!;
      expect(
        excavator.boom.size.x / excavator.boom.size.y,
        closeTo(boomMeta.aspectRatio, 1e-4),
      );

      // Hydraulic attachment length updates smoothly as boom raises and lowers
      final neutralHyd = excavator.currentHydraulicLengthPx;
      excavator.updatePose(
        const ExcavatorRigPose(
          cabinAngleDeg: 8.0,
          boomAngleDeg: -70.0,
          stickAngleDeg: 110.0,
          bucketAngleDeg: 60.0,
        ),
      );
      final raisedHyd = excavator.currentHydraulicLengthPx;
      expect(excavator.chassis.angle, closeTo(8.0 * math.pi / 180.0, 1e-6));
      expect(raisedHyd, greaterThan(neutralHyd));

      excavator.updatePose(
        const ExcavatorRigPose(
          cabinAngleDeg: 0.0,
          boomAngleDeg: 10.0,
          stickAngleDeg: 45.0,
          bucketAngleDeg: 15.0,
        ),
      );
      final loweredHyd = excavator.currentHydraulicLengthPx;
      expect(loweredHyd, lessThan(neutralHyd));

      // Fallback cleanly to complete illustration when modular sprites are incomplete
      final incompleteSet = ExcavatorSpriteSet(
        undercarriage: spriteSet.undercarriage,
        fallbackIllustration: spriteSet.fallbackIllustration,
      );
      final fallbackEx = ExcavatorComponent(
        realVisualSprite: spriteSet.fallbackIllustration,
        componentSprites: incompleteSet,
        manifest: manifest,
      );
      await fallbackEx.onLoad();
      expect(fallbackEx.isUsingRealComponents, isFalse);
      expect(fallbackEx.isUsingRealVisual, isTrue);

      images.clearCache();
    });
  });
}
