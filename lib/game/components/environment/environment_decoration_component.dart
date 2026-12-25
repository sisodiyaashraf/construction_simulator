import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import '../../environment/construction_environment_config.dart';
import '../../environment/environment_decoration.dart';
import '../../environment/environment_v2_1_catalog.dart';

/// Construction scenery & environment world-object renderer (Stage 16.0 + V2.1).
///
/// Draws deterministic world-space [EnvironmentDecorationDefinition]s using real
/// V2.1 cropped side-view artwork (rocks, construction materials, soil piles,
/// and vegetation anchored at `groundY`) when loaded, with zero-allocation
/// reusable procedural fallback shapes when running headless tests.
class EnvironmentDecorationComponent extends PositionComponent {
  EnvironmentDecorationComponent({
    required this.environment,
    required this.layout,
    Map<String, ui.Image>? objectImages,
    super.priority = 3,
  }) : _objectImages = Map<String, ui.Image>.unmodifiable(
         objectImages ?? const <String, ui.Image>{},
       ),
       super(position: Vector2.zero());

  ConstructionEnvironmentConfig environment;
  EnvironmentDecorationLayout layout;
  Map<String, ui.Image> _objectImages;

  static final Paint _spritePaint = Paint()..filterQuality = FilterQuality.medium;

  void updateObjectImages(Map<String, ui.Image> images) {
    _objectImages = Map<String, ui.Image>.unmodifiable(images);
  }

  bool get hasLoadedSprites => _objectImages.isNotEmpty;

  /// Spans (excavation/disposal zones) that site props must not cover.
  List<({double minX, double maxX})> clearSpans =
      const <({double minX, double maxX})>[];

  List<EnvironmentDecorationDefinition> _cached = const [];
  int _cachedFirstCell = 1 << 30;
  int _cachedLastCell = -(1 << 30);
  DecorationLayer? _cachedLayer;

  /// Performance/verification telemetry for this component.
  int renderedDecorationCount = 0;
  int totalDecorationCount = 0;
  int cullRefreshCount = 0;
  double lastViewLeft = 0;
  double lastViewRight = 0;

  List<EnvironmentDecorationDefinition> get cachedDecorations => _cached;

  /// Replaces the active profile (mission switch) and forces a re-cull.
  void setEnvironment(ConstructionEnvironmentConfig next) {
    if (next == environment) return;
    environment = next;
    layout = EnvironmentDecorationLayout(next);
    _cachedFirstCell = 1 << 30;
    _cachedLastCell = -(1 << 30);
  }

  /// Updates the culled draw list for `[viewLeft, viewRight]`. Cheap no-op
  /// when the visible cell range is unchanged, so per-frame calls are safe.
  void updateCameraSpan(double viewLeft, double viewRight) {
    lastViewLeft = viewLeft;
    lastViewRight = viewRight;
    final layer = _layerForPriority();
    final firstCell = (viewLeft / EnvironmentDecorationLayout.cellWidth)
        .floor();
    final lastCell = (viewRight / EnvironmentDecorationLayout.cellWidth)
        .floor();
    if (layer == _cachedLayer &&
        firstCell == _cachedFirstCell &&
        lastCell == _cachedLastCell) {
      return;
    }
    _cachedLayer = layer;
    _cachedFirstCell = firstCell;
    _cachedLastCell = lastCell;
    _cached = layout.decorationsForGameplayView(
      viewLeft: viewLeft,
      viewRight: viewRight,
      clearSpans: clearSpans,
      layer: layer,
    );
    cullRefreshCount++;
  }

  DecorationLayer? _layerForPriority() =>
      priority >= 7 ? DecorationLayer.foreground : DecorationLayer.siteProps;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    renderedDecorationCount = 0;
    for (final def in _cached) {
      if (!_isVisibleOnCanvas(canvas, def)) continue;
      renderedDecorationCount++;
      _drawDecoration(canvas, def);
    }
    totalDecorationCount++;
  }

  /// Flame already culls by component bounds for some components, but this
  /// component spans the whole world, so decorations are culled against the
  /// last camera span explicitly (the layout query already filtered them;
  /// this guards against stale spans during the first frame).
  bool _isVisibleOnCanvas(Canvas canvas, EnvironmentDecorationDefinition def) {
    if (lastViewRight <= lastViewLeft) return true;
    return def.intersectsView(lastViewLeft, lastViewRight);
  }

  // ---- Reusable paints (created once, never per-decoration) ----
  static final Paint _concretePaint = Paint()..color = const Color(0xFFBDBDBD);
  static final Paint _concreteDarkPaint = Paint()
    ..color = const Color(0xFF9E9E9E);
  static final Paint _brickPaint = Paint()..color = const Color(0xFFB5651D);
  static final Paint _brickDarkPaint = Paint()..color = const Color(0xFF96501A);
  static final Paint _rebarPaint = Paint()
    ..color = const Color(0xFF6D4C41)
    ..strokeWidth = 2.0;
  static final Paint _steelPaint = Paint()..color = const Color(0xFF78909C);
  static final Paint _steelDarkPaint = Paint()..color = const Color(0xFF546E7A);
  static final Paint _machineryPaint = Paint()..color = const Color(0xFFF9A825);
  static final Paint _machineryDarkPaint = Paint()
    ..color = const Color(0xFFEF6C00);
  static final Paint _barrierPaint = Paint()..color = const Color(0xFFFFB300);
  static final Paint _barrierStripePaint = Paint()
    ..color = const Color(0xFF263238);
  static final Paint _soilPaint = Paint()..color = const Color(0xFF795548);
  static final Paint _soilDarkPaint = Paint()..color = const Color(0xFF5D4037);
  static final Paint _conePaint = Paint()..color = const Color(0xFFFF6D00);
  static final Paint _coneStripePaint = Paint()..color = Colors.white;
  static final Paint _roadBarrierPaint = Paint()
    ..color = const Color(0xFFECEFF1);
  static final Paint _pipePaint = Paint()..color = const Color(0xFF8D6E63);
  static final Paint _pipeDarkPaint = Paint()..color = const Color(0xFF6D4C41);
  static final Paint _signPaint = Paint()..color = const Color(0xFFFFCA28);
  static final Paint _signPolePaint = Paint()
    ..color = const Color(0xFF37474F)
    ..strokeWidth = 3.0;
  static final Paint _buildingPaint = Paint()..color = const Color(0xFF90A4AE);
  static final Paint _buildingDarkPaint = Paint()
    ..color = const Color(0xFF607D8B);
  static final Paint _windowPaint = Paint()..color = const Color(0xFFFFE9A8);
  static final Paint _rubblePaint = Paint()..color = const Color(0xFF8D8D8D);
  static final Paint _rubbleDarkPaint = Paint()
    ..color = const Color(0xFF6E6E6E);
  static final Paint _debrisPaint = Paint()..color = const Color(0xFFA1887F);
  static final Paint _fencePaint = Paint()
    ..color = const Color(0xFF78909C)
    ..strokeWidth = 1.5;
  static final Paint _cranePaint = Paint()
    ..color = const Color(0xFFEF6C00)
    ..strokeWidth = 3.0;
  static final Paint _foundationStringPaint = Paint()
    ..color = const Color(0xFFFF7043)
    ..strokeWidth = 1.5;

  static final Paint _treeFoliagePaint = Paint()
    ..color = const Color(0xFF558B2F);
  static final Paint _treeTrunkPaint = Paint()
    ..color = const Color(0xFF5D4037);

  void _drawDecoration(Canvas canvas, EnvironmentDecorationDefinition def) {
    // Use real approved V2.1 cropped artwork anchored cleanly at groundY when
    // available (keeps foreground rubble micro-accents low profile).
    if (def.layer != DecorationLayer.foreground) {
      final spec = EnvironmentV21Catalog.specForDecoration(def);
      if (spec != null) {
        final img = _objectImages[spec.assetPath];
        if (img != null) {
          final dstRect = spec.destinationRectAt(
            centerX: def.worldX,
            groundY: def.groundY,
          );
          canvas.drawImageRect(img, spec.srcRect, dstRect, _spritePaint);
          return;
        }
      }
    }

    final x = def.leftX;
    final y = def.groundY;
    final w = def.width;
    final h = def.height;
    switch (def.kind) {
      case EnvironmentDecorationKind.foundationOutline:
        // Concrete footing strips with string lines marking the slab area.
        canvas.drawRect(Rect.fromLTWH(x, y - 6, w, 6), _concretePaint);
        canvas.drawRect(Rect.fromLTWH(x, y - 6, 8, 6), _concreteDarkPaint);
        canvas.drawRect(
          Rect.fromLTWH(x + w - 8, y - 6, 8, 6),
          _concreteDarkPaint,
        );
        canvas.drawLine(
          Offset(x, y - 10),
          Offset(x + w, y - 10),
          _foundationStringPaint,
        );
        canvas.drawLine(
          Offset(x + 4, y - 12),
          Offset(x + 4, y),
          _foundationStringPaint,
        );
        canvas.drawLine(
          Offset(x + w - 4, y - 12),
          Offset(x + w - 4, y),
          _foundationStringPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.25, y - 4, w * 0.5, 4),
          _concreteDarkPaint,
        );
      case EnvironmentDecorationKind.rebarBundle:
        for (int i = 0; i < 4; i++) {
          final ry = y - 4 - i * 5.0;
          canvas.drawLine(Offset(x, ry), Offset(x + w, ry), _rebarPaint);
        }
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.3, y - h, 3, h),
          _steelDarkPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.65, y - h, 3, h),
          _steelDarkPaint,
        );
      case EnvironmentDecorationKind.brickStack:
        final rows = 3;
        final rowH = h / rows;
        for (int r = 0; r < rows; r++) {
          canvas.drawRect(
            Rect.fromLTWH(x, y - rowH * (r + 1), w, rowH - 2),
            r.isEven ? _brickPaint : _brickDarkPaint,
          );
        }
        canvas.drawLine(
          Offset(x + w * 0.5, y - h),
          Offset(x + w * 0.5, y),
          _brickDarkPaint,
        );
      case EnvironmentDecorationKind.materialPallet:
        // Pallet with wrapped blocks.
        canvas.drawRect(Rect.fromLTWH(x, y - 6, w, 6), _soilDarkPaint);
        canvas.drawRect(
          Rect.fromLTWH(x + 4, y - h, w - 8, h - 8),
          _concretePaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + 4, y - h, w - 8, 5),
          _concreteDarkPaint,
        );
        canvas.drawLine(
          Offset(x + w * 0.5, y - h),
          Offset(x + w * 0.5, y - 6),
          _steelPaint,
        );
      case EnvironmentDecorationKind.safetyBarrier:
        canvas.drawRect(Rect.fromLTWH(x, y - h - 6, w, 10), _barrierPaint);
        for (double sx = x + 6; sx < x + w - 6; sx += 18) {
          canvas.drawLine(
            Offset(sx, y - h - 4),
            Offset(sx + 8, y - h + 2),
            _barrierStripePaint,
          );
        }
        canvas.drawRect(
          Rect.fromLTWH(x + 4, y - h - 6, 4, h + 6),
          _steelDarkPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w - 8, y - h - 6, 4, h + 6),
          _steelDarkPaint,
        );
      case EnvironmentDecorationKind.soilPile:
        final pile = Path()
          ..moveTo(x, y)
          ..quadraticBezierTo(x + w * 0.5, y - h * 1.7, x + w, y)
          ..close();
        canvas.drawPath(pile, _soilPaint);
        canvas.drawCircle(
          Offset(x + w * 0.35, y - h * 0.45),
          4,
          _soilDarkPaint,
        );
        canvas.drawCircle(Offset(x + w * 0.62, y - h * 0.3), 3, _soilDarkPaint);
      case EnvironmentDecorationKind.distantCrane:
        final cx = x + w * 0.18;
        canvas.drawLine(Offset(cx, y), Offset(cx, y - h), _cranePaint);
        canvas.drawLine(
          Offset(cx, y - h),
          Offset(x + w, y - h + 14),
          _cranePaint,
        );
        canvas.drawLine(
          Offset(cx, y - h),
          Offset(x + w * 0.55, y - h + 8),
          _cranePaint,
        );
        canvas.drawLine(
          Offset(x + w * 0.8, y - h + 12),
          Offset(x + w * 0.8, y - h + 40),
          _cranePaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.74, y - h + 40, 26, 14),
          _concreteDarkPaint,
        );
        canvas.drawLine(
          Offset(cx - 16, y - 4),
          Offset(cx + 16, y - 4),
          _steelDarkPaint,
        );
      case EnvironmentDecorationKind.distantMachinery:
        // Simple distant loader silhouette.
        final mh = h * 0.55;
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.3, y - h, w * 0.3, mh),
          _machineryPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.62, y - mh - 8, w * 0.34, mh * 0.7),
          _machineryDarkPaint,
        );
        canvas.drawCircle(Offset(x + w * 0.22, y - 10), 10, _steelDarkPaint);
        canvas.drawCircle(Offset(x + w * 0.78, y - 10), 10, _steelDarkPaint);
      case EnvironmentDecorationKind.trafficCone:
        final cone = Path()
          ..moveTo(x + w * 0.15, y)
          ..lineTo(x + w * 0.5, y - h)
          ..lineTo(x + w * 0.85, y)
          ..close();
        canvas.drawPath(cone, _conePaint);
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.34, y - h * 0.55, w * 0.32, h * 0.16),
          _coneStripePaint,
        );
        canvas.drawRect(Rect.fromLTWH(x, y - 3, w, 3), _conePaint);
      case EnvironmentDecorationKind.roadBarrier:
        canvas.drawRect(
          Rect.fromLTWH(x, y - h, w, h * 0.55),
          _roadBarrierPaint,
        );
        canvas.drawRect(Rect.fromLTWH(x, y - h * 0.55, w, 3), _steelPaint);
        canvas.drawRect(
          Rect.fromLTWH(x + 6, y - h * 0.45, 6, h * 0.45),
          _concreteDarkPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w - 12, y - h * 0.45, 6, h * 0.45),
          _concreteDarkPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.4, y - h, 10, h * 0.3),
          _barrierPaint,
        );
      case EnvironmentDecorationKind.roadSign:
        canvas.drawLine(
          Offset(x + w * 0.5, y),
          Offset(x + w * 0.5, y - h * 0.62),
          _signPolePaint,
        );
        canvas.drawRRect(
          RRect.fromRectAndRadius(
            Rect.fromLTWH(x, y - h, w, h * 0.42),
            const Radius.circular(4),
          ),
          _signPaint,
        );
        canvas.drawLine(
          Offset(x + 6, y - h + 8),
          Offset(x + w - 6, y - h + 8),
          _steelDarkPaint,
        );
        canvas.drawLine(
          Offset(x + 6, y - h + 15),
          Offset(x + w - 10, y - h + 15),
          _steelDarkPaint,
        );
      case EnvironmentDecorationKind.utilityPipe:
        // Stacked pipe sections (visual only — never excavatable).
        canvas.drawRect(Rect.fromLTWH(x, y - 14, w, 14), _pipePaint);
        canvas.drawRect(Rect.fromLTWH(x + 6, y - 26, w - 12, 12), _pipePaint);
        canvas.drawRect(Rect.fromLTWH(x, y - 14, w, 3), _pipeDarkPaint);
        canvas.drawRect(
          Rect.fromLTWH(x + 6, y - 26, w - 12, 3),
          _pipeDarkPaint,
        );
      case EnvironmentDecorationKind.distantBuilding:
        _drawBuilding(canvas, x, y, w, h, def.variant);
      case EnvironmentDecorationKind.rubblePile:
        _drawRubble(canvas, x, y, w, h, def.seed);
      case EnvironmentDecorationKind.brokenConcrete:
        canvas.drawRect(
          Rect.fromLTWH(x, y - h * 0.6, w * 0.55, h * 0.6),
          _concretePaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.4, y - h, w * 0.5, h * 0.4),
          _concreteDarkPaint,
        );
        canvas.drawLine(
          Offset(x + 6, y - h * 0.6),
          Offset(x + w * 0.3, y - 4),
          _concreteDarkPaint,
        );
        canvas.drawLine(
          Offset(x + w * 0.5, y - h),
          Offset(x + w * 0.62, y - h * 0.5),
          _concreteDarkPaint,
        );
      case EnvironmentDecorationKind.debrisScatter:
        _drawDebris(canvas, x, y, w, h, def.seed);
      case EnvironmentDecorationKind.materialStorage:
        // Container + crate stack.
        canvas.drawRect(
          Rect.fromLTWH(x, y - h * 0.7, w * 0.62, h * 0.7),
          _steelPaint,
        );
        for (double vx = x + 8; vx < x + w * 0.62 - 4; vx += 12) {
          canvas.drawLine(
            Offset(vx, y - h * 0.7),
            Offset(vx, y),
            _steelDarkPaint,
          );
        }
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.68, y - h * 0.45, w * 0.28, h * 0.45),
          _soilPaint,
        );
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.72, y - h, w * 0.2, h * 0.5),
          _brickPaint,
        );
      case EnvironmentDecorationKind.siteFence:
        // Continuous fence band: posts + two rails + faint mesh.
        for (double px = x; px <= x + w; px += 80) {
          canvas.drawLine(Offset(px, y), Offset(px, y - h), _fencePaint);
        }
        canvas.drawLine(Offset(x, y - h), Offset(x + w, y - h), _fencePaint);
        canvas.drawLine(
          Offset(x, y - h * 0.5),
          Offset(x + w, y - h * 0.5),
          _fencePaint,
        );
        final meshPaint = Paint()
          ..color = const Color(0x2278909C)
          ..strokeWidth = 0.7;
        for (double mx = x + 10; mx < x + w; mx += 22) {
          canvas.drawLine(Offset(mx, y - h), Offset(mx, y), meshPaint);
        }
      case EnvironmentDecorationKind.vegetationTree:
        canvas.drawRect(
          Rect.fromLTWH(x + w * 0.43, y - h * 0.45, w * 0.14, h * 0.45),
          _treeTrunkPaint,
        );
        canvas.drawCircle(
          Offset(x + w * 0.5, y - h * 0.65),
          w * 0.44,
          _treeFoliagePaint,
        );
      case EnvironmentDecorationKind.vegetationShrub:
        canvas.drawOval(
          Rect.fromLTWH(x, y - h, w, h),
          _treeFoliagePaint,
        );
    }
  }

  void _drawBuilding(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    int variant,
  ) {
    canvas.drawRect(Rect.fromLTWH(x, y - h, w, h), _buildingPaint);
    canvas.drawRect(Rect.fromLTWH(x, y - h, w, 6), _buildingDarkPaint);
    // Deterministic lit windows.
    final cols = math.max(2, (w / 22).floor());
    final rows = math.max(2, (h / 26).floor());
    for (int c = 0; c < cols; c++) {
      for (int r = 0; r < rows; r++) {
        final lit = ((variant >> ((c * 3 + r) % 20)) & 1) == 1;
        if (!lit) continue;
        canvas.drawRect(
          Rect.fromLTWH(x + 8 + c * 22.0, y - h + 12 + r * 26.0, 10, 13),
          _windowPaint,
        );
      }
    }
    canvas.drawRect(
      Rect.fromLTWH(x + w * 0.7, y - h - 10, 10, 10),
      _buildingDarkPaint,
    );
  }

  void _drawRubble(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    int seed,
  ) {
    final pile = Path()
      ..moveTo(x, y)
      ..quadraticBezierTo(x + w * 0.5, y - h * 1.8, x + w, y)
      ..close();
    canvas.drawPath(pile, _rubbleDarkPaint);
    // Deterministic chunks on the pile surface.
    int s = seed | 1;
    double next() {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      return s / 2147483648.0;
    }

    for (int i = 0; i < 9; i++) {
      final cx = x + 8 + next() * (w - 16);
      final cy = y - 3 - next() * h * 0.8;
      final r = 3 + next() * 5;
      canvas.drawCircle(
        Offset(cx, cy),
        r,
        i.isEven ? _rubblePaint : _concretePaint,
      );
    }
    // Broken slab on top.
    canvas.drawRect(
      Rect.fromLTWH(x + w * 0.38, y - h - 6, w * 0.3, 7),
      _concretePaint,
    );
  }

  void _drawDebris(
    Canvas canvas,
    double x,
    double y,
    double w,
    double h,
    int seed,
  ) {
    int s = seed | 1;
    double next() {
      s = (s * 1103515245 + 12345) & 0x7fffffff;
      return s / 2147483648.0;
    }

    for (int i = 0; i < 8; i++) {
      final cx = x + 4 + next() * (w - 8);
      final kind = i % 3;
      if (kind == 0) {
        canvas.drawRect(
          Rect.fromLTWH(cx, y - 4 - next() * 5, 12 + next() * 10, 4),
          _debrisPaint,
        );
      } else if (kind == 1) {
        canvas.drawCircle(Offset(cx, y - 3), 3 + next() * 4, _rubblePaint);
      } else {
        canvas.drawLine(
          Offset(cx, y),
          Offset(cx + 14, y - 8 - next() * 6),
          _debrisPaint,
        );
      }
    }
  }

  @override
  void onRemove() {
    // No image/Paint resources are owned per-instance (paints are static and
    // shared); dropping the cached culled list is the complete disposal.
    _cached = const [];
    super.onRemove();
  }
}
