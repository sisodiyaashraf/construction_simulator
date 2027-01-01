import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

/// Shared Phase 12 vehicle-local geometry & master-reference layout constants
/// derived directly from `assets/images/vehicles/dump_truck/metadata/assembly_pivots.json`
/// (`2720x1530` master space) scaled uniformly by [worldScale] (`0.172`).
class DumpTruckGeometrySpec {
  const DumpTruckGeometrySpec._();

  static const double worldScale = 0.172;
  static const double masterOriginX = 1340.0;
  static const double masterGroundY = 1283.0;

  static const double wheelMasterScale = 0.160;
  static const double wheelDiameterMaster = 1982.0 * wheelMasterScale; // 317.12
  static const double wheelCenterMasterY = masterGroundY - wheelDiameterMaster * 0.5; // 1124.44

  // Chassis anchored strictly so its 3 bolted hubs lock to the 3 wheel centers
  static const double chassisMasterScale = 1.00;
  static const double chassisMasterX = 266.0;
  static const double chassisMasterY = wheelCenterMasterY - 330.0; // 794.44
  static const double rearAftAxleMasterX = chassisMasterX + 335.0; // 601.0
  static const double rearForwardAxleMasterX = chassisMasterX + 735.0; // 1001.0
  static const double frontAxleMasterX = chassisMasterX + 1803.0; // 2069.0

  // Cabin aligned concentrically around front axle & seated on chassis cab mounts
  static const double cabinMasterScale = 0.452;
  static const double cabinMasterX = frontAxleMasterX - 294.0 * cabinMasterScale; // 1936.112
  static const double cabinMasterY = wheelCenterMasterY - 1690.0 * cabinMasterScale - 3.0; // 357.56

  // Rear & Front replacement mudguards aligned concentrically around chassis hubs & tyres
  static const double rearMudguardMasterScale = 400.0 / 410.0; // 0.97561
  static const double rearMudguardMasterX =
      ((rearAftAxleMasterX + rearForwardAxleMasterX) * 0.5) -
          447.0 * rearMudguardMasterScale; // 364.902
  static const double rearMudguardMasterY =
      wheelCenterMasterY - 230.0 * rearMudguardMasterScale - 4.0; // 896.050

  static const double frontMudguardMasterScale = 0.875;
  static const double frontMudguardMasterX =
      frontAxleMasterX - 266.0 * frontMudguardMasterScale; // 1836.250
  static const double frontMudguardMasterY =
      wheelCenterMasterY - 300.0 * frontMudguardMasterScale - 6.0; // 855.940

  // Dump bed rear hinge pinhole (335, 843 in 2450x899 sprite) locked to chassis rear pivot (134, 88)
  static const double bedMasterScale = 0.715;
  static const double bedHingeNormX = 335.0 / 2450.0;
  static const double bedHingeNormY = 843.0 / 899.0;
  static const double bedHingeMasterX = chassisMasterX + 146.0; // 412.0
  static const double bedHingeMasterY = chassisMasterY + 102.0; // 896.44
  static const double bedMasterX =
      bedHingeMasterX - 2450.0 * bedMasterScale * bedHingeNormX; // 172.475
  static const double bedMasterY =
      bedHingeMasterY - 899.0 * bedMasterScale * bedHingeNormY; // 293.695

  static const double tailgateMasterScale = bedMasterScale * 0.56;
  static const double tailgateHingeNormX = 0.68;
  static const double tailgateHingeNormY = 0.10;
  static const double tailgateHingeMasterX =
      bedMasterX + (307.2 - 175.0) * (bedMasterScale / 0.68);
  static const double tailgateHingeMasterY =
      bedMasterY + (408.9 - 337.0) * (bedMasterScale / 0.68);

  static const double fuelTankMasterScale = 0.55;
  static const double fuelTankMasterX = chassisMasterX + 996.85; // 1262.85
  static const double fuelTankMasterY = chassisMasterY + 171.0; // 965.44

  static const double exhaustMasterScale = 0.82;
  static const double exhaustMasterX = cabinMasterX - 64.0; // 1872.112
  static const double exhaustMasterY = cabinMasterY + 18.0; // 375.56

  // Phase 12.4: Transverse spare tyre + carrier rack bolted atop upper chassis rail
  // directly behind vertical exhaust and under forward cantilevered bed canopy.
  static const double spareTireCarrierMasterScale = 0.215;
  static const double spareTireCarrierAnchorNormX = 0.30;
  static const double spareTireCarrierAnchorNormY = 0.96;
  static const double spareTireCarrierAnchorMasterX = chassisMasterX + 1394.0; // 1660.0
  static const double spareTireCarrierAnchorMasterY = chassisMasterY + 87.56; // 882.0

  // Phase 12.4: Utility storage toolbox mounted flush beneath chassis side rail
  // between silver fuel tank and front wheel mudguard flap (preserves native 1608:720 aspect).
  static const double utilityToolboxMasterScale = 0.172;
  static const double utilityToolboxAnchorNormX = 0.50;
  static const double utilityToolboxAnchorNormY = 0.04;
  static const double utilityToolboxAnchorMasterX = chassisMasterX + 1436.0; // 1702.0
  static const double utilityToolboxAnchorMasterY = chassisMasterY + 163.56; // 958.0

  static const double hoistMasterScale = 0.24;
  static const double hoistLowerPinMasterX = chassisMasterX + 1451.0; // 1717.0
  static const double hoistLowerPinMasterY = chassisMasterY + 38.0; // 832.44
  static const double hoistUpperBedPinMasterX = chassisMasterX + 1242.0; // 1508.0
  static const double hoistUpperBedPinMasterY = chassisMasterY + 64.0; // 858.44

  /// Converts a point in `2720x1530` master space to vehicle-local coordinates
  /// where `(0, 0)` sits at the road ground centerline (`bottomCenter`).
  static Vector2 masterPoint(double mx, double my) => Vector2(
        (mx - masterOriginX) * worldScale,
        (my - masterGroundY) * worldScale,
      );

  /// Computes exact world-scaled component dimensions preserving native sprite aspect ratio.
  static Vector2 scaledSize(Sprite sprite, double masterScale) => Vector2(
        sprite.srcSize.x * masterScale * worldScale,
        sprite.srcSize.y * masterScale * worldScale,
      );
}

/// Vehicle-local assembly root mounted at `DumpTruckComponent` `(size.x / 2, size.y)`.
class DumpTruckAssemblyRoot extends PositionComponent {
  DumpTruckAssemblyRoot({required Vector2 position})
      : super(position: position, anchor: Anchor.topLeft);
}

/// 1. Main longitudinal steel chassis rail & suspension sub-component.
class DumpTruckChassisComponent extends SpriteComponent {
  DumpTruckChassisComponent({required Sprite sprite, super.priority = 1})
      : super(
          sprite: sprite,
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.chassisMasterX,
            DumpTruckGeometrySpec.chassisMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            sprite,
            DumpTruckGeometrySpec.chassisMasterScale,
          ),
          anchor: Anchor.topLeft,
        );
}

/// 2. Rear dual-tandem wheel arch mudguard aligned over both rear tyres.
class DumpTruckRearMudguardComponent extends SpriteComponent {
  DumpTruckRearMudguardComponent({required Sprite sprite, super.priority = 2})
      : super(
          sprite: sprite,
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.rearMudguardMasterX,
            DumpTruckGeometrySpec.rearMudguardMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            sprite,
            DumpTruckGeometrySpec.rearMudguardMasterScale,
          ),
          anchor: Anchor.topLeft,
        );
}

/// Exterior front wheel-arch mudguard (`details/dump_truck_front_mudguard.png`, `531x467`),
/// mounted behind the cabin (`priority = 3 < cabin 6`) without cropping or stretching
/// so its rear-left dark-grey arch, bolted brace, and mudflap extend cleanly from
/// the cabin's integrated wheel arch around the front tyre.
class DumpTruckFrontMudguardComponent extends SpriteComponent {
  DumpTruckFrontMudguardComponent({
    required Sprite sprite,
    this.isEnabled = true,
    super.priority = 3,
  }) : super(
          sprite: sprite,
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.frontMudguardMasterX,
            DumpTruckGeometrySpec.frontMudguardMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            sprite,
            DumpTruckGeometrySpec.frontMudguardMasterScale,
          ),
          anchor: Anchor.topLeft,
        );

  bool isEnabled;

  @override
  void render(Canvas canvas) {
    if (!isEnabled) return;
    super.render(canvas);
  }
}

/// 3. Articulated hydraulic hoist between chassis trunnion and dump-bed belly pin.
///
/// Uses source-rect crops of `attachments/dump_truck_hoist_cylinder.png` (`417x1796`)
/// for the bolted lower barrel and upper chrome rod without non-uniformly
/// stretching the complete cylinder image.
class DumpTruckHoistComponent extends PositionComponent {
  DumpTruckHoistComponent({
    required this.cylinderImage,
    super.priority = 3,
  })  : upperTargetLocal = DumpTruckGeometrySpec.masterPoint(
          DumpTruckGeometrySpec.hoistUpperBedPinMasterX,
          DumpTruckGeometrySpec.hoistUpperBedPinMasterY,
        ),
        super(
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.hoistLowerPinMasterX,
            DumpTruckGeometrySpec.hoistLowerPinMasterY,
          ),
          anchor: Anchor.topLeft,
        );

  final ui.Image cylinderImage;
  Vector2 upperTargetLocal;

  static const double _barrelSrcTop = 505.0;
  static const double _rodSrcHeight = 620.0;
  static final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;
  static final Paint _shaftOutlinePaint = Paint()
    ..color = const Color(0xFF1E2226)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 0.9;

  void updateAttachmentTarget(double bedAngleRad) {
    final hinge = DumpTruckGeometrySpec.masterPoint(
      DumpTruckGeometrySpec.bedHingeMasterX,
      DumpTruckGeometrySpec.bedHingeMasterY,
    );
    final basePin = DumpTruckGeometrySpec.masterPoint(
      DumpTruckGeometrySpec.hoistUpperBedPinMasterX,
      DumpTruckGeometrySpec.hoistUpperBedPinMasterY,
    );
    final rel = basePin - hinge;
    final cosA = math.cos(-bedAngleRad);
    final sinA = math.sin(-bedAngleRad);
    upperTargetLocal = Vector2(
      hinge.x + rel.x * cosA - rel.y * sinA,
      hinge.y + rel.x * sinA + rel.y * cosA,
    );
  }

  @override
  void render(Canvas canvas) {
    final dx = upperTargetLocal.x - position.x;
    final dy = upperTargetLocal.y - position.y;
    final len = math.max(12.0, math.sqrt(dx * dx + dy * dy));
    final ang = math.atan2(dy, dx) + math.pi / 2.0;

    final imgW = cylinderImage.width.toDouble();
    final imgH = cylinderImage.height.toDouble();
    const s = DumpTruckGeometrySpec.hoistMasterScale * DumpTruckGeometrySpec.worldScale;
    final drawW = imgW * s;
    final barrelSrcH = imgH - _barrelSrcTop;
    final barrelDrawH = barrelSrcH * s;
    final rodDrawH = _rodSrcHeight * s;

    canvas.save();
    canvas.rotate(ang);

    // Bridge inner telescopic stage behind bolted gland collar when extended past single stage
    final rodBottomY = -len + 0.85 * rodDrawH;
    final barrelCollarY = -barrelDrawH * 0.78;
    if (rodBottomY < barrelCollarY) {
      final shaftW = drawW * 0.36;
      final sy = -len + rodDrawH * 0.22;
      final sh = -sy - barrelDrawH * 0.65;
      if (sh > 0.5) {
        final rect = Rect.fromLTWH(-shaftW * 0.5, sy, shaftW, sh);
        final shaftPaint = Paint()
          ..shader = ui.Gradient.linear(
            Offset(-shaftW * 0.5, 0),
            Offset(shaftW * 0.5, 0),
            const [Color(0xFF8C949C), Color(0xFFE4EAF0), Color(0xFF7D858E)],
            const [0.0, 0.45, 1.0],
          );
        canvas.drawRect(rect, shaftPaint);
        canvas.drawRect(rect, _shaftOutlinePaint);
      }
    }

    // Upper chrome rod & clevis anchored at upper bed belly attachment (-len)
    final rodTopY = -len - 0.085 * rodDrawH;
    canvas.drawImageRect(
      cylinderImage,
      Rect.fromLTWH(0, 0, imgW, _rodSrcHeight),
      Rect.fromLTWH(-drawW * 0.5, rodTopY, drawW, rodDrawH),
      _spritePaint,
    );

    // Lower cylinder barrel & gland anchored at lower chassis clevis (0, 0)
    final barrelTopY = -0.916 * barrelDrawH;
    canvas.drawImageRect(
      cylinderImage,
      Rect.fromLTWH(0, _barrelSrcTop, imgW, barrelSrcH),
      Rect.fromLTWH(-drawW * 0.5, barrelTopY, drawW, barrelDrawH),
      _spritePaint,
    );

    canvas.restore();
  }
}

/// 4. Exterior chassis details (fuel tank & vertical exhaust stack).
class DumpTruckDetailsComponent extends PositionComponent {
  DumpTruckDetailsComponent({
    this.fuelTankSprite,
    this.exhaustStackSprite,
    super.priority = 4,
  }) : super(position: Vector2.zero(), anchor: Anchor.topLeft) {
    if (fuelTankSprite != null) {
      add(
        SpriteComponent(
          sprite: fuelTankSprite,
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.fuelTankMasterX,
            DumpTruckGeometrySpec.fuelTankMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            fuelTankSprite!,
            DumpTruckGeometrySpec.fuelTankMasterScale,
          ),
          anchor: Anchor.topLeft,
        ),
      );
    }
    if (exhaustStackSprite != null) {
      add(
        SpriteComponent(
          sprite: exhaustStackSprite,
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.exhaustMasterX,
            DumpTruckGeometrySpec.exhaustMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            exhaustStackSprite!,
            DumpTruckGeometrySpec.exhaustMasterScale,
          ),
          anchor: Anchor.topLeft,
        ),
      );
    }
  }

  final Sprite? fuelTankSprite;
  final Sprite? exhaustStackSprite;
}

/// 4b. Transverse spare tyre and carrier rack bolted atop the upper chassis rail
/// directly behind the vertical exhaust stack (`anchor: [0.30, 0.96]`).
class DumpTruckSpareTireCarrierComponent extends SpriteComponent {
  DumpTruckSpareTireCarrierComponent({required Sprite sprite, super.priority = 4})
      : super(
          sprite: sprite,
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.spareTireCarrierAnchorMasterX,
            DumpTruckGeometrySpec.spareTireCarrierAnchorMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            sprite,
            DumpTruckGeometrySpec.spareTireCarrierMasterScale,
          ),
          anchor: const Anchor(
            DumpTruckGeometrySpec.spareTireCarrierAnchorNormX,
            DumpTruckGeometrySpec.spareTireCarrierAnchorNormY,
          ),
        );
}

/// 4c. Under-chassis utility storage toolbox mounted flush beneath the main
/// frame rail between the silver fuel tank and front mudguard (`anchor: [0.50, 0.04]`,
/// uniform scale preserving native `1608x720` aspect ratio).
class DumpTruckUtilityToolboxComponent extends SpriteComponent {
  DumpTruckUtilityToolboxComponent({required Sprite sprite, super.priority = 5})
      : super(
          sprite: sprite,
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.utilityToolboxAnchorMasterX,
            DumpTruckGeometrySpec.utilityToolboxAnchorMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            sprite,
            DumpTruckGeometrySpec.utilityToolboxMasterScale,
          ),
          anchor: const Anchor(
            DumpTruckGeometrySpec.utilityToolboxAnchorNormX,
            DumpTruckGeometrySpec.utilityToolboxAnchorNormY,
          ),
        );
}

/// 5. Driver cabin seated on front chassis mounts (with integrated dark wheel arch).
class DumpTruckCabinComponent extends SpriteComponent {
  DumpTruckCabinComponent({required Sprite sprite, super.priority = 5})
      : super(
          sprite: sprite,
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.cabinMasterX,
            DumpTruckGeometrySpec.cabinMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            sprite,
            DumpTruckGeometrySpec.cabinMasterScale,
          ),
          anchor: Anchor.topLeft,
        );
}

/// 6. Hinged rear tailgate mounted as a child inside [DumpTruckDumpBedComponent].
class DumpTruckTailgateComponent extends SpriteComponent {
  DumpTruckTailgateComponent({required Sprite sprite, super.priority = 7})
      : super(
          sprite: sprite,
          position: Vector2(
            (DumpTruckGeometrySpec.tailgateHingeMasterX -
                    DumpTruckGeometrySpec.bedMasterX) *
                DumpTruckGeometrySpec.worldScale,
            (DumpTruckGeometrySpec.tailgateHingeMasterY -
                    DumpTruckGeometrySpec.bedMasterY) *
                DumpTruckGeometrySpec.worldScale,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            sprite,
            DumpTruckGeometrySpec.tailgateMasterScale,
          ),
          anchor: const Anchor(
            DumpTruckGeometrySpec.tailgateHingeNormX,
            DumpTruckGeometrySpec.tailgateHingeNormY,
          ),
        );

  /// Updates tailgate swing open smoothly relative to bed elevation so gravity
  /// swings the bottom latch outward as the bed raises.
  void updateSwing(double bedAngleRad) {
    angle = bedAngleRad * 1.12;
  }
}

/// 7. Tipping steel dump body rotated around real rear hinge pivot (`[0.16, 0.88]`).
class DumpTruckDumpBedComponent extends PositionComponent {
  DumpTruckDumpBedComponent({
    required this.bedSprite,
    Sprite? tailgateSprite,
    super.priority = 6,
  }) : super(
          position: DumpTruckGeometrySpec.masterPoint(
            DumpTruckGeometrySpec.bedHingeMasterX,
            DumpTruckGeometrySpec.bedHingeMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            bedSprite,
            DumpTruckGeometrySpec.bedMasterScale,
          ),
          anchor: const Anchor(
            DumpTruckGeometrySpec.bedHingeNormX,
            DumpTruckGeometrySpec.bedHingeNormY,
          ),
        ) {
    if (tailgateSprite != null) {
      tailgate = DumpTruckTailgateComponent(sprite: tailgateSprite);
      add(tailgate!);
    }
  }

  final Sprite bedSprite;
  DumpTruckTailgateComponent? tailgate;
  double cargoFillRatio = 0.0;
  String cargoMaterialType = 'soil';
  double _bedAngleRad = 0.0;

  void setDumpPose({
    required double bedAngleRad,
    required double fillRatio,
    required String materialType,
  }) {
    _bedAngleRad = bedAngleRad;
    angle = -bedAngleRad;
    cargoFillRatio = fillRatio.clamp(0.0, 1.0);
    cargoMaterialType = materialType;
    tailgate?.updateSwing(bedAngleRad);
  }

  @override
  void render(Canvas canvas) {
    // Render carried soil/gravel mound inside upper bed cavity behind steel body side panel,
    // growing with cargoFillRatio and sliding progressively toward the rear tailgate on tip.
    if (cargoFillRatio > 0.0) {
      final fillH = size.y * 0.27 * cargoFillRatio;
      final slideRatio = (_bedAngleRad / 0.75).clamp(0.0, 1.0);
      final rearShift = size.x * 0.16 * slideRatio;
      final isSoil = cargoMaterialType == 'soil';
      final soilColor = isSoil
          ? const Color(0xFF795548)
          : const Color(0xFF78909C);
      final deepColor = isSoil
          ? const Color(0xFF4E342E)
          : const Color(0xFF546E7A);
      final rimColor = isSoil
          ? const Color(0xFF3E2723)
          : const Color(0xFF37474F);

      final baseY = size.y * 0.22;
      final frontX = (size.x * 0.82 - rearShift).clamp(size.x * 0.30, size.x * 0.82);
      final rearX = (size.x * 0.16 - rearShift * 0.45).clamp(size.x * 0.06, size.x * 0.16);
      final peakX = rearX + (frontX - rearX) * (0.52 - 0.18 * slideRatio);
      final peakY = baseY - fillH * (1.12 - 0.15 * slideRatio);

      final moundPath = Path()
        ..moveTo(rearX, baseY)
        ..quadraticBezierTo(
          (rearX + peakX) * 0.5,
          peakY + fillH * 0.12,
          peakX,
          peakY,
        )
        ..quadraticBezierTo(
          (peakX + frontX) * 0.5,
          peakY + fillH * 0.20,
          frontX,
          baseY,
        )
        ..close();

      canvas.drawPath(moundPath, Paint()..color = soilColor);

      // Darker shaded lower aggregate band inside the mound
      final lowerBand = Path()
        ..moveTo(rearX, baseY)
        ..lineTo(frontX, baseY)
        ..lineTo(frontX - (frontX - rearX) * 0.08, baseY - fillH * 0.38)
        ..lineTo(rearX + (frontX - rearX) * 0.08, baseY - fillH * 0.38)
        ..close();
      canvas.drawPath(lowerBand, Paint()..color = deepColor);

      // Subtle crest outline & aggregate clod specks
      canvas.drawPath(
        moundPath,
        Paint()
          ..color = rimColor
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.0,
      );
      if (fillH > 4.0) {
        final clodPaint = Paint()..color = rimColor;
        canvas.drawCircle(Offset(peakX - 6.0, baseY - fillH * 0.45), 1.6, clodPaint);
        canvas.drawCircle(Offset(peakX + 8.0, baseY - fillH * 0.35), 1.4, clodPaint);
      }
    }

    bedSprite.render(canvas, size: size);
  }
}

/// Shared rotating circular wheel component centered strictly on its axle pin.
class DumpTruckWheelComponent extends SpriteComponent {
  DumpTruckWheelComponent({
    required Sprite sprite,
    required double axleMasterX,
    super.priority = 8,
  }) : super(
          sprite: sprite,
          position: DumpTruckGeometrySpec.masterPoint(
            axleMasterX,
            DumpTruckGeometrySpec.wheelCenterMasterY,
          ),
          size: DumpTruckGeometrySpec.scaledSize(
            sprite,
            DumpTruckGeometrySpec.wheelMasterScale,
          ),
          anchor: Anchor.center,
        );

  double rotationAngleRad = 0.0;

  void setWheelRotation(double angleRad) {
    rotationAngleRad = angleRad;
    angle = angleRad;
  }
}

/// Front axle wheel component.
class DumpTruckFrontWheelComponent extends DumpTruckWheelComponent {
  DumpTruckFrontWheelComponent({required super.sprite, super.priority = 8})
      : super(axleMasterX: DumpTruckGeometrySpec.frontAxleMasterX);
}

/// Forward tandem rear axle wheel component (independent rotation state).
class DumpTruckRearWheelFrontPositionComponent extends DumpTruckWheelComponent {
  DumpTruckRearWheelFrontPositionComponent({required super.sprite, super.priority = 8})
      : super(axleMasterX: DumpTruckGeometrySpec.rearForwardAxleMasterX);
}

/// Aft tandem rear axle wheel component (independent rotation state).
class DumpTruckRearWheelBackPositionComponent extends DumpTruckWheelComponent {
  DumpTruckRearWheelBackPositionComponent({required super.sprite, super.priority = 8})
      : super(axleMasterX: DumpTruckGeometrySpec.rearAftAxleMasterX);
}

/// Development-only calibration overlay inspecting axle centers, ground line,
/// bed/tailgate/hoist pivots, and vehicle-local coordinates.
class DumpTruckCalibrationOverlayComponent extends PositionComponent {
  DumpTruckCalibrationOverlayComponent({super.priority = 10});

  bool enabled = false;
  Vector2 hoistUpperLocal = Vector2.zero();

  static final Paint _groundPaint = Paint()
    ..color = Colors.greenAccent
    ..strokeWidth = 1.5;
  static final Paint _pivotPaint = Paint()
    ..color = Colors.cyanAccent
    ..style = PaintingStyle.fill;
  static final Paint _hoistPaint = Paint()
    ..color = Colors.orangeAccent
    ..strokeWidth = 1.4;

  @override
  void render(Canvas canvas) {
    if (!enabled) return;

    // Ground contact line (y = 0.0)
    canvas.drawLine(const Offset(-205, 0), const Offset(205, 0), _groundPaint);

    // Wheel axle centers
    for (final ax in [
      DumpTruckGeometrySpec.rearAftAxleMasterX,
      DumpTruckGeometrySpec.rearForwardAxleMasterX,
      DumpTruckGeometrySpec.frontAxleMasterX,
    ]) {
      final p = DumpTruckGeometrySpec.masterPoint(
        ax,
        DumpTruckGeometrySpec.wheelCenterMasterY,
      );
      canvas.drawCircle(Offset(p.x, p.y), 3.0, _pivotPaint);
      canvas.drawLine(Offset(p.x, p.y), Offset(p.x, 0), _groundPaint);
    }

    // Bed hinge
    final hinge = DumpTruckGeometrySpec.masterPoint(
      DumpTruckGeometrySpec.bedHingeMasterX,
      DumpTruckGeometrySpec.bedHingeMasterY,
    );
    canvas.drawCircle(Offset(hinge.x, hinge.y), 3.5, Paint()..color = Colors.yellowAccent);

    // Hoist line
    final hLow = DumpTruckGeometrySpec.masterPoint(
      DumpTruckGeometrySpec.hoistLowerPinMasterX,
      DumpTruckGeometrySpec.hoistLowerPinMasterY,
    );
    canvas.drawCircle(Offset(hLow.x, hLow.y), 3.0, _hoistPaint);
    canvas.drawCircle(Offset(hoistUpperLocal.x, hoistUpperLocal.y), 3.0, _hoistPaint);
    canvas.drawLine(
      Offset(hLow.x, hLow.y),
      Offset(hoistUpperLocal.x, hoistUpperLocal.y),
      _hoistPaint,
    );
  }
}
