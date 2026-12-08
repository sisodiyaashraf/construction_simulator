import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';
import 'excavator_bucket_soil.dart';

/// Undercarriage and crawler tracks component for excavator.
class ExcavatorUndercarriage extends PositionComponent {
  ExcavatorUndercarriage({
    super.position,
    Vector2? size,
    this.sprite,
    Anchor? anchor,
  }) : super(
          size: size ?? Vector2(160, 40),
          anchor: anchor ?? Anchor.bottomCenter,
          priority: 1,
        );

  final Sprite? sprite;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (sprite != null) {
      sprite!.render(canvas, size: size);
      return;
    }

    // Modular scaffolding track rendering
    final trackRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.x, size.y),
      const Radius.circular(12),
    );
    final trackPaint = Paint()..color = const Color(0xFF263238);
    canvas.drawRRect(trackRect, trackPaint);

    final borderPaint = Paint()
      ..color = const Color(0xFF455A64)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3;
    canvas.drawRRect(trackRect, borderPaint);

    // Rollers / Wheels
    final wheelPaint = Paint()..color = const Color(0xFF78909C);
    const count = 4;
    final spacing = (size.x - 40) / (count - 1);
    for (int i = 0; i < count; i++) {
      final cx = 20 + i * spacing;
      final cy = size.y / 2;
      canvas.drawCircle(Offset(cx, cy), 11, wheelPaint);
      canvas.drawCircle(
        Offset(cx, cy),
        4,
        Paint()..color = const Color(0xFF263238),
      );
    }
  }
}

/// Rotating chassis and turntable slew ring component.
class ExcavatorChassis extends PositionComponent {
  ExcavatorChassis({
    super.position,
    Vector2? size,
    this.sprite,
    super.anchor = Anchor.bottomCenter,
  }) : super(
          size: size ?? Vector2(120, 14),
          priority: 2,
        );

  final Sprite? sprite;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (sprite != null) {
      sprite!.render(canvas, size: size);
      return;
    }
    final paint = Paint()..color = const Color(0xFF37474F);
    final rect = RRect.fromRectAndRadius(
      Rect.fromLTWH(0, 0, size.x, size.y),
      const Radius.circular(4),
    );
    canvas.drawRRect(rect, paint);
  }
}

/// Operator cabin and engine superstructure component.
class ExcavatorCabin extends PositionComponent {
  ExcavatorCabin({
    super.position,
    Vector2? size,
    this.sprite,
    Anchor? anchor,
  }) : super(
          size: size ?? Vector2(120, 60),
          anchor: anchor ?? Anchor.bottomCenter,
          priority: 3,
        );

  final Sprite? sprite;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (sprite != null) {
      sprite!.render(canvas, size: size);
      return;
    }

    // Main cab
    final cabPaint = Paint()..color = GameConstants.constructionYellow;
    final cabRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(0, 0, size.x, size.y),
      topLeft: const Radius.circular(8),
      topRight: const Radius.circular(16),
      bottomLeft: const Radius.circular(4),
      bottomRight: const Radius.circular(4),
    );
    canvas.drawRRect(cabRect, cabPaint);

    // Rear counterweight
    final weightPaint = Paint()..color = const Color(0xFF37474F);
    canvas.drawRRect(
      RRect.fromRectAndCorners(
        Rect.fromLTWH(0, 0, 32, size.y),
        topLeft: const Radius.circular(8),
        bottomLeft: const Radius.circular(4),
      ),
      weightPaint,
    );

    // Glass window
    final windowPaint = Paint()..color = const Color(0xFF80DEEA);
    final windowRect = RRect.fromRectAndCorners(
      Rect.fromLTWH(size.x - 45, 8, 38, 30),
      topRight: const Radius.circular(10),
    );
    canvas.drawRRect(windowRect, windowPaint);
  }
}

/// Articulated main boom component rotating around its local base pivot.
class ExcavatorBoom extends PositionComponent {
  ExcavatorBoom({
    super.position,
    Vector2? size,
    this.sprite,
    Anchor? anchor,
  }) : super(
          size: size ?? Vector2(95, 20),
          anchor: anchor ?? Anchor.centerLeft,
          priority: 4,
        );

  final Sprite? sprite;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (sprite != null) {
      sprite!.render(canvas, size: size);
      return;
    }

    final paint = Paint()
      ..color = GameConstants.constructionYellow
      ..strokeWidth = 14
      ..strokeCap = StrokeCap.round;
    final border = Paint()
      ..color = const Color(0xFF263238)
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(6, size.y / 2),
      Offset(size.x - 6, size.y / 2),
      border,
    );
    canvas.drawLine(
      Offset(6, size.y / 2),
      Offset(size.x - 6, size.y / 2),
      paint,
    );
  }
}

/// Telescoping hydraulic cylinder component (barrel + chrome rod) for arm actuation.
///
/// Anchors at the barrel base pin ([Anchor.centerLeft] / real clevis pin) and aims
/// along [angle] toward the target joint at [extensionLength] without distorting sprites.
class ExcavatorHydraulicCylinder extends PositionComponent {
  ExcavatorHydraulicCylinder({
    super.position,
    Vector2? size,
    this.barrelSprite,
    this.pistonRodSprite,
    this.barrelRenderSize,
    this.rodRenderSize,
    this.barrelBasePivotNormX = 0.072,
    this.barrelBasePivotNormY = 0.545,
    this.rodTipPivotNormX = 0.946,
    this.rodTipPivotNormY = 0.500,
    double? initialExtensionLength,
  })  : extensionLength = initialExtensionLength ?? (size?.x ?? 55.0),
        super(
          size: size ?? Vector2(55, 11),
          anchor: Anchor.centerLeft,
          priority: 5,
        );

  final Sprite? barrelSprite;
  final Sprite? pistonRodSprite;
  final Vector2? barrelRenderSize;
  final Vector2? rodRenderSize;
  final double barrelBasePivotNormX;
  final double barrelBasePivotNormY;
  final double rodTipPivotNormX;
  final double rodTipPivotNormY;

  /// Current center-to-center distance between cylinder base pin and boom target pin.
  double extensionLength;

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    if (barrelSprite != null && pistonRodSprite != null) {
      final bSize = barrelRenderSize ?? size;
      final rSize = rodRenderSize ?? Vector2(size.x * 0.85, size.y * 0.53);
      final axisY = size.y / 2;

      // Render chrome piston rod behind barrel, pinning its outer clevis eye
      // directly onto the moving target joint at x = extensionLength.
      final rodPos = Vector2(
        extensionLength - rSize.x * rodTipPivotNormX,
        axisY - rSize.y * rodTipPivotNormY,
      );
      pistonRodSprite!.render(canvas, position: rodPos, size: rSize);

      // Render orange barrel housing anchored cleanly at rear clevis pin (0, axisY).
      final barrelPos = Vector2(
        -bSize.x * barrelBasePivotNormX,
        axisY - bSize.y * barrelBasePivotNormY,
      );
      barrelSprite!.render(canvas, position: barrelPos, size: bSize);
      return;
    }

    // Cylinder barrel (fixed housing length procedural fallback)
    final barrelLen = (size.x * 0.58).clamp(16.0, 42.0);
    final barrelPaint = Paint()..color = const Color(0xFF37474F);
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 1, barrelLen, size.y - 2),
        const Radius.circular(2),
      ),
      barrelPaint,
    );

    // Chrome piston rod extending from barrel to attachment pin
    final rodLen = (size.x - barrelLen).clamp(4.0, size.x);
    final rodPaint = Paint()..color = const Color(0xFFECEFF1);
    canvas.drawRect(
      Rect.fromLTWH(barrelLen, 2.5, rodLen, size.y - 5),
      rodPaint,
    );
  }
}

/// Articulated forearm / stick component rotating around its local boom joint.
class ExcavatorStick extends PositionComponent {
  ExcavatorStick({
    super.position,
    Vector2? size,
    this.sprite,
    Anchor? anchor,
  }) : super(
          size: size ?? Vector2(85, 16),
          anchor: anchor ?? Anchor.centerLeft,
          priority: 6,
        );

  final Sprite? sprite;

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (sprite != null) {
      sprite!.render(canvas, size: size);
      return;
    }

    final paint = Paint()
      ..color = GameConstants.constructionYellow
      ..strokeWidth = 11
      ..strokeCap = StrokeCap.round;
    final border = Paint()
      ..color = const Color(0xFF263238)
      ..strokeWidth = 13
      ..strokeCap = StrokeCap.round;

    canvas.drawLine(
      Offset(5, size.y / 2),
      Offset(size.x - 5, size.y / 2),
      border,
    );
    canvas.drawLine(
      Offset(5, size.y / 2),
      Offset(size.x - 5, size.y / 2),
      paint,
    );
  }
}

/// Excavator digging bucket component rotating around its local stick wrist pin.
class ExcavatorBucket extends PositionComponent {
  ExcavatorBucket({
    super.position,
    Vector2? size,
    this.sprite,
    Anchor? anchor,
    this.soilStorage,
    double fillRatio = 0.0,
  })  : _manualFillRatio = fillRatio.clamp(0.0, 1.0),
        super(
          size: size ?? Vector2(40, 35),
          anchor: anchor ?? Anchor.topLeft,
          priority: 7,
        );

  final Sprite? sprite;
  ExcavatorBucketSoil? soilStorage;
  double _manualFillRatio;

  double get fillRatio => soilStorage?.fillRatio ?? _manualFillRatio;
  set fillRatio(double value) => _manualFillRatio = value.clamp(0.0, 1.0);
  bool get hasVisibleSoil => fillRatio > 1e-4;

  Path? _cachedCavityPath;
  Rect _cachedCavityBounds = Rect.zero;
  double _cachedWidth = -1.0;
  double _cachedHeight = -1.0;
  bool _cachedHadSprite = false;

  static const List<Offset> _realInteriorNormPoints = [
    Offset(0.66, 0.31),
    Offset(0.75, 0.29),
    Offset(0.84, 0.44),
    Offset(0.86, 0.60),
    Offset(0.82, 0.76),
    Offset(0.73, 0.85),
    Offset(0.56, 0.88),
    Offset(0.36, 0.84),
    Offset(0.45, 0.66),
    Offset(0.56, 0.48),
  ];

  static const List<Offset> _proceduralInteriorNormPoints = [
    Offset(0.06, 0.14),
    Offset(0.86, 0.44),
    Offset(0.64, 0.90),
    Offset(-0.08, 0.75),
  ];

  static final Paint _soilBasePaint = Paint()..color = const Color(0xFF6D4C41);
  static final Paint _soilDeepPaint = Paint()..color = const Color(0xFF4E342E);
  static final Paint _soilClodPaint = Paint()..color = const Color(0xFF3E2723);
  static final Paint _soilRimPaint = Paint()
    ..color = const Color(0xFF2B1D16)
    ..strokeWidth = 1.4
    ..style = PaintingStyle.stroke;

  void _ensureCavityPath() {
    final hasSprite = sprite != null;
    if (_cachedCavityPath != null &&
        _cachedWidth == size.x &&
        _cachedHeight == size.y &&
        _cachedHadSprite == hasSprite) {
      return;
    }

    final pts =
        hasSprite ? _realInteriorNormPoints : _proceduralInteriorNormPoints;
    final path = Path()
      ..moveTo(pts.first.dx * size.x, pts.first.dy * size.y);
    for (int i = 1; i < pts.length; i++) {
      path.lineTo(pts[i].dx * size.x, pts[i].dy * size.y);
    }
    path.close();

    _cachedCavityPath = path;
    _cachedCavityBounds = path.getBounds();
    _cachedWidth = size.x;
    _cachedHeight = size.y;
    _cachedHadSprite = hasSprite;
  }

  /// Returns the bucket-local interior cavity polygon enclosing soil fill.
  Path getInteriorCavityPath() {
    _ensureCavityPath();
    return _cachedCavityPath!;
  }

  /// Returns the bucket-local bounding rectangle of the soil fill cavity.
  Rect getInteriorCavityBoundsLocal() {
    _ensureCavityPath();
    return _cachedCavityBounds;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (sprite != null) {
      sprite!.render(canvas, size: size);
    } else {
      final bucketPaint = Paint()..color = const Color(0xFF37474F);
      final path = Path()
        ..moveTo(0, 0)
        ..lineTo(size.x, size.y * 0.4)
        ..lineTo(size.x * 0.7, size.y)
        ..lineTo(-size.x * 0.2, size.y * 0.8)
        ..close();
      canvas.drawPath(path, bucketPaint);
    }

    final fill = fillRatio;
    if (fill > 1e-4) {
      _renderSoilFill(canvas, fill);
    }
  }

  void _renderSoilFill(Canvas canvas, double fill) {
    _ensureCavityPath();
    final cavity = _cachedCavityPath!;
    final bounds = _cachedCavityBounds;
    if (bounds.isEmpty) return;

    final clampedFill = fill.clamp(0.0, 1.0);
    final fillBottom = bounds.bottom + 1.0;
    final fillHeight = bounds.height * clampedFill;
    final fillTop = bounds.bottom - fillHeight;
    final left = bounds.left - 1.0;
    final right = bounds.right + 1.0;
    final centerX = bounds.center.dx;
    final crestLift = clampedFill >= 0.99 ? 0.0 : 2.2 * clampedFill;

    canvas.save();
    canvas.clipPath(cavity);

    final fillPath = Path()
      ..moveTo(left, fillBottom)
      ..lineTo(left, fillTop + crestLift)
      ..quadraticBezierTo(centerX, fillTop - crestLift, right, fillTop + crestLift)
      ..lineTo(right, fillBottom)
      ..close();
    canvas.drawPath(fillPath, _soilBasePaint);

    // Deeper shaded lower soil layer inside the bowl
    final deepTop = fillBottom - fillHeight * 0.42;
    canvas.drawRect(
      Rect.fromLTRB(left, deepTop, right, fillBottom),
      _soilDeepPaint,
    );

    // Deterministic soil clod specks inside filled region
    final clod1Y = bounds.bottom - bounds.height * 0.18;
    if (clod1Y >= fillTop + 3.0) {
      canvas.drawCircle(
        Offset(bounds.left + bounds.width * 0.48, clod1Y),
        2.1,
        _soilClodPaint,
      );
    }
    final clod2Y = bounds.bottom - bounds.height * 0.36;
    if (clod2Y >= fillTop + 3.0) {
      canvas.drawCircle(
        Offset(bounds.left + bounds.width * 0.68, clod2Y),
        1.7,
        _soilClodPaint,
      );
    }
    final clod3Y = bounds.bottom - bounds.height * 0.58;
    if (clod3Y >= fillTop + 3.0) {
      canvas.drawCircle(
        Offset(bounds.left + bounds.width * 0.56, clod3Y),
        1.9,
        _soilClodPaint,
      );
    }

    // Crisp cartoon soil crest line
    final rimPath = Path()
      ..moveTo(left, fillTop + crestLift)
      ..quadraticBezierTo(centerX, fillTop - crestLift, right, fillTop + crestLift);
    canvas.drawPath(rimPath, _soilRimPaint);

    canvas.restore();
  }
}
