import 'package:flutter/material.dart';

import 'terrain_surface_profile.dart';

/// The three construction environment profiles (Stage 16.0).
///
/// An environment is selected purely by mission configuration
/// (`MissionConfig.environmentType`); rendering components never hardcode
/// mission IDs or branch on mission numbers.
enum ConstructionEnvironmentType {
  /// Environment 01 — Foundation Construction Site (Mission 01).
  foundationSite,

  /// Environment 02 — Roadside Construction (Mission 02).
  roadside,

  /// Environment 03 — Construction Site Clearance (Mission 03).
  clearanceSite,
}

/// Immutable visual configuration for one construction environment:
/// sky palette, distant scenery colors, terrain skin, and decoration seed.
///
/// Environment configuration is deliberately separate from mission rewards,
/// completion logic, zones, and persistence. Future missions may reuse any
/// profile — or add a new one — without touching rendering code.
class ConstructionEnvironmentConfig {
  const ConstructionEnvironmentConfig({
    required this.type,
    required this.displayName,
    required this.skyTopColor,
    required this.skyMidColor,
    required this.skyBottomColor,
    required this.farHillColor,
    required this.midHillColor,
    required this.skylineColor,
    required this.skylineWindowColor,
    required this.sunColor,
    required this.terrainProfile,
    required this.decorationSeed,
  });

  final ConstructionEnvironmentType type;
  final String displayName;

  final Color skyTopColor;
  final Color skyMidColor;
  final Color skyBottomColor;
  final Color farHillColor;
  final Color midHillColor;
  final Color skylineColor;
  final Color skylineWindowColor;
  final Color sunColor;

  /// Visual terrain skin; never influences heights, digging, or volumes.
  final TerrainSurfaceProfile terrainProfile;

  /// Deterministic seed for world-space decoration placement.
  final int decorationSeed;

  static bool isDefaultForFoundation(ConstructionEnvironmentType type) =>
      type == ConstructionEnvironmentType.foundationSite;

  /// Profile catalogue keyed by type. Mission → environment mapping lives on
  /// `MissionConfig.environmentType`; this registry resolves the profile.
  static const Map<ConstructionEnvironmentType, ConstructionEnvironmentConfig>
      profiles = {
    ConstructionEnvironmentType.foundationSite: foundationSiteProfile,
    ConstructionEnvironmentType.roadside: roadsideProfile,
    ConstructionEnvironmentType.clearanceSite: clearanceSiteProfile,
  };

  static ConstructionEnvironmentConfig forType(ConstructionEnvironmentType type) =>
      profiles[type] ?? foundationSiteProfile;

  /// Environment 01 — Foundation Construction Site: open graded lot, cranes
  /// and half-built concrete frame silhouettes, warm morning sky.
  static const ConstructionEnvironmentConfig foundationSiteProfile =
      ConstructionEnvironmentConfig(
    type: ConstructionEnvironmentType.foundationSite,
    displayName: 'Foundation Construction Site',
    skyTopColor: Color(0xFF6FB1E3),
    skyMidColor: Color(0xFFA9D3F2),
    skyBottomColor: Color(0xFFE2F1FB),
    farHillColor: Color(0xFF93AFC4),
    midHillColor: Color(0xFF7D9BB1),
    skylineColor: Color(0xFF6E8AA3),
    skylineWindowColor: Color(0xFFFFE9A8),
    sunColor: Color(0xFFFFF8D6),
    terrainProfile: TerrainSurfaceProfile.foundation,
    decorationSeed: 16001,
  );

  /// Environment 02 — Roadside Construction: asphalt corridor, distant town
  /// buildings, pale hazy sky.
  static const ConstructionEnvironmentConfig roadsideProfile =
      ConstructionEnvironmentConfig(
    type: ConstructionEnvironmentType.roadside,
    displayName: 'Roadside Construction',
    skyTopColor: Color(0xFF7FB2D9),
    skyMidColor: Color(0xFFBCD8EC),
    skyBottomColor: Color(0xFFEAF3F0),
    farHillColor: Color(0xFF9DB2B8),
    midHillColor: Color(0xFF87A2A8),
    skylineColor: Color(0xFF7E97A6),
    skylineWindowColor: Color(0xFFFFF3C4),
    sunColor: Color(0xFFFFF6CF),
    terrainProfile: TerrainSurfaceProfile.roadsideAsphalt,
    decorationSeed: 16002,
  );

  /// Environment 03 — Construction Site Clearance: dusty open area, broken
  /// structures, warmer late-day sky.
  static const ConstructionEnvironmentConfig clearanceSiteProfile =
      ConstructionEnvironmentConfig(
    type: ConstructionEnvironmentType.clearanceSite,
    displayName: 'Construction Site Clearance',
    skyTopColor: Color(0xFF7AA7D6),
    skyMidColor: Color(0xFFC2CFC9),
    skyBottomColor: Color(0xFFF0E3C2),
    farHillColor: Color(0xFFA39A86),
    midHillColor: Color(0xFF8F8672),
    skylineColor: Color(0xFF8B8373),
    skylineWindowColor: Color(0xFFFFE4A3),
    sunColor: Color(0xFFFFEFC0),
    terrainProfile: TerrainSurfaceProfile.clearanceMixed,
    decorationSeed: 16003,
  );

  @override
  bool operator ==(Object other) =>
      other is ConstructionEnvironmentConfig && other.type == type;

  @override
  int get hashCode => type.hashCode;
}
