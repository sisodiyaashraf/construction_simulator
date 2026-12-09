import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';
import '../../environment/construction_environment_config.dart';

/// Seamless continuous side-view sky, distant hills, and construction horizon backdrop.
///
/// Tracks the camera horizontally with gentle parallax so the sky and distant hills
/// extend continuously in both directions with zero seam lines at screen edges.
class ConstructionBackdrop extends PositionComponent {
  ConstructionBackdrop({
    this.backdropSprite,
    this.isFullPanoramicScene = true,
    ConstructionEnvironmentConfig? environment,
    super.priority = -10,
  }) : environment =
           environment ??
           ConstructionEnvironmentConfig.forType(
             ConstructionEnvironmentType.foundationSite,
           ),
       super(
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

  /// Active Stage 16.0 environment profile (sky/hills/skyline palette).
  ///
  /// Mutable so a mission switch can swap the palette in place without
  /// remounting the component; the default foundation profile reproduces the
  /// Stage 15 palette exactly.
  ConstructionEnvironmentConfig environment;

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
      ..shader = LinearGradient(
        begin: Alignment.topCenter,
        end: Alignment.bottomCenter,
        colors: [
          environment.skyTopColor,
          environment.skyMidColor,
          environment.skyBottomColor,
        ],
      ).createShader(skyRect);
    canvas.drawRect(skyRect, skyPaint);

    // Subtle soft sun halo with gentle 0.12x sky parallax
    final sunLocalX = _cameraCenterX * 0.88 + worldOffsetX + 340.0;
    canvas.drawCircle(
      Offset(sunLocalX, 110.0),
      52.0,
      Paint()..color = environment.sunColor.withAlpha(110),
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
      color: environment.farHillColor.withAlpha(165),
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
      color: environment.midHillColor.withAlpha(185),
    );

    // 4. Distant skyline (0.62x parallax): cranes/frames, town buildings,
    // or broken structures per environment profile.
    _drawSkyline(
      canvas: canvas,
      worldLeft: worldLeft,
      worldRight: worldRight,
      worldOffsetX: worldOffsetX,
      groundLocalY: groundLocalY,
    );

    // 5. Subtle distant treeline & utility poles along horizon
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
      final h =
          baseElevation +
          math.sin(sampledX * freq1) * amp1 +
          math.cos(sampledX * freq2 + 0.8) * amp2;
      path.lineTo(wx + worldOffsetX, groundLocalY - h);
    }
    path
      ..lineTo(worldRight + step + worldOffsetX, groundLocalY + 12.0)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  /// Distant skyline band drawn between the mid hills and the ground line.
  ///
  /// Foundation: tower cranes + concrete frame blocks. Roadside: town
  /// buildings + streetlights. Clearance: broken blocks + tilted crane.
  /// All silhouettes are low-alpha so the excavator always dominates.
  void _drawSkyline({
    required Canvas canvas,
    required double worldLeft,
    required double worldRight,
    required double worldOffsetX,
    required double groundLocalY,
  }) {
    final paint = Paint()..color = environment.skylineColor.withAlpha(120);
    final darkPaint = Paint()..color = environment.skylineColor.withAlpha(165);
    final windowPaint = Paint()
      ..color = environment.skylineWindowColor.withAlpha(150);
    final strokePaint = Paint()
      ..color = environment.skylineColor.withAlpha(150)
      ..strokeWidth = 2.0;

    const spacing = 300.0;
    final firstIdx = (worldLeft / spacing).floor() - 1;
    final lastIdx = (worldRight / spacing).ceil() + 1;
    for (int i = firstIdx; i <= lastIdx; i++) {
      // 0.62x parallax: sample skyline phase in parallax space.
      final sampledX = i * spacing - _cameraCenterX * 0.38;
      final wx = i * spacing + (sampledX % 140.0);
      final lx = wx + worldOffsetX;
      final hVar = 34.0 + ((i * 37) % 5) * 9.0;
      final wVar = 52.0 + ((i * 53) % 4) * 14.0;
      switch (environment.type) {
        case ConstructionEnvironmentType.foundationSite:
          if (i.isEven) {
            // Tower crane silhouette.
            canvas.drawLine(
              Offset(lx, groundLocalY),
              Offset(lx, groundLocalY - hVar - 46),
              strokePaint,
            );
            canvas.drawLine(
              Offset(lx, groundLocalY - hVar - 46),
              Offset(lx + 74, groundLocalY - hVar - 36),
              strokePaint,
            );
            canvas.drawLine(
              Offset(lx - 16, groundLocalY - hVar - 40),
              Offset(lx, groundLocalY - hVar - 46),
              strokePaint,
            );
            canvas.drawLine(
              Offset(lx + 58, groundLocalY - hVar - 38),
              Offset(lx + 58, groundLocalY - hVar - 16),
              strokePaint,
            );
          } else {
            // Concrete frame block (columns + slab lines).
            canvas.drawRect(
              Rect.fromLTWH(lx - wVar / 2, groundLocalY - hVar, wVar, hVar),
              paint,
            );
            canvas.drawLine(
              Offset(lx - wVar / 2, groundLocalY - hVar * 0.6),
              Offset(lx + wVar / 2, groundLocalY - hVar * 0.6),
              darkPaint,
            );
            canvas.drawLine(
              Offset(lx, groundLocalY - hVar),
              Offset(lx, groundLocalY),
              darkPaint,
            );
          }
        case ConstructionEnvironmentType.roadside:
          // Town building with sparse lit windows; streetlight on odd cells.
          canvas.drawRect(
            Rect.fromLTWH(
              lx - wVar / 2,
              groundLocalY - hVar - 18,
              wVar,
              hVar + 18,
            ),
            paint,
          );
          for (int wy = 0; wy < 3; wy++) {
            if (((i + wy) % 3) == 0) {
              canvas.drawRect(
                Rect.fromLTWH(
                  lx - wVar / 2 + 8,
                  groundLocalY - hVar - 8 + wy * 16.0,
                  8,
                  10,
                ),
                windowPaint,
              );
            }
          }
          if (i.isOdd) {
            canvas.drawLine(
              Offset(lx + wVar / 2 + 24, groundLocalY),
              Offset(lx + wVar / 2 + 24, groundLocalY - 52),
              strokePaint,
            );
            canvas.drawLine(
              Offset(lx + wVar / 2 + 24, groundLocalY - 52),
              Offset(lx + wVar / 2 + 38, groundLocalY - 50),
              strokePaint,
            );
          }
        case ConstructionEnvironmentType.clearanceSite:
          if (i % 3 == 0) {
            // Tilted broken crane mast.
            canvas.drawLine(
              Offset(lx, groundLocalY),
              Offset(lx + 18, groundLocalY - hVar - 30),
              strokePaint,
            );
            canvas.drawLine(
              Offset(lx + 18, groundLocalY - hVar - 30),
              Offset(lx + 62, groundLocalY - hVar - 18),
              strokePaint,
            );
          } else {
            // Broken concrete block with a notch.
            canvas.drawRect(
              Rect.fromLTWH(
                lx - wVar / 2,
                groundLocalY - hVar * 0.7,
                wVar,
                hVar * 0.7,
              ),
              paint,
            );
            canvas.drawLine(
              Offset(lx - wVar / 4, groundLocalY - hVar * 0.7),
              Offset(lx, groundLocalY - hVar * 0.38),
              darkPaint,
            );
          }
      }
    }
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
