import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';
import 'excavator_bucket_soil.dart';

/// Undercarriage and crawler tracks component for excavator.
///
/// Animates track grousers/cleats, rear drive sprocket, front idler wheel, and
/// visible carrier/bottom rollers deterministically from ground travel distance
/// without distorting or rotating the underlying undercarriage sprite.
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

  double _trackDistancePx = 0.0;
  double _currentBeltSpeedPx = 0.0;
  double _sprocketAngleRad = 0.0;
  double _rollerAngleRad = 0.0;

  double get trackDistancePx => _trackDistancePx;
  double get currentBeltSpeedPx => _currentBeltSpeedPx;
  double get sprocketAngleRad => _sprocketAngleRad;
  double get rollerAngleRad => _rollerAngleRad;

  /// Normalized belt phase in `[0.0, 1.0)` wrapping cleanly across grouser pitch.
  double get beltPhaseNormalized {
    final pitch = math.max(8.0, size.x * 0.055);
    final mod = _trackDistancePx % pitch;
    return (mod < 0 ? mod + pitch : mod) / pitch;
  }

  // Reusable paints (allocated once, zero per-frame Paint creation)
  static final Paint _shoePadPaint = Paint()
    ..color = const Color(0xFF1F2A30).withAlpha(185)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.butt;
  static final Paint _cleatDarkPaint = Paint()
    ..color = const Color(0xFF141B20).withAlpha(215)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _cleatHighlightPaint = Paint()
    ..color = const Color(0xFF90A4AE).withAlpha(170)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;
  static final Paint _hubRingPaint = Paint()
    ..color = const Color(0xFF37474F).withAlpha(165)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  static final Paint _hubSpokePaint = Paint()
    ..color = const Color(0xFF263238).withAlpha(205)
    ..strokeWidth = 1.7
    ..strokeCap = StrokeCap.round;
  static final Paint _hubLugPaint = Paint()
    ..color = const Color(0xFFB0BEC5).withAlpha(195);
  static final Paint _rollerMarkPaint = Paint()
    ..color = const Color(0xFFECEFF1).withAlpha(180)
    ..strokeWidth = 1.4
    ..strokeCap = StrokeCap.round;

  static const List<double> _lowerRollerNormX = [
    0.258,
    0.348,
    0.448,
    0.548,
    0.648,
    0.745,
  ];
  static const List<double> _carrierRollerNormX = [0.388, 0.610];

  /// Advances belt phase and sprocket/roller rotation from horizontal world movement.
  void advanceTrack(double deltaWorldX, {double dt = 0.0}) {
    if (!deltaWorldX.isFinite || deltaWorldX.abs() <= 1e-7) {
      _currentBeltSpeedPx = 0.0;
      return;
    }
    _trackDistancePx += deltaWorldX;
    _currentBeltSpeedPx = dt > 1e-5 ? (deltaWorldX / dt) : deltaWorldX;

    final h = math.max(24.0, size.y);
    final sprocketRadius = math.max(6.0, h * 0.25);
    final rollerRadius = math.max(3.0, h * 0.075);
    _sprocketAngleRad += deltaWorldX / sprocketRadius;
    _rollerAngleRad += deltaWorldX / rollerRadius;
  }

  /// Stops belt speed readout while preserving current physical belt phase.
  void stopTrackMotion() {
    _currentBeltSpeedPx = 0.0;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (sprite != null) {
      sprite!.render(canvas, size: size);
      _renderRealTrackAnimation(canvas);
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

    _renderTrackLoopCleats(
      canvas,
      leftCx: 18.0,
      rightCx: math.max(24.0, size.x - 18.0),
      centerY: size.y * 0.5,
      loopRadius: math.max(6.0, size.y * 0.44),
      cleatThickness: 3.0,
      cleatHalfLen: 3.0,
    );

    // Rollers / Wheels with rotating lug marks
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
      _drawRotatingWheelSpokes(
        canvas,
        cx: cx,
        cy: cy,
        radius: 8.5,
        angle: _sprocketAngleRad,
        spokeCount: 3,
      );
    }
  }

  void _renderRealTrackAnimation(Canvas canvas) {
    final w = size.x;
    final h = size.y;
    if (w <= 0 || h <= 0) return;

    // 1. Rear drive sprocket rotation (left wheel in side-view undercarriage PNG)
    _drawRotatingWheelSpokes(
      canvas,
      cx: w * 0.094,
      cy: h * 0.575,
      radius: h * 0.22,
      angle: _sprocketAngleRad,
      spokeCount: 6,
    );

    // 2. Front idler wheel rotation (right wheel in side-view undercarriage PNG)
    _drawRotatingWheelSpokes(
      canvas,
      cx: w * 0.903,
      cy: h * 0.565,
      radius: h * 0.20,
      angle: _sprocketAngleRad * 1.04,
      spokeCount: 4,
    );

    // 3. Six visible bottom track rollers + two upper carrier rollers
    final lowerR = h * 0.068;
    for (final nx in _lowerRollerNormX) {
      _drawRollerMarker(canvas, cx: w * nx, cy: h * 0.775, radius: lowerR);
    }
    final carrierR = h * 0.052;
    for (final nx in _carrierRollerNormX) {
      _drawRollerMarker(canvas, cx: w * nx, cy: h * 0.315, radius: carrierR);
    }

    // 4. Continuous perimeter track grouser cleats moving along the belt loop
    _renderTrackLoopCleats(
      canvas,
      leftCx: w * 0.095,
      rightCx: w * 0.903,
      centerY: h * 0.565,
      loopRadius: h * 0.355,
      cleatThickness: math.max(1.8, h * 0.036),
      cleatHalfLen: math.max(2.4, h * 0.048),
    );
  }

  void _drawRotatingWheelSpokes(
    Canvas canvas, {
    required double cx,
    required double cy,
    required double radius,
    required double angle,
    required int spokeCount,
  }) {
    canvas.drawCircle(Offset(cx, cy), radius * 0.72, _hubRingPaint);
    final step = (2.0 * math.pi) / spokeCount;
    for (int i = 0; i < spokeCount; i++) {
      final a = angle + i * step;
      final cosA = math.cos(a);
      final sinA = math.sin(a);
      canvas.drawLine(
        Offset(cx + cosA * radius * 0.30, cy + sinA * radius * 0.30),
        Offset(cx + cosA * radius * 0.88, cy + sinA * radius * 0.88),
        _hubSpokePaint,
      );
      canvas.drawCircle(
        Offset(cx + cosA * radius * 0.72, cy + sinA * radius * 0.72),
        math.max(1.1, radius * 0.12),
        _hubLugPaint,
      );
    }
    canvas.drawCircle(
      Offset(cx, cy),
      math.max(1.4, radius * 0.14),
      _hubLugPaint,
    );
  }

  void _drawRollerMarker(
    Canvas canvas, {
    required double cx,
    required double cy,
    required double radius,
  }) {
    final cosR = math.cos(_rollerAngleRad);
    final sinR = math.sin(_rollerAngleRad);
    canvas.drawLine(
      Offset(cx - cosR * radius * 0.7, cy - sinR * radius * 0.7),
      Offset(cx + cosR * radius * 0.7, cy + sinR * radius * 0.7),
      _rollerMarkPaint,
    );
    canvas.drawCircle(
      Offset(cx + cosR * radius * 0.65, cy + sinR * radius * 0.65),
      math.max(1.0, radius * 0.28),
      _hubLugPaint,
    );
  }

  void _renderTrackLoopCleats(
    Canvas canvas, {
    required double leftCx,
    required double rightCx,
    required double centerY,
    required double loopRadius,
    required double cleatThickness,
    required double cleatHalfLen,
  }) {
    final straightLen = math.max(10.0, rightCx - leftCx);
    final arcLen = math.pi * loopRadius;
    final perimeter = 2.0 * straightLen + 2.0 * arcLen;
    if (perimeter <= 1.0) return;

    const cleatCount = 34;
    final spacing = perimeter / cleatCount;
    _shoePadPaint.strokeWidth = cleatThickness * 2.25;
    _cleatDarkPaint.strokeWidth = cleatThickness * 1.45;
    _cleatHighlightPaint.strokeWidth = cleatThickness * 0.85;

    // Positive vehicle travel moves top track forward (+) and bottom track backward (-)
    // relative to undercarriage, matching zero-slip contact with the earth.
    final phaseShift = _trackDistancePx % perimeter;

    for (int i = 0; i < cleatCount; i++) {
      var s = (i * spacing + phaseShift) % perimeter;
      if (s < 0) s += perimeter;

      late double px, py, nx, ny;
      if (s < straightLen) {
        // Top straight run: moving right -> outward normal is (0, -1)
        px = leftCx + s;
        py = centerY - loopRadius;
        nx = 0.0;
        ny = -1.0;
      } else if (s < straightLen + arcLen) {
        // Right idler semi-circle: -pi/2 -> +pi/2
        final a = -math.pi * 0.5 + (s - straightLen) / loopRadius;
        nx = math.cos(a);
        ny = math.sin(a);
        px = rightCx + nx * loopRadius;
        py = centerY + ny * loopRadius;
      } else if (s < 2.0 * straightLen + arcLen) {
        // Bottom ground-contact run: moving left -> outward normal is (0, +1)
        final u = s - (straightLen + arcLen);
        px = rightCx - u;
        py = centerY + loopRadius;
        nx = 0.0;
        ny = 1.0;
      } else {
        // Left drive sprocket semi-circle: +pi/2 -> +3*pi/2
        final u = s - (2.0 * straightLen + arcLen);
        final a = math.pi * 0.5 + u / loopRadius;
        nx = math.cos(a);
        ny = math.sin(a);
        px = leftCx + nx * loopRadius;
        py = centerY + ny * loopRadius;
      }

      // Tangential track shoe base plate anchored onto the crawler belt contour.
      final tx = -ny;
      final ty = nx;
      final padHalfSpan = spacing * 0.36;
      canvas.drawLine(
        Offset(px - tx * padHalfSpan, py - ty * padHalfSpan),
        Offset(px + tx * padHalfSpan, py + ty * padHalfSpan),
        _shoePadPaint,
      );

      final inner = Offset(px - nx * cleatHalfLen * 0.55, py - ny * cleatHalfLen * 0.55);
      final outer = Offset(px + nx * cleatHalfLen * 0.78, py + ny * cleatHalfLen * 0.78);
      canvas.drawLine(inner, outer, _cleatDarkPaint);
      canvas.drawLine(
        Offset(px + nx * 0.5, py + ny * 0.5),
        outer,
        _cleatHighlightPaint,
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
    this.fixedProceduralBarrelLength,
    this.barrelColor = const Color(0xFFEF6C00),
    this.drawEndPins = true,
    double? initialExtensionLength,
    super.priority = 5,
  })  : extensionLength = initialExtensionLength ?? (size?.x ?? 55.0),
        super(
          size: size ?? Vector2(55, 11),
          anchor: Anchor.centerLeft,
        );

  final Sprite? barrelSprite;
  final Sprite? pistonRodSprite;
  final Vector2? barrelRenderSize;
  final Vector2? rodRenderSize;
  final double barrelBasePivotNormX;
  final double barrelBasePivotNormY;
  final double rodTipPivotNormX;
  final double rodTipPivotNormY;
  final double? fixedProceduralBarrelLength;
  final Color barrelColor;
  final bool drawEndPins;

  /// Current center-to-center distance between cylinder base pin and target pin.
  double extensionLength;

  static final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF1C252B)
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.6;
  static final Paint _rodBodyPaint = Paint()..color = const Color(0xFFCFD8DC);
  static final Paint _rodHighlightPaint = Paint()
    ..color = const Color(0xFFFFFFFF).withAlpha(210);
  static final Paint _glandCollarPaint = Paint()
    ..color = const Color(0xFF37474F);
  static final Paint _pinOuterPaint = Paint()..color = const Color(0xFF263238);
  static final Paint _pinInnerPaint = Paint()..color = const Color(0xFFB0BEC5);
  static final Paint _barrelFillPaint = Paint();

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    final axisY = size.y * 0.5;
    final targetDist = math.max(12.0, extensionLength);

    if (barrelSprite != null && pistonRodSprite != null) {
      final bSize = barrelRenderSize ?? size;
      final rSize = rodRenderSize ?? Vector2(size.x * 0.85, size.y * 0.53);
      final barrelGlandX = bSize.x * (0.985 - barrelBasePivotNormX);
      final rodPosX = targetDist - rSize.x * rodTipPivotNormX;

      // Guarantee continuous chrome rod overlap even under extreme poses (zero gap).
      if (rodPosX > barrelGlandX - 4.0) {
        final sleeveHalfH = math.max(1.8, rSize.y * 0.28);
        canvas.drawRect(
          Rect.fromLTRB(
            barrelGlandX - 4.0,
            axisY - sleeveHalfH,
            rodPosX + rSize.x * 0.14,
            axisY + sleeveHalfH,
          ),
          _rodBodyPaint,
        );
      }

      // Render chrome piston rod behind barrel, pinning its outer clevis eye
      // directly onto the moving target joint at x = targetDist.
      final rodPos = Vector2(
        rodPosX,
        axisY - rSize.y * rodTipPivotNormY,
      );
      pistonRodSprite!.render(canvas, position: rodPos, size: rSize);

      // Render orange barrel housing anchored cleanly at rear clevis pin (0, axisY).
      final barrelPos = Vector2(
        -bSize.x * barrelBasePivotNormX,
        axisY - bSize.y * barrelBasePivotNormY,
      );
      barrelSprite!.render(canvas, position: barrelPos, size: bSize);

      if (drawEndPins) {
        _drawClevisPin(canvas, 0.0, axisY, math.max(2.2, bSize.y * 0.16));
        _drawClevisPin(canvas, targetDist, axisY, math.max(2.0, rSize.y * 0.24));
      }
      return;
    }

    // Procedural cylinder: constant-length industrial barrel + telescoping chrome rod
    final h = math.max(6.0, size.y);
    final fixedBarrelLen = (fixedProceduralBarrelLength ?? (size.x * 0.58))
        .clamp(16.0, math.max(18.0, targetDist - 6.0))
        .toDouble();
    final barrelHalfH = h * 0.42;
    final rodHalfH = math.max(1.5, h * 0.22);

    // Chrome piston rod sliding inside the fixed barrel out to targetDist
    final rodStart = math.max(4.0, fixedBarrelLen - 6.0);
    final rodRect = Rect.fromLTRB(
      rodStart,
      axisY - rodHalfH,
      targetDist,
      axisY + rodHalfH,
    );
    canvas.drawRect(rodRect, _rodBodyPaint);
    canvas.drawRect(
      Rect.fromLTRB(
        rodStart,
        axisY - rodHalfH * 0.65,
        targetDist,
        axisY - rodHalfH * 0.10,
      ),
      _rodHighlightPaint,
    );
    canvas.drawRect(rodRect, _outlinePaint);

    // Fixed-length cylinder barrel + gland collar cap
    final barrelRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        -barrelHalfH * 0.7,
        axisY - barrelHalfH,
        fixedBarrelLen,
        axisY + barrelHalfH,
      ),
      Radius.circular(barrelHalfH * 0.4),
    );
    canvas.drawRRect(barrelRect, _barrelFillPaint..color = barrelColor);
    canvas.drawRRect(barrelRect, _outlinePaint);

    final collarRect = RRect.fromRectAndRadius(
      Rect.fromLTRB(
        fixedBarrelLen - 5.0,
        axisY - barrelHalfH * 1.15,
        fixedBarrelLen + 1.5,
        axisY + barrelHalfH * 1.15,
      ),
      const Radius.circular(1.5),
    );
    canvas.drawRRect(collarRect, _glandCollarPaint);
    canvas.drawRRect(collarRect, _outlinePaint);

    if (drawEndPins) {
      _drawClevisPin(canvas, 0.0, axisY, math.max(2.2, barrelHalfH * 0.52));
      _drawClevisPin(canvas, targetDist, axisY, math.max(2.0, rodHalfH * 0.85));
    }
  }

  void _drawClevisPin(Canvas canvas, double x, double y, double radius) {
    canvas.drawCircle(Offset(x, y), radius + 1.0, _pinOuterPaint);
    canvas.drawCircle(Offset(x, y), radius * 0.68, _pinInnerPaint);
  }
}

/// Renders the steel four-bar H-linkage bell-crank, dogbone connecting link,
/// and fixed cylinder shoulder bracket connecting stick -> bucket clevis pins.
class ExcavatorBucketLinkage extends PositionComponent {
  ExcavatorBucketLinkage({
    required this.stickPivotLocal,
    required this.stickTailLugLocal,
    required this.rockerPivotLocal,
    super.priority = 7,
  }) : super(position: Vector2.zero());

  final Vector2 stickPivotLocal;
  final Vector2 stickTailLugLocal;
  final Vector2 rockerPivotLocal;

  Vector2 rockerTipLocal = Vector2.zero();
  Vector2 bucketLinkPinLocal = Vector2.zero();

  static final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF1C252B)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  static final Paint _rockerFillPaint = Paint()
    ..color = const Color(0xFF455A64)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  static final Paint _dogboneFillPaint = Paint()
    ..color = const Color(0xFF607D8B)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  static final Paint _tailBracketPaint = Paint()
    ..color = const Color(0xFFE68A00)
    ..strokeCap = StrokeCap.round
    ..style = PaintingStyle.stroke;
  static final Paint _pinDarkPaint = Paint()..color = const Color(0xFF1C252B);
  static final Paint _pinCenterPaint = Paint()..color = const Color(0xFFB0BEC5);

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    // 1. Fixed dark-steel/orange tail lug extending cleanly behind stick boom_joint
    //    so the stick hydraulic cylinder clevis eye bolts solidly to steel.
    _outlinePaint.strokeWidth = 7.4;
    _tailBracketPaint.strokeWidth = 4.6;
    canvas.drawLine(
      Offset(stickPivotLocal.x, stickPivotLocal.y),
      Offset(stickTailLugLocal.x, stickTailLugLocal.y),
      _outlinePaint,
    );
    canvas.drawLine(
      Offset(stickPivotLocal.x, stickPivotLocal.y),
      Offset(stickTailLugLocal.x, stickTailLugLocal.y),
      _tailBracketPaint,
    );
    _drawPin(canvas, stickTailLugLocal, 2.3);

    // 2. Dogbone connecting link (rockerTip -> bucket.link_pin)
    _outlinePaint.strokeWidth = 5.4;
    _dogboneFillPaint.strokeWidth = 3.0;
    canvas.drawLine(
      Offset(rockerTipLocal.x, rockerTipLocal.y),
      Offset(bucketLinkPinLocal.x, bucketLinkPinLocal.y),
      _outlinePaint,
    );
    canvas.drawLine(
      Offset(rockerTipLocal.x, rockerTipLocal.y),
      Offset(bucketLinkPinLocal.x, bucketLinkPinLocal.y),
      _dogboneFillPaint,
    );

    // 3. Rocker H-link bell-crank (stick rocker lug -> rockerTip)
    _outlinePaint.strokeWidth = 6.4;
    _rockerFillPaint.strokeWidth = 3.6;
    canvas.drawLine(
      Offset(rockerPivotLocal.x, rockerPivotLocal.y),
      Offset(rockerTipLocal.x, rockerTipLocal.y),
      _outlinePaint,
    );
    canvas.drawLine(
      Offset(rockerPivotLocal.x, rockerPivotLocal.y),
      Offset(rockerTipLocal.x, rockerTipLocal.y),
      _rockerFillPaint,
    );

    // Bolt pins at all linkage joints
    _drawPin(canvas, rockerPivotLocal, 2.4);
    _drawPin(canvas, rockerTipLocal, 2.5);
    _drawPin(canvas, bucketLinkPinLocal, 2.3);
  }

  void _drawPin(Canvas canvas, Vector2 pt, double r) {
    canvas.drawCircle(Offset(pt.x, pt.y), r + 1.0, _pinDarkPaint);
    canvas.drawCircle(Offset(pt.x, pt.y), r * 0.65, _pinCenterPaint);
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
  bool isActivelyDumping = false;
  double worldTiltRad = 0.0;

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
      if (isActivelyDumping) {
        _renderPourStream(canvas, fill);
      }
    }
  }

  static final Paint _pourStreamPaint = Paint()
    ..color = const Color(0xFF6D4C41).withAlpha(215)
    ..style = PaintingStyle.stroke
    ..strokeCap = StrokeCap.round;

  void _renderPourStream(Canvas canvas, double fill) {
    _ensureCavityPath();
    final bounds = _cachedCavityBounds;
    if (bounds.isEmpty) return;
    _pourStreamPaint.strokeWidth = 2.6 + fill * 3.4;
    final mouth = Offset(bounds.left + bounds.width * 0.25, bounds.bottom - 1.0);
    canvas.drawLine(
      mouth,
      Offset(mouth.dx - 2.0, mouth.dy + 14.0 + fill * 8.0),
      _pourStreamPaint,
    );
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
    final crestLift = clampedFill >= 0.99 ? 0.0 : 2.6 * clampedFill;
    // Gravity tilt shifts the visible free topsoil crest slightly during bucket curl/dump.
    final tiltSkew = math.sin(worldTiltRad).clamp(-0.6, 0.6) *
        math.min(5.0, fillHeight * 0.22);
    final leftTopY = fillTop + crestLift - tiltSkew;
    final rightTopY = fillTop + crestLift + tiltSkew;
    final crestPeakY = fillTop - crestLift;

    canvas.save();
    canvas.clipPath(cavity);

    final fillPath = Path()
      ..moveTo(left, fillBottom)
      ..lineTo(left, leftTopY)
      ..quadraticBezierTo(centerX, crestPeakY, right, rightTopY)
      ..lineTo(right, fillBottom)
      ..close();
    canvas.drawPath(fillPath, _soilBasePaint);

    // Deeper shaded lower soil layer inside the bowl
    final deepTop = fillBottom - fillHeight * 0.42;
    canvas.drawRect(
      Rect.fromLTRB(left, deepTop, right, fillBottom),
      _soilDeepPaint,
    );

    // Deterministic soil clod & pebble specks inside filled region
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
      ..moveTo(left, leftTopY)
      ..quadraticBezierTo(centerX, crestPeakY, right, rightTopY);
    canvas.drawPath(rimPath, _soilRimPaint);

    canvas.restore();
  }
}
