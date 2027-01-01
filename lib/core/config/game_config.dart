import '../../game/components/excavator/excavator_rig_pose.dart';
import '../constants/game_constants.dart';

/// Runtime configuration for Construction Simulator.
class GameConfig {
  const GameConfig({
    this.showDebugOverlay = true,
    this.showOperatorControls = true,
    this.developerDebugMode = false,
    this.showFps = true,
    this.showCoordinates = true,
    this.showDebugPivots = false,
    this.showHydraulicMarkers = false,
    this.showBucketTipMarker = false,
    this.showBucketCollisionBounds = false,
    this.showReachEnvelope = false,
    this.showTerrainDebug = false,
    this.showDiggingDebug = false,
    this.showSoilDebug = false,
    this.showRiggingDebugInfo = false,
    this.showComponentBounds = false,
    this.showComponentNames = false,
    this.showGroundContact = false,
    this.forceModularView = false,
    this.useCompleteFallback = false,
    this.cameraFollowEnabled = true,
    this.moveSpeed = GameConstants.defaultMoveSpeed,
    this.acceleration = GameConstants.moveAcceleration,
    this.deceleration = GameConstants.moveDeceleration,
    this.bucketCapacity = GameConstants.defaultBucketCapacity,
    this.bucketDumpRate = GameConstants.defaultBucketDumpRate,
    this.soundEnabled = false,
    this.joystickSensitivity = 1.0,
    this.rigPose = const ExcavatorRigPose.defaultPose(),
  });

  final bool showDebugOverlay;
  final bool showOperatorControls;
  final bool developerDebugMode;
  final bool showFps;
  final bool showCoordinates;
  final bool showDebugPivots;
  final bool showHydraulicMarkers;
  final bool showBucketTipMarker;
  final bool showBucketCollisionBounds;
  final bool showReachEnvelope;
  final bool showTerrainDebug;
  final bool showDiggingDebug;
  final bool showSoilDebug;
  final bool showRiggingDebugInfo;
  final bool showComponentBounds;
  final bool showComponentNames;
  final bool showGroundContact;
  final bool forceModularView;
  final bool useCompleteFallback;
  final bool cameraFollowEnabled;
  final double moveSpeed;
  final double acceleration;
  final double deceleration;
  final double bucketCapacity;
  final double bucketDumpRate;
  final bool soundEnabled;
  final double joystickSensitivity;
  final ExcavatorRigPose rigPose;

  GameConfig copyWith({
    bool? showDebugOverlay,
    bool? showOperatorControls,
    bool? developerDebugMode,
    bool? showFps,
    bool? showCoordinates,
    bool? showDebugPivots,
    bool? showHydraulicMarkers,
    bool? showBucketTipMarker,
    bool? showBucketCollisionBounds,
    bool? showReachEnvelope,
    bool? showTerrainDebug,
    bool? showDiggingDebug,
    bool? showSoilDebug,
    bool? showRiggingDebugInfo,
    bool? showComponentBounds,
    bool? showComponentNames,
    bool? showGroundContact,
    bool? forceModularView,
    bool? useCompleteFallback,
    bool? cameraFollowEnabled,
    double? moveSpeed,
    double? acceleration,
    double? deceleration,
    double? bucketCapacity,
    double? bucketDumpRate,
    bool? soundEnabled,
    double? joystickSensitivity,
    ExcavatorRigPose? rigPose,
  }) {
    return GameConfig(
      showDebugOverlay: showDebugOverlay ?? this.showDebugOverlay,
      showOperatorControls: showOperatorControls ?? this.showOperatorControls,
      developerDebugMode: developerDebugMode ?? this.developerDebugMode,
      showFps: showFps ?? this.showFps,
      showCoordinates: showCoordinates ?? this.showCoordinates,
      showDebugPivots: showDebugPivots ?? this.showDebugPivots,
      showHydraulicMarkers: showHydraulicMarkers ?? this.showHydraulicMarkers,
      showBucketTipMarker: showBucketTipMarker ?? this.showBucketTipMarker,
      showBucketCollisionBounds:
          showBucketCollisionBounds ?? this.showBucketCollisionBounds,
      showReachEnvelope: showReachEnvelope ?? this.showReachEnvelope,
      showTerrainDebug: showTerrainDebug ?? this.showTerrainDebug,
      showDiggingDebug: showDiggingDebug ?? this.showDiggingDebug,
      showSoilDebug: showSoilDebug ?? this.showSoilDebug,
      showRiggingDebugInfo: showRiggingDebugInfo ?? this.showRiggingDebugInfo,
      showComponentBounds: showComponentBounds ?? this.showComponentBounds,
      showComponentNames: showComponentNames ?? this.showComponentNames,
      showGroundContact: showGroundContact ?? this.showGroundContact,
      forceModularView: forceModularView ?? this.forceModularView,
      useCompleteFallback: useCompleteFallback ?? this.useCompleteFallback,
      cameraFollowEnabled: cameraFollowEnabled ?? this.cameraFollowEnabled,
      moveSpeed: moveSpeed ?? this.moveSpeed,
      acceleration: acceleration ?? this.acceleration,
      deceleration: deceleration ?? this.deceleration,
      bucketCapacity: bucketCapacity ?? this.bucketCapacity,
      bucketDumpRate: bucketDumpRate ?? this.bucketDumpRate,
      soundEnabled: soundEnabled ?? this.soundEnabled,
      joystickSensitivity: joystickSensitivity ?? this.joystickSensitivity,
      rigPose: rigPose ?? this.rigPose,
    );
  }
}
