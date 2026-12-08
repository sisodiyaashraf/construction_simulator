import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';

/// Seamless continuous side-view sky, distant hills, and construction horizon backdrop.
///
/// Tracks the camera horizontally with gentle parallax so the sky and distant hills
/// extend continuously in both directions with zero seam lines at screen edges.
class ConstructionBackdrop extends PositionComponent {
  ConstructionBackdrop({
    this.backdropSprite,
    this.isFullPanoramicScene = true,
    super.priority = -10,
  }) : super(
          position: Vector2(
            -GameConstants.logicalWidth / 2,
            -GameConstants.logicalHeight / 2,
          ),
          size: Vector2(
            GameConstants.logicalWidth,
            GameConstants.logicalHeight / 2 + GameConstants.groundSurfaceY,
          ),
        );

  final Sprite? backdropSprite;
  final bool isFullPanoramicScene;

  double _cameraCenterX = 0.0;
  double _viewportWidth = GameConstants.logicalWidth;

  void updateCameraSpan(double cameraCenterX, double viewportWidth) {
    _cameraCenterX = cameraCenterX;
    _viewportWidth = viewportWidth;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);

    final worldOffsetX = -position.x;
    final worldLeft = _cameraCenterX - _viewportWidth * 0.75;
    final worldRight = _cameraCenterX + _viewportWidth * 0.75;
    final localLeft = worldLeft + worldOffsetX;
    final localRight = worldRight + worldOffsetX;
    final groundLocalY = GameConstants.groundSurfaceY - position.y;
    const topLocalY = -280.0;

    // 1. Continuous sky gradient across visible camera window
    final skyRect = Rect.fromLTRB(
      localLeft,
      topLocalY,
      localRight,
      groundLocalY + 16.0,
    );
    final skyPaint = Paint()
      ..shader = const LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          Color(0xFF7CB9E8),
          Color(0xFFAED7F4),
          Color(0xFFDDF0FB),
        ],
      ).createShader(skyRect);
    canvas.drawRect(skyRect, skyPaint);

    // Subtle soft sun halo with gentle 0.12x sky parallax
    final sunLocalX = _cameraCenterX * 0.88 + worldOffsetX + 340.0;
    canvas.drawCircle(
      Offset(sunLocalX, 110.0),
      52.0,
      Paint()..color = const Color(0xFFFFF8D6).withAlpha(110),
    );

    // 2. Far mountain silhouette (0.30x parallax, seamless trigonometric spline)
    _drawHillLayer(
      canvas: canvas,
      worldLeft: worldLeft,
      worldRight: worldRight,
      worldOffsetX: worldOffsetX,
      groundLocalY: groundLocalY,
      parallax: 0.30,
      baseElevation: 120.0,
      amp1: 36.0,
      freq1: 0.0022,
      amp2: 18.0,
      freq2: 0.0053,
      color: const Color(0xFF93AFC4).withAlpha(165),
    );

    // 3. Mid distant rolling hills (0.50x parallax)
    _drawHillLayer(
      canvas: canvas,
      worldLeft: worldLeft,
      worldRight: worldRight,
      worldOffsetX: worldOffsetX,
      groundLocalY: groundLocalY,
      parallax: 0.50,
      baseElevation: 62.0,
      amp1: 22.0,
      freq1: 0.0036,
      amp2: 11.0,
      freq2: 0.0085,
      color: const Color(0xFF7D9BB1).withAlpha(185),
    );

    // 4. Subtle distant treeline & utility poles along horizon
    _drawHorizonSilhouettes(
      canvas: canvas,
      worldLeft: worldLeft,
      worldRight: worldRight,
      worldOffsetX: worldOffsetX,
      groundLocalY: groundLocalY,
    );
  }

  void _drawHillLayer({
    required Canvas canvas,
    required double worldLeft,
    required double worldRight,
    required double worldOffsetX,
    required double groundLocalY,
    required double parallax,
    required double baseElevation,
    required double amp1,
    required double freq1,
    required double amp2,
    required double freq2,
    required Color color,
  }) {
    final path = Path()..moveTo(worldLeft + worldOffsetX, groundLocalY + 12.0);
    const step = 28.0;
    for (double wx = worldLeft; wx <= worldRight + step; wx += step) {
      final sampledX = wx - _cameraCenterX * (1.0 - parallax);
      final h = baseElevation +
          math.sin(sampledX * freq1) * amp1 +
          math.cos(sampledX * freq2 + 0.8) * amp2;
      path.lineTo(wx + worldOffsetX, groundLocalY - h);
    }
    path
      ..lineTo(worldRight + step + worldOffsetX, groundLocalY + 12.0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  void _drawHorizonSilhouettes({
    required Canvas canvas,
    required double worldLeft,
    required double worldRight,
    required double worldOffsetX,
    required double groundLocalY,
  }) {
    final postPaint = Paint()
      ..color = const Color(0xFF5D768A).withAlpha(140)
      ..strokeWidth = 2.0;
    final treePaint = Paint()..color = const Color(0xFF6B8A7A).withAlpha(155);

    const poleSpacing = 360.0;
    final firstIdx = (worldLeft / poleSpacing).floor() - 1;
    final lastIdx = (worldRight / poleSpacing).ceil() + 1;

    for (int i = firstIdx; i <= lastIdx; i++) {
      final wx = i * poleSpacing + 140.0;
      final lx = wx + worldOffsetX;
      if (i.isEven) {
        canvas.drawCircle(
          Offset(lx - 45.0, groundLocalY - 18.0),
          20.0,
          treePaint,
        );
        canvas.drawCircle(
          Offset(lx - 26.0, groundLocalY - 26.0),
          24.0,
          treePaint,
        );
      } else {
        canvas.drawLine(
          Offset(lx, groundLocalY + 2.0),
          Offset(lx, groundLocalY - 74.0),
          postPaint,
        );
        canvas.drawLine(
          Offset(lx - 12.0, groundLocalY - 64.0),
          Offset(lx + 12.0, groundLocalY - 64.0),
          postPaint,
        );
      }
    }
  }
}
