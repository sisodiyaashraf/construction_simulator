import 'dart:ui';

import 'package:flame/camera.dart';
import 'package:flame/components.dart';

import '../../core/constants/game_constants.dart';

/// Responsive extension of [FixedResolutionViewport] that keeps at least
/// `1280x720` logical world scale while expanding horizontally (on ultrawide
/// phones) or vertically (on taller screens) to fill 100% of the canvas
/// without pillarbox or letterbox bars.
class ResponsiveFixedResolutionViewport extends FixedResolutionViewport {
  ResponsiveFixedResolutionViewport({
    double minLogicalWidth = GameConstants.logicalWidth,
    double logicalHeight = GameConstants.logicalHeight,
  })  : _minLogicalWidth = minLogicalWidth,
        _logicalHeight = logicalHeight,
        _dynamicAspectRatio = minLogicalWidth / logicalHeight,
        super(resolution: Vector2(minLogicalWidth, logicalHeight));

  final double _minLogicalWidth;
  final double _logicalHeight;
  double _dynamicAspectRatio;
  Rect _fullClipRect = Rect.zero;

  @override
  double get aspectRatio => _dynamicAspectRatio;

  @override
  void onLoad() {
    super.onLoad();
    _fitCanvas(findGame()!.canvasSize);
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _fitCanvas(size);
  }

  @override
  void clip(Canvas canvas) =>
      canvas.clipRect(_fullClipRect, doAntiAlias: false);

  void _fitCanvas(Vector2 canvasSize) {
    if (canvasSize.x <= 0 || canvasSize.y <= 0) return;
    final screenAspect = canvasSize.x / canvasSize.y;
    final baseAspect = _minLogicalWidth / _logicalHeight;

    if (screenAspect >= baseAspect) {
      resolution.y = _logicalHeight;
      resolution.x = _logicalHeight * screenAspect;
    } else {
      resolution.x = _minLogicalWidth;
      resolution.y = _minLogicalWidth / screenAspect;
    }

    _dynamicAspectRatio = resolution.x / resolution.y;
    size = canvasSize.clone();
    position.setValues(anchor.x * size.x, anchor.y * size.y);
    _fullClipRect = Rect.fromLTRB(0, 0, size.x, size.y);
    onViewportResize();
  }
}

/// Camera configuration helper for scalable full-bleed 2D side-view display.
class GameCamera {
  GameCamera._();

  /// Creates a responsive 2D camera starting at `1280x720` logical scale and
  /// expanding seamlessly across full-screen Android aspect ratios.
  static CameraComponent create({World? world}) {
    final camera = CameraComponent(
      viewport: ResponsiveFixedResolutionViewport(
        minLogicalWidth: GameConstants.logicalWidth,
        logicalHeight: GameConstants.logicalHeight,
      ),
      world: world,
    );

    // Default viewfinder centered at world origin (0, 0)
    camera.viewfinder.position = Vector2.zero();
    camera.viewfinder.anchor = Anchor.center;

    return camera;
  }
}
