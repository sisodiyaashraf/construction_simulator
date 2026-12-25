import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';

/// Side-view ground and excavation terrain component.
///
/// When [backdropProvidesGround] is true and no separate [groundSprite] is set,
/// leaves the panoramic scene's native soil strata unobstructed while still
/// providing an optional debug ground-contact line. When a [groundSprite] is
/// provided, tiles it horizontally with aspect preservation (never stretched).
class GroundComponent extends PositionComponent {
  GroundComponent({
    this.groundSprite,
    this.backdropProvidesGround = false,
    this.showGroundContactLine = false,
    super.priority = 2,
  }) : super(
          position: Vector2(
            -GameConstants.logicalWidth / 2,
            GameConstants.groundSurfaceY,
          ),
          size: Vector2(
            GameConstants.logicalWidth,
            GameConstants.groundDepth,
          ),
        );

  final Sprite? groundSprite;
  final bool backdropProvidesGround;
  final bool showGroundContactLine;

  static final Paint _tilePaint = Paint()..filterQuality = FilterQuality.medium;

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final groundRect = Rect.fromLTWH(0, 0, size.x, size.y);

    if (groundSprite != null) {
      final img = groundSprite!.image;
      final tileW =
          size.y * (img.width.toDouble() / img.height.toDouble()).clamp(0.1, 10.0);
      final src = Rect.fromLTWH(0, 0, img.width.toDouble(), img.height.toDouble());
      for (double x = 0; x < size.x; x += tileW) {
        canvas.drawImageRect(
          img,
          src,
          Rect.fromLTWH(x, 0, tileW, size.y),
          _tilePaint,
        );
      }
    } else if (!backdropProvidesGround) {
      // Procedural Fallback Terrain Strata
      final dirtPaint = Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFF8D6E63),
            Color(0xFF5D4037),
            Color(0xFF3E2723),
          ],
        ).createShader(groundRect);
      canvas.drawRect(groundRect, dirtPaint);

      final surfaceLinePaint = Paint()
        ..color = const Color(0xFF4CAF50)
        ..strokeWidth = 6.0
        ..style = PaintingStyle.stroke;
      canvas.drawLine(const Offset(0, 0), Offset(size.x, 0), surfaceLinePaint);

      final strataPaint = Paint()
        ..color = const Color(0x22FFFFFF)
        ..strokeWidth = 1.5;
      for (double y = 40; y < size.y; y += 40) {
        canvas.drawLine(Offset(0, y), Offset(size.x, y), strataPaint);
      }
    }

    if (showGroundContactLine) {
      final debugLinePaint = Paint()
        ..color = const Color(0xFF00E676)
        ..strokeWidth = 2.0
        ..style = PaintingStyle.stroke;
      canvas.drawLine(
        const Offset(-100000.0, 0),
        const Offset(100000.0, 0),
        debugLinePaint,
      );
    }
  }
}
