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
/// Keeps the approved `cmx_mixing_drum.png` silhouette aligned on its front and
/// rear support rollers while rendering clipped longitudinal helical mixing
/// bands across the drum's cylindrical surface driven by [drumPhaseRad].
/// Forward rotation scrolls bands upward/forward; reverse unloading scrolls
/// bands downward/backward.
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
  }

  late final Path _drumClipPath;
  double _drumPhaseRad = 0.0;
  bool _isUnloading = false;

  double get drumPhaseRad => _drumPhaseRad;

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

  static final Paint _bandDarkPaint = Paint()
    ..color = const Color(0x5A263238)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 3.2
    ..strokeCap = StrokeCap.round;

  static final Paint _bandHighlightPaint = Paint()
    ..color = const Color(0x66ECEFF1)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round;

  static final Paint _unloadAccentPaint = Paint()
    ..color = const Color(0x55E65100)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.0
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final w = size.x;
    final h = size.y;
    const bandCount = 4;
    final normPhase = (_drumPhaseRad / (2.0 * math.pi)) % 1.0;

    canvas.save();
    canvas.clipPath(_drumClipPath);

    for (int i = 0; i < bandCount; i++) {
      final v = (normPhase + i / bandCount) % 1.0;
      // Cylindrical foreshortening across visible side (0=top, 0.5=mid, 1=bottom)
      final theta = v * math.pi;
      final cyNorm = 0.5 - 0.42 * math.cos(theta);
      final visAlpha = (0.35 + 0.65 * math.sin(theta)).clamp(0.0, 1.0);

      // Helical diagonal slant along drum longitudinal axis
      final yLeft = h * (cyNorm + 0.10);
      final yMid = h * (cyNorm - 0.01);
      final yRight = h * (cyNorm - 0.12);

      final path = Path()
        ..moveTo(w * 0.04, yLeft)
        ..quadraticBezierTo(w * 0.48, yMid, w * 0.94, yRight);

      _bandDarkPaint.color =
          const Color(0xFF263238).withValues(alpha: 0.38 * visAlpha);
      _bandHighlightPaint.color =
          const Color(0xFFECEFF1).withValues(alpha: 0.44 * visAlpha);

      canvas.drawPath(path, _bandDarkPaint);
      canvas.drawPath(
        path.shift(const Offset(0, -1.5)),
        _isUnloading
            ? (_unloadAccentPaint
              ..color =
                  const Color(0xFFE65100).withValues(alpha: 0.34 * visAlpha))
            : _bandHighlightPaint,
      );
    }

    canvas.restore();
  }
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
