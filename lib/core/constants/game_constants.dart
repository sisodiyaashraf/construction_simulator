import 'package:flutter/material.dart';

/// Core constants for Construction Simulator.
class GameConstants {
  GameConstants._();

  /// Target logical viewport resolution for landscape 2D side-view.
  static const double logicalWidth = 1280.0;
  static const double logicalHeight = 720.0;
  static const double aspectRatio = 16.0 / 9.0;

  /// Side-view ground level in world coordinates (Y = 0 is world vertical center).
  static const double groundSurfaceY = 120.0;
  static const double groundDepth = 240.0;

  /// Excavator initial placement in world coordinates.
  static const double defaultExcavatorX = 0.0;
  static const double defaultExcavatorY = groundSurfaceY;

  /// Expansive Stage 15.1 world bounds supporting continuous multi-segment travel.
  static const double worldMinX = -100000.0;
  static const double worldMaxX = 100000.0;
  static const double cameraMinX = -100000.0;
  static const double cameraMaxX = 100000.0;

  /// Stage 14.2 locomotion & joint control speeds.
  static const double defaultMoveSpeed = 140.0;
  static const double moveAcceleration = 420.0;
  static const double moveDeceleration = 560.0;
  static const double cabinRotationSpeedDeg = 28.0;
  static const double boomRotationSpeedDeg = 42.0;
  static const double stickRotationSpeedDeg = 55.0;
  static const double bucketRotationSpeedDeg = 70.0;
  static const double cameraFollowSmoothness = 6.0;
  static const double defaultBucketCollisionRadius = 16.0;

  /// Stage 15.3 bucket soil storage & dumping defaults (world px^2 units).
  static const double defaultBucketCapacity = 2500.0;
  static const double defaultBucketDumpRate = 2000.0;
  static const double minDumpDownwardDot = 0.45;
  static const int defaultMaxSoilDeposits = 128;
  static const double defaultDepositMergeDistance = 36.0;

  /// Default background sky color for construction site atmosphere.
  static const Color skyColor = Color(0xFF8AB4F8);
  static const Color horizonColor = Color(0xFFD3E3FD);
  static const Color groundSurfaceColor = Color(0xFF795548);
  static const Color groundSubsurfaceColor = Color(0xFF4E342E);
  static const Color constructionYellow = Color(0xFFFFB300);
  static const Color constructionDark = Color(0xFF263238);

  /// Maximum physics step delta (100 ms) to prevent frame-spike teleports.
  static const double maxPhysicsDt = 0.1;

  /// Clamps elapsed frame time into `[0.0, maxPhysicsDt]` and guards NaN/Inf.
  static double clampPhysicsDt(double dt) =>
      dt.isFinite ? dt.clamp(0.0, maxPhysicsDt) : 0.0;

  /// Overlay keys
  static const String debugOverlayKey = 'debug_overlay';
  static const String operatorOverlayKey = 'operator_controls';
  static const String missionHudOverlayKey = 'mission_hud';
  static const String missionBriefingOverlayKey = 'mission_briefing';
  static const String missionCompletedOverlayKey = 'mission_completed';
  static const String missionSelectionOverlayKey = 'mission_selection';
  static const String pauseOverlayKey = 'pause_overlay';
}
