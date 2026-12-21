import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../construction_object/physics/construction_object_physical_state.dart';
import 'mobile_crane_v5_geometry.dart';

/// Root container anchored at bottom-center ground baseline of the Mobile Crane.
class MobileCraneV5AssemblyRoot extends PositionComponent {
  MobileCraneV5AssemblyRoot({required Vector2 position})
      : super(position: position, anchor: Anchor.topLeft);
}

/// Rotating carrier wheel centered on its axle pin.
class MobileCraneV5WheelComponent extends SpriteComponent {
  MobileCraneV5WheelComponent({
    required Sprite sprite,
    required double centerMasterX,
    required double centerMasterY,
    super.priority = 30,
  }) : super(
          sprite: sprite,
          position: MobileCraneV5GeometrySpec.masterPoint(
            centerMasterX,
            centerMasterY,
          ),
          size: MobileCraneV5GeometrySpec.scaledSize(sprite),
          anchor: Anchor.center,
        );
}

/// Independent outrigger assembly (housing/beam/leg/footpad) supporting both
/// near-side and far-side stations in 2D orthographic side elevation.
class MobileCraneV5OutriggerAssembly extends PositionComponent {
  MobileCraneV5OutriggerAssembly({
    required Sprite? housingSprite,
    required Sprite? beamSprite,
    required Sprite legSprite,
    required Sprite footpadSprite,
    required double legPivotWorldX,
    required double legPivotWorldY,
    required double beamSlideMasterPx,
    required double legDropMasterPx,
    required double footpadLocalDy,
    double? housingWorldX,
    double? housingWorldY,
    double? beamPivotWorldX,
    double? beamPivotWorldY,
    this.isFarSide = false,
    super.priority = 12,
  })  : _legPivotWorldX = legPivotWorldX,
        _legPivotWorldY = legPivotWorldY,
        _beamSlideMasterPx = beamSlideMasterPx,
        _legDropMasterPx = legDropMasterPx,
        _beamPivotWorldX = beamPivotWorldX,
        _beamPivotWorldY = beamPivotWorldY {
    final tintPaint = isFarSide
        ? (Paint()
            ..colorFilter = const ColorFilter.mode(
              Color(0x66000000),
              BlendMode.srcATop,
            ))
        : null;

    if (housingSprite != null &&
        housingWorldX != null &&
        housingWorldY != null) {
      housingPart = SpriteComponent(
        sprite: housingSprite,
        position: MobileCraneV5GeometrySpec.masterPoint(
          housingWorldX +
              (isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetX : 0.0),
          housingWorldY +
              (isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetY : 0.0),
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(housingSprite),
        anchor: Anchor.topLeft,
        priority: 1,
      );
      if (tintPaint != null) housingPart!.paint = tintPaint;
      add(housingPart!);
    }

    if (beamSprite != null &&
        beamPivotWorldX != null &&
        beamPivotWorldY != null) {
      beamPart = SpriteComponent(
        sprite: beamSprite,
        position: MobileCraneV5GeometrySpec.masterPoint(
          beamPivotWorldX +
              (isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetX : 0.0),
          beamPivotWorldY +
              (isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetY : 0.0),
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(beamSprite),
        anchor: Anchor(
          195.0 / beamSprite.srcSize.x,
          40.0 / beamSprite.srcSize.y,
        ),
        priority: 2,
      );
      if (tintPaint != null) beamPart!.paint = tintPaint;
      add(beamPart!);
    }

    legPart = SpriteComponent(
      sprite: legSprite,
      position: MobileCraneV5GeometrySpec.masterPoint(
        legPivotWorldX +
            (isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetX : 0.0),
        legPivotWorldY +
            (isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetY : 0.0),
      ),
      size: MobileCraneV5GeometrySpec.scaledSize(legSprite),
      anchor: Anchor(
        31.0 / legSprite.srcSize.x,
        10.0 / legSprite.srcSize.y,
      ),
      priority: 3,
    );
    if (tintPaint != null) legPart.paint = tintPaint;
    add(legPart);

    footpadPart = SpriteComponent(
      sprite: footpadSprite,
      position: MobileCraneV5GeometrySpec.masterPoint(
        legPivotWorldX +
            (isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetX : 0.0),
        legPivotWorldY +
            footpadLocalDy +
            (isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetY : 0.0),
      ),
      size: MobileCraneV5GeometrySpec.scaledSize(footpadSprite),
      anchor: Anchor(
        51.0 / footpadSprite.srcSize.x,
        4.0 / footpadSprite.srcSize.y,
      ),
      priority: 4,
    );
    if (tintPaint != null) footpadPart.paint = tintPaint;
    add(footpadPart);
    _footpadLocalDy = footpadLocalDy;
  }

  final double _legPivotWorldX;
  final double _legPivotWorldY;
  final double _beamSlideMasterPx;
  final double _legDropMasterPx;
  final double? _beamPivotWorldX;
  final double? _beamPivotWorldY;
  final bool isFarSide;
  late final double _footpadLocalDy;

  SpriteComponent? housingPart;
  SpriteComponent? beamPart;
  late final SpriteComponent legPart;
  late final SpriteComponent footpadPart;

  double get currentBeamOffsetWorldX =>
      _beamSlideMasterPx * _lastBeamRatio * MobileCraneV5GeometrySpec.worldScale;
  double get currentLegDropWorldY =>
      _legDropMasterPx * _lastLegRatio * MobileCraneV5GeometrySpec.worldScale;

  double _lastBeamRatio = 0.0;
  double _lastLegRatio = 0.0;

  void updateDeployment(double deployRatio) {
    final r = deployRatio.clamp(0.0, 1.0);
    // Horizontal beam extends first (0..0.45), vertical leg drops (0.30..1.0)
    _lastBeamRatio = (r / 0.45).clamp(0.0, 1.0);
    _lastLegRatio = ((r - 0.30) / 0.70).clamp(0.0, 1.0);

    final fx = isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetX : 0.0;
    final fy = isFarSide ? MobileCraneV5GeometrySpec.farSideOutriggerOffsetY : 0.0;
    final slideX = _beamSlideMasterPx * _lastBeamRatio;
    final dropY = _legDropMasterPx * _lastLegRatio;

    if (beamPart != null && _beamPivotWorldX != null && _beamPivotWorldY != null) {
      beamPart!.position = MobileCraneV5GeometrySpec.masterPoint(
        _beamPivotWorldX + fx + slideX,
        _beamPivotWorldY + fy,
      );
    }
    legPart.position = MobileCraneV5GeometrySpec.masterPoint(
      _legPivotWorldX + fx + slideX,
      _legPivotWorldY + fy + dropY,
    );
    footpadPart.position = MobileCraneV5GeometrySpec.masterPoint(
      _legPivotWorldX + fx + slideX,
      _legPivotWorldY + _footpadLocalDy + fy + dropY,
    );
  }
}

/// Lower carrier chassis with cab, engine hood, exhaust, fuel tank, ladder,
/// storage panels, mudguards, 5 wheels, and 4 outrigger assemblies.
class MobileCraneV5CarrierGroup extends PositionComponent {
  MobileCraneV5CarrierGroup({
    required Map<String, Sprite> sprites,
    super.priority = 10,
  }) : super(anchor: Anchor.topLeft) {
    final chassis = sprites['v5_carrier_chassis']!;
    final leg = sprites['v5_outrigger_leg']!;
    final footpad = sprites['v5_outrigger_footpad']!;
    final beam = sprites['v5_outrigger_beam'];
    final housing = sprites['v5_outrigger_housing'];

    // 2 Far-side outrigger assemblies behind carrier chassis
    final farRearOutrigger = MobileCraneV5OutriggerAssembly(
      housingSprite: null,
      beamSprite: beam,
      legSprite: leg,
      footpadSprite: footpad,
      legPivotWorldX: MobileCraneV5GeometrySpec.rearOutriggerLegPivotWorldX,
      legPivotWorldY: MobileCraneV5GeometrySpec.rearOutriggerLegPivotWorldY,
      beamSlideMasterPx: MobileCraneV5GeometrySpec.rearOutriggerBeamSlideMasterPx,
      legDropMasterPx: MobileCraneV5GeometrySpec.rearOutriggerLegDropMasterPx,
      footpadLocalDy: MobileCraneV5GeometrySpec.rearOutriggerFootpadLocalDx == 0.0
          ? MobileCraneV5GeometrySpec.rearOutriggerFootpadLocalDy
          : MobileCraneV5GeometrySpec.rearOutriggerFootpadLocalDy,
      beamPivotWorldX: MobileCraneV5GeometrySpec.rearOutriggerBeamPivotWorldX,
      beamPivotWorldY: MobileCraneV5GeometrySpec.rearOutriggerBeamPivotWorldY,
      isFarSide: true,
      priority: 2,
    );
    final farFrontOutrigger = MobileCraneV5OutriggerAssembly(
      housingSprite: null,
      beamSprite: null,
      legSprite: leg,
      footpadSprite: footpad,
      legPivotWorldX: MobileCraneV5GeometrySpec.frontOutriggerLegPivotWorldX,
      legPivotWorldY: MobileCraneV5GeometrySpec.frontOutriggerLegPivotWorldY,
      beamSlideMasterPx: MobileCraneV5GeometrySpec.frontOutriggerBeamSlideMasterPx,
      legDropMasterPx: MobileCraneV5GeometrySpec.frontOutriggerLegDropMasterPx,
      footpadLocalDy: MobileCraneV5GeometrySpec.frontOutriggerFootpadLocalDy,
      isFarSide: true,
      priority: 2,
    );
    outriggers.addAll([farRearOutrigger, farFrontOutrigger]);
    addAll([farRearOutrigger, farFrontOutrigger]);

    // Main carrier chassis
    chassisPart = SpriteComponent(
      sprite: chassis,
      position: MobileCraneV5GeometrySpec.masterPoint(
        MobileCraneV5GeometrySpec.chassisMasterX,
        MobileCraneV5GeometrySpec.chassisMasterY,
      ),
      size: MobileCraneV5GeometrySpec.scaledSize(chassis),
      anchor: Anchor.topLeft,
      priority: 10,
    );
    add(chassisPart);

    // 2 Near-side outrigger assemblies
    final nearRearOutrigger = MobileCraneV5OutriggerAssembly(
      housingSprite: housing,
      beamSprite: beam,
      legSprite: leg,
      footpadSprite: footpad,
      housingWorldX: MobileCraneV5GeometrySpec.rearOutriggerHousingMasterX,
      housingWorldY: MobileCraneV5GeometrySpec.rearOutriggerHousingMasterY,
      beamPivotWorldX: MobileCraneV5GeometrySpec.rearOutriggerBeamPivotWorldX,
      beamPivotWorldY: MobileCraneV5GeometrySpec.rearOutriggerBeamPivotWorldY,
      legPivotWorldX: MobileCraneV5GeometrySpec.rearOutriggerLegPivotWorldX,
      legPivotWorldY: MobileCraneV5GeometrySpec.rearOutriggerLegPivotWorldY,
      beamSlideMasterPx: MobileCraneV5GeometrySpec.rearOutriggerBeamSlideMasterPx,
      legDropMasterPx: MobileCraneV5GeometrySpec.rearOutriggerLegDropMasterPx,
      footpadLocalDy: MobileCraneV5GeometrySpec.rearOutriggerFootpadLocalDy,
      priority: 14,
    );
    final nearFrontOutrigger = MobileCraneV5OutriggerAssembly(
      housingSprite: null,
      beamSprite: null,
      legSprite: leg,
      footpadSprite: footpad,
      legPivotWorldX: MobileCraneV5GeometrySpec.frontOutriggerLegPivotWorldX,
      legPivotWorldY: MobileCraneV5GeometrySpec.frontOutriggerLegPivotWorldY,
      beamSlideMasterPx: MobileCraneV5GeometrySpec.frontOutriggerBeamSlideMasterPx,
      legDropMasterPx: MobileCraneV5GeometrySpec.frontOutriggerLegDropMasterPx,
      footpadLocalDy: MobileCraneV5GeometrySpec.frontOutriggerFootpadLocalDy,
      priority: 14,
    );
    outriggers.addAll([nearRearOutrigger, nearFrontOutrigger]);
    addAll([nearRearOutrigger, nearFrontOutrigger]);

    void addOptional(String key, double mx, double my, int prio) {
      final sp = sprites[key];
      if (sp == null) return;
      add(
        SpriteComponent(
          sprite: sp,
          position: MobileCraneV5GeometrySpec.masterPoint(mx, my),
          size: MobileCraneV5GeometrySpec.scaledSize(sp),
          anchor: Anchor.topLeft,
          priority: prio,
        ),
      );
    }

    addOptional('v5_carrier_storage_panels',
        MobileCraneV5GeometrySpec.storagePanelsMasterX, MobileCraneV5GeometrySpec.storagePanelsMasterY, 16);
    addOptional('v5_carrier_ladder',
        MobileCraneV5GeometrySpec.ladderMasterX, MobileCraneV5GeometrySpec.ladderMasterY, 17);
    addOptional('v5_carrier_fuel_tank',
        MobileCraneV5GeometrySpec.fuelTankMasterX, MobileCraneV5GeometrySpec.fuelTankMasterY, 18);
    addOptional('v5_carrier_exhaust',
        MobileCraneV5GeometrySpec.exhaustMasterX, MobileCraneV5GeometrySpec.exhaustMasterY, 19);
    addOptional('v5_carrier_engine_hood',
        MobileCraneV5GeometrySpec.engineHoodMasterX, MobileCraneV5GeometrySpec.engineHoodMasterY, 20);
    addOptional('v5_carrier_mudguards',
        MobileCraneV5GeometrySpec.mudguardsMasterX, MobileCraneV5GeometrySpec.mudguardsMasterY, 21);
    addOptional('v5_driver_cabin',
        MobileCraneV5GeometrySpec.driverCabinMasterX, MobileCraneV5GeometrySpec.driverCabinMasterY, 24);

    // 5 independent circular wheels
    for (int i = 0; i < 5; i++) {
      final wSprite = sprites['v5_wheel_axle_${i + 1}'];
      final center = MobileCraneV5GeometrySpec.wheelCentersMaster[i];
      if (wSprite != null) {
        final wheel = MobileCraneV5WheelComponent(
          sprite: wSprite,
          centerMasterX: center.cx,
          centerMasterY: center.cy,
          priority: 22,
        );
        wheels.add(wheel);
        add(wheel);
      }
    }
  }

  late final SpriteComponent chassisPart;
  final List<MobileCraneV5WheelComponent> wheels = [];
  final List<MobileCraneV5OutriggerAssembly> outriggers = [];

  void updatePose({
    required double wheelAngleRad,
    required double outriggerDeployRatio,
  }) {
    for (final w in wheels) {
      w.angle = wheelAngleRad;
    }
    for (final o in outriggers) {
      o.updateDeployment(outriggerDeployRatio);
    }
  }
}

/// Telescopic boom group pivoted at the turret heel `[548.0, 741.9]`.
class MobileCraneV5BoomGroup extends PositionComponent {
  MobileCraneV5BoomGroup({
    required Map<String, Sprite> sprites,
    required Vector2 localPosition,
    super.priority = 12,
  }) : super(position: localPosition, anchor: Anchor.topLeft) {
    final s3 = sprites['v5_boom_section_3'];
    if (s3 != null) {
      section3 = SpriteComponent(
        sprite: s3,
        position: MobileCraneV5GeometrySpec.masterDelta(
          MobileCraneV5GeometrySpec.boomSec3OffsetX,
          MobileCraneV5GeometrySpec.boomSec3OffsetY,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(s3),
        anchor: Anchor.topLeft,
        priority: 1,
      );
      add(section3!);
    }

    final s2 = sprites['v5_boom_section_2'];
    if (s2 != null) {
      section2 = SpriteComponent(
        sprite: s2,
        position: MobileCraneV5GeometrySpec.masterDelta(
          MobileCraneV5GeometrySpec.boomSec2OffsetX,
          MobileCraneV5GeometrySpec.boomSec2OffsetY,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(s2),
        anchor: Anchor.topLeft,
        priority: 2,
      );
      add(section2!);
    }

    final s1 = sprites['v5_boom_section_1'];
    if (s1 != null) {
      section1 = SpriteComponent(
        sprite: s1,
        position: MobileCraneV5GeometrySpec.masterDelta(
          MobileCraneV5GeometrySpec.boomSec1OffsetX,
          MobileCraneV5GeometrySpec.boomSec1OffsetY,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(s1),
        anchor: Anchor.topLeft,
        priority: 3,
      );
      add(section1!);
    }

    final base = sprites['v5_boom_base']!;
    boomBase = SpriteComponent(
      sprite: base,
      position: MobileCraneV5GeometrySpec.masterDelta(
        -MobileCraneV5GeometrySpec.boomBasePivotLocalX,
        -MobileCraneV5GeometrySpec.boomBasePivotLocalY,
      ),
      size: MobileCraneV5GeometrySpec.scaledSize(base),
      anchor: Anchor.topLeft,
      priority: 4,
    );
    add(boomBase);

    final topP = sprites['v5_boom_top_pulley'];
    if (topP != null) {
      topPulley = SpriteComponent(
        sprite: topP,
        position: MobileCraneV5GeometrySpec.masterDelta(
          MobileCraneV5GeometrySpec.boomTopPulleyOffsetX + 33.0,
          MobileCraneV5GeometrySpec.boomTopPulleyOffsetY + 33.0,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(topP),
        anchor: Anchor.center,
        priority: 5,
      );
      add(topPulley!);
    }

    final botP = sprites['v5_boom_bottom_pulley'];
    if (botP != null) {
      bottomPulley = SpriteComponent(
        sprite: botP,
        position: MobileCraneV5GeometrySpec.masterDelta(
          MobileCraneV5GeometrySpec.boomBottomPulleyOffsetX + 37.0,
          MobileCraneV5GeometrySpec.boomBottomPulleyOffsetY + 37.0,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(botP),
        anchor: Anchor.center,
        priority: 5,
      );
      add(bottomPulley!);
    }

    final head = sprites['v5_boom_head'];
    if (head != null) {
      boomHead = SpriteComponent(
        sprite: head,
        position: MobileCraneV5GeometrySpec.masterDelta(
          MobileCraneV5GeometrySpec.boomHeadOffsetX,
          MobileCraneV5GeometrySpec.boomHeadOffsetY,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(head),
        anchor: Anchor.topLeft,
        priority: 6,
      );
      add(boomHead!);
    }
  }

  late final SpriteComponent boomBase;
  SpriteComponent? section1;
  SpriteComponent? section2;
  SpriteComponent? section3;
  SpriteComponent? topPulley;
  SpriteComponent? bottomPulley;
  SpriteComponent? boomHead;

  void updateBoom({
    required double pitchRad,
    required double extensionRatio,
    required double pulleyAngleRad,
  }) {
    angle = -pitchRad;
    final ext = extensionRatio.clamp(0.0, 1.0);
    final st1 = ext * MobileCraneV5GeometrySpec.sec1MaxStrokeMasterPx;
    final st2 = ext * MobileCraneV5GeometrySpec.sec2MaxStrokeMasterPx;
    final st3 = ext * MobileCraneV5GeometrySpec.sec3MaxStrokeMasterPx;
    final total = st1 + st2 + st3;

    if (section1 != null) {
      section1!.position = MobileCraneV5GeometrySpec.masterDelta(
        MobileCraneV5GeometrySpec.boomSec1OffsetX + st1,
        MobileCraneV5GeometrySpec.boomSec1OffsetY,
      );
    }
    if (section2 != null) {
      section2!.position = MobileCraneV5GeometrySpec.masterDelta(
        MobileCraneV5GeometrySpec.boomSec2OffsetX + st1 + st2,
        MobileCraneV5GeometrySpec.boomSec2OffsetY,
      );
    }
    if (section3 != null) {
      section3!.position = MobileCraneV5GeometrySpec.masterDelta(
        MobileCraneV5GeometrySpec.boomSec3OffsetX + total,
        MobileCraneV5GeometrySpec.boomSec3OffsetY,
      );
    }
    if (boomHead != null) {
      boomHead!.position = MobileCraneV5GeometrySpec.masterDelta(
        MobileCraneV5GeometrySpec.boomHeadOffsetX + total,
        MobileCraneV5GeometrySpec.boomHeadOffsetY,
      );
    }
    if (topPulley != null) {
      topPulley!
        ..position = MobileCraneV5GeometrySpec.masterDelta(
          MobileCraneV5GeometrySpec.boomTopPulleyOffsetX + 33.0 + total,
          MobileCraneV5GeometrySpec.boomTopPulleyOffsetY + 33.0,
        )
        ..angle = pulleyAngleRad;
    }
    if (bottomPulley != null) {
      bottomPulley!
        ..position = MobileCraneV5GeometrySpec.masterDelta(
          MobileCraneV5GeometrySpec.boomBottomPulleyOffsetX + 37.0 + total,
          MobileCraneV5GeometrySpec.boomBottomPulleyOffsetY + 37.0,
        )
        ..angle = pulleyAngleRad;
    }
  }
}

/// Dynamic wire rope & hook block/lifting hook renderer following V5 pulley route.
class MobileCraneV5WinchCableAndHook extends PositionComponent {
  MobileCraneV5WinchCableAndHook({
    required Sprite? cableAttachSprite,
    required Sprite? hookBlockSprite,
    required Sprite? liftingHookSprite,
    super.priority = 30,
  }) : super(anchor: Anchor.topLeft) {
    if (cableAttachSprite != null) {
      cableAttachPart = SpriteComponent(
        sprite: cableAttachSprite,
        size: MobileCraneV5GeometrySpec.scaledSize(cableAttachSprite),
        anchor: Anchor(0.0, 14.0 / cableAttachSprite.srcSize.y),
        priority: 1,
      );
      add(cableAttachPart!);
    }
    if (hookBlockSprite != null) {
      hookBlockPart = SpriteComponent(
        sprite: hookBlockSprite,
        size: MobileCraneV5GeometrySpec.scaledSize(hookBlockSprite),
        anchor: Anchor(
          MobileCraneV5GeometrySpec.hookBlockPivotLocalX /
              hookBlockSprite.srcSize.x,
          MobileCraneV5GeometrySpec.hookBlockPivotLocalY /
              hookBlockSprite.srcSize.y,
        ),
        priority: 2,
      );
      add(hookBlockPart!);
    }
    if (liftingHookSprite != null) {
      liftingHookPart = SpriteComponent(
        sprite: liftingHookSprite,
        size: MobileCraneV5GeometrySpec.scaledSize(liftingHookSprite),
        anchor: Anchor(
          MobileCraneV5GeometrySpec.liftingHookPivotLocalX /
              liftingHookSprite.srcSize.x,
          MobileCraneV5GeometrySpec.liftingHookPivotLocalY /
              liftingHookSprite.srcSize.y,
        ),
        priority: 1,
      );
      add(liftingHookPart!);
    }
  }

  SpriteComponent? cableAttachPart;
  SpriteComponent? hookBlockPart;
  SpriteComponent? liftingHookPart;

  Vector2 _turretExit = Vector2.zero();
  Vector2 _midGuide = Vector2.zero();
  Vector2 _collarGuide = Vector2.zero();
  Vector2 _topSheave = Vector2.zero();
  Vector2 _botSheaveLeft = Vector2.zero();
  Vector2 _botSheaveRight = Vector2.zero();
  Vector2 _hookTop = Vector2.zero();
  ConstructionObjectPhysicalState? _cargo;

  static final Paint _cablePaint = Paint()
    ..color = const Color(0xFF1E232B)
    ..strokeWidth = 2.6 * MobileCraneV5GeometrySpec.worldScale
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  static final Paint _cargoPaint = Paint()..color = const Color(0xFF1565C0);
  static final Paint _cargoBorder = Paint()
    ..color = const Color(0xFF0D47A1)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  void updateRoute({
    required Vector2 turretExit,
    required Vector2 midGuide,
    required Vector2 collarGuide,
    required Vector2 topSheave,
    required Vector2 botSheaveLeft,
    required Vector2 botSheaveRight,
    required Vector2 cableAttachPos,
    required double boomPitchRad,
    required double cableLengthPx,
    required ConstructionObjectPhysicalState? cargo,
  }) {
    _turretExit = turretExit;
    _midGuide = midGuide;
    _collarGuide = collarGuide;
    _topSheave = topSheave;
    _botSheaveLeft = botSheaveLeft;
    _botSheaveRight = botSheaveRight;
    _hookTop = Vector2(botSheaveLeft.x, botSheaveLeft.y + cableLengthPx);
    _cargo = cargo;

    if (cableAttachPart != null) {
      cableAttachPart!
        ..position = cableAttachPos
        ..angle = -boomPitchRad;
    }

    final hookCenterX = (botSheaveLeft.x + botSheaveRight.x) * 0.5;
    final hookTopPos = Vector2(hookCenterX, _hookTop.y);
    if (hookBlockPart != null) {
      hookBlockPart!.position = hookTopPos;
    }
    if (liftingHookPart != null) {
      const s = MobileCraneV5GeometrySpec.worldScale;
      liftingHookPart!.position = Vector2(
        hookTopPos.x,
        hookTopPos.y +
            (MobileCraneV5GeometrySpec.liftingHookOffsetFromBlockY -
                    MobileCraneV5GeometrySpec.hookBlockPivotLocalY) *
                s,
      );
    }
  }

  @override
  void render(Canvas canvas) {
    // Boom wire rope route: turret exit -> mid guide -> collar -> top sheave
    canvas.drawLine(_turretExit.toOffset(), _midGuide.toOffset(), _cablePaint);
    canvas.drawLine(_midGuide.toOffset(), _collarGuide.toOffset(), _cablePaint);
    canvas.drawLine(_collarGuide.toOffset(), _topSheave.toOffset(), _cablePaint);

    // Multi-part hoist falls descending from head sheaves to hook block
    canvas.drawLine(
      _topSheave.toOffset(),
      Offset(_topSheave.x, _hookTop.y),
      _cablePaint,
    );
    canvas.drawLine(
      _botSheaveLeft.toOffset(),
      Offset(_botSheaveLeft.x, _hookTop.y),
      _cablePaint,
    );
    canvas.drawLine(
      _botSheaveRight.toOffset(),
      Offset(_botSheaveRight.x, _hookTop.y),
      _cablePaint,
    );

    if (_cargo != null) {
      const s = MobileCraneV5GeometrySpec.worldScale;
      final hookCenterX = (_botSheaveLeft.x + _botSheaveRight.x) * 0.5;
      final cargoRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          hookCenterX - 110 * s,
          _hookTop.y + 235 * s,
          220 * s,
          95 * s,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(cargoRect, _cargoPaint);
      canvas.drawRRect(cargoRect, _cargoBorder);
    }

    super.render(canvas);
  }
}

/// Renders an inner telescoping chrome hydraulic stage bridging the luffing
/// barrel gland and piston rod inner end at high boom elevations (> 30 deg).
class _MobileCraneLuffingStageBridge extends PositionComponent {
  _MobileCraneLuffingStageBridge({super.priority = 11})
      : super(anchor: Anchor.topLeft);

  Offset _start = Offset.zero;
  Offset _end = Offset.zero;
  bool _visible = false;

  static final Paint _stagePaint = Paint()
    ..color = const Color(0xFFB0BEC5)
    ..strokeWidth = 34.0 * MobileCraneV5GeometrySpec.worldScale
    ..strokeCap = StrokeCap.butt;

  static final Paint _stageBorder = Paint()
    ..color = const Color(0xFF263238)
    ..strokeWidth = 40.0 * MobileCraneV5GeometrySpec.worldScale
    ..strokeCap = StrokeCap.butt;

  void updateSpan(Vector2 start, Vector2 end, bool visible) {
    _start = start.toOffset();
    _end = end.toOffset();
    _visible = visible;
  }

  @override
  void render(Canvas canvas) {
    if (!_visible) return;
    canvas.drawLine(_start, _end, _stageBorder);
    canvas.drawLine(_start, _end, _stagePaint);
  }
}

/// Upper rotating structure group mounted at slewing ring `[930.0, 1043.0]`.
class MobileCraneV5UpperStructureGroup extends PositionComponent {
  MobileCraneV5UpperStructureGroup({
    required Map<String, Sprite> sprites,
    super.priority = 20,
  }) : super(
          position: MobileCraneV5GeometrySpec.masterPoint(
            MobileCraneV5GeometrySpec.slewingPivotMasterX,
            MobileCraneV5GeometrySpec.slewingPivotMasterY,
          ),
          anchor: Anchor.topLeft,
        ) {
    Vector2 rel(double mx, double my) => MobileCraneV5GeometrySpec.masterDelta(
          mx - MobileCraneV5GeometrySpec.slewingPivotMasterX,
          my - MobileCraneV5GeometrySpec.slewingPivotMasterY,
        );

    final slew = sprites['v5_slewing_platform'];
    if (slew != null) {
      slewingPlatform = SpriteComponent(
        sprite: slew,
        position: rel(
          MobileCraneV5GeometrySpec.slewingPlatformMasterX,
          MobileCraneV5GeometrySpec.slewingPlatformMasterY,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(slew),
        anchor: Anchor.topLeft,
        priority: 1,
      );
      add(slewingPlatform!);
    }

    upperDeck = PositionComponent(anchor: Anchor.topLeft, priority: 2);
    add(upperDeck);

    void addDeckSprite(String key, double mx, double my, int prio) {
      final sp = sprites[key];
      if (sp == null) return;
      upperDeck.add(
        SpriteComponent(
          sprite: sp,
          position: rel(mx, my),
          size: MobileCraneV5GeometrySpec.scaledSize(sp),
          anchor: Anchor.topLeft,
          priority: prio,
        ),
      );
    }

    addDeckSprite('v5_counterweight_tray',
        MobileCraneV5GeometrySpec.counterweightTrayMasterX, MobileCraneV5GeometrySpec.counterweightTrayMasterY, 2);
    addDeckSprite('v5_counterweight',
        MobileCraneV5GeometrySpec.counterweightMasterX, MobileCraneV5GeometrySpec.counterweightMasterY, 3);
    addDeckSprite('v5_rotating_superstructure',
        MobileCraneV5GeometrySpec.rotatingSuperstructureMasterX, MobileCraneV5GeometrySpec.rotatingSuperstructureMasterY, 4);
    addDeckSprite('v5_winch_platform',
        MobileCraneV5GeometrySpec.winchPlatformMasterX, MobileCraneV5GeometrySpec.winchPlatformMasterY, 5);

    final drum = sprites['v5_winch_drum'];
    if (drum != null) {
      winchDrum = SpriteComponent(
        sprite: drum,
        position: rel(
          MobileCraneV5GeometrySpec.winchDrumCenterMasterX,
          MobileCraneV5GeometrySpec.winchDrumCenterMasterY,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(drum),
        anchor: Anchor.center,
        priority: 6,
      );
      upperDeck.add(winchDrum!);
    }

    boomGroup = MobileCraneV5BoomGroup(
      sprites: sprites,
      localPosition: rel(
        MobileCraneV5GeometrySpec.boomPivotMasterX,
        MobileCraneV5GeometrySpec.boomPivotMasterY,
      ),
      priority: 10,
    );
    upperDeck.add(boomGroup);

    // Luffing hydraulic cylinder barrel, piston rod, and clevis pin
    final rod = sprites['v5_luffing_piston_rod'];
    _luffingStageBridge = _MobileCraneLuffingStageBridge(priority: 11);
    upperDeck.add(_luffingStageBridge);
    if (rod != null) {
      luffingPiston = SpriteComponent(
        sprite: rod,
        size: MobileCraneV5GeometrySpec.scaledSize(rod),
        anchor: Anchor(
          MobileCraneV5GeometrySpec.luffingPistonTipLocalX / rod.srcSize.x,
          MobileCraneV5GeometrySpec.luffingPistonTipLocalY / rod.srcSize.y,
        ),
        priority: 12,
      );
      upperDeck.add(luffingPiston!);
    }

    final barrel = sprites['v5_luffing_cylinder_barrel'];
    if (barrel != null) {
      luffingBarrel = SpriteComponent(
        sprite: barrel,
        position: rel(
          MobileCraneV5GeometrySpec.luffingBasePinMasterX,
          MobileCraneV5GeometrySpec.luffingBasePinMasterY,
        ),
        size: MobileCraneV5GeometrySpec.scaledSize(barrel),
        anchor: Anchor(
          MobileCraneV5GeometrySpec.luffingBarrelBaseLocalX / barrel.srcSize.x,
          MobileCraneV5GeometrySpec.luffingBarrelBaseLocalY / barrel.srcSize.y,
        ),
        priority: 13,
      );
      upperDeck.add(luffingBarrel!);
    }

    final clevis = sprites['v5_hydraulic_clevis_pin'];
    if (clevis != null) {
      clevisPin = SpriteComponent(
        sprite: clevis,
        size: MobileCraneV5GeometrySpec.scaledSize(clevis),
        anchor: Anchor.center,
        priority: 14,
      );
      upperDeck.add(clevisPin!);
    }

    addDeckSprite('v5_upper_operator_cabin',
        MobileCraneV5GeometrySpec.upperCabinMasterX, MobileCraneV5GeometrySpec.upperCabinMasterY, 16);
    addDeckSprite('v5_superstructure_handrail',
        MobileCraneV5GeometrySpec.handrailMasterX, MobileCraneV5GeometrySpec.handrailMasterY, 17);

    winchCableAndHook = MobileCraneV5WinchCableAndHook(
      cableAttachSprite: sprites['v5_cable_attachment'],
      hookBlockSprite: sprites['v5_hook_block'],
      liftingHookSprite: sprites['v5_lifting_hook'],
      priority: 20,
    );
    upperDeck.add(winchCableAndHook);
  }

  SpriteComponent? slewingPlatform;
  late final PositionComponent upperDeck;
  SpriteComponent? winchDrum;
  late final MobileCraneV5BoomGroup boomGroup;
  SpriteComponent? luffingBarrel;
  SpriteComponent? luffingPiston;
  SpriteComponent? clevisPin;
  late final _MobileCraneLuffingStageBridge _luffingStageBridge;
  late final MobileCraneV5WinchCableAndHook winchCableAndHook;

  /// Updates slewing offset, boom pitch/extension, luffing hydraulic linkage,
  /// winch drum rotation, dynamic rope route, and hook block vertical travel.
  void updatePose({
    required double slewRad,
    required double boomPitchRad,
    required double boomExtensionRatio,
    required double cableLengthPx,
    required ConstructionObjectPhysicalState? cargo,
  }) {
    final slewShiftX =
        math.sin(slewRad) *
        MobileCraneV5GeometrySpec.slewMaxVisualShiftMasterPx *
        MobileCraneV5GeometrySpec.worldScale;
    upperDeck.position.x = slewShiftX;

    final pulleyAngle = cableLengthPx * 0.12;
    if (winchDrum != null) {
      winchDrum!.angle = pulleyAngle * 0.5;
    }

    boomGroup.updateBoom(
      pitchRad: boomPitchRad,
      extensionRatio: boomExtensionRatio,
      pulleyAngleRad: pulleyAngle,
    );

    const s = MobileCraneV5GeometrySpec.worldScale;
    final boomOrigin = boomGroup.position;
    final cosB = math.cos(-boomPitchRad);
    final sinB = math.sin(-boomPitchRad);

    Vector2 boomLocalToDeck(double lx, double ly) {
      final wx = lx * s;
      final wy = ly * s;
      return Vector2(
        boomOrigin.x + wx * cosB - wy * sinB,
        boomOrigin.y + wx * sinB + wy * cosB,
      );
    }

    // Luffing hydraulic cylinder pin-to-pin connection
    final basePin = MobileCraneV5GeometrySpec.masterDelta(
      MobileCraneV5GeometrySpec.luffingBasePinMasterX -
          MobileCraneV5GeometrySpec.slewingPivotMasterX,
      MobileCraneV5GeometrySpec.luffingBasePinMasterY -
          MobileCraneV5GeometrySpec.slewingPivotMasterY,
    );
    final lugPos = boomLocalToDeck(
      MobileCraneV5GeometrySpec.luffingLugBoomLocalX,
      MobileCraneV5GeometrySpec.luffingLugBoomLocalY,
    );
    final cylVec = lugPos - basePin;
    final cylLen = cylVec.length;
    final cylAngle = math.atan2(cylVec.y, cylVec.x);
    final cylDir = cylLen > 1e-4 ? cylVec / cylLen : Vector2(1, 0);

    if (luffingBarrel != null) {
      luffingBarrel!.angle = cylAngle;
    }
    if (luffingPiston != null) {
      luffingPiston!
        ..position = lugPos
        ..angle = cylAngle;
    }
    const barrelReach = 250.0 * s;
    const pistonReach = 225.0 * s;
    final needsBridge = cylLen > barrelReach + pistonReach - 12.0 * s;
    _luffingStageBridge.updateSpan(
      basePin + cylDir * (barrelReach - 8.0 * s),
      lugPos - cylDir * (pistonReach - 8.0 * s),
      needsBridge,
    );
    if (clevisPin != null) {
      clevisPin!.position = lugPos;
    }

    // Wire rope route & hook block
    final totalStroke =
        boomExtensionRatio.clamp(0.0, 1.0) *
        MobileCraneV5GeometrySpec.totalMaxStrokeMasterPx;
    final turretExit = MobileCraneV5GeometrySpec.masterDelta(
      MobileCraneV5GeometrySpec.turretRopeExitMasterX -
          MobileCraneV5GeometrySpec.slewingPivotMasterX,
      MobileCraneV5GeometrySpec.turretRopeExitMasterY -
          MobileCraneV5GeometrySpec.slewingPivotMasterY,
    );
    final midGuide = boomLocalToDeck(
      MobileCraneV5GeometrySpec.midBoomGuideLocalX,
      MobileCraneV5GeometrySpec.midBoomGuideLocalY,
    );
    final collarGuide = boomLocalToDeck(
      MobileCraneV5GeometrySpec.collarGuideLocalX +
          boomExtensionRatio.clamp(0.0, 1.0) *
              MobileCraneV5GeometrySpec.sec1MaxStrokeMasterPx,
      MobileCraneV5GeometrySpec.collarGuideLocalY,
    );
    final topSheave = boomLocalToDeck(
      MobileCraneV5GeometrySpec.headTopSheaveLocalX + totalStroke,
      MobileCraneV5GeometrySpec.headTopSheaveLocalY,
    );
    final botSheaveLeft = boomLocalToDeck(
      MobileCraneV5GeometrySpec.headBottomSheaveLeftLocalX + totalStroke,
      MobileCraneV5GeometrySpec.headBottomSheaveLeftLocalY,
    );
    final botSheaveRight = boomLocalToDeck(
      MobileCraneV5GeometrySpec.headBottomSheaveRightLocalX + totalStroke,
      MobileCraneV5GeometrySpec.headBottomSheaveRightLocalY,
    );
    final cableAttachPos = boomLocalToDeck(
      MobileCraneV5GeometrySpec.cableAttachOffsetFromHeadX + totalStroke,
      MobileCraneV5GeometrySpec.cableAttachOffsetFromHeadY,
    );

    winchCableAndHook.updateRoute(
      turretExit: turretExit,
      midGuide: midGuide,
      collarGuide: collarGuide,
      topSheave: topSheave,
      botSheaveLeft: botSheaveLeft,
      botSheaveRight: botSheaveRight,
      cableAttachPos: cableAttachPos,
      boomPitchRad: boomPitchRad,
      cableLengthPx: cableLengthPx,
      cargo: cargo,
    );
  }
}
