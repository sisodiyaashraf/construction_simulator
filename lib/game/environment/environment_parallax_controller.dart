import 'dart:ui';

/// Specification for one layer in the Environment V2.1 seven-layer parallax stack.
class ParallaxLayerSpec {
  const ParallaxLayerSpec({
    required this.id,
    required this.depthOrder,
    required this.displayName,
    required this.assetPath,
    required this.defaultParallaxSpeed,
    this.sourceWidth = 3840.0,
    this.sourceHeight = 1080.0,
    this.horizonFractionY = 892.0 / 1080.0,
  });

  final String id;
  final int depthOrder;
  final String displayName;
  final String assetPath;
  final double defaultParallaxSpeed;
  final double sourceWidth;
  final double sourceHeight;

  /// Normalized Y inside the 3840x1080 artwork where midground structures
  /// touch the world horizon ground line (`y = 892 / 1080`).
  final double horizonFractionY;

  double get aspectRatio => sourceWidth / sourceHeight;
}

/// One positioned horizontal repeat tile to draw in local component coordinates.
class ParallaxTileSpan {
  const ParallaxTileSpan({
    required this.tileIndex,
    required this.dstRect,
  });

  final int tileIndex;
  final Rect dstRect;
}

/// Configurable controller for the seven-layer Environment V2.1 parallax stack
/// (Layers A through G).
///
/// Computes aspect-preserved (`3840:1080`) seamless horizontal repeating tiles
/// so vehicle and camera traversal wrap continuously left and right with zero
/// boundary gaps and zero horizontal stretching.
class EnvironmentParallaxController {
  EnvironmentParallaxController({
    List<ParallaxLayerSpec>? layers,
    Map<String, double>? speedOverrides,
  }) : layers = List<ParallaxLayerSpec>.unmodifiable(
         (layers ?? defaultLayers).toList()
           ..sort((a, b) => a.depthOrder.compareTo(b.depthOrder)),
       ),
       _speedOverrides = Map<String, double>.from(speedOverrides ?? const {});

  /// Approved V2.1 depth-ordered layers A (farthest) through G (nearest horizon).
  static const List<ParallaxLayerSpec> defaultLayers = <ParallaxLayerSpec>[
    ParallaxLayerSpec(
      id: 'layer_a',
      depthOrder: 0,
      displayName: 'Distant sky and atmospheric layer',
      assetPath: 'assets/images/environment/backgrounds/bg_layer_a_sky_atmosphere.png',
      defaultParallaxSpeed: 0.05,
    ),
    ParallaxLayerSpec(
      id: 'layer_b',
      depthOrder: 1,
      displayName: 'Distant hills and mountains',
      assetPath: 'assets/images/environment/backgrounds/bg_layer_b_distant_hills_mountains.png',
      defaultParallaxSpeed: 0.14,
    ),
    ParallaxLayerSpec(
      id: 'layer_c',
      depthOrder: 2,
      displayName: 'Far industrial skyline',
      assetPath: 'assets/images/environment/backgrounds/bg_layer_c_far_industrial_skyline.png',
      defaultParallaxSpeed: 0.26,
    ),
    ParallaxLayerSpec(
      id: 'layer_d',
      depthOrder: 3,
      displayName: 'Distant construction-site buildings and cranes',
      assetPath: 'assets/images/environment/backgrounds/bg_layer_d_distant_buildings_and_cranes.png',
      defaultParallaxSpeed: 0.40,
    ),
    ParallaxLayerSpec(
      id: 'layer_e',
      depthOrder: 4,
      displayName: 'Middle-distance industrial structures',
      assetPath: 'assets/images/environment/backgrounds/bg_layer_e_midground_industrial_structures.png',
      defaultParallaxSpeed: 0.56,
    ),
    ParallaxLayerSpec(
      id: 'layer_f',
      depthOrder: 5,
      displayName: 'Near-distance construction-site environment',
      assetPath: 'assets/images/environment/backgrounds/bg_layer_f_near_construction_environment.png',
      defaultParallaxSpeed: 0.76,
    ),
    ParallaxLayerSpec(
      id: 'layer_g',
      depthOrder: 6,
      displayName: 'Separate ground horizon transition',
      assetPath: 'assets/images/environment/backgrounds/bg_layer_g_ground_horizon_transition.png',
      defaultParallaxSpeed: 0.94,
    ),
  ];

  final List<ParallaxLayerSpec> layers;
  final Map<String, double> _speedOverrides;

  double speedForLayer(ParallaxLayerSpec layer) =>
      _speedOverrides[layer.id] ?? layer.defaultParallaxSpeed;

  void setLayerSpeed(String layerId, double speed) {
    _speedOverrides[layerId] = speed.clamp(0.0, 2.0);
  }

  /// Preserves exact `3840:1080` proportions (`32:9`) for any [drawHeight].
  double tileWidthForHeight(ParallaxLayerSpec layer, double drawHeight) =>
      drawHeight * layer.aspectRatio;

  /// Computes positive modulo horizontal shift in `[0, tileWidth)` so repeating
  /// background tiles wrap continuously at both world directions.
  double wrapShift({
    required ParallaxLayerSpec layer,
    required double cameraCenterX,
    required double tileWidth,
  }) {
    if (tileWidth <= 0) return 0.0;
    final rawOffset = cameraCenterX * speedForLayer(layer);
    final mod = rawOffset % tileWidth;
    return mod < 0 ? mod + tileWidth : mod;
  }

  /// Generates contiguous horizontal [ParallaxTileSpan] tiles covering
  /// `[localLeft, localRight]` in component-local coordinates.
  ///
  /// When [cameraCenterX] moves right by `dx`, layers with slower parallax
  /// speeds drift right in world space relative to terrain, keeping the perceived
  /// scroll speed at `speed * dx`. Adjacent tiles share exact edges
  /// (`prev.dstRect.right == next.dstRect.left`) so no seam gap can appear.
  List<ParallaxTileSpan> visibleTileSpans({
    required ParallaxLayerSpec layer,
    required double cameraCenterX,
    required double worldOffsetX,
    required double localLeft,
    required double localRight,
    required double topY,
    required double drawHeight,
  }) {
    final tileW = tileWidthForHeight(layer, drawHeight);
    if (tileW <= 0 || localRight <= localLeft) {
      return const <ParallaxTileSpan>[];
    }

    // World X coordinate where the scrolling tile strip begins relative to camera:
    // background moves with camera at factor (1 - speed), so in world coordinates
    // pattern origin sits at cameraCenterX * (1 - speed).
    final patternOriginWorldX = cameraCenterX * (1.0 - speedForLayer(layer));
    final patternOriginLocalX = patternOriginWorldX + worldOffsetX;

    final firstTile = ((localLeft - patternOriginLocalX) / tileW).floor();
    final lastTile = ((localRight - patternOriginLocalX) / tileW).ceil() - 1;

    final out = <ParallaxTileSpan>[];
    for (int idx = firstTile; idx <= lastTile; idx++) {
      final left = patternOriginLocalX + idx * tileW;
      out.add(
        ParallaxTileSpan(
          tileIndex: idx,
          dstRect: Rect.fromLTWH(left, topY, tileW, drawHeight),
        ),
      );
    }
    return out;
  }
}
