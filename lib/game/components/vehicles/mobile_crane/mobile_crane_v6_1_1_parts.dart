import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../construction_object/physics/construction_object_physical_state.dart';
import 'mobile_crane_v6_1_1_geometry.dart';

/// Root container anchored at bottom-center ground baseline of the V6.1.1 Mobile Crane.
class MobileCraneV611AssemblyRoot extends PositionComponent {
  MobileCraneV611AssemblyRoot({required Vector2 position})
      : super(position: position, anchor: Anchor.topLeft);
}

/// Rotating carrier wheel centered on its axle pin `[125, 125]`.
class MobileCraneV611WheelComponent extends SpriteComponent {
  MobileCraneV611WheelComponent({
    required Sprite sprite,
    required double centerMasterX,
    required double centerMasterY,
    super.priority = 30,
  }) : super(
          sprite: sprite,
          position: MobileCraneV611GeometrySpec.masterPoint(
            centerMasterX,
            centerMasterY,
          ),
          size: MobileCraneV611GeometrySpec.scaledSize(sprite),
          anchor: Anchor.center,
        );
}

/// Rear outrigger assembly (housing + charcoal-steel horizontal beam + vertical
/// sleeve + chrome piston + footpad). Beam is hidden inside pocket when stowed.
class MobileCraneV611RearOutriggerAssembly extends PositionComponent {
  MobileCraneV611RearOutriggerAssembly({
    required Sprite? housingSprite,
    required Sprite? beamSprite,
    required Sprite legSprite,
    required Sprite? pistonSprite,
    required Sprite footpadSprite,
    this.isFarSide = false,
    super.priority = 2,
  }) {
    final tintPaint = isFarSide
        ? (Paint()
            ..colorFilter = const ColorFilter.mode(
              Color(0x66000000),
              BlendMode.srcATop,
            ))
        : null;
    final fx =
        isFarSide ? MobileCraneV611GeometrySpec.farSideOutriggerOffsetX : 0.0;
    final fy =
        isFarSide ? MobileCraneV611GeometrySpec.farSideOutriggerOffsetY : 0.0;

    if (housingSprite != null) {
      housingPart = SpriteComponent(
        sprite: housingSprite,
        position: MobileCraneV611GeometrySpec.masterPoint(
          MobileCraneV611GeometrySpec.rearOutriggerHousingMasterX + fx,
          MobileCraneV611GeometrySpec.rearOutriggerHousingMasterY + fy,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(housingSprite),
        anchor: Anchor.topLeft,
        priority: 4,
      );
      if (tintPaint != null) housingPart!.paint = tintPaint;
      add(housingPart!);
    }

    if (beamSprite != null) {
      beamPart = SpriteComponent(
        sprite: beamSprite,
        position: MobileCraneV611GeometrySpec.masterPoint(
          MobileCraneV611GeometrySpec.rearOutriggerBeamMasterX +
              MobileCraneV611GeometrySpec.rearOutriggerBeamPivotLocalX +
              fx,
          MobileCraneV611GeometrySpec.rearOutriggerBeamMasterY +
              MobileCraneV611GeometrySpec.rearOutriggerBeamPivotLocalY +
              fy,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(beamSprite),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.rearOutriggerBeamPivotLocalX /
              beamSprite.srcSize.x,
          MobileCraneV611GeometrySpec.rearOutriggerBeamPivotLocalY /
              beamSprite.srcSize.y,
        ),
        priority: 1,
      );
      beamPart!.paint = (tintPaint ?? Paint())..color = const Color(0x00FFFFFF);
      add(beamPart!);
    }

    legPart = SpriteComponent(
      sprite: legSprite,
      position: MobileCraneV611GeometrySpec.masterPoint(
        MobileCraneV611GeometrySpec.rearOutriggerLegMasterX +
            MobileCraneV611GeometrySpec.rearOutriggerLegPivotLocalX +
            fx,
        MobileCraneV611GeometrySpec.rearOutriggerLegMasterY +
            MobileCraneV611GeometrySpec.rearOutriggerLegPivotLocalY +
            fy,
      ),
      size: MobileCraneV611GeometrySpec.scaledSize(legSprite),
      anchor: Anchor(
        MobileCraneV611GeometrySpec.rearOutriggerLegPivotLocalX /
            legSprite.srcSize.x,
        MobileCraneV611GeometrySpec.rearOutriggerLegPivotLocalY /
            legSprite.srcSize.y,
      ),
      priority: 3,
    );
    if (tintPaint != null) legPart.paint = tintPaint;
    add(legPart);

    if (pistonSprite != null) {
      pistonPart = SpriteComponent(
        sprite: pistonSprite,
        position: MobileCraneV611GeometrySpec.masterPoint(
          MobileCraneV611GeometrySpec.rearOutriggerPistonMasterX +
              MobileCraneV611GeometrySpec.rearOutriggerPistonPivotLocalX +
              fx,
          MobileCraneV611GeometrySpec.rearOutriggerPistonMasterY +
              MobileCraneV611GeometrySpec.rearOutriggerPistonPivotLocalY +
              fy,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(pistonSprite),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.rearOutriggerPistonPivotLocalX /
              pistonSprite.srcSize.x,
          MobileCraneV611GeometrySpec.rearOutriggerPistonPivotLocalY /
              pistonSprite.srcSize.y,
        ),
        priority: 2,
      );
      if (tintPaint != null) pistonPart!.paint = tintPaint;
      add(pistonPart!);
    }

    footpadPart = SpriteComponent(
      sprite: footpadSprite,
      position: MobileCraneV611GeometrySpec.masterPoint(
        MobileCraneV611GeometrySpec.rearOutriggerFootpadMasterX +
            MobileCraneV611GeometrySpec.rearOutriggerFootpadPivotLocalX +
            fx,
        MobileCraneV611GeometrySpec.rearOutriggerFootpadMasterY +
            MobileCraneV611GeometrySpec.rearOutriggerFootpadPivotLocalY +
            fy,
      ),
      size: MobileCraneV611GeometrySpec.scaledSize(footpadSprite),
      anchor: Anchor(
        MobileCraneV611GeometrySpec.rearOutriggerFootpadPivotLocalX /
            footpadSprite.srcSize.x,
        MobileCraneV611GeometrySpec.rearOutriggerFootpadPivotLocalY /
            footpadSprite.srcSize.y,
      ),
      priority: 5,
    );
    if (tintPaint != null) footpadPart.paint = tintPaint;
    add(footpadPart);
  }

  final bool isFarSide;
  SpriteComponent? housingPart;
  SpriteComponent? beamPart;
  late final SpriteComponent legPart;
  SpriteComponent? pistonPart;
  late final SpriteComponent footpadPart;

  double _lastBeamRatio = 0.0;
  double _lastLegRatio = 0.0;

  double get currentBeamOffsetWorldX =>
      MobileCraneV611GeometrySpec.rearOutriggerBeamSlideMasterPx *
      _lastBeamRatio *
      MobileCraneV611GeometrySpec.worldScale;
  double get currentLegDropWorldY =>
      MobileCraneV611GeometrySpec.rearOutriggerLegDropMasterPx *
      _lastLegRatio *
      MobileCraneV611GeometrySpec.worldScale;
  bool get isBeamVisible => _lastBeamRatio > 0.02;

  void updateDeployment(double deployRatio) {
    final r = deployRatio.clamp(0.0, 1.0);
    _lastBeamRatio = (r / 0.45).clamp(0.0, 1.0);
    _lastLegRatio = ((r - 0.30) / 0.70).clamp(0.0, 1.0);

    final fx =
        isFarSide ? MobileCraneV611GeometrySpec.farSideOutriggerOffsetX : 0.0;
    final fy =
        isFarSide ? MobileCraneV611GeometrySpec.farSideOutriggerOffsetY : 0.0;
    final slideX =
        MobileCraneV611GeometrySpec.rearOutriggerBeamSlideMasterPx *
            _lastBeamRatio;
    final dropY =
        MobileCraneV611GeometrySpec.rearOutriggerLegDropMasterPx *
            _lastLegRatio;

    if (beamPart != null) {
      beamPart!.position = MobileCraneV611GeometrySpec.masterPoint(
        MobileCraneV611GeometrySpec.rearOutriggerBeamMasterX +
            MobileCraneV611GeometrySpec.rearOutriggerBeamPivotLocalX +
            slideX +
            fx,
        MobileCraneV611GeometrySpec.rearOutriggerBeamMasterY +
            MobileCraneV611GeometrySpec.rearOutriggerBeamPivotLocalY +
            fy,
      );
      beamPart!.paint.color = isBeamVisible
          ? const Color(0xFFFFFFFF)
          : const Color(0x00FFFFFF);
    }

    legPart.position = MobileCraneV611GeometrySpec.masterPoint(
      MobileCraneV611GeometrySpec.rearOutriggerLegMasterX +
          MobileCraneV611GeometrySpec.rearOutriggerLegPivotLocalX +
          slideX +
          fx,
      MobileCraneV611GeometrySpec.rearOutriggerLegMasterY +
          MobileCraneV611GeometrySpec.rearOutriggerLegPivotLocalY +
          fy,
    );

    if (pistonPart != null) {
      pistonPart!.position = MobileCraneV611GeometrySpec.masterPoint(
        MobileCraneV611GeometrySpec.rearOutriggerPistonMasterX +
            MobileCraneV611GeometrySpec.rearOutriggerPistonPivotLocalX +
            slideX +
            fx,
        MobileCraneV611GeometrySpec.rearOutriggerPistonMasterY +
            MobileCraneV611GeometrySpec.rearOutriggerPistonPivotLocalY +
            dropY +
            fy,
      );
    }

    footpadPart.position = MobileCraneV611GeometrySpec.masterPoint(
      MobileCraneV611GeometrySpec.rearOutriggerFootpadMasterX +
          MobileCraneV611GeometrySpec.rearOutriggerFootpadPivotLocalX +
          slideX +
          fx,
      MobileCraneV611GeometrySpec.rearOutriggerFootpadMasterY +
          MobileCraneV611GeometrySpec.rearOutriggerFootpadPivotLocalY +
          dropY +
          fy,
    );
  }
}

/// Tyre-side mid-front outrigger assembly: FIXED housing (zero horizontal slide)
/// + vertical chrome piston + footpad dropping straight down (+68 px).
class MobileCraneV611MidOutriggerAssembly extends PositionComponent {
  MobileCraneV611MidOutriggerAssembly({
    required Sprite housingSprite,
    required Sprite? pistonSprite,
    required Sprite footpadSprite,
    this.isFarSide = false,
    super.priority = 3,
  }) {
    final tintPaint = isFarSide
        ? (Paint()
            ..colorFilter = const ColorFilter.mode(
              Color(0x66000000),
              BlendMode.srcATop,
            ))
        : null;
    final fx =
        isFarSide ? MobileCraneV611GeometrySpec.farSideOutriggerOffsetX : 0.0;
    final fy =
        isFarSide ? MobileCraneV611GeometrySpec.farSideOutriggerOffsetY : 0.0;

    housingPart = SpriteComponent(
      sprite: housingSprite,
      position: MobileCraneV611GeometrySpec.masterPoint(
        MobileCraneV611GeometrySpec.midOutriggerHousingMasterX +
            MobileCraneV611GeometrySpec.midOutriggerHousingPivotLocalX +
            fx,
        MobileCraneV611GeometrySpec.midOutriggerHousingMasterY +
            MobileCraneV611GeometrySpec.midOutriggerHousingPivotLocalY +
            fy,
      ),
      size: MobileCraneV611GeometrySpec.scaledSize(housingSprite),
      anchor: Anchor(
        MobileCraneV611GeometrySpec.midOutriggerHousingPivotLocalX /
            housingSprite.srcSize.x,
        MobileCraneV611GeometrySpec.midOutriggerHousingPivotLocalY /
            housingSprite.srcSize.y,
      ),
      priority: 3,
    );
    if (tintPaint != null) housingPart.paint = tintPaint;
    add(housingPart);

    if (pistonSprite != null) {
      pistonPart = SpriteComponent(
        sprite: pistonSprite,
        position: MobileCraneV611GeometrySpec.masterPoint(
          MobileCraneV611GeometrySpec.midOutriggerPistonMasterX +
              MobileCraneV611GeometrySpec.midOutriggerPistonPivotLocalX +
              fx,
          MobileCraneV611GeometrySpec.midOutriggerPistonMasterY +
              MobileCraneV611GeometrySpec.midOutriggerPistonPivotLocalY +
              fy,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(pistonSprite),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.midOutriggerPistonPivotLocalX /
              pistonSprite.srcSize.x,
          MobileCraneV611GeometrySpec.midOutriggerPistonPivotLocalY /
              pistonSprite.srcSize.y,
        ),
        priority: 2,
      );
      if (tintPaint != null) pistonPart!.paint = tintPaint;
      add(pistonPart!);
    }

    footpadPart = SpriteComponent(
      sprite: footpadSprite,
      position: MobileCraneV611GeometrySpec.masterPoint(
        MobileCraneV611GeometrySpec.midOutriggerFootpadMasterX +
            MobileCraneV611GeometrySpec.midOutriggerFootpadPivotLocalX +
            fx,
        MobileCraneV611GeometrySpec.midOutriggerFootpadMasterY +
            MobileCraneV611GeometrySpec.midOutriggerFootpadPivotLocalY +
            fy,
      ),
      size: MobileCraneV611GeometrySpec.scaledSize(footpadSprite),
      anchor: Anchor(
        MobileCraneV611GeometrySpec.midOutriggerFootpadPivotLocalX /
            footpadSprite.srcSize.x,
        MobileCraneV611GeometrySpec.midOutriggerFootpadPivotLocalY /
            footpadSprite.srcSize.y,
      ),
      priority: 4,
    );
    if (tintPaint != null) footpadPart.paint = tintPaint;
    add(footpadPart);
  }

  final bool isFarSide;
  late final SpriteComponent housingPart;
  SpriteComponent? pistonPart;
  late final SpriteComponent footpadPart;

  double _lastLegRatio = 0.0;

  double get currentLegDropWorldY =>
      MobileCraneV611GeometrySpec.midOutriggerLegDropMasterPx *
      _lastLegRatio *
      MobileCraneV611GeometrySpec.worldScale;

  void updateDeployment(double deployRatio) {
    final r = deployRatio.clamp(0.0, 1.0);
    _lastLegRatio = ((r - 0.30) / 0.70).clamp(0.0, 1.0);

    final fx =
        isFarSide ? MobileCraneV611GeometrySpec.farSideOutriggerOffsetX : 0.0;
    final fy =
        isFarSide ? MobileCraneV611GeometrySpec.farSideOutriggerOffsetY : 0.0;
    final dropY =
        MobileCraneV611GeometrySpec.midOutriggerLegDropMasterPx *
            _lastLegRatio;

    if (pistonPart != null) {
      pistonPart!.position = MobileCraneV611GeometrySpec.masterPoint(
        MobileCraneV611GeometrySpec.midOutriggerPistonMasterX +
            MobileCraneV611GeometrySpec.midOutriggerPistonPivotLocalX +
            fx,
        MobileCraneV611GeometrySpec.midOutriggerPistonMasterY +
            MobileCraneV611GeometrySpec.midOutriggerPistonPivotLocalY +
            dropY +
            fy,
      );
    }

    footpadPart.position = MobileCraneV611GeometrySpec.masterPoint(
      MobileCraneV611GeometrySpec.midOutriggerFootpadMasterX +
          MobileCraneV611GeometrySpec.midOutriggerFootpadPivotLocalX +
          fx,
      MobileCraneV611GeometrySpec.midOutriggerFootpadMasterY +
          MobileCraneV611GeometrySpec.midOutriggerFootpadPivotLocalY +
          dropY +
          fy,
    );
  }
}

/// Carrier chassis, 5 circular wheels, front driver cabin, accessories, and outriggers.
class MobileCraneV611CarrierGroup extends PositionComponent {
  MobileCraneV611CarrierGroup({
    required Map<String, Sprite> sprites,
    super.priority = 10,
  }) : super(anchor: Anchor.topLeft) {
    // Far-side outriggers (behind carrier chassis)
    final housing = sprites['v6_1_1_outrigger_housing'];
    final beam = sprites['v6_1_1_outrigger_beam'];
    final leg = sprites['v6_1_1_outrigger_leg'];
    final rearPiston = sprites['v6_1_1_rear_outrigger_piston'];
    final footpad = sprites['v6_1_1_outrigger_footpad'];
    final midHousing = sprites['v6_1_1_mid_outrigger_housing'];
    final midPiston = sprites['v6_1_1_mid_outrigger_piston'];
    final midFootpad = sprites['v6_1_1_mid_outrigger_footpad'];

    if (leg != null && footpad != null) {
      farRearOutrigger = MobileCraneV611RearOutriggerAssembly(
        housingSprite: housing,
        beamSprite: beam,
        legSprite: leg,
        pistonSprite: rearPiston,
        footpadSprite: footpad,
        isFarSide: true,
        priority: 2,
      );
      add(farRearOutrigger!);
    }

    if (midHousing != null && midFootpad != null) {
      farMidOutrigger = MobileCraneV611MidOutriggerAssembly(
        housingSprite: midHousing,
        pistonSprite: midPiston,
        footpadSprite: midFootpad,
        isFarSide: true,
        priority: 3,
      );
      add(farMidOutrigger!);
    }

    void addCarrierPart(
      String key,
      double mx,
      double my,
      int prio, {
      void Function(SpriteComponent)? assign,
    }) {
      final sp = sprites[key];
      if (sp == null) return;
      final comp = SpriteComponent(
        sprite: sp,
        position: MobileCraneV611GeometrySpec.masterPoint(mx, my),
        size: MobileCraneV611GeometrySpec.scaledSize(sp),
        anchor: Anchor.topLeft,
        priority: prio,
      );
      assign?.call(comp);
      add(comp);
    }

    // Layer 1: Carrier chassis
    addCarrierPart(
      'v6_1_1_carrier_chassis',
      MobileCraneV611GeometrySpec.chassisMasterX,
      MobileCraneV611GeometrySpec.chassisMasterY,
      10,
      assign: (c) => chassis = c,
    );

    // Layer 4 carrier subsystems
    addCarrierPart(
      'v6_1_1_carrier_storage_panels',
      MobileCraneV611GeometrySpec.storagePanelsMasterX,
      MobileCraneV611GeometrySpec.storagePanelsMasterY,
      14,
    );
    addCarrierPart(
      'v6_1_1_carrier_ladder',
      MobileCraneV611GeometrySpec.ladderMasterX,
      MobileCraneV611GeometrySpec.ladderMasterY,
      15,
    );
    addCarrierPart(
      'v6_1_1_carrier_fuel_tank',
      MobileCraneV611GeometrySpec.fuelTankMasterX,
      MobileCraneV611GeometrySpec.fuelTankMasterY,
      16,
    );
    addCarrierPart(
      'v6_1_1_carrier_exhaust',
      MobileCraneV611GeometrySpec.exhaustMasterX,
      MobileCraneV611GeometrySpec.exhaustMasterY,
      13,
    );
    addCarrierPart(
      'v6_1_1_carrier_engine_hood',
      MobileCraneV611GeometrySpec.engineHoodMasterX,
      MobileCraneV611GeometrySpec.engineHoodMasterY,
      14,
    );
    addCarrierPart(
      'v6_1_1_carrier_mudguards',
      MobileCraneV611GeometrySpec.mudguardsMasterX,
      MobileCraneV611GeometrySpec.mudguardsMasterY,
      20,
    );
    addCarrierPart(
      'v6_1_1_driver_cabin',
      MobileCraneV611GeometrySpec.driverCabinMasterX,
      MobileCraneV611GeometrySpec.driverCabinMasterY,
      22,
      assign: (c) => driverCabin = c,
    );

    // Layer 2 & 3 near-side outriggers
    if (leg != null && footpad != null) {
      nearRearOutrigger = MobileCraneV611RearOutriggerAssembly(
        housingSprite: housing,
        beamSprite: beam,
        legSprite: leg,
        pistonSprite: rearPiston,
        footpadSprite: footpad,
        isFarSide: false,
        priority: 24,
      );
      add(nearRearOutrigger!);
    }

    if (midHousing != null && midFootpad != null) {
      nearMidOutrigger = MobileCraneV611MidOutriggerAssembly(
        housingSprite: midHousing,
        pistonSprite: midPiston,
        footpadSprite: midFootpad,
        isFarSide: false,
        priority: 25,
      );
      add(nearMidOutrigger!);
    }

    // 5 independent circular wheels
    for (int i = 0; i < 5; i++) {
      final sp = sprites['v6_1_1_wheel_axle_${i + 1}'];
      if (sp == null) continue;
      final center = MobileCraneV611GeometrySpec.wheelCentersMaster[i];
      final wheel = MobileCraneV611WheelComponent(
        sprite: sp,
        centerMasterX: center.cx,
        centerMasterY: center.cy,
        priority: 30 + i,
      );
      wheels.add(wheel);
      add(wheel);
    }
  }

  SpriteComponent? chassis;
  SpriteComponent? driverCabin;
  final List<MobileCraneV611WheelComponent> wheels = [];
  MobileCraneV611RearOutriggerAssembly? nearRearOutrigger;
  MobileCraneV611RearOutriggerAssembly? farRearOutrigger;
  MobileCraneV611MidOutriggerAssembly? nearMidOutrigger;
  MobileCraneV611MidOutriggerAssembly? farMidOutrigger;

  void updatePose({
    required double wheelAngleRad,
    required double outriggerDeployRatio,
  }) {
    for (final w in wheels) {
      w.angle = wheelAngleRad;
    }
    nearRearOutrigger?.updateDeployment(outriggerDeployRatio);
    farRearOutrigger?.updateDeployment(outriggerDeployRatio);
    nearMidOutrigger?.updateDeployment(outriggerDeployRatio);
    farMidOutrigger?.updateDeployment(outriggerDeployRatio);
  }
}

/// Telescopic boom assembly pivoted at `[520.0, 764.0]` with 3 nested sections,
/// boom head, and independently rotating tip & lower rope-guide pulleys.
class MobileCraneV611BoomGroup extends PositionComponent {
  MobileCraneV611BoomGroup({
    required Map<String, Sprite> sprites,
    super.priority = 16,
  }) : super(
          position: MobileCraneV611GeometrySpec.masterPoint(
            MobileCraneV611GeometrySpec.boomPivotMasterX,
            MobileCraneV611GeometrySpec.boomPivotMasterY,
          ),
          anchor: Anchor.topLeft,
        ) {
    final sec3 = sprites['v6_1_1_boom_section_3'];
    if (sec3 != null) {
      section3 = SpriteComponent(
        sprite: sec3,
        position: MobileCraneV611GeometrySpec.masterDelta(
          MobileCraneV611GeometrySpec.boomSec3OffsetX,
          MobileCraneV611GeometrySpec.boomSec3OffsetY,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(sec3),
        anchor: Anchor.topLeft,
        priority: 1,
      );
      add(section3!);
    }

    final sec2 = sprites['v6_1_1_boom_section_2'];
    if (sec2 != null) {
      section2 = SpriteComponent(
        sprite: sec2,
        position: MobileCraneV611GeometrySpec.masterDelta(
          MobileCraneV611GeometrySpec.boomSec2OffsetX,
          MobileCraneV611GeometrySpec.boomSec2OffsetY,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(sec2),
        anchor: Anchor.topLeft,
        priority: 2,
      );
      add(section2!);
    }

    final sec1 = sprites['v6_1_1_boom_section_1'];
    if (sec1 != null) {
      section1 = SpriteComponent(
        sprite: sec1,
        position: MobileCraneV611GeometrySpec.masterDelta(
          MobileCraneV611GeometrySpec.boomSec1OffsetX,
          MobileCraneV611GeometrySpec.boomSec1OffsetY,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(sec1),
        anchor: Anchor.topLeft,
        priority: 3,
      );
      add(section1!);
    }

    final base = sprites['v6_1_1_boom_base'];
    if (base != null) {
      boomBase = SpriteComponent(
        sprite: base,
        position: Vector2.zero(),
        size: MobileCraneV611GeometrySpec.scaledSize(base),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.boomBasePivotLocalX / base.srcSize.x,
          MobileCraneV611GeometrySpec.boomBasePivotLocalY / base.srcSize.y,
        ),
        priority: 4,
      );
      add(boomBase!);
    }

    final tp = sprites['v6_1_1_boom_tip_pulley'];
    if (tp != null) {
      tipPulley = SpriteComponent(
        sprite: tp,
        position: MobileCraneV611GeometrySpec.masterDelta(
          MobileCraneV611GeometrySpec.boomTopPulleyOffsetX +
              MobileCraneV611GeometrySpec.boomTopPulleyRadiusPx,
          MobileCraneV611GeometrySpec.boomTopPulleyOffsetY +
              MobileCraneV611GeometrySpec.boomTopPulleyRadiusPx,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(tp),
        anchor: Anchor.center,
        priority: 5,
      );
      add(tipPulley!);
    }

    final lp = sprites['v6_1_1_boom_lower_pulley'];
    if (lp != null) {
      lowerPulley = SpriteComponent(
        sprite: lp,
        position: MobileCraneV611GeometrySpec.masterDelta(
          MobileCraneV611GeometrySpec.boomLowerPulleyOffsetX +
              MobileCraneV611GeometrySpec.boomLowerPulleyRadiusPx,
          MobileCraneV611GeometrySpec.boomLowerPulleyOffsetY +
              MobileCraneV611GeometrySpec.boomLowerPulleyRadiusPx,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(lp),
        anchor: Anchor.center,
        priority: 5,
      );
      add(lowerPulley!);
    }

    final head = sprites['v6_1_1_boom_head'];
    if (head != null) {
      boomHead = SpriteComponent(
        sprite: head,
        position: MobileCraneV611GeometrySpec.masterDelta(
          MobileCraneV611GeometrySpec.boomHeadOffsetX,
          MobileCraneV611GeometrySpec.boomHeadOffsetY,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(head),
        anchor: Anchor.topLeft,
        priority: 6,
      );
      add(boomHead!);
    }
  }

  SpriteComponent? boomBase;
  SpriteComponent? section1;
  SpriteComponent? section2;
  SpriteComponent? section3;
  SpriteComponent? boomHead;
  SpriteComponent? tipPulley;
  SpriteComponent? lowerPulley;
  SpriteComponent? cableAttachment;

  void updateBoom({
    required double pitchRad,
    required double extensionRatio,
    required double pulleyAngleRad,
  }) {
    angle = -pitchRad;
    final ext = extensionRatio.clamp(0.0, 1.0);
    final st1 = ext * MobileCraneV611GeometrySpec.sec1MaxStrokeMasterPx;
    final st2 = ext * MobileCraneV611GeometrySpec.sec2MaxStrokeMasterPx;
    final st3 = ext * MobileCraneV611GeometrySpec.sec3MaxStrokeMasterPx;
    final total = st1 + st2 + st3;

    if (section1 != null) {
      section1!.position = MobileCraneV611GeometrySpec.masterDelta(
        MobileCraneV611GeometrySpec.boomSec1OffsetX + st1,
        MobileCraneV611GeometrySpec.boomSec1OffsetY,
      );
    }
    if (section2 != null) {
      section2!.position = MobileCraneV611GeometrySpec.masterDelta(
        MobileCraneV611GeometrySpec.boomSec2OffsetX + st1 + st2,
        MobileCraneV611GeometrySpec.boomSec2OffsetY,
      );
    }
    if (section3 != null) {
      section3!.position = MobileCraneV611GeometrySpec.masterDelta(
        MobileCraneV611GeometrySpec.boomSec3OffsetX + total,
        MobileCraneV611GeometrySpec.boomSec3OffsetY,
      );
    }
    if (boomHead != null) {
      boomHead!.position = MobileCraneV611GeometrySpec.masterDelta(
        MobileCraneV611GeometrySpec.boomHeadOffsetX + total,
        MobileCraneV611GeometrySpec.boomHeadOffsetY,
      );
    }
    if (tipPulley != null) {
      tipPulley!
        ..position = MobileCraneV611GeometrySpec.masterDelta(
          MobileCraneV611GeometrySpec.boomTopPulleyOffsetX +
              MobileCraneV611GeometrySpec.boomTopPulleyRadiusPx +
              total,
          MobileCraneV611GeometrySpec.boomTopPulleyOffsetY +
              MobileCraneV611GeometrySpec.boomTopPulleyRadiusPx,
        )
        ..angle = pulleyAngleRad;
    }
    if (lowerPulley != null) {
      lowerPulley!
        ..position = MobileCraneV611GeometrySpec.masterDelta(
          MobileCraneV611GeometrySpec.boomLowerPulleyOffsetX +
              MobileCraneV611GeometrySpec.boomLowerPulleyRadiusPx +
              total,
          MobileCraneV611GeometrySpec.boomLowerPulleyOffsetY +
              MobileCraneV611GeometrySpec.boomLowerPulleyRadiusPx,
        )
        ..angle = pulleyAngleRad;
    }
    if (cableAttachment != null) {
      cableAttachment!.position = MobileCraneV611GeometrySpec.masterDelta(
        MobileCraneV611GeometrySpec.cableAttachLocalX + total,
        MobileCraneV611GeometrySpec.cableAttachLocalY,
      );
    }
  }
}

/// Dynamic wire rope & hook block/lifting hook renderer following V6.1.1 pulley route.
class MobileCraneV611WinchCableAndHook extends PositionComponent {
  MobileCraneV611WinchCableAndHook({
    required Sprite? hookBlockSprite,
    required Sprite? liftingHookSprite,
    super.priority = 25,
  }) : super(anchor: Anchor.topLeft) {
    if (hookBlockSprite != null) {
      hookBlockPart = SpriteComponent(
        sprite: hookBlockSprite,
        size: MobileCraneV611GeometrySpec.scaledSize(hookBlockSprite),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.hookBlockPivotLocalX /
              hookBlockSprite.srcSize.x,
          MobileCraneV611GeometrySpec.hookBlockPivotLocalY /
              hookBlockSprite.srcSize.y,
        ),
        priority: 2,
      );
      add(hookBlockPart!);
    }
    if (liftingHookSprite != null) {
      liftingHookPart = SpriteComponent(
        sprite: liftingHookSprite,
        size: MobileCraneV611GeometrySpec.scaledSize(liftingHookSprite),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.liftingHookPivotLocalX /
              liftingHookSprite.srcSize.x,
          MobileCraneV611GeometrySpec.liftingHookPivotLocalY /
              liftingHookSprite.srcSize.y,
        ),
        priority: 1,
      );
      add(liftingHookPart!);
    }
  }

  SpriteComponent? hookBlockPart;
  SpriteComponent? liftingHookPart;

  /// V6.1.5 continuous wire rope toggle (set false for V6.1.4 zero-rope rollback).
  static bool enableContinuousWireRope = true;

  Vector2 _rearPulleyCenter = Vector2.zero();
  Vector2 _topSheaveCenter = Vector2.zero();
  Vector2 _botSheaveCenter = Vector2.zero();
  Vector2 _hookTop = Vector2.zero();
  double _cargoSwayAngleRad = 0.0;
  ConstructionObjectPhysicalState? _cargo;

  static final Paint _cablePaint = Paint()
    ..color = const Color(0xFF263238)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.65
    ..strokeCap = StrokeCap.round
    ..strokeJoin = StrokeJoin.round;

  static final Paint _cargoPaint = Paint()..color = const Color(0xFF1565C0);
  static final Paint _cargoBorder = Paint()
    ..color = const Color(0xFF90CAF9)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5;

  /// Returns the exact continuous 4-point wire rope path in upper-structure
  /// local space: rear counterweight pulley -> boom-tip pulley -> lower pulley
  /// -> yellow hanger attachment.
  List<Vector2> computeCableWaypoints() {
    const s = MobileCraneV611GeometrySpec.worldScale;
    final rearRadius = 52.0 * s;
    final topRadius =
        (MobileCraneV611GeometrySpec.boomTopPulleyRadiusPx - 10.0) * s;

    final span = _topSheaveCenter - _rearPulleyCenter;
    final len = span.length;
    final normal = len > 1e-4
        ? Vector2(span.y / len, -span.x / len)
        : Vector2(0.0, -1.0);
    // Ensure normal points upward (-y) along the top of the boom
    final upNormal = normal.y <= 0 ? normal : -normal;

    final p0 = _rearPulleyCenter + upNormal * rearRadius;
    final p1 = _topSheaveCenter + upNormal * topRadius;
    final p2 = Vector2(_botSheaveCenter.x, _botSheaveCenter.y);
    final p3 = Vector2(_hookTop.x, _hookTop.y);
    return [p0, p1, p2, p3];
  }

  void updateCableRoute({
    required Vector2 winchTop,
    required Vector2 rearPulley,
    required Vector2 topSheave,
    required Vector2 botSheave,
    required double cableLengthPx,
    ConstructionObjectPhysicalState? cargo,
    double cargoSwayAngleRad = 0.0,
  }) {
    const s = MobileCraneV611GeometrySpec.worldScale;
    _rearPulleyCenter = rearPulley.clone();
    _topSheaveCenter = topSheave.clone();
    _botSheaveCenter = botSheave.clone();
    _cargoSwayAngleRad = cargo != null ? cargoSwayAngleRad : 0.0;
    final sinSway = math.sin(_cargoSwayAngleRad);
    final cosSway = math.cos(_cargoSwayAngleRad);
    _hookTop = Vector2(
      botSheave.x + sinSway * cableLengthPx,
      botSheave.y + cosSway * cableLengthPx,
    );
    _cargo = cargo;

    if (hookBlockPart != null) {
      hookBlockPart!.position = _hookTop;
      hookBlockPart!.angle = -_cargoSwayAngleRad;
    }
    if (liftingHookPart != null) {
      final hookDrop =
          (176.0 - MobileCraneV611GeometrySpec.hookBlockPivotLocalY - 6.0) * s;
      liftingHookPart!.position = Vector2(
        _hookTop.x + sinSway * hookDrop,
        _hookTop.y + cosSway * hookDrop,
      );
      liftingHookPart!.angle = -_cargoSwayAngleRad;
    }
  }

  @override
  void render(Canvas canvas) {
    if (enableContinuousWireRope) {
      final pts = computeCableWaypoints();
      final path = Path()
        ..moveTo(pts[0].x, pts[0].y)
        ..lineTo(pts[1].x, pts[1].y)
        ..lineTo(pts[2].x, pts[2].y)
        ..lineTo(pts[3].x, pts[3].y);
      _cablePaint.strokeWidth = _cargo != null ? 1.9 : 1.65;
      canvas.drawPath(path, _cablePaint);
    }

    if (_cargo != null) {
      const s = MobileCraneV611GeometrySpec.worldScale;
      canvas.save();
      canvas.translate(_hookTop.x, _hookTop.y);
      canvas.rotate(-_cargoSwayAngleRad);

      // Twin steel rigging slings connecting the lifting hook tip to beam lift lugs
      const hookTipY = 176.0 * s;
      const beamTopY = 235.0 * s;
      final slingPaint = Paint()
        ..color = const Color(0xFF37474F)
        ..strokeWidth = 1.4
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        const Offset(0.0, hookTipY),
        const Offset(-72 * s, beamTopY),
        slingPaint,
      );
      canvas.drawLine(
        const Offset(0.0, hookTipY),
        const Offset(72 * s, beamTopY),
        slingPaint,
      );

      final cargoRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(
          -110 * s,
          beamTopY,
          220 * s,
          95 * s,
        ),
        const Radius.circular(3),
      );
      canvas.drawRRect(cargoRect, _cargoPaint);
      canvas.drawRRect(cargoRect, _cargoBorder);
      canvas.restore();
    }

    super.render(canvas);
  }
}

/// Slewing upper deck, counterweight, rotating rear pulley, winch drum, boom,
/// unified Layer 7 luffing hydraulic assembly, split Layer 8/9 upper cabin,
/// and Layer 10 wire rope & hook.
class MobileCraneV611UpperStructureGroup extends PositionComponent {
  MobileCraneV611UpperStructureGroup({
    required Map<String, Sprite> sprites,
    super.priority = 20,
  }) : super(anchor: Anchor.topLeft) {
    void addPart(
      String key,
      double mx,
      double my,
      int prio, {
      Anchor anchor = Anchor.topLeft,
      void Function(SpriteComponent)? assign,
    }) {
      final sp = sprites[key];
      if (sp == null) return;
      final comp = SpriteComponent(
        sprite: sp,
        position: MobileCraneV611GeometrySpec.masterPoint(mx, my),
        size: MobileCraneV611GeometrySpec.scaledSize(sp),
        anchor: anchor,
        priority: prio,
      );
      assign?.call(comp);
      add(comp);
    }

    // Layer 5: Slewing platform + rotating deck
    addPart(
      'v6_1_1_slewing_platform',
      MobileCraneV611GeometrySpec.slewingPlatformMasterX,
      MobileCraneV611GeometrySpec.slewingPlatformMasterY,
      5,
    );
    addPart(
      'v6_1_1_counterweight',
      MobileCraneV611GeometrySpec.counterweightMasterX,
      MobileCraneV611GeometrySpec.counterweightMasterY,
      7,
    );
    addPart(
      'v6_1_1_rotating_superstructure',
      MobileCraneV611GeometrySpec.rotatingSuperstructureMasterX,
      MobileCraneV611GeometrySpec.rotatingSuperstructureMasterY,
      8,
    );
    addPart(
      'v6_1_1_winch_platform',
      MobileCraneV611GeometrySpec.winchPlatformMasterX,
      MobileCraneV611GeometrySpec.winchPlatformMasterY,
      9,
    );
    // Vertical/coiled winchDrum sprite removed per V6.1.4 user request;
    // circular rearPulley on the left is preserved.
    addPart(
      'v6_1_1_rear_rope_guide_bracket',
      MobileCraneV611GeometrySpec.rearRopeGuideBracketMasterX,
      MobileCraneV611GeometrySpec.rearRopeGuideBracketMasterY,
      10,
    );
    addPart(
      'v6_1_1_rear_rope_guide_pulley',
      MobileCraneV611GeometrySpec.rearRopeGuidePulleyCenterX,
      MobileCraneV611GeometrySpec.rearRopeGuidePulleyCenterY,
      11,
      anchor: Anchor.center,
      assign: (c) => rearPulley = c,
    );

    // Layer 6: Telescopic boom + tip/lower pulleys
    boomGroup = MobileCraneV611BoomGroup(sprites: sprites, priority: 14);
    add(boomGroup);

    // Layer 7: Unified moving luffing hydraulic cylinder (visible behind Layer 8/9 cab glass!)
    final piston = sprites['v6_1_1_luffing_piston_rod'];
    if (piston != null) {
      luffingPiston = SpriteComponent(
        sprite: piston,
        position: MobileCraneV611GeometrySpec.boomLugInUpperLocal(
          MobileCraneV611GeometrySpec.boomReferenceAngleRad,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(piston),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.luffingPistonPivotLocalX /
              piston.srcSize.x,
          MobileCraneV611GeometrySpec.luffingPistonPivotLocalY /
              piston.srcSize.y,
        ),
        priority: 17,
      );
      add(luffingPiston!);
    }

    final barrel = sprites['v6_1_1_luffing_cylinder_barrel'];
    if (barrel != null) {
      luffingBarrel = SpriteComponent(
        sprite: barrel,
        position: MobileCraneV611GeometrySpec.masterPoint(
          MobileCraneV611GeometrySpec.luffingBasePinMasterX,
          MobileCraneV611GeometrySpec.luffingBasePinMasterY,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(barrel),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.luffingBarrelPivotLocalX /
              barrel.srcSize.x,
          MobileCraneV611GeometrySpec.luffingBarrelPivotLocalY /
              barrel.srcSize.y,
        ),
        priority: 17,
      );
      add(luffingBarrel!);
    }

    final clevis = sprites['v6_1_1_hydraulic_clevis_pin'];
    if (clevis != null) {
      clevisPin = SpriteComponent(
        sprite: clevis,
        position: MobileCraneV611GeometrySpec.boomLugInUpperLocal(
          MobileCraneV611GeometrySpec.boomReferenceAngleRad,
        ),
        size: MobileCraneV611GeometrySpec.scaledSize(clevis),
        anchor: Anchor(
          MobileCraneV611GeometrySpec.clevisPivotLocalX / clevis.srcSize.x,
          MobileCraneV611GeometrySpec.clevisPivotLocalY / clevis.srcSize.y,
        ),
        priority: 17,
      );
      add(clevisPin!);
    }

    // Layer 8: Split Upper Operator Cabin Frame (open window cutouts)
    addPart(
      'v6_1_1_upper_cab_frame',
      MobileCraneV611GeometrySpec.upperCabinMasterX,
      MobileCraneV611GeometrySpec.upperCabinMasterY,
      18,
      assign: (c) => upperCabFrame = c,
    );

    // Layer 9: Translucent Upper Cab Glass + Roof Handrail (shows live Layer 7 hydraulic behind glass)
    addPart(
      'v6_1_1_upper_cab_glass',
      MobileCraneV611GeometrySpec.upperCabinMasterX,
      MobileCraneV611GeometrySpec.upperCabinMasterY,
      19,
      assign: (c) => upperCabGlass = c,
    );
    addPart(
      'v6_1_1_handrail',
      MobileCraneV611GeometrySpec.handrailMasterX,
      MobileCraneV611GeometrySpec.handrailMasterY,
      19,
    );

    // Layer 10: Dynamic steel hoist cables + hook block + lifting hook
    winchCableAndHook = MobileCraneV611WinchCableAndHook(
      hookBlockSprite: sprites['v6_1_1_hook_block'],
      liftingHookSprite: sprites['v6_1_1_lifting_hook'],
      priority: 25,
    );
    add(winchCableAndHook);
  }

  SpriteComponent? winchDrum;
  SpriteComponent? rearPulley;
  late final MobileCraneV611BoomGroup boomGroup;
  SpriteComponent? luffingBarrel;
  SpriteComponent? luffingPiston;
  SpriteComponent? clevisPin;
  SpriteComponent? upperCabFrame;
  SpriteComponent? upperCabGlass;
  late final MobileCraneV611WinchCableAndHook winchCableAndHook;

  double _currentSlewShiftWorldX = 0.0;
  double get currentSlewShiftWorldX => _currentSlewShiftWorldX;

  void updatePose({
    required double superstructureRotationRad,
    required double boomPitchRad,
    required double boomExtensionRatio,
    required double cableLengthPx,
    ConstructionObjectPhysicalState? cargo,
    double cargoSwayAngleRad = 0.0,
  }) {
    final slewNorm = (superstructureRotationRad / 1.2).clamp(-1.0, 1.0);
    final slewShiftMasterPx =
        slewNorm * MobileCraneV611GeometrySpec.slewMaxVisualShiftMasterPx;
    _currentSlewShiftWorldX =
        slewShiftMasterPx * MobileCraneV611GeometrySpec.worldScale;
    position = Vector2(_currentSlewShiftWorldX, 0.0);

    // Independent pulley rotation proportional to cable payout & boom extension
    final pulleyAngle =
        (cableLengthPx / 24.0) + (boomExtensionRatio * math.pi * 2.5);
    winchDrum?.angle = pulleyAngle * 0.5;
    rearPulley?.angle = pulleyAngle;

    boomGroup.updateBoom(
      pitchRad: boomPitchRad,
      extensionRatio: boomExtensionRatio,
      pulleyAngleRad: pulleyAngle,
    );

    // Unified Layer 7 hydraulic kinematics: base pin -> boom lug
    final basePin = MobileCraneV611GeometrySpec.masterPoint(
      MobileCraneV611GeometrySpec.luffingBasePinMasterX,
      MobileCraneV611GeometrySpec.luffingBasePinMasterY,
    );
    final lug = MobileCraneV611GeometrySpec.boomLugInUpperLocal(boomPitchRad);
    final cylDelta = lug - basePin;
    final cylAngle = math.atan2(cylDelta.y, cylDelta.x);

    if (luffingBarrel != null) {
      luffingBarrel!
        ..position = basePin
        ..angle = cylAngle;
    }
    if (luffingPiston != null) {
      luffingPiston!
        ..position = lug
        ..angle = cylAngle;
    }
    if (clevisPin != null) {
      clevisPin!
        ..position = lug
        ..angle = -boomPitchRad;
    }

    // Dynamic wire rope route
    final winchTop = MobileCraneV611GeometrySpec.masterPoint(
      MobileCraneV611GeometrySpec.winchDrumCenterMasterX,
      MobileCraneV611GeometrySpec.winchDrumCenterMasterY - 20.0,
    );
    final rearPulleyPos = MobileCraneV611GeometrySpec.masterPoint(
      MobileCraneV611GeometrySpec.rearRopeGuidePulleyCenterX,
      MobileCraneV611GeometrySpec.rearRopeGuidePulleyCenterY,
    );
    final topSheave = MobileCraneV611GeometrySpec.boomHeadTopSheaveInUpperLocal(
      pitchRad: boomPitchRad,
      extensionRatio: boomExtensionRatio,
    );
    final botSheave =
        MobileCraneV611GeometrySpec.boomHeadLowerSheaveInUpperLocal(
      pitchRad: boomPitchRad,
      extensionRatio: boomExtensionRatio,
    );

    winchCableAndHook.updateCableRoute(
      winchTop: winchTop,
      rearPulley: rearPulleyPos,
      topSheave: topSheave,
      botSheave: botSheave,
      cableLengthPx: cableLengthPx,
      cargo: cargo,
      cargoSwayAngleRad: cargoSwayAngleRad,
    );
  }
}
