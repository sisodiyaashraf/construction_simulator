import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'package:construction_simulator/data/models/construction_object_instance.dart';
import 'package:construction_simulator/data/models/construction_object_type.dart';
import 'package:construction_simulator/game/components/construction_object/construction_object_layout.dart';
import 'package:construction_simulator/game/components/construction_object/physics/construction_object_physics_manager.dart';
import 'package:construction_simulator/game/components/construction_object/physics/object_physical_interaction_state.dart';
import 'package:construction_simulator/game/environment/construction_environment_config.dart';

/// Renderer for [ConstructionObjectInstance]s.
///
/// Draws deterministic world-space construction objects. The component is a
/// single Flame component — instances are not individual components — and it
/// refreshes its culled draw list only when the visible cell range or profile
/// changes. All paints are static/reused; no images are loaded here, so nothing
/// needs disposal beyond dropping the cached list in [onRemove].
class ConstructionObjectComponent extends PositionComponent {
  ConstructionObjectComponent({
    required this.environment,
    required this.layout,
    super.priority = 5,
  }) : super(position: Vector2.zero());

  ConstructionEnvironmentConfig environment;
  ConstructionObjectLayout layout;
  ConstructionObjectPhysicsManager? physicsManager;

  /// Spans (excavation/disposal zones) that objects must not visually block.
  List<({double minX, double maxX})> clearSpans =
      const <({double minX, double maxX})>[];

  /// Cached culled list of [ConstructionObjectInstance]s.
  List<ConstructionObjectInstance> _cached = const [];
  int _cachedFirstCell = 1 << 30;
  int _cachedLastCell = -(1 << 30);

  /// Performance/verification telemetry.
  int renderedObjectCount = 0;
  int totalObjectCount = 0;
  int cullRefreshCount = 0;
  double lastViewLeft = 0;
  double lastViewRight = 0;

  List<ConstructionObjectInstance> get cachedObjects => _cached;

  /// Replaces the active profile (mission switch) and forces a re-cull.
  void setEnvironment(ConstructionEnvironmentConfig next) {
    if (next == environment) return;
    environment = next;
    layout = ConstructionObjectLayout(next);
    _cachedFirstCell = 1 << 30;
    _cachedLastCell = -(1 << 30);
  }

  /// Updates the culled draw list for [viewLeft, viewRight]. Cheap no-op
  /// when the visible cell range is unchanged, so per-frame calls are safe.
  void updateCameraSpan(double viewLeft, double viewRight) {
    lastViewLeft = viewLeft;
    lastViewRight = viewRight;
    final firstCell = (viewLeft / ConstructionObjectLayout.cellWidth).floor();
    final lastCell = (viewRight / ConstructionObjectLayout.cellWidth).floor();
    if (_cachedFirstCell == firstCell && _cachedLastCell == lastCell) {
      return;
    }
    _cachedFirstCell = firstCell;
    _cachedLastCell = lastCell;
    _cached = layout.constructionObjectsForView(
      viewLeft: viewLeft,
      viewRight: viewRight,
      clearSpans: clearSpans,
    );
    cullRefreshCount++;
    renderedObjectCount = _cached.length;
    totalObjectCount++;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    renderedObjectCount = 0;
    for (final obj in _cached) {
      if (!_isVisibleOnCanvas(canvas, obj)) continue;
      renderedObjectCount++;
      _drawObject(canvas, obj);
    }
    totalObjectCount++;
  }

  /// Flame already culls by component bounds for some components, but this
  /// component spans the whole world, so objects are culled against the last
  /// camera span explicitly (the layout query already filtered them; this
  /// guards against stale spans during the first frame).
  bool _isVisibleOnCanvas(Canvas canvas, ConstructionObjectInstance obj) {
    if (lastViewRight <= lastViewLeft) return true;
    return obj.intersectsView(lastViewLeft, lastViewRight);
  }

  // ---- Reusable paints (created once, never per-object) ----

  static final Paint _concretePaint = Paint()..color = const Color(0xFFBDBDBD);
  static final Paint _concreteDarkPaint = Paint()
    ..color = const Color(0xFF9E9E9E);
  static final Paint _steelPaint = Paint()..color = const Color(0xFF78909C);
  static final Paint _steelDarkPaint = Paint()..color = const Color(0xFF546E7A);
  static final Paint _barrierPaint = Paint()..color = const Color(0xFFFFB300);
  static final Paint _barrierStripePaint = Paint()
    ..color = const Color(0xFF263238);
  static final Paint _signPaint = Paint()..color = const Color(0xFFFFCA28);
  static final Paint _signPolePaint = Paint()
    ..color = const Color(0xFF37474F)
    ..strokeWidth = 3.0;
  static final Paint _pipePaint = Paint()..color = const Color(0xFF8D6E63);
  static final Paint _pipeDarkPaint = Paint()..color = const Color(0xFF6D4C41);
  static final Paint _woodPaint = Paint()..color = const Color(0xFFD7B6A0);
  static final Paint _rubblePaint = Paint()..color = const Color(0xFF8D8D8D);
  static final Paint _rubbleDarkPaint = Paint()..color = const Color(0xFF6E6E6E);
  static final Paint _debrisPaint = Paint()..color = const Color(0xFFA1887F);
  static final Paint _fencePaint = Paint()
    ..color = const Color(0xFF78909C)
    ..strokeWidth = 1.5;
  static final Paint _yellowPaint = Paint()..color = const Color(0xFFFF6D00);
  static final Paint _soilPaint = Paint()..color = const Color(0xFFF5DEB3);
  static final Paint _yellowStripePaint = Paint()..color = Colors.white;
  static final Paint _brickPaint = Paint()..color = const Color(0xFFB5651D);
  static final Paint _brickDarkPaint = Paint()..color = const Color(0xFF96501A);

  // ---- Drawing methods ----

  void _drawObject(Canvas canvas, ConstructionObjectInstance obj) {
    final def = obj.definition;
    final x = obj.leftX;
    final y = obj.groundY;
    final w = def.width;
    final h = def.height;

    final phys = physicsManager?.getObject(def.type.name) ??
        physicsManager?.getObject('${def.type.name}_01');

    if (phys != null && phys.isDestroyed) {
      _drawDebrisPile(canvas, x, y, w, h);
      return;
    }

    // Draw based on type
    switch (def.type) {
      case ConstructionObjectType.trafficCone:
        _drawTrafficCone(canvas, x, y, w, h);
      case ConstructionObjectType.concreteRoadBarrier:
        _drawRoadBarrier(canvas, x, y, w, h);
      case ConstructionObjectType.constructionFencing:
      case ConstructionObjectType.siteFence:
        _drawConstructionFencing(canvas, x, y, w, h);
      case ConstructionObjectType.warningSign:
        _drawWarningSign(canvas, x, y, w, h);
      case ConstructionObjectType.smallConstructionSign:
        _drawSmallConstructionSign(canvas, x, y, w, h);
      case ConstructionObjectType.concretePipe:
      case ConstructionObjectType.utilityPipe:
        _drawConcretePipe(canvas, x, y, w, h);
      case ConstructionObjectType.rebarBundle:
        _drawRebarBundle(canvas, x, y, w, h);
      case ConstructionObjectType.brickPallet:
        _drawBrickPallet(canvas, x, y, w, h);
      case ConstructionObjectType.woodenPallet:
      case ConstructionObjectType.roadsideMaterial:
        _drawWoodenPallet(canvas, x, y, w, h);
      case ConstructionObjectType.materialStack:
      case ConstructionObjectType.materialStorage:
        _drawMaterialStack(canvas, x, y, w, h);
      case ConstructionObjectType.smallRock:
      case ConstructionObjectType.rock:
        _drawSmallRock(canvas, x, y, w, h);
      case ConstructionObjectType.concreteRubble:
      case ConstructionObjectType.rubblePile:
      case ConstructionObjectType.brokenConcretePiece:
        _drawConcreteRubble(canvas, x, y, w, h);
      case ConstructionObjectType.debrisPile:
      case ConstructionObjectType.scatteredDebris:
        _drawDebrisPile(canvas, x, y, w, h);
      case ConstructionObjectType.brokenConcrete:
      case ConstructionObjectType.foundationPiece:
        _drawBrokenConcrete(canvas, x, y, w, h);
      case ConstructionObjectType.workLight:
        _drawWorkLight(canvas, x, y, w, h);
      case ConstructionObjectType.materialContainer:
      case ConstructionObjectType.materialContainer2:
        _drawMaterialContainer(canvas, x, y, w, h);
      case ConstructionObjectType.staticMachinery:
      case ConstructionObjectType.roadworkEquipment:
      case ConstructionObjectType.staticMachinerySilhouette:
      case ConstructionObjectType.distantBuilding:
        _drawStaticMachinery(canvas, x, y, w, h);
    }

    if (phys != null && phys.interactionState == ObjectPhysicalInteractionState.damaged) {
      final crackPaint = Paint()
        ..color = const Color(0xFF212121)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      canvas.drawLine(Offset(x + w * 0.3, y - h * 0.8), Offset(x + w * 0.5, y - h * 0.3), crackPaint);
      canvas.drawLine(Offset(x + w * 0.5, y - h * 0.3), Offset(x + w * 0.7, y - h * 0.6), crackPaint);
    }
  }

  void _drawTrafficCone(Canvas canvas, double x, double y, double w, double h) {
    final cone = Path()
      ..moveTo(x + w * 0.15, y)
      ..lineTo(x + w * 0.5, y - h)
      ..lineTo(x + w * 0.85, y)
      ..close();
    canvas.drawPath(cone, _yellowPaint);
    canvas.drawRect(
      Rect.fromLTWH(x + w * 0.34, y - h * 0.55, w * 0.32, h * 0.16),
      _yellowStripePaint,
    );
    canvas.drawRect(Rect.fromLTWH(x, y - 3, w, 3), _yellowPaint);
  }

  void _drawRoadBarrier(Canvas canvas, double x, double y, double w, double h) {
    canvas.drawRect(
      Rect.fromLTWH(x, y - h, w, h * 0.55),
      _barrierPaint,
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
  }

  void _drawConstructionFencing(Canvas canvas, double x, double y, double w, double h) {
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
    // Stripe
    canvas.drawLine(Offset(x + 10, y - h * 0.3), Offset(x + w - 10, y - h * 0.3), _barrierStripePaint);
    // Mesh
    final meshPaint = Paint()
      ..color = const Color(0x2278909C)
      ..strokeWidth = 0.7;
    for (double mx = x + 10; mx < x + w; mx += 22) {
      canvas.drawLine(Offset(mx, y - h), Offset(mx, y), meshPaint);
    }
  }

  void _drawWarningSign(Canvas canvas, double x, double y, double w, double h) {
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
  }

  void _drawConcretePipe(Canvas canvas, double x, double y, double w, double h) {
    // Stacked pipe sections (visual only — never excavatable).
    canvas.drawRect(Rect.fromLTWH(x, y - 14, w, 14), _pipePaint);
    canvas.drawRect(Rect.fromLTWH(x + 6, y - 26, w - 12, 12), _pipePaint);
    canvas.drawRect(Rect.fromLTWH(x, y - 14, w, 3), _pipeDarkPaint);
    canvas.drawRect(
      Rect.fromLTWH(x + 6, y - 26, w - 12, 3),
      _pipeDarkPaint,
    );
  }

  void _drawRebarBundle(Canvas canvas, double x, double y, double w, double h) {
    for (int i = 0; i < 4; i++) {
      final ry = y - 4 - i * 5.0;
      canvas.drawLine(Offset(x, ry), Offset(x + w, ry), _steelPaint);
    }
    canvas.drawRect(
      Rect.fromLTWH(x + w * 0.3, y - h, 3, h),
      _steelDarkPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(x + w * 0.65, y - h, 3, h),
      _steelDarkPaint,
    );
  }

  void _drawBrickPallet(Canvas canvas, double x, double y, double w, double h) {
    // Pallet with wrapped blocks.
    canvas.drawRect(Rect.fromLTWH(x, y - 6, w, 6), _woodPaint);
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
  }

  void _drawWoodenPallet(Canvas canvas, double x, double y, double w, double h) {
    canvas.drawRect(Rect.fromLTWH(x, y - 6, w, 6), _woodPaint);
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
  }

  void _drawMaterialStack(Canvas canvas, double x, double y, double w, double h) {
    // Stack of blocks.
    final rows = 3;
    final rowH = h / rows;
    for (int r = 0; r < rows; r++) {
      canvas.drawRect(
        Rect.fromLTWH(x, y - rowH * (r + 1), w, rowH - 2),
        r.isEven ? _concretePaint : _concreteDarkPaint,
      );
    }
    canvas.drawLine(
      Offset(x + w * 0.5, y - h),
      Offset(x + w * 0.5, y),
      _concreteDarkPaint,
    );
    // Brick joint lines
    canvas.drawLine(
      Offset(x + w * 0.25, y - h),
      Offset(x + w * 0.25, y),
      _brickDarkPaint,
    );
    canvas.drawLine(
      Offset(x + w * 0.75, y - h),
      Offset(x + w * 0.75, y),
      _brickDarkPaint,
    );
  }

  void _drawSmallRock(Canvas canvas, double x, double y, double w, double h) {
    // Random-looking rock shape using deterministic seed-like placement.
    canvas.drawCircle(Offset(x + w * 0.5, y - h * 0.5), w * 0.4, _rubblePaint);
    canvas.drawCircle(
      Offset(x + w * 0.3, y - h * 0.6),
      w * 0.15,
      _rubbleDarkPaint,
    );
    canvas.drawCircle(
      Offset(x + w * 0.7, y - h * 0.6),
      w * 0.15,
      _rubbleDarkPaint,
    );
  }

  void _drawConcreteRubble(Canvas canvas, double x, double y, double w, double h) {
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
  }

  void _drawDebrisPile(Canvas canvas, double x, double y, double w, double h) {
    final pile = Path()
      ..moveTo(x, y)
      ..quadraticBezierTo(x + w * 0.5, y - h * 1.8, x + w, y)
      ..close();
    canvas.drawPath(pile, _rubbleDarkPaint);
    // Deterministic chunks on the pile surface.
    int s = 1;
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
        i.isEven ? _rubblePaint : _debrisPaint,
      );
    }
    // Broken slab on top.
    canvas.drawRect(
      Rect.fromLTWH(x + w * 0.38, y - h - 6, w * 0.3, 7),
      _concretePaint,
    );
  }

  void _drawBrokenConcrete(Canvas canvas, double x, double y, double w, double h) {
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
  }

  void _drawSmallConstructionSign(Canvas canvas, double x, double y, double w, double h) {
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
  }

  void _drawWorkLight(Canvas canvas, double x, double y, double w, double h) {
    // Simple work light silhouette
    canvas.drawCircle(Offset(x + w * 0.5, y - h * 0.5), w * 0.3, _steelPaint);
    canvas.drawCircle(
      Offset(x + w * 0.5, y - h * 0.5),
      w * 0.3,
      Paint()..color = const Color(0xFFFFE9A8)..style = PaintingStyle.stroke..strokeWidth = 2.0,
    );
  }

  void _drawMaterialContainer(Canvas canvas, double x, double y, double w, double h) {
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
  }

  void _drawStaticMachinery(Canvas canvas, double x, double y, double w, double h) {
    // Simple machinery silhouette - compact base with vertical element
    canvas.drawRect(
      Rect.fromLTWH(x + w * 0.2, y - h * 0.7, w * 0.6, h * 0.7),
      _steelPaint,
    );
    canvas.drawRect(
      Rect.fromLTWH(x + w * 0.35, y - h * 0.5, w * 0.3, h * 0.5),
      _steelDarkPaint,
    );
    canvas.drawLine(
      Offset(x + w * 0.5, y - h * 0.7),
      Offset(x + w * 0.5, y),
      _steelDarkPaint,
    );
  }

  @override
  void onRemove() {
    // No image/Paint resources are owned per-instance (paints are static and
    // shared); dropping the cached culled list is the complete disposal.
    _cached = const [];
    super.onRemove();
  }
}