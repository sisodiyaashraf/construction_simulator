import 'dart:ui';

import 'construction_environment_config.dart';
import 'environment_decoration.dart';
import 'terrain_surface_profile.dart';

/// Excluded duplicate granite texture documented in Phase 17.5/17.6.
/// Must never be loaded or used as a terrain texture in Flutter.
const String excludedGraniteTerrainAssetPath =
    'assets/images/environment/rocks/Granite terrain texture.png';

/// Modular ground and soil cross-section texture specification for a profile.
class EnvironmentGroundSurfaceSpec {
  const EnvironmentGroundSurfaceSpec({
    required this.profileId,
    required this.primaryGroundAsset,
    required this.subsurfaceSoilAsset,
    required this.tileSourceWidth,
    required this.tileSourceHeight,
    required this.supportsHorizontalRepeat,
  });

  final String profileId;
  final String primaryGroundAsset;
  final String subsurfaceSoilAsset;
  final double tileSourceWidth;
  final double tileSourceHeight;
  final bool supportsHorizontalRepeat;

  double get aspectRatio => tileSourceWidth / tileSourceHeight;
}

/// Reusable world-object placement specification with exact measured opaque
/// source bounds so every prop rests flush on `groundY` without floating.
class EnvironmentWorldObjectSpec {
  const EnvironmentWorldObjectSpec({
    required this.id,
    required this.category,
    required this.assetPath,
    required this.srcRect,
    required this.targetHeight,
    this.groundSinkPx = 0.0,
  });

  final String id;
  final String category;
  final String assetPath;
  final Rect srcRect;
  final double targetHeight;

  /// Optional small overlap below `groundY` for boulders/roots resting in dirt.
  final double groundSinkPx;

  double get targetWidth => targetHeight * (srcRect.width / srcRect.height);

  Rect destinationRectAt({required double centerX, required double groundY}) {
    final w = targetWidth;
    final bottom = groundY + groundSinkPx;
    return Rect.fromLTWH(centerX - w * 0.5, bottom - targetHeight, w, targetHeight);
  }
}

/// Authoritative catalog for Environment V2.1 assets transferred into Flutter.
class EnvironmentV21Catalog {
  EnvironmentV21Catalog._();

  static const int expectedTransferredAssetCount = 162;

  /// Ground & soil cross-section mapping per construction environment.
  static const Map<ConstructionEnvironmentType, EnvironmentGroundSurfaceSpec>
      groundSpecsByEnvironment = {
    ConstructionEnvironmentType.foundationSite: EnvironmentGroundSurfaceSpec(
      profileId: 'foundation_natural_soil',
      primaryGroundAsset: 'assets/images/environment/ground/Soil terrain texture.png',
      subsurfaceSoilAsset: 'assets/images/environment/ground/Topsoil terrain texture.png',
      tileSourceWidth: 2720.0,
      tileSourceHeight: 1530.0,
      supportsHorizontalRepeat: true,
    ),
    ConstructionEnvironmentType.roadside: EnvironmentGroundSurfaceSpec(
      profileId: 'roadside_asphalt',
      primaryGroundAsset: 'assets/images/environment/ground/Asphalt terrain texture.png',
      subsurfaceSoilAsset: 'assets/images/environment/ground/Soil terrain texture.png',
      tileSourceWidth: 2720.0,
      tileSourceHeight: 830.0,
      supportsHorizontalRepeat: true,
    ),
    ConstructionEnvironmentType.clearanceSite: EnvironmentGroundSurfaceSpec(
      profileId: 'clearance_mixed_gravel',
      primaryGroundAsset: 'assets/images/environment/ground/Crushed stone terrain texture.png',
      subsurfaceSoilAsset: 'assets/images/environment/ground/Gravel terrain texture.png',
      tileSourceWidth: 2720.0,
      tileSourceHeight: 1530.0,
      supportsHorizontalRepeat: true,
    ),
  };

  static EnvironmentGroundSurfaceSpec groundSpecForEnvironment(
    ConstructionEnvironmentType type,
  ) =>
      groundSpecsByEnvironment[type] ??
      groundSpecsByEnvironment[ConstructionEnvironmentType.foundationSite]!;

  static EnvironmentGroundSurfaceSpec groundSpecForProfile(
    TerrainSurfaceProfile profile,
  ) {
    switch (profile.surfaceBandStyle) {
      case TerrainSurfaceBandStyle.asphalt:
        return groundSpecsByEnvironment[ConstructionEnvironmentType.roadside]!;
      case TerrainSurfaceBandStyle.gravelMixed:
        return groundSpecsByEnvironment[ConstructionEnvironmentType.clearanceSite]!;
      case TerrainSurfaceBandStyle.bareSoil:
        return groundSpecsByEnvironment[ConstructionEnvironmentType.foundationSite]!;
    }
  }

  /// Approved modular world-object specs with measured opaque bounds from
  /// `assets/metadata/environment/environment_object_bounds.json`.
  static const Map<String, EnvironmentWorldObjectSpec> worldObjects = {
    'steel_beam_pile': EnvironmentWorldObjectSpec(
      id: 'steel_beam_pile',
      category: 'construction_materials',
      assetPath: 'assets/images/environment/construction_materials/Steel beam pile.png',
      srcRect: Rect.fromLTWH(359, 584, 2002, 653),
      targetHeight: 62.0,
    ),
    'timber_pile': EnvironmentWorldObjectSpec(
      id: 'timber_pile',
      category: 'construction_materials',
      assetPath: 'assets/images/environment/construction_materials/Timber pile.png',
      srcRect: Rect.fromLTWH(271, 447, 2178, 637),
      targetHeight: 48.0,
    ),
    'brick_pile': EnvironmentWorldObjectSpec(
      id: 'brick_pile',
      category: 'construction_materials',
      assetPath: 'assets/images/environment/construction_materials/Brick pile.png',
      srcRect: Rect.fromLTWH(292, 373, 2154, 874),
      targetHeight: 54.0,
    ),
    'pipe_pile': EnvironmentWorldObjectSpec(
      id: 'pipe_pile',
      category: 'construction_materials',
      assetPath: 'assets/images/environment/construction_materials/Pipe pile.png',
      srcRect: Rect.fromLTWH(248, 371, 2224, 788),
      targetHeight: 52.0,
    ),
    'rebar_bundle': EnvironmentWorldObjectSpec(
      id: 'rebar_bundle',
      category: 'construction_materials',
      assetPath: 'assets/images/environment/construction_materials/Rebar bundle.png',
      srcRect: Rect.fromLTWH(206, 457, 2309, 582),
      targetHeight: 34.0,
    ),
    'granite_pile': EnvironmentWorldObjectSpec(
      id: 'granite_pile',
      category: 'rocks',
      assetPath: 'assets/images/environment/rocks/Granite pile.png',
      srcRect: Rect.fromLTWH(163, 375, 2394, 784),
      targetHeight: 58.0,
      groundSinkPx: 2.0,
    ),
    'gravel_pile': EnvironmentWorldObjectSpec(
      id: 'gravel_pile',
      category: 'rocks',
      assetPath: 'assets/images/environment/rocks/Gravel pile.png',
      srcRect: Rect.fromLTWH(185, 448, 2320, 747),
      targetHeight: 48.0,
      groundSinkPx: 2.0,
    ),
    'rubble_pile': EnvironmentWorldObjectSpec(
      id: 'rubble_pile',
      category: 'rocks',
      assetPath: 'assets/images/environment/rocks/Rubble pile.png',
      srcRect: Rect.fromLTWH(252, 414, 2216, 762),
      targetHeight: 52.0,
      groundSinkPx: 2.0,
    ),
    'stone_pile': EnvironmentWorldObjectSpec(
      id: 'stone_pile',
      category: 'rocks',
      assetPath: 'assets/images/environment/rocks/Stone pile.png',
      srcRect: Rect.fromLTWH(271, 441, 2178, 700),
      targetHeight: 46.0,
      groundSinkPx: 2.0,
    ),
    'topsoil_pile': EnvironmentWorldObjectSpec(
      id: 'topsoil_pile',
      category: 'soil',
      assetPath: 'assets/images/environment/soil/Topsoil pile.png',
      srcRect: Rect.fromLTWH(199, 419, 2323, 798),
      targetHeight: 50.0,
      groundSinkPx: 2.0,
    ),
    'loose_soil_pile': EnvironmentWorldObjectSpec(
      id: 'loose_soil_pile',
      category: 'soil',
      assetPath: 'assets/images/environment/soil/Loose soil pile.png',
      srcRect: Rect.fromLTWH(207, 435, 2306, 706),
      targetHeight: 46.0,
      groundSinkPx: 2.0,
    ),
    'veg_tree_oak': EnvironmentWorldObjectSpec(
      id: 'veg_tree_oak',
      category: 'vegetation',
      assetPath: 'assets/images/environment/vegetation/extracted_side_view/veg_landscaping_01.png',
      srcRect: Rect.fromLTWH(4, 4, 218, 368),
      targetHeight: 165.0,
      groundSinkPx: 2.0,
    ),
    'veg_tree_wide': EnvironmentWorldObjectSpec(
      id: 'veg_tree_wide',
      category: 'vegetation',
      assetPath: 'assets/images/environment/vegetation/extracted_side_view/veg_landscaping_04.png',
      srcRect: Rect.fromLTWH(4, 4, 309, 467),
      targetHeight: 185.0,
      groundSinkPx: 2.0,
    ),
    'veg_shrub_low': EnvironmentWorldObjectSpec(
      id: 'veg_shrub_low',
      category: 'vegetation',
      assetPath: 'assets/images/environment/vegetation/extracted_side_view/veg_landscaping_07.png',
      srcRect: Rect.fromLTWH(4, 4, 337, 158),
      targetHeight: 44.0,
      groundSinkPx: 2.0,
    ),
    'veg_bush_tall': EnvironmentWorldObjectSpec(
      id: 'veg_bush_tall',
      category: 'vegetation',
      assetPath: 'assets/images/environment/vegetation/extracted_side_view/veg_and_soil_side_05.png',
      srcRect: Rect.fromLTWH(4, 4, 264, 343),
      targetHeight: 96.0,
      groundSinkPx: 2.0,
    ),
  };

  /// Resolves the best matching V2.1 world-object sprite spec for a decoration
  /// slot (returns null for procedural-only markings like foundation stringlines).
  static EnvironmentWorldObjectSpec? specForDecoration(
    EnvironmentDecorationDefinition def,
  ) {
    switch (def.kind) {
      case EnvironmentDecorationKind.rebarBundle:
        return worldObjects['rebar_bundle'];
      case EnvironmentDecorationKind.brickStack:
        return worldObjects['brick_pile'];
      case EnvironmentDecorationKind.materialPallet:
        return def.variant.isEven
            ? worldObjects['steel_beam_pile']
            : worldObjects['timber_pile'];
      case EnvironmentDecorationKind.soilPile:
        return def.variant.isEven
            ? worldObjects['topsoil_pile']
            : worldObjects['loose_soil_pile'];
      case EnvironmentDecorationKind.utilityPipe:
        return worldObjects['pipe_pile'];
      case EnvironmentDecorationKind.rubblePile:
        return worldObjects['rubble_pile'];
      case EnvironmentDecorationKind.brokenConcrete:
        return worldObjects['granite_pile'];
      case EnvironmentDecorationKind.debrisScatter:
        return worldObjects['gravel_pile'];
      case EnvironmentDecorationKind.materialStorage:
        return worldObjects['steel_beam_pile'];
      case EnvironmentDecorationKind.distantMachinery:
        return worldObjects['stone_pile'];
      case EnvironmentDecorationKind.vegetationTree:
        return def.variant.isEven
            ? worldObjects['veg_tree_oak']
            : worldObjects['veg_tree_wide'];
      case EnvironmentDecorationKind.vegetationShrub:
        return def.variant.isEven
            ? worldObjects['veg_shrub_low']
            : worldObjects['veg_bush_tall'];
      case EnvironmentDecorationKind.foundationOutline:
      case EnvironmentDecorationKind.safetyBarrier:
      case EnvironmentDecorationKind.distantCrane:
      case EnvironmentDecorationKind.trafficCone:
      case EnvironmentDecorationKind.roadBarrier:
      case EnvironmentDecorationKind.roadSign:
      case EnvironmentDecorationKind.distantBuilding:
      case EnvironmentDecorationKind.siteFence:
        return null;
    }
  }

  /// Asset paths preloaded for live environment rendering (excludes the
  /// obsolete Granite terrain duplicate and keeps only approved assets).
  static Set<String> get coreRuntimeAssetPaths => <String>{
    'assets/images/environment/backgrounds/bg_layer_a_sky_atmosphere.png',
    'assets/images/environment/backgrounds/bg_layer_b_distant_hills_mountains.png',
    'assets/images/environment/backgrounds/bg_layer_c_far_industrial_skyline.png',
    'assets/images/environment/backgrounds/bg_layer_d_distant_buildings_and_cranes.png',
    'assets/images/environment/backgrounds/bg_layer_e_midground_industrial_structures.png',
    'assets/images/environment/backgrounds/bg_layer_f_near_construction_environment.png',
    'assets/images/environment/backgrounds/bg_layer_g_ground_horizon_transition.png',
    for (final g in groundSpecsByEnvironment.values) ...[
      g.primaryGroundAsset,
      g.subsurfaceSoilAsset,
    ],
    for (final o in worldObjects.values) o.assetPath,
  };
}
