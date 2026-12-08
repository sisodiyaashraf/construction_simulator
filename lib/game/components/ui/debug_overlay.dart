import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../../../core/config/game_config.dart';
import '../../../core/constants/game_constants.dart';
import '../../construction_game.dart';
import '../excavator/excavator_rig_pose.dart';

/// Debug HUD overlay showing performance telemetry, asset status, and
/// optional rigging inspection controls.
class DebugOverlayWidget extends StatelessWidget {
  const DebugOverlayWidget({
    required this.game,
    super.key,
  });

  final ConstructionGame game;

  @override
  Widget build(BuildContext context) {
    return Positioned(
      top: 12,
      left: 12,
      child: ValueListenableBuilder<GameConfig>(
        valueListenable: game.configNotifier,
        builder: (context, config, _) {
          if (!config.showDebugOverlay) {
            return _buildCollapsedToggle(config);
          }

          return ValueListenableBuilder<double>(
            valueListenable: game.fpsNotifier,
            builder: (context, fps, _) {
              final screenSize = MediaQuery.of(context).size;
              final memMb = (game.assetRepository.totalEstimatedMemoryBytes /
                      (1024 * 1024))
                  .toStringAsFixed(1);
              final spriteSet =
                  game.assetRepository.getComponentSprites(game.images);
              final loadedParts = spriteSet.loadedComponentCount;

              return Container(
                constraints: BoxConstraints(
                  maxWidth: 380,
                  maxHeight: math.min(
                    430.0,
                    math.max(180.0, screenSize.height - 110.0),
                  ),
                ),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.black.withAlpha(215),
                  borderRadius: BorderRadius.circular(6),
                  border: Border.all(
                    color: Colors.amber.withAlpha(180),
                    width: 1.5,
                  ),
                  boxShadow: const [
                    BoxShadow(
                      color: Colors.black45,
                      blurRadius: 4,
                      offset: Offset(0, 2),
                    ),
                  ],
                ),
                child: SingleChildScrollView(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          const Icon(Icons.videogame_asset,
                              size: 13, color: Colors.amber),
                          const SizedBox(width: 4),
                          const Expanded(
                            child: Text(
                              'CONSTRUCTION SIMULATOR (STAGE 14.1 RIGGING)',
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: Colors.amber,
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                          InkWell(
                            onTap: () => game.updateConfig(
                              config.copyWith(showDebugOverlay: false),
                            ),
                            child: const Padding(
                              padding: EdgeInsets.symmetric(horizontal: 4),
                              child: Text(
                                'HIDE',
                                style: TextStyle(
                                  color: Colors.white60,
                                  fontSize: 9,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'FPS: ${fps.toStringAsFixed(1)} | Viewport: ${GameConstants.logicalWidth.toInt()}x${GameConstants.logicalHeight.toInt()} (16:9)',
                        style: TextStyle(
                          color: fps >= 50
                              ? Colors.greenAccent
                              : (fps >= 30
                                  ? Colors.orangeAccent
                                  : Colors.redAccent),
                          fontSize: 10,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        'Screen: ${screenSize.width.toInt()}x${screenSize.height.toInt()} | Active Texture RAM: ~$memMb MB',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 9,
                          fontFamily: 'monospace',
                        ),
                      ),
                      const Divider(color: Colors.white24, height: 8),
                      Text(
                        config.useCompleteFallback
                            ? 'Visual: COMPLETE ILLUSTRATION (Fallback)'
                            : (spriteSet.hasCoreArticulatedParts
                                ? 'Visual: ARTICULATED REAL SPRITES ($loadedParts/8)'
                                : (config.forceModularView
                                    ? 'Visual: MODULAR RIG SCAFFOLDING (FK Preview)'
                                    : 'Visual: TRANSPARENT FALLBACK')),
                        style: TextStyle(
                          color: config.useCompleteFallback
                              ? Colors.amberAccent
                              : (spriteSet.hasAllEightComponents
                                  ? Colors.lightGreenAccent
                                  : Colors.orangeAccent),
                          fontSize: 9,
                          fontFamily: 'monospace',
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        spriteSet.missingComponentKeys.isEmpty
                            ? 'All 8 Stage 13.3 component sprites & pivots ready'
                            : 'Missing Sprites (${spriteSet.missingComponentKeys.length}): ${spriteSet.missingComponentKeys.join(", ")}',
                        style: const TextStyle(
                          color: Colors.white70,
                          fontSize: 9,
                          fontFamily: 'monospace',
                        ),
                      ),
                      ValueListenableBuilder<ExcavatorTelemetry>(
                        valueListenable: game.telemetryNotifier,
                        builder: (context, t, _) {
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'Pos:(${t.worldX.toStringAsFixed(0)},${t.worldY.toStringAsFixed(0)}) Vel:${t.velocityX.toStringAsFixed(0)}px/s | Tip:(${t.bucketTipX.toStringAsFixed(0)},${t.bucketTipY.toStringAsFixed(0)})',
                                style: const TextStyle(
                                  color: Colors.cyanAccent,
                                  fontSize: 9,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              Text(
                                'CamX:${t.cameraX.toStringAsFixed(0)} | Segs:${t.activeSegmentCount}(gen:${t.totalGeneratedSegments}) [${t.terrainMinX.toStringAsFixed(0)}..${t.terrainMaxX.toStringAsFixed(0)}] GroundY:${t.groundHeightAtExcavator.toStringAsFixed(1)}',
                                style: const TextStyle(
                                  color: Colors.lightGreenAccent,
                                  fontSize: 9,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              Text(
                                'Dig:${t.isDiggingActive ? "ACTIVE" : "OFF"} | Dump:${t.isDumpingActive ? "ACTIVE" : "OFF"}(${t.isBucketDumpOriented ? "TILT" : "HOLD"}) | ModSamples:${t.modifiedTerrainSamples} | MaxDepth:${t.maxDigDepthPx.toStringAsFixed(1)}px',
                                style: TextStyle(
                                  color: t.isDiggingActive
                                      ? Colors.orangeAccent
                                      : (t.isDumpingActive
                                          ? Colors.lightGreenAccent
                                          : Colors.white70),
                                  fontSize: 9,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              Text(
                                'Bucket:${t.bucketSoilVolume.toStringAsFixed(1)}/${t.bucketCapacity.toStringAsFixed(0)} (${t.bucketFillPercentage.toStringAsFixed(1)}%) | DigStep:${t.soilRemovedPerUpdate.toStringAsFixed(1)}',
                                style: const TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 9,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              Text(
                                'DumpStep:${t.soilDepositedPerUpdate.toStringAsFixed(1)} | Deposited:${t.totalDepositedSoil.toStringAsFixed(1)} | Piles:${t.activeSoilPileCount}',
                                style: const TextStyle(
                                  color: Colors.lightGreenAccent,
                                  fontSize: 9,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ],
                          );
                        },
                      ),
                      const SizedBox(height: 6),
                      Wrap(
                        spacing: 6,
                        runSpacing: 4,
                        children: [
                          _buildButton(
                            label: config.showDebugPivots
                                ? 'Hide Pivots'
                                : 'Show Pivots',
                            isActive: config.showDebugPivots,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                    showDebugPivots: !config.showDebugPivots),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showHydraulicMarkers
                                ? 'Hide Hyd'
                                : 'Show Hyd',
                            isActive: config.showHydraulicMarkers,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showHydraulicMarkers:
                                      !config.showHydraulicMarkers,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showGroundContact
                                ? 'Hide Ground'
                                : 'Show Ground',
                            isActive: config.showGroundContact,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showGroundContact: !config.showGroundContact,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showComponentBounds
                                ? 'Hide Bounds'
                                : 'Show Bounds',
                            isActive: config.showComponentBounds,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showComponentBounds:
                                      !config.showComponentBounds,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showBucketTipMarker
                                ? 'Hide Tip'
                                : 'Show Tip',
                            isActive: config.showBucketTipMarker,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showBucketTipMarker:
                                      !config.showBucketTipMarker,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showBucketCollisionBounds
                                ? 'Hide BktBox'
                                : 'Show BktBox',
                            isActive: config.showBucketCollisionBounds,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showBucketCollisionBounds:
                                      !config.showBucketCollisionBounds,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showReachEnvelope
                                ? 'Hide Reach'
                                : 'Show Reach',
                            isActive: config.showReachEnvelope,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showReachEnvelope: !config.showReachEnvelope,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showTerrainDebug
                                ? 'Hide Terrain'
                                : 'Show Terrain',
                            isActive: config.showTerrainDebug,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showTerrainDebug: !config.showTerrainDebug,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showDiggingDebug
                                ? 'Hide Dig'
                                : 'Show Dig',
                            isActive: config.showDiggingDebug,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showDiggingDebug: !config.showDiggingDebug,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showSoilDebug
                                ? 'Hide Soil'
                                : 'Show Soil',
                            isActive: config.showSoilDebug,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showSoilDebug: !config.showSoilDebug,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.showRiggingDebugInfo
                                ? 'Hide Rig Info'
                                : 'Show Rig Info',
                            isActive: config.showRiggingDebugInfo,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  showRiggingDebugInfo:
                                      !config.showRiggingDebugInfo,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.useCompleteFallback
                                ? 'Articulated Rig'
                                : 'Fallback Img',
                            isActive: config.useCompleteFallback,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                  useCompleteFallback:
                                      !config.useCompleteFallback,
                                ),
                              );
                            },
                          ),
                          _buildButton(
                            label: config.forceModularView
                                ? 'Real Asset View'
                                : 'Modular Rig',
                            isActive: config.forceModularView,
                            onPressed: () {
                              game.updateConfig(
                                config.copyWith(
                                    forceModularView: !config.forceModularView),
                              );
                            },
                          ),
                        ],
                      ),
                      if (!config.useCompleteFallback) ...[
                        const Divider(color: Colors.white24, height: 10),
                        _buildRiggingSliders(config, spriteSet.hasAllEightComponents),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }

  Widget _buildCollapsedToggle(GameConfig config) {
    return InkWell(
      onTap: () => game.updateConfig(config.copyWith(showDebugOverlay: true)),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: Colors.black.withAlpha(170),
          borderRadius: BorderRadius.circular(4),
          border: Border.all(color: Colors.amber.withAlpha(140)),
        ),
        child: const Text(
          'DEBUG',
          style: TextStyle(
            color: Colors.amber,
            fontSize: 10,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
      ),
    );
  }

  Widget _buildRiggingSliders(GameConfig config, bool usingRealSprites) {
    final pose = config.rigPose;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Flexible(
              child: Text(
                usingRealSprites
                    ? 'RIGGING CONTROLS (REAL SPRITES)'
                    : 'RIGGING FK PREVIEW (SCAFFOLDING)',
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.cyanAccent,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            const SizedBox(width: 8),
            InkWell(
              onTap: game.resetRigPose,
              child: const Text(
                'RESET POSE',
                style: TextStyle(
                  color: Colors.amber,
                  fontSize: 9,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        ),
        _buildAngleSlider(
          label: 'Cabin',
          value: pose.cabinAngleDeg,
          min: ExcavatorRigPose.minCabinDeg,
          max: ExcavatorRigPose.maxCabinDeg,
          onChanged: (v) => game.updateRigPose(pose.copyWith(cabinAngleDeg: v)),
        ),
        _buildAngleSlider(
          label: 'Boom',
          value: pose.boomAngleDeg,
          min: ExcavatorRigPose.minBoomDeg,
          max: ExcavatorRigPose.maxBoomDeg,
          onChanged: (v) => game.updateRigPose(pose.copyWith(boomAngleDeg: v)),
        ),
        _buildAngleSlider(
          label: 'Stick',
          value: pose.stickAngleDeg,
          min: ExcavatorRigPose.minStickDeg,
          max: ExcavatorRigPose.maxStickDeg,
          onChanged: (v) => game.updateRigPose(pose.copyWith(stickAngleDeg: v)),
        ),
        _buildAngleSlider(
          label: 'Bucket',
          value: pose.bucketAngleDeg,
          min: ExcavatorRigPose.minBucketDeg,
          max: ExcavatorRigPose.maxBucketDeg,
          onChanged: (v) =>
              game.updateRigPose(pose.copyWith(bucketAngleDeg: v)),
        ),
      ],
    );
  }

  Widget _buildAngleSlider({
    required String label,
    required double value,
    required double min,
    required double max,
    required ValueChanged<double> onChanged,
  }) {
    return SizedBox(
      height: 22,
      child: Row(
        children: [
          SizedBox(
            width: 42,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.white70,
                fontSize: 9,
                fontFamily: 'monospace',
              ),
            ),
          ),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                trackHeight: 2,
                thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 5),
                overlayShape: const RoundSliderOverlayShape(overlayRadius: 10),
                activeTrackColor: Colors.amber,
                inactiveTrackColor: Colors.white24,
                thumbColor: Colors.amberAccent,
              ),
              child: Slider(
                value: value.clamp(min, max),
                min: min,
                max: max,
                onChanged: onChanged,
              ),
            ),
          ),
          SizedBox(
            width: 38,
            child: Text(
              '${value.toStringAsFixed(0)}°',
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.white,
                fontSize: 9,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildButton({
    required String label,
    required bool isActive,
    required VoidCallback onPressed,
  }) {
    return InkWell(
      onTap: onPressed,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        decoration: BoxDecoration(
          color: isActive ? Colors.amber.withAlpha(180) : Colors.white12,
          borderRadius: BorderRadius.circular(3),
          border: Border.all(
            color: isActive ? Colors.amber : Colors.white24,
            width: 1,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isActive ? Colors.black : Colors.white,
            fontSize: 9,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
      ),
    );
  }
}
