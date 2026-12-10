import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';

import 'excavator_attachment.dart';
import 'excavator_attachment_definition.dart';

/// Articulated dual-jaw grapple attachment for grabbing, carrying, and placing materials.
class GrappleAttachment extends ExcavatorAttachment {
  GrappleAttachment({
    super.position,
    Vector2? size,
    Anchor? anchor,
  }) : super(
          definition: ExcavatorAttachmentDefinition.grappleDef,
          size: size ?? Vector2(46, 32),
          anchor: anchor ?? Anchor.topLeft,
        );

  /// Jaw opening ratio: 0.0 = clamped shut, 1.0 = fully open.
  double jawOpeningRatio = 0.5;

  /// Optional ID of the currently clamped material item.
  String? carriedObjectId;

  /// Optional type of the currently clamped material item.
  String? carriedObjectType;

  bool get isClamped => jawOpeningRatio < 0.25;
  bool get isCarrying => carriedObjectId != null;

  static final Paint _framePaint = Paint()..color = const Color(0xFF37474F);
  static final Paint _bracketPaint = Paint()..color = const Color(0xFFFFB300);
  static final Paint _jawPaint = Paint()..color = const Color(0xFF546E7A);
  static final Paint _jawEdgePaint = Paint()
    ..color = const Color(0xFF263238)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;
  static final Paint _payloadPaint = Paint()..color = const Color(0xFF8D6E63);

  /// Smoothly animates jaw opening / closing toward target ratio.
  void setTargetJawOpening(double targetRatio, double dt) {
    final speed = 4.0;
    if (jawOpeningRatio < targetRatio) {
      jawOpeningRatio = math.min(targetRatio, jawOpeningRatio + speed * dt);
    } else if (jawOpeningRatio > targetRatio) {
      jawOpeningRatio = math.max(targetRatio, jawOpeningRatio - speed * dt);
    }
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final w = size.x;
    final h = size.y;

    // 1. Mounting bracket
    canvas.drawRRect(
      RRect.fromRectAndRadius(
        Rect.fromLTWH(0, 0, 12, h * 0.5),
        const Radius.circular(3),
      ),
      _bracketPaint,
    );

    // 2. Grapple main pivot housing
    canvas.drawCircle(Offset(14, h * 0.4), 8.0, _framePaint);

    // 3. Articulated Jaws
    // Upper Jaw rotation (spreads upward when open)
    final upperAngle = -0.15 - jawOpeningRatio * 0.45;
    canvas.save();
    canvas.translate(14, h * 0.4);
    canvas.rotate(upperAngle);
    final upperJawPath = Path()
      ..moveTo(0, -4)
      ..lineTo(w * 0.6, -10)
      ..lineTo(w * 0.75, 2)
      ..lineTo(w * 0.4, 2)
      ..close();
    canvas.drawPath(upperJawPath, _jawPaint);
    canvas.drawPath(upperJawPath, _jawEdgePaint);
    canvas.restore();

    // Lower Jaw rotation (spreads downward when open)
    final lowerAngle = 0.15 + jawOpeningRatio * 0.45;
    canvas.save();
    canvas.translate(14, h * 0.4);
    canvas.rotate(lowerAngle);
    final lowerJawPath = Path()
      ..moveTo(0, 4)
      ..lineTo(w * 0.6, 10)
      ..lineTo(w * 0.75, -2)
      ..lineTo(w * 0.4, -2)
      ..close();
    canvas.drawPath(lowerJawPath, _jawPaint);
    canvas.drawPath(lowerJawPath, _jawEdgePaint);
    canvas.restore();

    // 4. Carried object rendering clamped in jaws with visual grip confirmation
    if (carriedObjectId != null) {
      final payloadRect = RRect.fromRectAndRadius(
        Rect.fromLTWH(w * 0.4, h * 0.2, 20, 18),
        const Radius.circular(3),
      );
      canvas.drawRRect(payloadRect, _payloadPaint);
      final clampGlowPaint = Paint()
        ..color = Colors.lightGreenAccent
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1.5;
      canvas.drawRRect(payloadRect, clampGlowPaint);
    }
  }
}
