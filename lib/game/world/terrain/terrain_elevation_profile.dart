import 'dart:math' as math;

/// Deterministic road and construction-site elevation profiles for campaign levels.
///
/// Negative Y offsets raise the terrain higher on screen (Flame Y-down coordinates),
/// creating uphill climbs when driving right (`+X`); positive Y offsets lower it.
enum TerrainElevationProfile {
  flat('Flat Grade'),
  gentleUphillAccess('Gentle Uphill Access Road'),
  downhillTransport('Downhill Transport Grade'),
  slopedDirtRoad('Sloped Dirt Haul Road'),
  steepAccessRamp('Compacted Access Ramp'),
  elevatedPlatform('Elevated Portal Platform'),
  raisedPitAccess('Raised Pit Access Road'),
  mixedSiteGrades('Mixed Cut & Fill Grades');

  const TerrainElevationProfile(this.label);

  final String label;

  bool get hasRoadGrade => this != flat;

  static double _smoothstep(double edge0, double edge1, double x) {
    final t = ((x - edge0) / (edge1 - edge0)).clamp(0.0, 1.0);
    return t * t * (3.0 - 2.0 * t);
  }

  /// Continuous deterministic Y offset (px) relative to `baseGroundY` at [worldX].
  double offsetAt(double worldX) {
    switch (this) {
      case TerrainElevationProfile.flat:
        return 0.0;
      case TerrainElevationProfile.gentleUphillAccess:
        // Rises 28 px smoothly between X=700 and X=1800
        return -28.0 * _smoothstep(700.0, 1800.0, worldX);
      case TerrainElevationProfile.downhillTransport:
        // Starts elevated (-24 px) and descends smoothly between X=750 and X=1850
        return -24.0 * (1.0 - _smoothstep(750.0, 1850.0, worldX));
      case TerrainElevationProfile.slopedDirtRoad:
        // Long rolling dirt haul road with gentle S-curve grade
        final envelope = _smoothstep(350.0, 750.0, worldX) *
            (1.0 - _smoothstep(2400.0, 2900.0, worldX));
        return envelope *
            (-16.0 * math.sin((worldX - 450.0) * 0.0028) - 8.0);
      case TerrainElevationProfile.steepAccessRamp:
        // Compacted ramp climbing 32 px between X=950 and X=1500
        return -32.0 * _smoothstep(950.0, 1500.0, worldX);
      case TerrainElevationProfile.elevatedPlatform:
        // Gentle lowboy-safe ramp rising 22 px between X=750 and X=1650
        return -22.0 * _smoothstep(750.0, 1650.0, worldX);
      case TerrainElevationProfile.raisedPitAccess:
        // Access road rising 26 px between X=700 and X=1450 to level crane pad
        return -26.0 * _smoothstep(700.0, 1450.0, worldX);
      case TerrainElevationProfile.mixedSiteGrades:
        // Raised access berm (-20 px) descending into cut pit (+10 px)
        final rise = -20.0 * _smoothstep(200.0, 550.0, worldX);
        final cut = 30.0 * _smoothstep(800.0, 1450.0, worldX);
        return rise + cut;
    }
  }
}
