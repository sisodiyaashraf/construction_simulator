import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../construction_object/physics/construction_object_physical_state.dart';
import 'telehandler_geometry.dart';

/// Vehicle-local assembly root mounted at `TelehandlerComponent` `(size.x / 2, size.y)`.
class TelehandlerAssemblyRoot extends PositionComponent {
  TelehandlerAssemblyRoot({required Vector2 position})
      : super(position: position, anchor: Anchor.topLeft);
}

/// Rear counterweight casting mounted flush behind the chassis rear turret.
class TelehandlerCounterweightComponent extends PositionComponent {
  TelehandlerCounterweightComponent({
    required Sprite sprite,
    Sprite? rearLightsSprite,
    super.priority = 20,
  }) : super(
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.counterweightMasterX,
            TelehandlerGeometrySpec.counterweightMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.counterweightMasterScale,
          ),
          anchor: Anchor.topLeft,
        ) {
    counterweightBody = SpriteComponent(
      sprite: sprite,
      size: size.clone(),
      anchor: Anchor.topLeft,
      priority: 1,
    );
    add(counterweightBody);

    if (rearLightsSprite != null) {
      rearLightsPart = TelehandlerRearLightsComponent(
        sprite: rearLightsSprite,
        priority: 2,
      );
      add(rearLightsPart!);
    }
  }

  late final SpriteComponent counterweightBody;
  TelehandlerRearLightsComponent? rearLightsPart;
}

/// Exterior tail-light bezel mounted to the outer counterweight face.
class TelehandlerRearLightsComponent extends SpriteComponent {
  TelehandlerRearLightsComponent({
    required Sprite sprite,
    super.priority = 2,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterDelta(
            TelehandlerGeometrySpec.rearLightsAttachMasterX -
                TelehandlerGeometrySpec.counterweightMasterX,
            TelehandlerGeometrySpec.rearLightsAttachMasterY -
                TelehandlerGeometrySpec.counterweightMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.rearLightsMasterScale,
          ),
          anchor: const Anchor(
            TelehandlerGeometrySpec.rearLightsPivotNormX,
            TelehandlerGeometrySpec.rearLightsPivotNormY,
          ),
        );
}

/// Vertical exhaust stack mounted behind the cabin and boom base.
class TelehandlerExhaustPipeComponent extends SpriteComponent {
  TelehandlerExhaustPipeComponent({
    required Sprite sprite,
    super.priority = 24,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.exhaustMasterX,
            TelehandlerGeometrySpec.exhaustMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.exhaustMasterScale,
          ),
          anchor: Anchor.topLeft,
        );
}

/// Side-view driver cabin and roof warning beacon.
class TelehandlerCabinComponent extends PositionComponent {
  TelehandlerCabinComponent({
    required Sprite sprite,
    Sprite? roofBeaconSprite,
    super.priority = 25,
  }) : super(
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.cabinMasterX,
            TelehandlerGeometrySpec.cabinMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.cabinMasterScale,
          ),
          anchor: Anchor.topLeft,
        ) {
    cabinBody = SpriteComponent(
      sprite: sprite,
      size: size.clone(),
      anchor: Anchor.topLeft,
      priority: 1,
    );
    add(cabinBody);

    if (roofBeaconSprite != null) {
      roofBeaconPart = TelehandlerRoofBeaconComponent(
        sprite: roofBeaconSprite,
        priority: 2,
      );
      add(roofBeaconPart!);
    }
  }

  late final SpriteComponent cabinBody;
  TelehandlerRoofBeaconComponent? roofBeaconPart;
}

/// Roof warning beacon mounted flush on the cabin roof boss.
class TelehandlerRoofBeaconComponent extends SpriteComponent {
  TelehandlerRoofBeaconComponent({
    required Sprite sprite,
    super.priority = 2,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterDelta(
            TelehandlerGeometrySpec.roofBeaconAttachMasterX -
                TelehandlerGeometrySpec.cabinMasterX,
            TelehandlerGeometrySpec.roofBeaconAttachMasterY -
                TelehandlerGeometrySpec.cabinMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.roofBeaconMasterScale,
          ),
          anchor: const Anchor(
            TelehandlerGeometrySpec.roofBeaconPivotNormX,
            TelehandlerGeometrySpec.roofBeaconPivotNormY,
          ),
        );
}

/// Front stabilizer outrigger translating vertically onto the ground line.
class TelehandlerOutriggerComponent extends SpriteComponent {
  TelehandlerOutriggerComponent({
    required Sprite sprite,
    super.priority = 28,
  })  : _restPos = TelehandlerGeometrySpec.masterPoint(
          TelehandlerGeometrySpec.outriggerRestMasterX,
          TelehandlerGeometrySpec.outriggerRestMasterY,
        ),
        super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.outriggerRestMasterX,
            TelehandlerGeometrySpec.outriggerRestMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.outriggerMasterScale,
          ),
          anchor: Anchor.topLeft,
        );

  final Vector2 _restPos;

  void setDeployRatio(double ratio) {
    final clamped = ratio.clamp(0.0, 1.0);
    position.setValues(
      _restPos.x,
      _restPos.y +
          clamped *
              TelehandlerGeometrySpec.outriggerDeployDropMasterPx *
              TelehandlerGeometrySpec.worldScale,
    );
  }
}

/// Main side-view lower chassis frame & engine cowling.
class TelehandlerChassisComponent extends SpriteComponent {
  TelehandlerChassisComponent({
    required Sprite sprite,
    super.priority = 30,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.chassisMasterX,
            TelehandlerGeometrySpec.chassisMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.chassisMasterScale,
          ),
          anchor: Anchor.topLeft,
        );
}

/// Front work headlight stalk mounted above the front fender.
class TelehandlerHeadlightsComponent extends SpriteComponent {
  TelehandlerHeadlightsComponent({
    required Sprite sprite,
    super.priority = 34,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.headlightsAttachMasterX,
            TelehandlerGeometrySpec.headlightsAttachMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.headlightsMasterScale,
          ),
          anchor: const Anchor(
            TelehandlerGeometrySpec.headlightsPivotNormX,
            TelehandlerGeometrySpec.headlightsPivotNormY,
          ),
        );
}

/// Circular rotating all-terrain wheel centered on its chassis axle pin.
class TelehandlerWheelComponent extends SpriteComponent {
  TelehandlerWheelComponent({
    required Sprite sprite,
    required double axleMasterX,
    super.priority = 40,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterPoint(
            axleMasterX,
            TelehandlerGeometrySpec.wheelCenterMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.wheelMasterScale,
          ),
          anchor: const Anchor(
            TelehandlerGeometrySpec.wheelPivotNormX,
            TelehandlerGeometrySpec.wheelPivotNormY,
          ),
        );

  double rotationAngleRad = 0.0;

  void setWheelRotation(double angleRad) {
    rotationAngleRad = angleRad;
    angle = angleRad;
  }
}

class TelehandlerRearWheelComponent extends TelehandlerWheelComponent {
  TelehandlerRearWheelComponent({required super.sprite, super.priority = 40})
      : super(axleMasterX: TelehandlerGeometrySpec.rearAxleMasterX);
}

class TelehandlerFrontWheelComponent extends TelehandlerWheelComponent {
  TelehandlerFrontWheelComponent({required super.sprite, super.priority = 40})
      : super(axleMasterX: TelehandlerGeometrySpec.frontAxleMasterX);
}

/// Front and rear mudguard arches framing the top tread of each tyre.
class TelehandlerFrontMudguardComponent extends SpriteComponent {
  TelehandlerFrontMudguardComponent({
    required Sprite sprite,
    super.priority = 42,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.frontMudguardMasterX,
            TelehandlerGeometrySpec.frontMudguardMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.frontMudguardMasterScale,
          ),
          anchor: Anchor.topLeft,
        );
}

class TelehandlerRearMudguardComponent extends SpriteComponent {
  TelehandlerRearMudguardComponent({
    required Sprite sprite,
    super.priority = 42,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.rearMudguardMasterX,
            TelehandlerGeometrySpec.rearMudguardMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(
            sprite,
            TelehandlerGeometrySpec.rearMudguardMasterScale,
          ),
          anchor: Anchor.topLeft,
        );
}

/// Chrome lift cylinder piston rod pinned dynamically to boom underside clevis.
class TelehandlerHydraulicPistonComponent extends SpriteComponent {
  TelehandlerHydraulicPistonComponent({
    required Sprite sprite,
    super.priority = 46,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.computeBoomClevisLocal(0.0),
          size: TelehandlerGeometrySpec.scaledSize(sprite, 1.0),
          anchor: const Anchor(
            TelehandlerGeometrySpec.hydPistonPivotNormX,
            TelehandlerGeometrySpec.hydPistonPivotNormY,
          ),
        );
}

/// Hydraulic lift cylinder barrel pinned to the lower chassis mount.
class TelehandlerHydraulicCylinderComponent extends SpriteComponent {
  TelehandlerHydraulicCylinderComponent({
    required Sprite sprite,
    super.priority = 48,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.hydLowerPinMasterX,
            TelehandlerGeometrySpec.hydLowerPinMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(sprite, 1.0),
          anchor: const Anchor(
            TelehandlerGeometrySpec.hydCylinderPivotNormX,
            TelehandlerGeometrySpec.hydCylinderPivotNormY,
          ),
        );

  void syncAim({
    required Vector2 clevisLocal,
    TelehandlerHydraulicPistonComponent? piston,
  }) {
    final dx = clevisLocal.x - position.x;
    final dy = clevisLocal.y - position.y;
    final aimAngle = math.atan2(dy, dx);
    angle = aimAngle;
    if (piston != null) {
      piston.position.setFrom(clevisLocal);
      piston.angle = aimAngle;
    }
  }
}

/// Outer boom structural section rotated around turret pivot `(0, 0)`.
class TelehandlerBoomBaseComponent extends SpriteComponent {
  TelehandlerBoomBaseComponent({
    required Sprite sprite,
    super.priority = 3,
  }) : super(
          sprite: sprite,
          position: Vector2.zero(),
          size: TelehandlerGeometrySpec.scaledSize(sprite, 1.0),
          anchor: const Anchor(
            TelehandlerGeometrySpec.boomBasePivotNormX,
            TelehandlerGeometrySpec.boomBasePivotNormY,
          ),
        );
}

/// Extending inner boom section translating coaxially without stretching.
class TelehandlerInnerBoomComponent extends SpriteComponent {
  TelehandlerInnerBoomComponent({
    required Sprite sprite,
    super.priority = 1,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterDelta(
            TelehandlerGeometrySpec.innerBoomRestDxMaster,
            TelehandlerGeometrySpec.innerBoomRestDyMaster,
          ),
          size: TelehandlerGeometrySpec.scaledSize(sprite, 1.0),
          anchor: const Anchor(
            TelehandlerGeometrySpec.boomInnerPivotNormX,
            TelehandlerGeometrySpec.boomInnerPivotNormY,
          ),
        );
}

/// Goose-neck boom head & quick coupler attached to inner boom right flange.
class TelehandlerBoomHeadComponent extends SpriteComponent {
  TelehandlerBoomHeadComponent({
    required Sprite sprite,
    super.priority = 2,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterDelta(
            TelehandlerGeometrySpec.innerBoomRestDxMaster,
            TelehandlerGeometrySpec.innerBoomRestDyMaster,
          ),
          size: TelehandlerGeometrySpec.scaledSize(sprite, 1.0),
          anchor: const Anchor(
            TelehandlerGeometrySpec.boomHeadPivotNormX,
            TelehandlerGeometrySpec.boomHeadPivotNormY,
          ),
        );
}

/// Side-view L-shaped fork pair mounted flush onto the front carriage bar.
class TelehandlerForkPairComponent extends SpriteComponent {
  TelehandlerForkPairComponent({
    required Sprite sprite,
    super.priority = 1,
  }) : super(
          sprite: sprite,
          position: TelehandlerGeometrySpec.masterDelta(
            TelehandlerGeometrySpec.forkMountInCarriageMasterX,
            TelehandlerGeometrySpec.forkMountInCarriageMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(sprite, 1.0),
          anchor: const Anchor(
            TelehandlerGeometrySpec.forkPairPivotNormX,
            TelehandlerGeometrySpec.forkPairPivotNormY,
          ),
        );
}

/// Visual representation of carried brick pallet or rebar payload seated on forks.
class TelehandlerPayloadVisualComponent extends PositionComponent {
  TelehandlerPayloadVisualComponent({super.priority = 2})
      : super(
          position: TelehandlerGeometrySpec.masterDelta(
            TelehandlerGeometrySpec.forkMountInCarriageMasterX + 104.0,
            TelehandlerGeometrySpec.forkMountInCarriageMasterY + 92.0,
          ),
          anchor: Anchor.bottomCenter,
        );

  ConstructionObjectPhysicalState? carriedPayload;

  static final Paint _woodBasePaint = Paint()..color = const Color(0xFF795548);
  static final Paint _brickPaint = Paint()..color = const Color(0xFFD84315);
  static final Paint _brickStroke = Paint()
    ..color = const Color(0xFF4E1A0C)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.8;
  static final Paint _rebarPaint = Paint()..color = const Color(0xFF546E7A);
  static final Paint _rebarStroke = Paint()
    ..color = const Color(0xFF263238)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0;

  @override
  void render(Canvas canvas) {
    final item = carriedPayload;
    if (item == null) return;
    if (item.id.contains('rebar')) {
      const rect = Rect.fromLTWH(-24.0, -14.0, 48.0, 14.0);
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2.0)),
        _rebarPaint,
      );
      canvas.drawRRect(
        RRect.fromRectAndRadius(rect, const Radius.circular(2.0)),
        _rebarStroke,
      );
      for (double lx = -16.0; lx <= 16.0; lx += 8.0) {
        canvas.drawLine(Offset(lx, -14.0), Offset(lx, 0.0), _rebarStroke);
      }
      return;
    }

    // Brick pallet seated squarely above horizontal fork tines with visible fork-tine pockets
    const palletBase = Rect.fromLTWH(-22.0, -7.0, 44.0, 7.0);
    const leftPocket = Rect.fromLTWH(-16.0, -4.5, 9.0, 3.5);
    const rightPocket = Rect.fromLTWH(7.0, -4.5, 9.0, 3.5);
    const brickStack = Rect.fromLTWH(-20.0, -25.0, 40.0, 18.0);
    canvas.drawRect(palletBase, _woodBasePaint);
    canvas.drawRect(leftPocket, _rebarStroke);
    canvas.drawRect(rightPocket, _rebarStroke);
    canvas.drawRect(brickStack, _brickPaint);
    canvas.drawRect(brickStack, _brickStroke);
    canvas.drawLine(const Offset(-20, -16), const Offset(20, -16), _brickStroke);
    canvas.drawLine(const Offset(-7, -25), const Offset(-7, -7), _brickStroke);
    canvas.drawLine(const Offset(7, -25), const Offset(7, -7), _brickStroke);
  }
}

/// Self-leveling fork carriage hinged on the boom head coupler pin.
class TelehandlerForkCarriageComponent extends PositionComponent {
  TelehandlerForkCarriageComponent({
    required Sprite carriageSprite,
    required Sprite forkPairSprite,
    super.priority = 4,
  }) : super(
          position: TelehandlerGeometrySpec.masterDelta(
            TelehandlerGeometrySpec.innerBoomRestDxMaster +
                TelehandlerGeometrySpec.carriageHingeDeltaFromHeadPivotMasterX,
            TelehandlerGeometrySpec.innerBoomRestDyMaster +
                TelehandlerGeometrySpec.carriageHingeDeltaFromHeadPivotMasterY,
          ),
          size: TelehandlerGeometrySpec.scaledSize(carriageSprite, 1.0),
          anchor: const Anchor(
            TelehandlerGeometrySpec.forkCarriagePivotNormX,
            TelehandlerGeometrySpec.forkCarriagePivotNormY,
          ),
        ) {
    carriageBody = SpriteComponent(
      sprite: carriageSprite,
      size: size.clone(),
      anchor: Anchor.topLeft,
      priority: 0,
    );
    forkPairPart = TelehandlerForkPairComponent(
      sprite: forkPairSprite,
      priority: 1,
    );
    payloadVisual = TelehandlerPayloadVisualComponent(priority: 2);

    add(carriageBody);
    add(forkPairPart);
    add(payloadVisual);
  }

  late final SpriteComponent carriageBody;
  late final TelehandlerForkPairComponent forkPairPart;
  late final TelehandlerPayloadVisualComponent payloadVisual;
}

/// Complete articulated telescopic boom hierarchy anchored at turret pivot `(206, 307)`.
class TelehandlerBoomAssemblyComponent extends PositionComponent {
  TelehandlerBoomAssemblyComponent({
    required Sprite boomBaseSprite,
    required Sprite innerBoomSprite,
    required Sprite boomHeadSprite,
    required Sprite forkCarriageSprite,
    required Sprite forkPairSprite,
    super.priority = 60,
  }) : super(
          position: TelehandlerGeometrySpec.masterPoint(
            TelehandlerGeometrySpec.turretPivotMasterX,
            TelehandlerGeometrySpec.turretPivotMasterY,
          ),
          anchor: Anchor.topLeft,
        ) {
    innerBoomPart = TelehandlerInnerBoomComponent(
      sprite: innerBoomSprite,
      priority: 1,
    );
    boomHeadPart = TelehandlerBoomHeadComponent(
      sprite: boomHeadSprite,
      priority: 2,
    );
    boomBasePart = TelehandlerBoomBaseComponent(
      sprite: boomBaseSprite,
      priority: 3,
    );
    forkCarriagePart = TelehandlerForkCarriageComponent(
      carriageSprite: forkCarriageSprite,
      forkPairSprite: forkPairSprite,
      priority: 4,
    );

    add(innerBoomPart);
    add(boomHeadPart);
    add(boomBasePart);
    add(forkCarriagePart);
  }

  late final TelehandlerInnerBoomComponent innerBoomPart;
  late final TelehandlerBoomHeadComponent boomHeadPart;
  late final TelehandlerBoomBaseComponent boomBasePart;
  late final TelehandlerForkCarriageComponent forkCarriagePart;

  void syncKinematics({
    required double boomPitchRad,
    required double extensionRatio,
    required double forkTiltRad,
    ConstructionObjectPhysicalState? carriedPayload,
  }) {
    final worldBoomAngle =
        TelehandlerGeometrySpec.restBoomAngleRad - boomPitchRad;
    angle = worldBoomAngle;

    final extPx = extensionRatio.clamp(0.0, 1.0) *
        TelehandlerGeometrySpec.maxBoomStrokeMasterPx;
    final attachX =
        (TelehandlerGeometrySpec.innerBoomRestDxMaster + extPx) *
            TelehandlerGeometrySpec.worldScale;
    const attachY = TelehandlerGeometrySpec.innerBoomRestDyMaster *
        TelehandlerGeometrySpec.worldScale;

    innerBoomPart.position.setValues(attachX, attachY);
    boomHeadPart.position.setValues(attachX, attachY);
    forkCarriagePart.position.setValues(
      attachX +
          TelehandlerGeometrySpec.carriageHingeDeltaFromHeadPivotMasterX *
              TelehandlerGeometrySpec.worldScale,
      attachY +
          TelehandlerGeometrySpec.carriageHingeDeltaFromHeadPivotMasterY *
              TelehandlerGeometrySpec.worldScale,
    );
    // Keep forks horizontally self-leveled + operator fork tilt offset
    forkCarriagePart.angle = -worldBoomAngle - forkTiltRad;
    forkCarriagePart.payloadVisual.carriedPayload = carriedPayload;
  }
}

/// Optional dev-only calibration overlay inspecting axle ground contact & pins.
class TelehandlerCalibrationOverlayComponent extends PositionComponent {
  TelehandlerCalibrationOverlayComponent({super.priority = 80});

  bool enabled = false;
  Vector2 clevisLocal = Vector2.zero();
  Vector2 forkTipLocal = Vector2.zero();

  static final Paint _groundPaint = Paint()
    ..color = Colors.greenAccent
    ..strokeWidth = 1.5;
  static final Paint _pinPaint = Paint()
    ..color = Colors.cyanAccent
    ..style = PaintingStyle.fill;
  static final Paint _hydPaint = Paint()
    ..color = Colors.orangeAccent
    ..strokeWidth = 1.4;

  @override
  void render(Canvas canvas) {
    if (!enabled) return;

    canvas.drawLine(const Offset(-210, 0), const Offset(230, 0), _groundPaint);

    for (final ax in [
      TelehandlerGeometrySpec.rearAxleMasterX,
      TelehandlerGeometrySpec.frontAxleMasterX,
    ]) {
      final p = TelehandlerGeometrySpec.masterPoint(
        ax,
        TelehandlerGeometrySpec.wheelCenterMasterY,
      );
      canvas.drawCircle(Offset(p.x, p.y), 3.0, _pinPaint);
      canvas.drawLine(Offset(p.x, p.y), Offset(p.x, 0), _groundPaint);
    }

    final turret = TelehandlerGeometrySpec.masterPoint(
      TelehandlerGeometrySpec.turretPivotMasterX,
      TelehandlerGeometrySpec.turretPivotMasterY,
    );
    canvas.drawCircle(
      Offset(turret.x, turret.y),
      3.5,
      Paint()..color = Colors.yellowAccent,
    );

    final hydLow = TelehandlerGeometrySpec.masterPoint(
      TelehandlerGeometrySpec.hydLowerPinMasterX,
      TelehandlerGeometrySpec.hydLowerPinMasterY,
    );
    canvas.drawCircle(Offset(hydLow.x, hydLow.y), 3.0, _hydPaint);
    canvas.drawCircle(Offset(clevisLocal.x, clevisLocal.y), 3.0, _hydPaint);
    canvas.drawLine(
      Offset(hydLow.x, hydLow.y),
      Offset(clevisLocal.x, clevisLocal.y),
      _hydPaint,
    );

    canvas.drawCircle(
      Offset(forkTipLocal.x, forkTipLocal.y),
      3.5,
      Paint()..color = Colors.redAccent,
    );
  }
}
