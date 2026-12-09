import 'package:flutter/material.dart';

/// How the top surface band of a terrain segment is rendered.
///
/// This is a purely visual classification. It never participates in surface
/// height evaluation, digging, volume accounting, or persistence, so switching
/// a profile can never change the authoritative terrain surface.
enum TerrainSurfaceBandStyle {
  /// Natural bare-soil construction ground above visible soil strata.
  bareSoil,

  /// Dark asphalt road surface with painted centre dashes above soil layers.
  asphalt,

  /// Mixed gravel / compacted rubble surface for clearance work.
  gravelMixed,
}

/// Immutable mission-specific visual skin for the deformable terrain.
///
/// A profile only supplies colors and surface-band decoration for
/// `TerrainSegment` picture recording. Sample coordinates, surface heights,
/// strata boundary curves, deformation deltas, and soil volumes are entirely
/// unaffected by the active profile.
class TerrainSurfaceProfile {
  const TerrainSurfaceProfile({
    required this.id,
    required this.topsoilColor,
    required this.subsoilColor,
    required this.bedrockColor,
    required this.surfaceBandColor,
    required this.surfaceBandStyle,
    this.surfaceBandHeight = 12.0,
    this.showGrassVerge = false,
    this.showGrassTufts = false,
    this.detailSalt = 0,
  });

  /// Stable identifier, also useful for equality/debug output.
  final String id;

  final Color topsoilColor;
  final Color subsoilColor;
  final Color bedrockColor;

  /// Color of the flat surface band drawn inside the soil clip path.
  final Color surfaceBandColor;
  final TerrainSurfaceBandStyle surfaceBandStyle;
  final double surfaceBandHeight;

  /// Foundation sites keep the Stage 15.1 natural grass verge at the lot edge.
  final bool showGrassVerge;

  /// Whether grass tuft details are generated on undisturbed grade.
  final bool showGrassTufts;

  /// Deterministic detail-generation salt (0 preserves Stage 15.1 details).
  final int detailSalt;

  /// Environment 01 — natural soil construction lot.
  static const TerrainSurfaceProfile foundation = TerrainSurfaceProfile(
    id: 'foundation_natural_soil',
    topsoilColor: Color(0xFF795548),
    subsoilColor: Color(0xFF5D4037),
    bedrockColor: Color(0xFF3E2B22),
    surfaceBandColor: Color(0xFFB39B73),
    surfaceBandStyle: TerrainSurfaceBandStyle.bareSoil,
    surfaceBandHeight: 9.0,
    showGrassVerge: true,
    showGrassTufts: true,
    detailSalt: 0,
  );

  /// Environment 02 — asphalt road above compacted roadbed and soil strata.
  static const TerrainSurfaceProfile roadsideAsphalt = TerrainSurfaceProfile(
    id: 'roadside_asphalt',
    topsoilColor: Color(0xFF8D7B68),
    subsoilColor: Color(0xFF5D4A3A),
    bedrockColor: Color(0xFF3B3230),
    surfaceBandColor: Color(0xFF424242),
    surfaceBandStyle: TerrainSurfaceBandStyle.asphalt,
    surfaceBandHeight: 13.0,
    detailSalt: 7919,
  );

  /// Environment 03 — mixed gravel and rubble-strewn clearance surface.
  static const TerrainSurfaceProfile clearanceMixed = TerrainSurfaceProfile(
    id: 'clearance_mixed_gravel',
    topsoilColor: Color(0xFF7A6753),
    subsoilColor: Color(0xFF59453A),
    bedrockColor: Color(0xFF352A24),
    surfaceBandColor: Color(0xFF9A8B74),
    surfaceBandStyle: TerrainSurfaceBandStyle.gravelMixed,
    surfaceBandHeight: 12.0,
    detailSalt: 104729,
  );

  static const List<TerrainSurfaceProfile> all = [
    foundation,
    roadsideAsphalt,
    clearanceMixed,
  ];

  @override
  bool operator ==(Object other) =>
      other is TerrainSurfaceProfile && other.id == id;

  @override
  int get hashCode => id.hashCode;
}
