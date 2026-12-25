import 'dart:math' as math;

import '../../core/constants/game_constants.dart';
import 'construction_environment_config.dart';

/// Rendering layer for a decoration. Values map onto Flame component
/// priorities in `ConstructionWorld` (see `EnvironmentDecorationComponent`):
/// distant scenery sits behind terrain, site props sit between terrain and
/// the excavator, and foreground detail sits in front but small/low.
enum DecorationLayer {
  /// Site props between terrain (priority 1/2) and excavator (priority 5).
  siteProps,

  /// Subtle low foreground detail in front of the excavator (priority 7).
  foreground,
}

/// Kinds of procedural construction scenery drawn by the environment layer.
///
/// All decorations are drawn with reusable [Paint]s and simple shapes so no
/// image assets are loaded for scenery; the existing excavator artwork and
/// panoramic backdrop sprite are untouched.
enum EnvironmentDecorationKind {
  // Foundation site
  foundationOutline,
  rebarBundle,
  brickStack,
  materialPallet,
  safetyBarrier,
  soilPile,
  distantCrane,
  distantMachinery,

  // Roadside
  trafficCone,
  roadBarrier,
  roadSign,
  utilityPipe,
  distantBuilding,

  // Clearance
  rubblePile,
  brokenConcrete,
  debrisScatter,
  materialStorage,
  siteFence,

  // V2.1 Side-View Vegetation
  vegetationTree,
  vegetationShrub,
}

/// One deterministic decoration placed at an absolute world coordinate.
///
/// [width]/[height] describe the decoration's bounding box with its ground
/// anchor at ([worldX], [groundY]) — width is centred on [worldX], height
/// extends upward from [groundY]. [variant] drives deterministic internal
/// variation (e.g. rubble arrangement), [seed] decorrelates placement RNG.
class EnvironmentDecorationDefinition {
  const EnvironmentDecorationDefinition({
    required this.kind,
    required this.layer,
    required this.worldX,
    required this.groundY,
    required this.width,
    required this.height,
    required this.variant,
    required this.seed,
  });

  final EnvironmentDecorationKind kind;
  final DecorationLayer layer;
  final double worldX;
  final double groundY;
  final double width;
  final double height;
  final int variant;
  final int seed;

  double get leftX => worldX - width / 2;
  double get rightX => worldX + width / 2;
  double get topY => groundY - height;

  /// True when the bounding box intersects `[viewLeft, viewRight]`.
  bool intersectsView(double viewLeft, double viewRight) =>
      rightX >= viewLeft && leftX <= viewRight;

  @override
  bool operator ==(Object other) =>
      other is EnvironmentDecorationDefinition &&
      other.kind == kind &&
      other.layer == layer &&
      other.worldX == worldX &&
      other.groundY == groundY &&
      other.width == width &&
      other.height == height &&
      other.variant == variant &&
      other.seed == seed;

  @override
  int get hashCode =>
      Object.hash(kind, layer, worldX, groundY, width, height, variant, seed);
}

/// Configurable visual density presets for world decoration placement.
enum EnvironmentDensityPreset {
  sparse,
  moderate,
  dense,
}

/// Rules governing object density, minimum spacing, and duplicate suppression.
class EnvironmentDensityConfig {
  const EnvironmentDensityConfig({
    required this.preset,
    required this.maxSitePropsPerCell,
    required this.maxForegroundPerCell,
    required this.minPropGapPx,
    required this.minTreeCellStride,
    required this.minLargeLandmarkCellStride,
    required this.preventAdjacentDuplicates,
  });

  final EnvironmentDensityPreset preset;
  final int maxSitePropsPerCell;
  final int maxForegroundPerCell;
  final double minPropGapPx;
  final int minTreeCellStride;
  final int minLargeLandmarkCellStride;
  final bool preventAdjacentDuplicates;

  static const EnvironmentDensityConfig sparse = EnvironmentDensityConfig(
    preset: EnvironmentDensityPreset.sparse,
    maxSitePropsPerCell: 2,
    maxForegroundPerCell: 0,
    minPropGapPx: 140.0,
    minTreeCellStride: 3,
    minLargeLandmarkCellStride: 4,
    preventAdjacentDuplicates: true,
  );

  static const EnvironmentDensityConfig moderate = EnvironmentDensityConfig(
    preset: EnvironmentDensityPreset.moderate,
    maxSitePropsPerCell: 3,
    maxForegroundPerCell: 1,
    minPropGapPx: 95.0,
    minTreeCellStride: 2,
    minLargeLandmarkCellStride: 3,
    preventAdjacentDuplicates: true,
  );

  static const EnvironmentDensityConfig dense = EnvironmentDensityConfig(
    preset: EnvironmentDensityPreset.dense,
    maxSitePropsPerCell: 5,
    maxForegroundPerCell: 1,
    minPropGapPx: 42.0,
    minTreeCellStride: 1,
    minLargeLandmarkCellStride: 1,
    preventAdjacentDuplicates: false,
  );
}

/// Deterministic, infinite world-space decoration layout for one environment.
///
/// Decorations are generated per 800px world cell (aligned with terrain
/// segments) from a hash of `(environmentSeed, cell, slot)`, so placement is
/// stable across frames, camera movement, restarts, and devices, with zero
/// duplication. [decorationsForView] only materialises cells intersecting the
/// requested view, which is how the renderer culls off-screen scenery.
class EnvironmentDecorationLayout {
  EnvironmentDecorationLayout(
    this.environment, {
    this.densityConfig = EnvironmentDensityConfig.moderate,
  });

  final ConstructionEnvironmentConfig environment;
  final EnvironmentDensityConfig densityConfig;

  /// Width of one deterministic decoration cell in world units.
  static const double cellWidth = 800.0;

  /// Decorations from cells intersecting `[viewLeft, viewRight]`, filtered to
  /// [layer], sorted by world X. Pure and allocation-light: callers refresh
  /// only when the visible cell range changes.
  List<EnvironmentDecorationDefinition> decorationsForView(
    double viewLeft,
    double viewRight, {
    DecorationLayer? layer,
  }) {
    final firstCell = (viewLeft / cellWidth).floor();
    final lastCell = (viewRight / cellWidth).floor();
    final out = <EnvironmentDecorationDefinition>[];
    for (int cell = firstCell; cell <= lastCell; cell++) {
      for (final def in decorationsInCell(cell)) {
        if (layer != null && def.layer != layer) continue;
        if (def.intersectsView(viewLeft, viewRight)) out.add(def);
      }
    }
    out.sort((a, b) => a.worldX.compareTo(b.worldX));
    return out;
  }

  /// Number of cells intersecting `[viewLeft, viewRight]` (culling tests).
  int cellCountForView(double viewLeft, double viewRight) =>
      ((viewRight / cellWidth).floor() - (viewLeft / cellWidth).floor() + 1);

  /// All decorations generated for a single world cell (deterministic).
  List<EnvironmentDecorationDefinition> decorationsInCell(int cell) {
    final rng = _CellRandom(environment.decorationSeed, cell);
    final cellStartX = cell * cellWidth;
    final gy = GameConstants.groundSurfaceY;
    final out = <EnvironmentDecorationDefinition>[];

    void add(
      EnvironmentDecorationKind kind,
      DecorationLayer layer,
      double offsetInCell,
      double width,
      double height, {
      int? variant,
      double? groundY,
      bool preventOverlap = false,
    }) {
      final wx = cellStartX + offsetInCell;
      if (layer == DecorationLayer.siteProps &&
          kind != EnvironmentDecorationKind.foundationOutline &&
          kind != EnvironmentDecorationKind.siteFence) {
        final propCount = out
            .where((d) =>
                d.layer == DecorationLayer.siteProps &&
                d.kind != EnvironmentDecorationKind.foundationOutline &&
                d.kind != EnvironmentDecorationKind.siteFence)
            .length;
        if (propCount >= densityConfig.maxSitePropsPerCell) return;
      }
      if (layer == DecorationLayer.foreground) {
        final fgCount =
            out.where((d) => d.layer == DecorationLayer.foreground).length;
        if (fgCount >= densityConfig.maxForegroundPerCell) return;
      }
      if (preventOverlap && layer == DecorationLayer.siteProps) {
        final minAllowedGap = width * 0.5 + densityConfig.minPropGapPx;
        for (final existing in out) {
          if (existing.layer != DecorationLayer.siteProps) continue;
          if (existing.kind == EnvironmentDecorationKind.foundationOutline ||
              existing.kind == EnvironmentDecorationKind.siteFence) {
            continue;
          }
          if (densityConfig.preventAdjacentDuplicates &&
              existing.kind == kind) {
            return;
          }
          if ((existing.worldX - wx).abs() < existing.width * 0.5 + minAllowedGap) {
            return;
          }
        }
      }
      out.add(
        EnvironmentDecorationDefinition(
          kind: kind,
          layer: layer,
          worldX: wx,
          groundY: groundY ?? gy,
          width: width,
          height: height,
          variant: variant ?? rng.nextInt(1 << 30),
          seed: rng.nextInt(1 << 30),
        ),
      );
    }

    final slot = (cell % 3).abs();
    final allowTree = (cell % densityConfig.minTreeCellStride) == 0;
    final allowLandmark = (cell % densityConfig.minLargeLandmarkCellStride) == 0;

    switch (environment.type) {
      case ConstructionEnvironmentType.foundationSite:
        add(EnvironmentDecorationKind.foundationOutline, DecorationLayer.siteProps,
            140 + rng.nextDouble() * 520, 150 + rng.nextDouble() * 90, 12);
        // Intentional work-zone groupings with clean open ground between them
        if (slot == 0) {
          add(EnvironmentDecorationKind.rebarBundle, DecorationLayer.siteProps,
              90 + rng.nextDouble() * 140, 130, 34, preventOverlap: true);
          add(EnvironmentDecorationKind.brickStack, DecorationLayer.siteProps,
              420 + rng.nextDouble() * 160, 115, 54, preventOverlap: true);
        } else if (slot == 1) {
          add(EnvironmentDecorationKind.materialPallet, DecorationLayer.siteProps,
              140 + rng.nextDouble() * 160, 185, 62, preventOverlap: true);
          add(EnvironmentDecorationKind.safetyBarrier, DecorationLayer.siteProps,
              520 + rng.nextDouble() * 120, 96, 34, preventOverlap: true);
        } else {
          add(EnvironmentDecorationKind.soilPile, DecorationLayer.siteProps,
              220 + rng.nextDouble() * 200, 145, 50, preventOverlap: true);
        }
        if (allowTree && rng.nextDouble() < 0.6) {
          add(EnvironmentDecorationKind.vegetationTree, DecorationLayer.siteProps,
              45 + rng.nextDouble() * 75, 105, 170);
        } else if (!allowTree && rng.nextDouble() < 0.35) {
          add(EnvironmentDecorationKind.vegetationShrub, DecorationLayer.siteProps,
              640 + rng.nextDouble() * 90, 92, 44);
        }
        if (allowLandmark && rng.nextDouble() < 0.5) {
          add(EnvironmentDecorationKind.distantMachinery, DecorationLayer.siteProps,
              140 + rng.nextDouble() * 520, 130, 62);
        }
        if (cell.isEven) {
          add(EnvironmentDecorationKind.brickStack, DecorationLayer.foreground,
              120 + rng.nextDouble() * 560, 34, 16);
        }
        break;
      case ConstructionEnvironmentType.roadside:
        if (slot == 0) {
          add(EnvironmentDecorationKind.trafficCone, DecorationLayer.siteProps,
              110 + rng.nextDouble() * 120, 20, 30, preventOverlap: true);
          add(EnvironmentDecorationKind.roadBarrier, DecorationLayer.siteProps,
              430 + rng.nextDouble() * 140, 120, 40, preventOverlap: true);
        } else if (slot == 1) {
          add(EnvironmentDecorationKind.roadSign, DecorationLayer.siteProps,
              180 + rng.nextDouble() * 120, 44, 66, preventOverlap: true);
          add(EnvironmentDecorationKind.utilityPipe, DecorationLayer.siteProps,
              500 + rng.nextDouble() * 140, 145, 52, preventOverlap: true);
        } else {
          add(EnvironmentDecorationKind.trafficCone, DecorationLayer.siteProps,
              320 + rng.nextDouble() * 160, 20, 30, preventOverlap: true);
        }
        if (allowTree && rng.nextDouble() < 0.55) {
          add(EnvironmentDecorationKind.vegetationTree, DecorationLayer.siteProps,
              45 + rng.nextDouble() * 75, 105, 168);
        }
        if (allowLandmark && rng.nextDouble() < 0.45) {
          add(EnvironmentDecorationKind.distantBuilding, DecorationLayer.siteProps,
              140 + rng.nextDouble() * 520, 150, 120,
              groundY: gy - 6);
        }
        if (cell.isEven) {
          add(EnvironmentDecorationKind.trafficCone, DecorationLayer.foreground,
              120 + rng.nextDouble() * 560, 14, 20);
        }
        break;
      case ConstructionEnvironmentType.clearanceSite:
        if (slot == 0) {
          add(EnvironmentDecorationKind.rubblePile, DecorationLayer.siteProps,
              120 + rng.nextDouble() * 150, 150, 52, preventOverlap: true);
          add(EnvironmentDecorationKind.brokenConcrete, DecorationLayer.siteProps,
              460 + rng.nextDouble() * 150, 170, 58, preventOverlap: true);
        } else if (slot == 1) {
          add(EnvironmentDecorationKind.debrisScatter, DecorationLayer.siteProps,
              160 + rng.nextDouble() * 160, 145, 48, preventOverlap: true);
          add(EnvironmentDecorationKind.materialStorage, DecorationLayer.siteProps,
              500 + rng.nextDouble() * 140, 185, 62, preventOverlap: true);
        } else {
          add(EnvironmentDecorationKind.rubblePile, DecorationLayer.siteProps,
              280 + rng.nextDouble() * 200, 150, 52, preventOverlap: true);
        }
        if (!allowTree && rng.nextDouble() < 0.4) {
          add(EnvironmentDecorationKind.vegetationShrub, DecorationLayer.siteProps,
              640 + rng.nextDouble() * 80, 92, 44);
        }
        if (cell.isEven) {
          add(EnvironmentDecorationKind.siteFence, DecorationLayer.siteProps,
              400, 800, 46);
        }
        if (cell % 3 == 0) {
          add(EnvironmentDecorationKind.rubblePile, DecorationLayer.foreground,
              120 + rng.nextDouble() * 560, 54, 20);
        }
        break;
    }
    return out;
  }

  /// Returns decorations intersecting the view, excluding any site-prop whose
  /// bounding box overlaps the open excavation/disposal spans by more than
  /// [edgeTolerance] — decorative objects must never visually block the
  /// mission zones' pylons/labels. Foreground rubble is kept low regardless.
  List<EnvironmentDecorationDefinition> decorationsForGameplayView({
    required double viewLeft,
    required double viewRight,
    required List<({double minX, double maxX})> clearSpans,
    DecorationLayer? layer,
    double edgeTolerance = 24.0,
  }) {
    final all = decorationsForView(viewLeft, viewRight, layer: layer);
    if (clearSpans.isEmpty) return all;
    return all.where((def) {
      if (def.layer == DecorationLayer.foreground) return true;
      for (final span in clearSpans) {
        final overlapLeft = math.max(def.leftX, span.minX + edgeTolerance);
        final overlapRight = math.min(def.rightX, span.maxX - edgeTolerance);
        if (overlapRight > overlapLeft) return false;
      }
      return true;
    }).toList();
  }
}

/// Small deterministic PRNG seeded by `(seed, cell)` — identical decoration
/// layouts on every run and device. Not cryptographic; just stable hashing.
class _CellRandom {
  _CellRandom(int envSeed, int cell) {
    _state = (envSeed * 2654435761 + cell * 40503 + 0x9E3779B9) & 0xFFFFFFFF;
    if (_state == 0) _state = 0x1234567;
  }

  int _state = 1;

  int _next() {
    // xorshift32
    _state ^= (_state << 13) & 0xFFFFFFFF;
    _state ^= (_state >> 17) & 0xFFFFFFFF;
    _state ^= (_state << 5) & 0xFFFFFFFF;
    _state &= 0xFFFFFFFF;
    return _state;
  }

  double nextDouble() => _next() / 4294967296.0;

  int nextInt(int max) {
    if (max <= 0) return 0;
    return (_next() % max).abs();
  }
}
