import 'dart:math' as math;
import 'dart:typed_data';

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

/// Independently animated 2.5D Cement Mixer Drum component (Option B — Runtime
/// Cylindrical Surface Animation).
///
/// Renders the complete yellow-orange painted-steel mixing drum rotating around
/// its fixed longitudinal centerline:
/// 1. Yellow-orange cylindrical steel body with pre-built 2.5D curvature shading,
/// 2. 6 continuous cylindrical surface-mapped steel plates + subtle helical weld
///    seams that visibly roll around the bi-conical drum profile,
/// 3. Two dark charcoal steel roller-track rings (front & rear) with rotating
///    machined cleats synchronized to the exact same `drumPhaseRad`,
/// 4. Tilted rear elliptical mouth cavity with wet concrete pool and 2 curved
///    internal helical mixing blades occluded by a thick steel rim.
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
    _bodyPaint = Paint()..shader = _buildYellowOrangeBodyShader(size);
    _sheenPaint = Paint()..shader = _buildCylindricalSheenShader(size);
  }

  late final Path _drumClipPath;
  late final Path _rearMouthClipPath;
  late final Paint _bodyPaint;
  late final Paint _sheenPaint;

  double _drumPhaseRad = 0.0;
  bool _isUnloading = false;
  bool _hasConcrete = true;

  // Reusable paths to avoid per-frame GC allocations in render().
  final Path _panelPath = Path();
  final Path _seamHighlightPath = Path();
  final Path _seamShadowPath = Path();
  final Path _trackBandPath = Path();
  final Path _bladeBodyPath = Path();
  final Path _bladeEdgePath = Path();

  double get drumPhaseRad => _drumPhaseRad;
  bool get isUnloading => _isUnloading;
  bool get hasConcrete => _hasConcrete;

  /// Normalized drum surface radius `r(xNorm)` in `[0, 1]` along the
  /// bi-conical steel drum profile (rear mouth -> belly -> front nose).
  static double surfaceRadiusFactor(double xNorm) {
    if (xNorm < 0.48) {
      final t = ((xNorm - 0.05) / 0.43).clamp(0.0, 1.0);
      return 0.50 + 0.50 * t;
    }
    final t = ((xNorm - 0.48) / 0.48).clamp(0.0, 1.0);
    return 1.0 - 0.48 * t;
  }

  /// Vertical centerline `yNorm(xNorm)` of the tilted drum axis.
  static double axisCenterYNorm(double xNorm) => 0.355 + 0.245 * xNorm;

  void updateDrumAnimation({
    required double phaseRad,
    required bool isUnloading,
    bool hasConcrete = true,
  }) {
    _drumPhaseRad = phaseRad;
    _isUnloading = isUnloading;
    _hasConcrete = hasConcrete;
  }

  static Path _buildDrumClipPath(Vector2 sz) {
    final w = sz.x;
    final h = sz.y;
    return Path()
      ..moveTo(w * 0.025, h * 0.22)
      ..lineTo(w * 0.21, h * 0.055)
      ..lineTo(w * 0.49, h * 0.018)
      ..lineTo(w * 0.77, h * 0.135)
      ..lineTo(w * 0.99, h * 0.34)
      ..lineTo(w * 0.99, h * 0.93)
      ..lineTo(w * 0.89, h * 0.94)
      ..lineTo(w * 0.51, h * 0.965)
      ..lineTo(w * 0.16, h * 0.82)
      ..lineTo(w * 0.025, h * 0.52)
      ..close();
  }

  static Path _buildRearMouthClipPath(Vector2 sz) {
    final w = sz.x;
    final h = sz.y;
    final cx = w * 0.054;
    final cy = h * 0.355;
    final rect = Rect.fromCenter(
      center: Offset.zero,
      width: w * 0.082,
      height: h * 0.38,
    );
    const angle = 0.22;
    final c = math.cos(angle);
    final s = math.sin(angle);
    final m = Float64List.fromList([
      c, s, 0.0, 0.0,
      -s, c, 0.0, 0.0,
      0.0, 0.0, 1.0, 0.0,
      cx, cy, 0.0, 1.0,
    ]);
    return (Path()..addOval(rect)).transform(m);
  }

  static Shader _buildYellowOrangeBodyShader(Vector2 sz) {
    return const LinearGradient(
      begin: Alignment(-0.18, -1.0),
      end: Alignment(0.18, 1.0),
      stops: [0.0, 0.14, 0.30, 0.56, 0.80, 1.0],
      colors: [
        Color(0xFF9EA8B0),
        Color(0xFFDCE3E8),
        Color(0xFFC2CCD3),
        Color(0xFF98A2AA),
        Color(0xFF6B747C),
        Color(0xFF424950),
      ],
    ).createShader(Rect.fromLTWH(0, 0, sz.x, sz.y));
  }

  static Shader _buildCylindricalSheenShader(Vector2 sz) {
    return const LinearGradient(
      begin: Alignment(-0.18, -1.0),
      end: Alignment(0.18, 1.0),
      stops: [0.0, 0.16, 0.27, 0.42, 0.72, 1.0],
      colors: [
        Color(0x18000000),
        Color(0x00FFFFFF),
        Color(0x38F4F8FA),
        Color(0x00FFFFFF),
        Color(0x28000000),
        Color(0x4E000000),
      ],
    ).createShader(Rect.fromLTWH(0, 0, sz.x, sz.y));
  }

  static final Paint _panelPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _panelSeamPaint = Paint()
    ..color = const Color(0x4820262C)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.05;
  static final Paint _trackBandFillPaint = Paint()
    ..color = const Color(0xFF343D46)
    ..style = PaintingStyle.fill;
  static final Paint _trackBandEdgePaint = Paint()
    ..color = const Color(0xFF1C2329)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;
  static final Paint _drumOutlinePaint = Paint()
    ..color = const Color(0xFF1A2026)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  static final Paint _cavityPaint = Paint()..color = const Color(0xFF10151B);
  static final Paint _cavityInnerWallPaint = Paint()
    ..color = const Color(0xFF1F2831);
  static final Paint _concretePoolPaint = Paint()
    ..color = const Color(0xFF5D6B73);
  static final Paint _bladeBodyPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _bladeEdgePaint = Paint()
    ..color = const Color(0xFFE0E7EB)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.4
    ..strokeCap = StrokeCap.round;
  static final Paint _rimOuterPaint = Paint()
    ..color = const Color(0xFF222A32)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 2.6;
  static final Paint _rimInnerPaint = Paint()
    ..color = const Color(0xFF90A4AE)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.1;
  static final Paint _lugShadowPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _lugHighlightPaint = Paint()..style = PaintingStyle.fill;
  static final Paint _seamShadowPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6
    ..strokeCap = StrokeCap.round;
  static final Paint _seamHighlightPaint = Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.0
    ..strokeCap = StrokeCap.round;

  @override
  void render(Canvas canvas) {
    final w = size.x;
    final h = size.y;

    // 1. Yellow-orange painted-steel cylindrical drum body inside silhouette clip.
    canvas.save();
    canvas.clipPath(_drumClipPath);
    super.render(canvas);
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _bodyPaint);

    // 2. Rotating cylindrical steel plates (6 plates wrapping 0..2pi) so the
    //    entire yellow-orange drum surface visibly rolls around its centerline.
    _drawRotatingDrumSurfacePanels(canvas, w, h);

    // 3. Two subtle embossed helical weld-seam reliefs (180 deg apart).
    _drawHelicalWeldSeams(canvas, w, h);

    // 4. Cylindrical specular sheen & underside curvature shadow.
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h), _sheenPaint);

    // 5. Rear & front dark charcoal steel roller-track bands + rotating cleats.
    _drawTrackBand(canvas, w, h, xTop: 0.205, xBot: 0.135, yTop: 0.048, yBot: 0.695, bandW: w * 0.026);
    _drawRingCleats(
      canvas: canvas,
      w: w,
      h: h,
      xTop: 0.205,
      xBot: 0.135,
      yTop: 0.048,
      yBot: 0.695,
      count: 10,
      cleatW: 3.6,
      cleatH: 2.9,
      alphaScale: 0.88,
    );

    // Mid-drum weld seam flange bolts.
    _drawRingCleats(
      canvas: canvas,
      w: w,
      h: h,
      xTop: 0.488,
      xBot: 0.375,
      yTop: 0.025,
      yBot: 0.935,
      count: 8,
      cleatW: 2.5,
      cleatH: 2.3,
      alphaScale: 0.68,
    );

    _drawTrackBand(canvas, w, h, xTop: 0.768, xBot: 0.675, yTop: 0.145, yBot: 0.935, bandW: w * 0.022);
    _drawRingCleats(
      canvas: canvas,
      w: w,
      h: h,
      xTop: 0.768,
      xBot: 0.675,
      yTop: 0.145,
      yBot: 0.935,
      count: 8,
      cleatW: 2.8,
      cleatH: 2.4,
      alphaScale: 0.82,
    );
    canvas.restore();

    // Clean 2D ink outline around the drum silhouette.
    canvas.drawPath(_drumClipPath, _drumOutlinePaint);

    // 6. Tilted rear elliptical mouth cavity & synchronized internal blades.
    canvas.save();
    canvas.clipPath(_rearMouthClipPath);
    canvas.drawRect(Rect.fromLTWH(0, 0, w * 0.14, h * 0.68), _cavityPaint);
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(w * 0.062, h * 0.365),
        width: w * 0.065,
        height: h * 0.29,
      ),
      _cavityInnerWallPaint,
    );
    if (_hasConcrete) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(w * 0.056, h * 0.48),
          width: w * 0.068,
          height: h * 0.12,
        ),
        _concretePoolPaint,
      );
    }

    final mouthCx = w * 0.054;
    final mouthCy = h * 0.355;
    final rx = w * 0.036;
    final ry = h * 0.175;

    for (int b = 0; b < 2; b++) {
      final a0 = _drumPhaseRad + b * math.pi;
      final a1 = a0 + 1.45;
      final p0 = Offset(
        mouthCx + math.cos(a0) * rx * 0.95,
        mouthCy + math.sin(a0) * ry * 0.95,
      );
      final ctrl = Offset(
        mouthCx + math.cos(a0 + 0.72) * rx * 1.05,
        mouthCy + math.sin(a0 + 0.72) * ry * 1.05,
      );
      final p1 = Offset(
        mouthCx + math.cos(a1) * rx * 0.32,
        mouthCy + math.sin(a1) * ry * 0.32,
      );
      final innerHub = Offset(
        mouthCx + math.cos(a0 + 0.95) * rx * 0.14,
        mouthCy + math.sin(a0 + 0.95) * ry * 0.14,
      );

      _bladeBodyPath
        ..reset()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy)
        ..lineTo(innerHub.dx, innerHub.dy)
        ..close();

      final facingLight = (-math.sin(a0) * 0.5 + 0.5).clamp(0.0, 1.0);
      _bladeBodyPaint.color = Color.lerp(
        const Color(0xFF455A64),
        const Color(0xFF90A4AE),
        facingLight,
      )!;
      canvas.drawPath(_bladeBodyPath, _bladeBodyPaint);

      _bladeEdgePath
        ..reset()
        ..moveTo(p0.dx, p0.dy)
        ..quadraticBezierTo(ctrl.dx, ctrl.dy, p1.dx, p1.dy);
      canvas.drawPath(_bladeEdgePath, _bladeEdgePaint);
    }
    canvas.restore();

    // 7. Thick steel rim bevel occluding the mouth cavity.
    canvas.drawPath(_rearMouthClipPath, _rimOuterPaint);
    canvas.drawPath(_rearMouthClipPath, _rimInnerPaint);
  }

  void _drawRotatingDrumSurfacePanels(Canvas canvas, double w, double h) {
    const panelCount = 6;
    const xStations = [0.025, 0.21, 0.49, 0.77, 0.99];
    final twoPi = 2.0 * math.pi;

    for (int p = 0; p < panelCount; p++) {
      final rawA = (_drumPhaseRad + p * (twoPi / panelCount)) % twoPi;
      final rawB = rawA + (twoPi / panelCount);
      final a0 = rawA.clamp(0.0, math.pi);
      final a1 = rawB.clamp(0.0, math.pi);
      if (a1 - a0 < 0.01) continue;

      _panelPath.reset();
      for (int i = 0; i < xStations.length; i++) {
        final xN = xStations[i];
        final r = surfaceRadiusFactor(xN) * 0.50;
        final cy = axisCenterYNorm(xN);
        final x = w * (xN - 0.028 * math.cos(a0));
        final y = h * (cy - math.cos(a0) * r);
        if (i == 0) {
          _panelPath.moveTo(x, y);
        } else {
          _panelPath.lineTo(x, y);
        }
      }
      for (int i = xStations.length - 1; i >= 0; i--) {
        final xN = xStations[i];
        final r = surfaceRadiusFactor(xN) * 0.50;
        final cy = axisCenterYNorm(xN);
        final x = w * (xN - 0.028 * math.cos(a1));
        final y = h * (cy - math.cos(a1) * r);
        _panelPath.lineTo(x, y);
      }
      _panelPath.close();

      // Brushed silver-steel tonal variation across the rotating cylindrical plates.
      final midA = (a0 + a1) * 0.5;
      final sunDot = (math.sin(midA) * 0.65 + math.cos(midA) * 0.35).clamp(0.0, 1.0);
      final isEven = p.isEven;
      _panelPaint.color = isEven
          ? Color.fromRGBO(236, 242, 246, 0.20 * sunDot + 0.04)
          : Color.fromRGBO(72, 82, 92, 0.18 * (1.0 - sunDot * 0.45) + 0.03);
      canvas.drawPath(_panelPath, _panelPaint);
      canvas.drawPath(_panelPath, _panelSeamPaint);
    }
  }

  void _drawHelicalWeldSeams(Canvas canvas, double w, double h) {
    const steps = 22;
    for (int k = 0; k < 2; k++) {
      _seamHighlightPath.reset();
      _seamShadowPath.reset();
      bool started = false;
      for (int i = 0; i <= steps; i++) {
        final u = i / steps;
        final xNorm = 0.04 + 0.92 * u;
        final theta =
            (_drumPhaseRad + k * math.pi + u * math.pi * 1.35) % (2.0 * math.pi);
        if (theta > math.pi) {
          started = false;
          continue;
        }
        final r = surfaceRadiusFactor(xNorm) * 0.49;
        final cy = axisCenterYNorm(xNorm);
        final yNorm = cy - math.cos(theta) * r;
        final x = w * (xNorm - 0.028 * math.cos(theta));
        final y = h * yNorm;
        if (!started) {
          _seamHighlightPath.moveTo(x, y - 0.9);
          _seamShadowPath.moveTo(x, y + 0.9);
          started = true;
        } else {
          _seamHighlightPath.lineTo(x, y - 0.9);
          _seamShadowPath.lineTo(x, y + 0.9);
        }
      }
      _seamShadowPaint.color = const Color(0x401E242A);
      _seamHighlightPaint.color = const Color(0x44F5F9FC);
      canvas.drawPath(_seamShadowPath, _seamShadowPaint);
      canvas.drawPath(_seamHighlightPath, _seamHighlightPaint);
    }
  }

  void _drawTrackBand(
    Canvas canvas,
    double w,
    double h, {
    required double xTop,
    required double xBot,
    required double yTop,
    required double yBot,
    required double bandW,
  }) {
    final half = bandW * 0.5;
    _trackBandPath
      ..reset()
      ..moveTo(w * xTop - half, h * yTop)
      ..lineTo(w * xTop + half, h * yTop)
      ..lineTo(w * xBot + half, h * yBot)
      ..lineTo(w * xBot - half, h * yBot)
      ..close();
    canvas.drawPath(_trackBandPath, _trackBandFillPaint);
    canvas.drawPath(_trackBandPath, _trackBandEdgePaint);
  }

  void _drawRingCleats({
    required Canvas canvas,
    required double w,
    required double h,
    required double xTop,
    required double xBot,
    required double yTop,
    required double yBot,
    required int count,
    required double cleatW,
    required double cleatH,
    required double alphaScale,
  }) {
    final normPhase = (_drumPhaseRad / (2.0 * math.pi)) % 1.0;
    for (int i = 0; i < count; i++) {
      final v = (normPhase + i / count) % 1.0;
      if (v > 0.52) continue; // Front-facing half of the drum only
      final t = v / 0.52;
      final sinT = math.sin(t * math.pi);
      final lx = w * (xTop + (xBot - xTop) * t);
      final ly = h * (yTop + (yBot - yTop) * t);
      final curH = (cleatH * sinT).clamp(0.8, cleatH + 0.2);

      _lugShadowPaint.color =
          const Color(0xFF161D24).withValues(alpha: alphaScale * sinT);
      _lugHighlightPaint.color =
          const Color(0xFFE0E7EB).withValues(alpha: alphaScale * 0.85 * sinT);

      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromCenter(center: Offset(lx, ly), width: cleatW, height: curH),
          const Radius.circular(0.9),
        ),
        _lugShadowPaint,
      );
      canvas.drawRect(
        Rect.fromCenter(
          center: Offset(lx + 0.5, ly - curH * 0.24),
          width: cleatW * 0.65,
          height: curH * 0.36,
        ),
        _lugHighlightPaint,
      );
    }
  }
}

/// Solid machined cylindrical steel support roller.
///
/// Renders a genuine cylindrical steel roller (curved outer rolling barrel +
/// chamfered circular end face + stationary central axle & bearing cap) with
/// ZERO radial fan blades, propeller geometry, or decorative spokes.
/// Rotates strictly around its own axle via delta-time integration derived
/// from `omega_r = -omega_d * (R_track / R_roller)`.
class CementMixerSupportRollerComponent extends PositionComponent {
  CementMixerSupportRollerComponent({
    required Vector2 position,
    required this.rollerRadiusWorldPx,
    this.tiltAngleRad = -0.22,
    super.priority = 21,
  }) : super(position: position, anchor: Anchor.center);

  final double rollerRadiusWorldPx;
  final double tiltAngleRad;
  double _rollerAngleRad = 0.0;
  double get rollerAngleRad => _rollerAngleRad;

  static final Paint _contactShadowPaint = Paint()
    ..color = const Color(0x550A0E12);
  static final Paint _barrelBodyPaint = Paint()
    ..color = const Color(0xFF788692);
  static final Paint _barrelHighlightPaint = Paint()
    ..color = const Color(0xFFD0D9DF);
  static final Paint _barrelDarkPaint = Paint()
    ..color = const Color(0xFF424C54);
  static final Paint _endFacePaint = Paint()..color = const Color(0xFF909EA8);
  static final Paint _endRimPaint = Paint()
    ..color = const Color(0xFF232A30)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.05;
  static final Paint _machinedMarkPaint = Paint()
    ..color = const Color(0xFFE0E7EC);
  static final Paint _machinedShadowPaint = Paint()
    ..color = const Color(0xFF2C343C);
  static final Paint _axleCapPaint = Paint()..color = const Color(0xFF37424A);
  static final Paint _axlePinPaint = Paint()..color = const Color(0xFFB0BEC5);

  void setRollerAngle(double angleRad) {
    _rollerAngleRad = angleRad;
  }

  @override
  void render(Canvas canvas) {
    final r = rollerRadiusWorldPx;
    final barrelW = r * 1.15;

    canvas.save();
    canvas.rotate(tiltAngleRad);

    // 1. Contact shadow beneath the cylindrical roller against the track/cradle.
    canvas.drawOval(
      Rect.fromCenter(
        center: Offset(0.0, r * 0.85),
        width: r * 2.1,
        height: r * 0.55,
      ),
      _contactShadowPaint,
    );

    // 2. Curved cylindrical rolling barrel behind the circular end face.
    final barrelRect = RRect.fromRectAndRadius(
      Rect.fromCenter(
        center: Offset(-barrelW * 0.28, 0.0),
        width: barrelW,
        height: r * 2.0,
      ),
      Radius.circular(r * 0.35),
    );
    canvas.drawRRect(barrelRect, _barrelBodyPaint);

    // Top specular band & underside shadow on the cylindrical rolling surface
    // (modulated subtly by cos(_rollerAngleRad) to show continuous rolling).
    final sheenShift = math.sin(_rollerAngleRad) * r * 0.14;
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-barrelW * 0.72, -r * 0.72 + sheenShift, barrelW * 0.78, r * 0.42),
        const Radius.circular(0.8),
      ),
      _barrelHighlightPaint,
    );
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(-barrelW * 0.72, r * 0.34, barrelW * 0.78, r * 0.56),
        const Radius.circular(0.8),
      ),
      _barrelDarkPaint,
    );
    canvas.drawRRect(barrelRect, _endRimPaint);

    // 3. Chamfered circular steel end face.
    canvas.drawCircle(Offset.zero, r, _endFacePaint);
    canvas.drawCircle(Offset.zero, r, _endRimPaint);

    // 4. Solid machined surface rolling cue: single recessed keyway notch +
    // circumferential lathe groove (no radial fan blades or spokes).
    canvas.save();
    canvas.rotate(_rollerAngleRad);
    canvas.drawCircle(
      Offset(r * 0.62, 0.0),
      r * 0.22,
      _machinedShadowPaint,
    );
    canvas.drawCircle(
      Offset(r * 0.60, -r * 0.04),
      r * 0.13,
      _machinedMarkPaint,
    );
    canvas.restore();

    // 5. Stationary central axle pin & bearing cap (does NOT rotate).
    canvas.drawCircle(Offset.zero, r * 0.38, _axleCapPaint);
    canvas.drawCircle(Offset.zero, r * 0.18, _axlePinPaint);

    canvas.restore();
  }
}

/// Articulated rear discharge chute + exact pin-to-pin hydraulic piston + pour stream.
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
          CementMixerGeometrySpec.chuteHydBasePinMasterX,
          CementMixerGeometrySpec.chuteHydBasePinMasterY,
        ),
        size: CementMixerGeometrySpec.scaledSize(barrelSp),
        anchor: Anchor(
          barrelCfg.pivotLocalX / barrelSp.srcSize.x,
          barrelCfg.pivotLocalY / barrelSp.srcSize.y,
        ),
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
          CementMixerGeometrySpec.chuteHydRodPinMasterX,
          CementMixerGeometrySpec.chuteHydRodPinMasterY,
        ),
        size: CementMixerGeometrySpec.scaledSize(pistonSp),
        anchor: Anchor(
          pistonCfg.pivotLocalX / pistonSp.srcSize.x,
          pistonCfg.pivotLocalY / pistonSp.srcSize.y,
        ),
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

  late final Vector2 _baseExtPos;
  bool _isPouring = false;
  double _pourPulse = 0.0;

  static final Paint _concretePaint = Paint()
    ..color = const Color(0xCC78909C)
    ..strokeWidth = 3.4
    ..strokeCap = StrokeCap.round;

  static final Vector2 _chutePivotWorld = CementMixerGeometrySpec.masterPoint(
    CementMixerGeometrySpec.chutePivotMasterX,
    CementMixerGeometrySpec.chutePivotMasterY,
  );
  static final Vector2 _hydBasePinWorld = CementMixerGeometrySpec.masterPoint(
    CementMixerGeometrySpec.chuteHydBasePinMasterX,
    CementMixerGeometrySpec.chuteHydBasePinMasterY,
  );
  static final Vector2 _hydRodPinWorld = CementMixerGeometrySpec.masterPoint(
    CementMixerGeometrySpec.chuteHydRodPinMasterX,
    CementMixerGeometrySpec.chuteHydRodPinMasterY,
  );
  static final double _restHydAngle = math.atan2(
    _hydRodPinWorld.y - _hydBasePinWorld.y,
    _hydRodPinWorld.x - _hydBasePinWorld.x,
  );

  static Vector2 _rotateAroundPivot(Vector2 p, Vector2 pivot, double angleRad) {
    final dx = p.x - pivot.x;
    final dy = p.y - pivot.y;
    final c = math.cos(angleRad);
    final s = math.sin(angleRad);
    return Vector2(pivot.x + dx * c - dy * s, pivot.y + dx * s + dy * c);
  }

  void updateChute({
    required double chuteDeployRatio,
    required bool isPouring,
    required double phaseRad,
  }) {
    final t = chuteDeployRatio.clamp(0.0, 1.0);
    _isPouring = isPouring;
    _pourPulse = phaseRad;
    final pitchRad = -0.22 * t;
    chuteMainPart?.angle = pitchRad;

    // Exact rigid-body hinge rotation of extension around chutePivot.
    if (chuteExtPart != null) {
      final rotatedExtHinge =
          _rotateAroundPivot(_baseExtPos, _chutePivotWorld, pitchRad);
      chuteExtPart!
        ..position = rotatedExtHinge
        ..angle = pitchRad + 0.28 * t;
    }

    // Exact pin-to-pin hydraulic barrel & piston rod alignment.
    final rotatedRodPin =
        _rotateAroundPivot(_hydRodPinWorld, _chutePivotWorld, pitchRad);
    final curHydAngle = math.atan2(
      rotatedRodPin.y - _hydBasePinWorld.y,
      rotatedRodPin.x - _hydBasePinWorld.x,
    );
    final deltaHydAngle = curHydAngle - _restHydAngle;
    if (hydBarrelPart != null) {
      hydBarrelPart!.angle = deltaHydAngle;
    }
    if (hydPistonPart != null) {
      hydPistonPart!
        ..position = rotatedRodPin
        ..angle = deltaHydAngle;
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (_isPouring && chuteExtPart != null) {
      final tip = chuteExtPart!.position + Vector2(-9.0, 9.0);
      final wobble = math.sin(_pourPulse * 3.0) * 1.2;
      canvas.drawLine(
        tip.toOffset(),
        Offset(tip.x - 4.0 + wobble, 0.0),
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

    // Rear & front cylindrical steel support rollers seated in their saddles.
    rearSupportRoller = CementMixerSupportRollerComponent(
      position: CementMixerGeometrySpec.masterPoint(
        CementMixerGeometrySpec.rearRollerMasterX,
        CementMixerGeometrySpec.rearRollerMasterY,
      ),
      rollerRadiusWorldPx:
          CementMixerGeometrySpec.rearRollerRadiusMasterPx *
              CementMixerGeometrySpec.worldScale,
      tiltAngleRad: -0.22,
      priority: 21,
    );
    frontSupportRoller = CementMixerSupportRollerComponent(
      position: CementMixerGeometrySpec.masterPoint(
        CementMixerGeometrySpec.frontRollerMasterX,
        CementMixerGeometrySpec.frontRollerMasterY,
      ),
      rollerRadiusWorldPx:
          CementMixerGeometrySpec.frontRollerRadiusMasterPx *
              CementMixerGeometrySpec.worldScale,
      tiltAngleRad: 0.24,
      priority: 20,
    );
    supportRollers.addAll([rearSupportRoller, frontSupportRoller]);
    for (final roller in supportRollers) {
      add(roller);
    }

    chuteAssembly = CementMixerChuteAssembly(sprites: sprites, priority: 26);
    add(chuteAssembly);
  }

  final List<CementMixerWheelComponent> wheels = [];
  final List<CementMixerSupportRollerComponent> supportRollers = [];
  late final CementMixerSupportRollerComponent rearSupportRoller;
  late final CementMixerSupportRollerComponent frontSupportRoller;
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
    double drumAngularVelocity = 0.0,
    double? rearRollerAngleRad,
    double? frontRollerAngleRad,
    required bool isUnloading,
    bool hasConcrete = true,
    required double chuteDeployRatio,
  }) {
    for (final w in wheels) {
      w.angle = wheelAngleRad;
    }
    drumPart?.updateDrumAnimation(
      phaseRad: drumPhaseRad,
      isUnloading: isUnloading,
      hasConcrete: hasConcrete,
    );
    rearSupportRoller.setRollerAngle(
      rearRollerAngleRad ??
          (-drumPhaseRad * CementMixerGeometrySpec.rearRollerGearRatio),
    );
    frontSupportRoller.setRollerAngle(
      frontRollerAngleRad ??
          (-drumPhaseRad * CementMixerGeometrySpec.frontRollerGearRatio),
    );
    chuteAssembly.updateChute(
      chuteDeployRatio: chuteDeployRatio,
      isPouring: isUnloading && chuteDeployRatio > 0.25,
      phaseRad: drumPhaseRad,
    );
  }
}
