import '../../../core/constants/game_constants.dart';
import 'terrain_elevation_profile.dart';

/// Centralized configuration for infinite side-view terrain generation & deformation.
class TerrainConfig {
  const TerrainConfig({
    this.segmentWidth = 800.0,
    this.baseGroundY = GameConstants.groundSurfaceY,
    this.soilDepth = 320.0,
    this.generateAheadMargin = 960.0,
    this.retainBehindMargin = 1600.0,
    this.maxRetainedSegments = 16,
    this.sampleSpacing = 8.0,
    this.seed = 42151,
    this.flatDrivableGrade = true,
    this.elevationProfile = TerrainElevationProfile.flat,
    this.maxDigDepth = 110.0,
    this.digRatePerSecond = 85.0,
    this.maxDeformationPerUpdate = 6.0,
    this.deformationRadius = 46.0,
    this.maxSamplesPerUpdate = 20,
    this.maxStoredDeformationSamples = 8192,
  })  : assert(segmentWidth >= 200.0),
        assert(soilDepth >= 140.0),
        assert(sampleSpacing > 0.0),
        assert(maxRetainedSegments >= 5),
        assert(maxDigDepth > 0.0 && maxDigDepth <= soilDepth - 32.0);

  /// Width of each horizontal terrain chunk in world units.
  final double segmentWidth;

  /// Canonical world-space top ground line (`groundSurfaceY = 120.0`).
  final double baseGroundY;

  /// Depth of soil cross-section rendered below [baseGroundY].
  final double soilDepth;

  /// Distance beyond left/right visible camera bounds to pre-generate segments.
  final double generateAheadMargin;

  /// Distance beyond camera bounds before distant segments become eligible for cleanup.
  final double retainBehindMargin;

  /// Upper bound on retained in-memory segments to prevent unbounded growth.
  final int maxRetainedSegments;

  /// Horizontal spacing between contiguous segment surface vertices.
  final double sampleSpacing;

  /// Deterministic world seed ensuring identical visual terrain across runs & tests.
  final int seed;

  /// Keeps the base procedural driving grade flat at [baseGroundY] (`120.0`) before deformation.
  final bool flatDrivableGrade;

  /// Mission-specific uphill/downhill/ramp elevation profile.
  final TerrainElevationProfile elevationProfile;

  /// Maximum excavation depth below base surface (`<= soilDepth - 32.0`).
  final double maxDigDepth;

  /// Vertical soil removal speed in world units per second at the bucket contact core.
  final double digRatePerSecond;

  /// Hard cap on vertical depth change applied during a single update step.
  final double maxDeformationPerUpdate;

  /// Horizontal excavation radius around the bucket digging point.
  final double deformationRadius;

  /// Maximum sample columns modified per update step.
  final int maxSamplesPerUpdate;

  /// Hard upper bound on sparse world-space deformation map entries.
  final int maxStoredDeformationSamples;

  int get samplesPerSegment => (segmentWidth / sampleSpacing).round().clamp(4, 256);

  TerrainConfig copyWith({TerrainElevationProfile? elevationProfile}) {
    return TerrainConfig(
      segmentWidth: segmentWidth,
      baseGroundY: baseGroundY,
      soilDepth: soilDepth,
      generateAheadMargin: generateAheadMargin,
      retainBehindMargin: retainBehindMargin,
      maxRetainedSegments: maxRetainedSegments,
      sampleSpacing: sampleSpacing,
      seed: seed,
      flatDrivableGrade: flatDrivableGrade,
      elevationProfile: elevationProfile ?? this.elevationProfile,
      maxDigDepth: maxDigDepth,
      digRatePerSecond: digRatePerSecond,
      maxDeformationPerUpdate: maxDeformationPerUpdate,
      deformationRadius: deformationRadius,
      maxSamplesPerUpdate: maxSamplesPerUpdate,
      maxStoredDeformationSamples: maxStoredDeformationSamples,
    );
  }
}
