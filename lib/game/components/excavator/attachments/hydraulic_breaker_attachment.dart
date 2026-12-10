import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'excavator_attachment.dart';
import 'excavator_attachment_definition.dart';

/// Hydraulic breaker attachment for percussive impact breaking of obstacle rubble.
class HydraulicBreakerAttachment extends ExcavatorAttachment {
  HydraulicBreakerAttachment({
    super.position,
    Vector2? size,
    Anchor? anchor,
  }) : super(
          definition: ExcavatorAttachmentDefinition.hydraulicBreakerDef,
          size: size ?? Vector2(50, 22),
          anchor: anchor ?? Anchor.topLeft,
        );

  bool isBreakerActive = false;
  double _impactAnimTimer = 0.0;
  double _chiselOffsetPx = 0.0;

  static final Paint _bodyPaint = Paint()..color = const Color(0xFF37474F);
  static final Paint _bodyDarkPaint = Paint()..color = const Color(0xFF263238);
  static final Paint _chiselPaint = Paint()..color = const Color(0xFFCFD8DC);
  static final Paint _bracketPaint = Paint()..color = const Color(0xFFFFB300);
  static final Paint _hosePaint = Paint()
    ..color = const Color(0xFF101010)
    ..strokeWidth = 2.5
    ..style = PaintingStyle.stroke;
  static final Paint _sparkPaint = Paint()..color = Colors.amberAccent;

  @override
  void onActionStarted() {
    isBreakerActive = true;
  }

  @override
  void onActionStopped() {
    isBreakerActive = false;
  }

  /// Triggers a percussive impact stroke animation.
  void triggerImpactStroke() {
    _impactAnimTimer = 0.25;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_impactAnimTimer > 0.0) {
      _impactAnimTimer = math.max(0.0, _impactAnimTimer - dt);
      _chiselOffsetPx = math.sin(_impactAnimTimer * math.pi * 20.0) * 4.0;
    } else {
      _chiselOffsetPx = 0.0;
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final w = size.x;
    final h = size.y;

    // 1. Mounting bracket at wrist pin
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, 14, h),
        const Radius.circular(3),
      ),
      _bracketPaint,
    );

    // 2. Hydraulic Breaker main housing body
    final bodyRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(12, 2, w * 0.55, h - 4),
      const Radius.circular(4),
    );
    canvas.drawRRect(bodyRect, _bodyPaint);
    canvas.drawRect(
      Rect.fromLTWH(16, 4, w * 0.45, 3),
      _bodyDarkPaint,
    );

    // 3. Hydraulic hoses connecting bracket to housing
    final hosePath = Path()
      ..moveTo(4, 2)
      ..cubicTo(8, -6, 18, -4, 22, 2);
    canvas.drawPath(hosePath, _hosePaint);

    // 4. Reciprocating chisel point extending from housing
    final chiselX = 12 + w * 0.55 + _chiselOffsetPx;
    final chiselPath = Path()
      ..moveTo(chiselX, h * 0.3)
      ..lineTo(chiselX + 16, h * 0.5)
      ..lineTo(chiselX, h * 0.7)
      ..close();
    canvas.drawPath(chiselPath, _chiselPaint);

    // 5. Impact spark/flash overlay & percussive dust particles when percussive impact is firing
    if (_impactAnimTimer > 0.0) {
      final sparkCenter = Offset(chiselX + 16, h * 0.5);
      canvas.drawCircle(sparkCenter, 8.0 * (_impactAnimTimer / 0.25), _sparkPaint);
      final dustPaint = Paint()..color = Colors.white70;
      for (int i = 0; i < 5; i++) {
        final angle = (i * 0.4) - 0.8;
        final dist = 14.0 * (1.0 - _impactAnimTimer / 0.25);
        final px = sparkCenter.dx + math.cos(angle) * dist;
        final py = sparkCenter.dy + math.sin(angle) * dist;
        canvas.drawCircle(Offset(px, py), 2.5, dustPaint);
      }
    }
  }
}
