import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'cement_mixer_geometry.dart';

/// Independently rotating circular wheel component for Cement Mixer Truck V1.2.
class CementMixerWheelComponent extends SpriteComponent {
  CementMixerWheelComponent({
    required Sprite sprite,
    required CementMixerPartPlacement placement,
  }) : super(
          sprite: sprite,
          position: CementMixerGeometrySpec.masterPoint(
            placement.worldX + placement.pivotLocalX,
            placement.worldY + placement.pivotLocalY,
          ),
          size: CementMixerGeometrySpec.scaledSize(sprite),
          anchor: Anchor(
            placement.pivotLocalX / sprite.srcSize.x,
            placement.pivotLocalY / sprite.srcSize.y,
          ),
          priority: placement.renderOrder,
        );
}

/// Independently animated Cement Mixer Drum component.
///
/// Renders `cmx_mixing_drum.png` as a solid painted-steel cylinder with:
/// 1. Subtle cylindrical curvature shading and soft moving specular sheen,
/// 2. Mechanical bolt/cleat lugs traveling along the raised roller track collar,
/// 3. Rear elliptical drum opening cavity with rotating curved internal helical
///    mixing blades clipped strictly to the interior opening.
class CementMixerDrumComponent extends SpriteComponent {
  CementMixerDrumComponent({
    required Sprite sprite,
    required CementMixerPartPlacement placement,
  }) : super(
          sprite: sprite,
          position: CementMixerGeometrySpec.masterPoint(
            placement.worldX,
            placement.worldY,
          ),
          size: CementMixerGeometrySpec.scaledSize(sprite),
          anchor: Anchor.topLeft,
          priority: placement.renderOrder,
        ) {
    _drumClipPath = _buildDrumClipPath(size);
    _rearMouthClipPath = _buildRearMouthClipPath(size);
  }

  late final Path _drumClipPath;
  late final Path _rearMouthClipPath;
  double _drumPhaseRad = 0.0;
  bool _isUnloading = false;

  double get drumPhaseRad => _drumPhaseRad;
  bool get isUnloading => _isUnloading;

  void updateDrumAnimation({
    required double phaseRad,
    required bool isUnloading,
  }) {
    _drumPhaseRad = phaseRad;
    _isUnloading = isUnloading;
  }

  static Path _buildDrumClipPath(Vector2 sz) {
    final w = sz.x;
    final h = sz.y;
    return Path()
      ..moveTo(w * 0.03, h * 0.22)
      ..lineTo(w * 0.24, h * 0.06)
      ..lineTo(w * 0.50, h * 0.02)
      ..lineTo(w * 0.78, h * 0.14)
      ..lineTo(w * 0.96, h * 0.34)
      ..lineTo(w * 0.94, h * 0.88)
      ..lineTo(w * 0.52, h * 0.96)
      ..lineTo(w * 0.16, h * 0.82)
      ..lineTo(w * 0.03, h * 0.52)
      ..close();
  }

  static Path _buildRearMouthClipPath(Vector2 sz) {
    final w = sz.x;
    final h = sz.y;
    return Path()
      ..addOval(
        Rect.fromCenter(
          center: Offset(w * 0.048, h * 0.34),
          width: w * 0.072,
          height: h * 0.34,
        ),
      );
  }

  static final Paint _cavityPaint = Paint()..color = const Color(0xFF1A2128);
  static final Paint _bladeFillPaint = Paint()
    ..color = const Color(0xFF78909C)
    ..style = PaintingStyle.fill;
  static final Paint _bladeEdgePaint = Paint()
    ..color = const Color(0xFFCFD8DC)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.3
    ..strokeCap = StrokeCap.round;
  static final Paint _rimPaint = Paint()
    ..color = const Color(0xFF37474F)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  static final Paint _lugDarkPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _lugLightPaint = Paint()..style = PaintingStyle.fill;

  @override
  void render(Canvas canvas) {
    // 1. Base approved solid-steel drum sprite
    super.render(canvas);

    final w = size.x;
    final h = size.y;
    final normPhase = (_drumPhaseRad / (2.0 * math.pi)) % 1.0;

    // 2. Subtle cylindrical shading + broad soft rotating specular sheen
    canvas.save();
    canvas.clipPath(_drumClipPath);
    final sheenOffset = math.sin(_drumPhaseRad) * 0.08;
    final sheenCenter = (0.34 + sheenOffset).clamp(0.18, 0.52);
    final sheenPaint = Paint()
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        stops: [
          0.0,
          sheenCenter - 0.14,
          sheenCenter,
          sheenCenter + 0.18,
          0.82,
          1.0,
        ],
        colors: [
          const Color(0x18263238),
          const Color(0x00FFFFFF),
          const Color(0x22FFFFFF),
          const Color(0x00FFFFFF),
          const Color(0x1E102027),
          const Color(0x32102027),
        ],
      ).createShader(Rect.fromLTWH(0, 0, w, h));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), sheenPaint);

    // 3. Mechanical steel lugs / cleats traveling along the raised roller collar
    const lugCount = 8;
    for (int i = 0; i < lugCount; i++) {
      final v = (normPhase + i / lugCount) % 1.0;
      if (v > 0.52) continue; // Only visible front-facing half of collar
      final t = v / 0.52; // 0 = top rim, 1 = bottom rim
      final theta = t * math.pi;
      final sinT = math.sin(theta);
      final lx = w * (0.205 - 0.068 * t);
      final ly = h * (0.045 + 0.64 * t);
      final lugH = (2.6 * sinT).clamp(0.8, 2.8);

      _lugDarkPaint.color =
          const Color(0xFF263238).withValues(alpha: 0.72 * sinT);
      _lugLightPaint.color =
          const Color(0xFFCFD8DC).withValues(alpha: 0.65 * sinT);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(lx, ly), width: 3.4, height: lugH),
          const Radius.circular(0.8),
        ),
        _lugDarkPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(lx + 0.6, ly - lugH * 0.25),
          width: 2.2,
          height: lugH * 0.35,
        ),
        _lugLightPaint,
      );
    }

    // Subtle secondary weld-seam bolt markers on the mid-drum ring (w*0.48..0.38)
    const midLugCount = 6;
    for (int i = 0; i < midLugCount; i++) {
      final v = (normPhase + i / midLugCount) % 1.0;
      if (v > 0.52) continue;
      final t = v / 0.52;
      final sinT = math.sin(thetaFor(t));
      final mx = w * (0.485 - 0.115 * t);
      final my = h * (0.03 + 0.90 * t);
      _lugDarkPaint.color =
          const Color(0xFF263238).withValues(alpha: 0.48 * sinT);
      canvas.drawCircle(Offset(mx, my), 1.4 * sinT, _lugDarkPaint);
    }
    canvas.restore();

    // 4. Rear drum elliptical opening with internal helical mixing blades
    canvas.save();
    canvas.clipPath(_rearMouthClipPath);
    canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.12, h * 0.65), _cavityPaint);

    final mouthCx = w * 0.048;
    final mouthCy = h * 0.34;
    final rx = w * 0.032;
    final ry = h * 0.155;

    for (int b = 0; b < 2; b++) {
      final a0 = _drumPhaseRad + b * math.pi;
      final a1 = a0 + 1.35;
      final p0 = Offset(mouthCx + math.cos(a0) * rx * 0.9, mouthCy + math.sin(a0) * ry * 0.9);
      final p1 = Offset(mouthCx + math.cos(a1) * rx * 0.35, mouthCy + math.sin(a1) * ry * 0.35);
      final ctrl = Offset(mouthCx + math.cos(a0 + 0.65) * rx * 0.95, mouthCy + math.sin(a0 + 0.65) * ry * 0.95);

      final bladePath = Path()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy)
        ..lineTo(mouthCx, mouthCy)
        ..close();

      canvas.drawPath(bladePath, _bladeFillPaint);
      canvas.drawPath(
        Path()
          ..moveTo(p0.dx, p0.dy)
          ..quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy),
        _bladeEdgePaint,
      );
    }
    canvas.restore();

    // Crisp front rim occlusion around rear opening
    canvas.drawPath(_rearMouthClipPath, _rimPaint);
  }

  static double thetaFor(double t) => t * math.pi;
}

/// Articulated rear discharge chute + hydraulic piston + optional concrete stream.
class CementMixerChuteAssembly extends PositionComponent {
  CementMixerChuteAssembly({
    required Map<String, Sprite> sprites,
    super.priority = 26,
  }) : super(anchor: Anchor.topLeft) {
    CementMixerPartPlacement find(String id) =>
        CementMixerGeometrySpec.allPlacements
            .firstWhere((p) => p.componentId == id);

    final pivotCfg = find('cmx_chute_pivot_assembly');
    final pivotSp = sprites[pivotCfg.componentId];
    if (pivotSp != null) {
      chutePivotPart = SpriteComponent(
        sprite: pivotSp,
        position: CementMixerGeometrySpec.masterPoint(
          pivotCfg.worldX,
          pivotCfg.worldY,
        ),
        size: CementMixerGeometrySpec.scaledSize(pivotSp),
        anchor: Anchor.topLeft,
        priority: pivotCfg.renderOrder,
      );
      add(chutePivotPart!);
    }

    final barrelCfg = find('cmx_chute_hydraulic_barrel');
    final barrelSp = sprites[barrelCfg.componentId];
    if (barrelSp != null) {
      hydBarrelPart = SpriteComponent(
        sprite: barrelSp,
        position: CementMixerGeometrySpec.masterPoint(
          barrelCfg.worldX,
          barrelCfg.worldY,
        ),
        size: CementMixerGeometrySpec.scaledSize(barrelSp),
        anchor: Anchor.topLeft,
        priority: barrelCfg.renderOrder,
      );
      add(hydBarrelPart!);
    }

    final pistonCfg = find('cmx_chute_hydraulic_piston');
    final pistonSp = sprites[pistonCfg.componentId];
    if (pistonSp != null) {
      hydPistonPart = SpriteComponent(
        sprite: pistonSp,
        position: CementMixerGeometrySpec.masterPoint(
          pistonCfg.worldX,
          pistonCfg.worldY,
        ),
        size: CementMixerGeometrySpec.scaledSize(pistonSp),
        anchor: Anchor.topLeft,
        priority: pistonCfg.renderOrder,
      );
      add(hydPistonPart!);
    }

    final armCfg = find('cmx_chute_support_arm');
    final armSp = sprites[armCfg.componentId];
    if (armSp != null) {
      supportArmPart = SpriteComponent(
        sprite: armSp,
        position: CementMixerGeometrySpec.masterPoint(
          armCfg.worldX,
          armCfg.worldY,
        ),
        size: CementMixerGeometrySpec.scaledSize(armSp),
        anchor: Anchor.topLeft,
        priority: armCfg.renderOrder,
      );
      add(supportArmPart!);
    }

    final mainCfg = find('cmx_discharge_chute_main');
    final mainSp = sprites[mainCfg.componentId];
    if (mainSp != null) {
      chuteMainPart = SpriteComponent(
        sprite: mainSp,
        position: CementMixerGeometrySpec.masterPoint(
          CementMixerGeometrySpec.chutePivotMasterX,
          CementMixerGeometrySpec.chutePivotMasterY,
        ),
        size: CementMixerGeometrySpec.scaledSize(mainSp),
        anchor: Anchor(
          mainCfg.pivotLocalX / mainSp.srcSize.x,
          mainCfg.pivotLocalY / mainSp.srcSize.y,
        ),
        priority: mainCfg.renderOrder,
      );
      add(chuteMainPart!);
    }

    final extCfg = find('cmx_discharge_chute_extension');
    final extSp = sprites[extCfg.componentId];
    if (extSp != null) {
      chuteExtPart = SpriteComponent(
        sprite: extSp,
        position: CementMixerGeometrySpec.masterPoint(
          CementMixerGeometrySpec.chuteExtHingeMasterX,
          CementMixerGeometrySpec.chuteExtHingeMasterY,
        ),
        size: CementMixerGeometrySpec.scaledSize(extSp),
        anchor: Anchor(
          extCfg.pivotLocalX / extSp.srcSize.x,
          extCfg.pivotLocalY / extSp.srcSize.y,
        ),
        priority: extCfg.renderOrder,
      );
      add(chuteExtPart!);
    }

    _baseHydPos = CementMixerGeometrySpec.masterPoint(
      pistonCfg.worldX,
      pistonCfg.worldY,
    );
    _baseExtPos = CementMixerGeometrySpec.masterPoint(
      CementMixerGeometrySpec.chuteExtHingeMasterX,
      CementMixerGeometrySpec.chuteExtHingeMasterY,
    );
  }

  SpriteComponent? chutePivotPart;
  SpriteComponent? hydBarrelPart;
  SpriteComponent? hydPistonPart;
  SpriteComponent? supportArmPart;
  SpriteComponent? chuteMainPart;
  SpriteComponent? chuteExtPart;

  late final Vector2 _baseHydPos;
  late final Vector2 _baseExtPos;
  bool _isPouring = false;
  double _pourPulse = 0.0;

  static final Paint _concretePaint = Paint()
    ..color = const Color(0xCC90A4AE)
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round;

  void updateChute({
    required double chuteDeployRatio,
    required bool isPouring,
    required double phaseRad,
  }) {
    final t = chuteDeployRatio.clamp(0.0, 1.0);
    _isPouring = isPouring;
    _pourPulse = phaseRad;
    final pitchRad = -0.18 * t;
    chuteMainPart?.angle = pitchRad;
    if (chuteExtPart != null) {
      chuteExtPart!
        ..position = _baseExtPos + Vector2(-8.0 * t, 4.0 * t)
        ..angle = pitchRad * 1.15;
    }
    if (hydPistonPart != null) {
      hydPistonPart!.position = _baseHydPos + Vector2(-4.5 * t, -2.5 * t);
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (_isPouring && chuteExtPart != null) {
      final tip = chuteExtPart!.position + Vector2(-14.0, 14.0);
      final wobble = math.sin(_pourPulse * 3.0) * 1.2;
      canvas.drawLine(
        tip.toOffset(),
        Offset(tip.x - 3.0 + wobble, 0.0),
        _concretePaint,
      );
    }
  }
}

/// Complete 39-component modular Cement Mixer Truck V1.2 assembly root.
class CementMixerAssemblyRoot extends PositionComponent {
  CementMixerAssemblyRoot({
    required Map<String, Sprite> sprites,
    super.priority = 1,
  }) : super(anchor: Anchor.topLeft) {
    final wheelIds = {
      'cmx_wheel_axle_1',
      'cmx_wheel_axle_2',
      'cmx_wheel_axle_3',
      'cmx_wheel_axle_4',
    };
    final chuteIds = {
      'cmx_chute_pivot_assembly',
      'cmx_chute_hydraulic_piston',
      'cmx_chute_hydraulic_barrel',
      'cmx_chute_support_arm',
      'cmx_discharge_chute_main',
      'cmx_discharge_chute_extension',
    };

    for (final p in CementMixerGeometrySpec.allPlacements) {
      final sp = sprites[p.componentId];
      if (sp == null) continue;

      if (wheelIds.contains(p.componentId)) {
        final wheel = CementMixerWheelComponent(sprite: sp, placement: p);
        wheels.add(wheel);
        add(wheel);
      } else if (p.componentId == 'cmx_mixing_drum') {
        drumPart = CementMixerDrumComponent(sprite: sp, placement: p);
        add(drumPart!);
      } else if (!chuteIds.contains(p.componentId)) {
        final comp = SpriteComponent(
          sprite: sp,
          position: CementMixerGeometrySpec.masterPoint(p.worldX, p.worldY),
          size: CementMixerGeometrySpec.scaledSize(sp),
          anchor: Anchor.topLeft,
          priority: p.renderOrder,
        );
        rigidParts[p.componentId] = comp;
        add(comp);
      }
    }

    chuteAssembly = CementMixerChuteAssembly(sprites: sprites, priority: 26);
    add(chuteAssembly);
  }

  final List<CementMixerWheelComponent> wheels = [];
  final Map<String, SpriteComponent> rigidParts = {};
  CementMixerDrumComponent? drumPart;
  late final CementMixerChuteAssembly chuteAssembly;

  int get mountedComponentCount =>
      rigidParts.length +
      wheels.length +
      (drumPart != null ? 1 : 0) +
      (chuteAssembly.chutePivotPart != null ? 1 : 0) +
      (chuteAssembly.hydBarrelPart != null ? 1 : 0) +
      (chuteAssembly.hydPistonPart != null ? 1 : 0) +
      (chuteAssembly.supportArmPart != null ? 1 : 0) +
      (chuteAssembly.chuteMainPart != null ? 1 : 0) +
      (chuteAssembly.chuteExtPart != null ? 1 : 0);

  void updatePose({
    required double wheelAngleRad,
    required double drumPhaseRad,
    required bool isUnloading,
    required double chuteDeployRatio,
  }) {
    for (final w in wheels) {
      w.angle = wheelAngleRad;
    }
    drumPart?.updateDrumAnimation(
      phaseRad: drumPhaseRad,
      isUnloading: isUnloading,
    );
    chuteAssembly.updateChute(
      chuteDeployRatio: chuteDeployRatio,
      isPouring: isUnloading && chuteDeployRatio > 0.25,
      phaseRad: drumPhaseRad,
    );
  }
}
