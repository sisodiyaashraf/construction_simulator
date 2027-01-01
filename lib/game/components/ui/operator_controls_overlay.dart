import 'package:flutter/material.dart';
import '../../../core/config/game_config.dart';
import '../../../features/home/industrial_theme.dart';
import '../../../systems/input/excavator_operator_input.dart';
import '../../construction_game.dart';
import '../../missions/mission_manager.dart';
import '../vehicles/cement_mixer/cement_mixer_drum_state.dart';
import '../vehicles/heavy_haul/lowboy_cargo_type.dart';
import '../vehicles/vehicle_type.dart';
import 'attachment_selection_dialog.dart';
import 'mechanical_console.dart';

/// Responsive landscape touchscreen operator interface kept fixed on screen.
///
/// Left side: press-and-hold Forward / Reverse locomotion pads.
/// Right side: press-and-hold Cabin, Boom, Stick, and Bucket controls.
/// Top-right: Reset Pose, Camera Follow toggle, and Operator / Dev Debug mode switch.
class OperatorControlsOverlayWidget extends StatelessWidget {
  const OperatorControlsOverlayWidget({required this.game, super.key});

  final ConstructionGame game;

  String _interactionButtonLabel() {
    if (!game.world.isReady) return 'INTERACT';
    if (game.world.excavator.attachmentManager.isBreakerActive) {
      return 'BREAK';
    }
    if (game.world.excavator.attachmentManager.isGrappleActive) {
      return game.world.excavator.carriedMaterialType != null
          ? 'RELEASE'
          : 'GRAB';
    }
    return game.world.excavator.carriedMaterialType != null
        ? 'RELEASE'
        : 'INTERACT';
  }

  IconData _interactionButtonIcon() {
    if (!game.world.isReady) return Icons.touch_app;
    if (game.world.excavator.attachmentManager.isBreakerActive) {
      return Icons.gavel;
    }
    if (game.world.excavator.attachmentManager.isGrappleActive) {
      return Icons.pan_tool;
    }
    return Icons.touch_app;
  }

  String _activeVehicleLabel() {
    if (!game.world.isReady) return 'EXCAVATOR';
    final vm = game.world.vehicleManager;
    if (vm.isDumpTruckActive) return 'TRUCK';
    if (vm.isTelehandlerActive) return 'TELEHANDLER';
    if (vm.isBackhoeLoaderActive) return 'BACKHOE';
    if (vm.isHeavyHaulActive) return 'HEAVY HAUL';
    if (vm.isMobileCraneActive) return 'CRANE';
    if (vm.isCementMixerActive) return 'MIXER';
    return 'EXCAVATOR';
  }

  IconData _activeVehicleIcon() {
    if (!game.world.isReady) return Icons.precision_manufacturing;
    final vm = game.world.vehicleManager;
    if (vm.isDumpTruckActive) return Icons.local_shipping;
    if (vm.isTelehandlerActive) return Icons.hardware;
    if (vm.isBackhoeLoaderActive) return Icons.agriculture;
    if (vm.isHeavyHaulActive) return Icons.departure_board;
    if (vm.isMobileCraneActive) return Icons.architecture;
    if (vm.isCementMixerActive) return Icons.cyclone;
    return Icons.precision_manufacturing;
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compactVertical = constraints.maxHeight < 380;
            final hPad = constraints.maxWidth < 760 ? 6.0 : 10.0;
            final vPad = compactVertical ? 4.0 : 8.0;
            return Padding(
              padding: EdgeInsets.symmetric(horizontal: hPad, vertical: vPad),
              child: ValueListenableBuilder<GameConfig>(
                valueListenable: game.configNotifier,
                builder: (context, config, _) {
                  return ValueListenableBuilder<bool>(
                    valueListenable: game.isPausedNotifier,
                    builder: (context, isPaused, _) {
                      if (isPaused) {
                        return const SizedBox.shrink();
                      }
                      Widget buildOverlayBody() {
                        Column buildColumn() => Column(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                _buildTopModeBar(context, config),
                                Expanded(
                                  child: IgnorePointer(
                                    child: Align(
                                      alignment: Alignment.topCenter,
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          top: compactVertical ? 4.0 : 8.0,
                                          left: (!config.showDebugOverlay &&
                                                  constraints.maxWidth < 1050)
                                              ? 256.0
                                              : 0.0,
                                          right: (config.showDebugOverlay &&
                                                  constraints.maxWidth < 1050)
                                              ? 256.0
                                              : 0.0,
                                        ),
                                        child: _InterlockWarningPill(
                                          notifier: game.interlockWarningNotifier,
                                          compact: compactVertical,
                                        ),
                                      ),
                                    ),
                                  ),
                                ),
                                _buildBottomControlPads(),
                              ],
                            );

                        if (!game.world.isReady) {
                          return buildColumn();
                        }
                        return ValueListenableBuilder(
                          valueListenable:
                              game.world.vehicleManager.activeVehicleNotifier,
                          builder: (context, activeVehicle, _) => buildColumn(),
                        );
                      }

                      if (game.world.isReady) {
                        return buildOverlayBody();
                      }
                      return FutureBuilder<void>(
                        future: game.world.readyFuture,
                        builder: (context, _) => buildOverlayBody(),
                      );
                    },
                  );
                },
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildTopModeBar(BuildContext context, GameConfig config) {
    final showEquip =
        !game.world.isReady || game.world.vehicleManager.isExcavatorActive;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Top-Left: Permanently visible MENU + PAUSE (never covered by Mission HUD)
        _ActionPillButton(
          key: const ValueKey('op_btn_pause_menu'),
          icon: Icons.menu_rounded,
          label: 'MENU',
          isActive: false,
          onTap: () => _openPauseSettingsMenu(context),
        ),
        const SizedBox(width: 4),
        _ActionPillButton(
          key: const ValueKey('op_btn_pause'),
          icon: Icons.pause,
          label: 'PAUSE',
          isActive: false,
          onTap: game.pauseGameplay,
        ),
        const SizedBox(width: 6),
        // Top-Center: PANEL 02 — 2D Side-View Game Map & Telemetry
        Expanded(
          child: ValueListenableBuilder<MissionUiState>(
            valueListenable: game.missionUiNotifier,
            builder: (context, ui, _) {
              final cfg = ui.config;
              return ChamferedConsoleFrame(
                key: const ValueKey('mission_hud_top_status'),
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                chamfer: 5.0,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Row(
                      children: [
                        const Icon(
                          Icons.flag_rounded,
                          size: 10,
                          color: IndustrialPalette.constructionOrange,
                        ),
                        const SizedBox(width: 4),
                        Expanded(
                          child: Text(
                            '${cfg.shortTitle} • ${ui.overallPercent}%',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: IndustrialTokens.telemetryValue.copyWith(
                              fontSize: 8.5,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 2),
                    ValueListenableBuilder<MapTrackingState>(
                      valueListenable: game.mapTrackingNotifier,
                      builder: (context, track, _) {
                        if (!game.world.isReady) {
                          return SideViewMiniMap(
                            key: const ValueKey('panel02_side_map'),
                            vehicleType: track.vehicleType,
                            vehicleX: track.worldX,
                            headingRadians: track.headingRadians,
                            terrainProfileOffsets: track.terrainProfileOffsets,
                            excavationMinX: cfg.excavationZone.minX,
                            excavationMaxX: cfg.excavationZone.maxX,
                            disposalMinX: cfg.disposalZone.minX,
                            disposalMaxX: cfg.disposalZone.maxX,
                          );
                        }
                        return ValueListenableBuilder<VehicleType>(
                          valueListenable:
                              game.world.vehicleManager.activeVehicleNotifier,
                          builder: (context, activeType, _) {
                            final isSameVehicle =
                                track.vehicleType == activeType;
                            return SideViewMiniMap(
                              key: const ValueKey('panel02_side_map'),
                              vehicleType: activeType,
                              vehicleX: isSameVehicle
                                  ? track.worldX
                                  : game
                                        .world
                                        .vehicleManager
                                        .activeVehicleWorldX,
                              headingRadians: isSameVehicle
                                  ? track.headingRadians
                                  : 0.0,
                              terrainProfileOffsets:
                                  track.terrainProfileOffsets,
                              excavationMinX: cfg.excavationZone.minX,
                              excavationMaxX: cfg.excavationZone.maxX,
                              disposalMinX: cfg.disposalZone.minX,
                              disposalMaxX: cfg.disposalZone.maxX,
                            );
                          },
                        );
                      },
                    ),
                  ],
                ),
              );
            },
          ),
        ),
        const SizedBox(width: 6),
        // Top-Right: Existing supported HUD toggles & actions
        Flexible(
          child: Align(
            alignment: Alignment.centerRight,
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerRight,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ActionPillButton(
                    key: const ValueKey('op_btn_reset_pose'),
                    icon: Icons.restart_alt,
                    label: 'RESET',
                    isActive: false,
                    onTap: game.resetRigPose,
                  ),
                  const SizedBox(width: 4),
                  _ActionPillButton(
                    key: const ValueKey('op_btn_cam_follow'),
                    icon: config.cameraFollowEnabled
                        ? Icons.videocam
                        : Icons.videocam_off,
                    label: config.cameraFollowEnabled
                        ? 'CAM FOLLOW'
                        : 'CAM FIXED',
                    isActive: config.cameraFollowEnabled,
                    onTap: () => game.updateConfig(
                      config.copyWith(
                        cameraFollowEnabled: !config.cameraFollowEnabled,
                      ),
                    ),
                  ),
                  const SizedBox(width: 4),
                  _ActionPillButton(
                    key: const ValueKey('op_btn_vehicle_switch'),
                    icon: _activeVehicleIcon(),
                    label: _activeVehicleLabel(),
                    isActive:
                        game.world.isReady &&
                        !game.world.vehicleManager.isExcavatorActive,
                    onTap: () {
                      if (game.world.isReady) {
                        game.world.handleTopBarVehicleAction(
                          developerDebugMode: config.developerDebugMode,
                        );
                      }
                    },
                  ),
                  if (showEquip) ...[
                    const SizedBox(width: 4),
                    _ActionPillButton(
                      key: const ValueKey('op_btn_equip'),
                      icon: Icons.extension_rounded,
                      label:
                          game.world.isReady &&
                              !game
                                  .world
                                  .excavator
                                  .attachmentManager
                                  .isBucketActive
                          ? game
                                .world
                                .excavator
                                .attachmentManager
                                .activeDefinition
                                .name
                                .toUpperCase()
                          : 'EQUIP',
                      isActive:
                          game.world.isReady &&
                          !game
                              .world
                              .excavator
                              .attachmentManager
                              .isBucketActive,
                      onTap: () => _openAttachmentSelectionDialog(context),
                    ),
                  ],
                  const SizedBox(width: 4),
                  _ActionPillButton(
                    key: const ValueKey('op_btn_interact'),
                    icon: _interactionButtonIcon(),
                    label: _interactionButtonLabel(),
                    isActive:
                        game.world.isReady && game.world.isInteractionAvailable,
                    onTap: game.performContextualInteraction,
                  ),
                  const SizedBox(width: 4),
                  _ActionPillButton(
                    key: const ValueKey('op_btn_mode_toggle'),
                    icon: config.developerDebugMode
                        ? Icons.bug_report
                        : Icons.construction,
                    label: config.developerDebugMode ? 'DEV DEBUG' : 'OPERATOR',
                    isActive: config.developerDebugMode,
                    onTap: game.toggleDeveloperMode,
                  ),
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Future<void> _openAttachmentSelectionDialog(BuildContext context) async {
    game.releaseAllInputs();
    await showDialog<void>(
      context: context,
      builder: (dialogContext) {
        return AttachmentSelectionDialog(
          activeType: game.world.excavator.attachmentManager.activeType,
          preservedBucketSoil:
              game.world.excavator.attachmentManager.preservedBucketSoilVolume,
          onSelectAttachment: (type) {
            game.world.equipAttachment(type);
          },
        );
      },
    );
  }

  Future<void> _openPauseSettingsMenu(BuildContext context) async {
    game.releaseAllInputs();
    final t = game.telemetryNotifier.value;
    await showDialog<void>(
      context: context,
      builder: (menuContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A222D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Colors.amber, width: 1.5),
          ),
          titlePadding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          contentPadding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          title: const Row(
            children: [
              Icon(Icons.pause_circle_outline, color: Colors.amber, size: 18),
              SizedBox(width: 8),
              Text(
                'SIMULATOR SETTINGS',
                style: TextStyle(
                  color: Colors.amber,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    'World X: ${t.worldX.toStringAsFixed(0)} | '
                    'Bucket: ${t.bucketSoilVolume.toStringAsFixed(0)} | '
                    'Piles: ${t.activeSoilPileCount} (${t.totalDepositedSoil.toStringAsFixed(0)})',
                    style: const TextStyle(
                      color: Colors.white70,
                      fontSize: 10.5,
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    key: const ValueKey('menu_btn_reset_world'),
                    onPressed: () async {
                      final confirmed = await _showResetWorldConfirmation(
                        menuContext,
                      );
                      if (confirmed == true) {
                        await game.resetWorldSafely();
                        if (menuContext.mounted) {
                          Navigator.of(menuContext).pop();
                        }
                      }
                    },
                    icon: const Icon(
                      Icons.delete_forever,
                      color: Colors.deepOrangeAccent,
                      size: 18,
                    ),
                    label: const Text(
                      'RESET WORLD',
                      style: TextStyle(
                        color: Colors.deepOrangeAccent,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Colors.deepOrangeAccent),
                      padding: const EdgeInsets.symmetric(vertical: 10),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('menu_btn_resume'),
              onPressed: () => Navigator.of(menuContext).pop(),
              child: const Text(
                'RESUME',
                style: TextStyle(
                  color: Colors.amberAccent,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Future<bool?> _showResetWorldConfirmation(BuildContext context) {
    return showDialog<bool>(
      context: context,
      barrierDismissible: true,
      builder: (confirmContext) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A222D),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
            side: const BorderSide(color: Colors.deepOrangeAccent, width: 1.5),
          ),
          titlePadding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
          contentPadding: const EdgeInsets.fromLTRB(16, 6, 16, 8),
          actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
          title: const Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Colors.deepOrangeAccent,
                size: 18,
              ),
              SizedBox(width: 8),
              Text(
                'CONFIRM RESET WORLD',
                style: TextStyle(
                  color: Colors.deepOrangeAccent,
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ],
          ),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: const SingleChildScrollView(
              child: Text(
                'Terrain changes, bucket soil contents, deposited soil piles, saved excavator position, and all campaign progress & coins will be cleared and restored to initial spawn.',
                style: TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
            ),
          ),
          actions: [
            TextButton(
              key: const ValueKey('confirm_reset_cancel'),
              onPressed: () => Navigator.of(confirmContext).pop(false),
              child: const Text(
                'CANCEL',
                style: TextStyle(
                  color: Colors.white70,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
            ElevatedButton(
              key: const ValueKey('confirm_reset_confirm'),
              onPressed: () => Navigator.of(confirmContext).pop(true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.deepOrangeAccent,
                foregroundColor: Colors.black,
              ),
              child: const Text(
                'RESET WORLD',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBottomControlPads() {
    if (game.world.isReady && game.world.vehicleManager.isDumpTruckActive) {
      return _buildDumpTruckControlPads();
    }
    if (game.world.isReady && game.world.vehicleManager.isTelehandlerActive) {
      return _buildTelehandlerControlPads();
    }
    if (game.world.isReady && game.world.vehicleManager.isBackhoeLoaderActive) {
      return _buildBackhoeLoaderControlPads();
    }
    if (game.world.isReady && game.world.vehicleManager.isHeavyHaulActive) {
      return _buildHeavyHaulControlPads();
    }
    if (game.world.isReady && game.world.vehicleManager.isMobileCraneActive) {
      return _buildMobileCraneControlPads();
    }
    if (game.world.isReady && game.world.vehicleManager.isCementMixerActive) {
      return _buildCementMixerControlPads();
    }
    return _buildExcavatorControlPads();
  }

  Widget _buildDumpTruckControlPads() {
    final dt = game.world.dumpTruck;
    return ValueListenableBuilder<ExcavatorTelemetry>(
      valueListenable: game.telemetryNotifier,
      builder: (context, telemetry, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ChamferedConsoleFrame(
              title: 'PANEL 03 • DRIVE & BRAKE',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MechanicalHoldButton(
                    key: const ValueKey('dt_btn_reverse'),
                    icon: Icons.arrow_back,
                    label: 'REV',
                    width: 52,
                    height: 44,
                    onHoldChanged: (pressed) => dt.isDrivingReverse = pressed,
                  ),
                  const SizedBox(width: 4),
                  MechanicalHoldButton(
                    key: const ValueKey('dt_btn_forward'),
                    icon: Icons.arrow_forward,
                    label: 'FWD',
                    width: 52,
                    height: 44,
                    onHoldChanged: (pressed) => dt.isDrivingForward = pressed,
                  ),
                  const SizedBox(width: 4),
                  MechanicalHoldButton(
                    key: const ValueKey('dt_btn_brake'),
                    icon: Icons.stop_circle,
                    label: 'BRAKE',
                    width: 52,
                    height: 44,
                    activeColor: IndustrialPalette.statusDanger,
                    onHoldChanged: (pressed) => dt.isBraking = pressed,
                  ),
                ],
              ),
            ),
            ChamferedConsoleFrame(
              title: 'PANEL 04 • DUMP BED',
              borderColor: IndustrialPalette.constructionOrange.withAlpha(150),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ActionPillButton(
                    key: const ValueKey('dt_btn_load'),
                    icon: Icons.move_to_inbox,
                    label: 'LOAD',
                    isActive:
                        game.world.isReady &&
                        game.world.excavator.bucketSoil.hasSoil,
                    onTap: game.world.transferSoilFromBucketToTruck,
                  ),
                  const SizedBox(width: 4),
                  MechanicalHoldButton(
                    key: const ValueKey('dt_btn_bed_up'),
                    icon: Icons.navigation,
                    label: 'BED UP',
                    width: 52,
                    height: 44,
                    onHoldChanged: (pressed) => dt.isRaisingBed = pressed,
                  ),
                  const SizedBox(width: 4),
                  MechanicalHoldButton(
                    key: const ValueKey('dt_btn_bed_dn'),
                    icon: Icons.south,
                    label: 'BED DN',
                    width: 52,
                    height: 44,
                    onHoldChanged: (pressed) => dt.isLoweringBed = pressed,
                  ),
                  const SizedBox(width: 4),
                  MechanicalHoldButton(
                    key: const ValueKey('dt_btn_unload'),
                    icon: Icons.unarchive,
                    label: dt.cargoVolume > 0 ? 'UNLOAD' : 'EMPTY',
                    width: 54,
                    height: 44,
                    activeColor: IndustrialPalette.statusSuccess,
                    onHoldChanged: (pressed) => dt.isUnloadingCargo = pressed,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTelehandlerControlPads() {
    final th = game.world.telehandler;
    return ValueListenableBuilder<ExcavatorTelemetry>(
      valueListenable: game.telemetryNotifier,
      builder: (context, telemetry, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ChamferedConsoleFrame(
              title: 'PANEL 03 • DRIVE & STAB',
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_reverse'),
                        icon: Icons.arrow_back,
                        label: 'REV',
                        width: 48,
                        height: 36,
                        fontSize: 8.0,
                        onHoldChanged: (pressed) =>
                            th.isDrivingReverse = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_forward'),
                        icon: Icons.arrow_forward,
                        label: 'FWD',
                        width: 48,
                        height: 36,
                        fontSize: 8.0,
                        onHoldChanged: (pressed) =>
                            th.isDrivingForward = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_brake'),
                        icon: Icons.stop_circle,
                        label: 'BRAKE',
                        width: 50,
                        height: 36,
                        fontSize: 8.0,
                        activeColor: IndustrialPalette.statusDanger,
                        onHoldChanged: (pressed) => th.isBraking = pressed,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_outrigger_deploy'),
                        icon: Icons.vertical_align_bottom,
                        label: th.isOutriggerDeployed ? 'OUT ON' : 'OUT DN',
                        width: 74,
                        height: 34,
                        iconSize: 13,
                        fontSize: 8.0,
                        onHoldChanged: (pressed) =>
                            th.isDeployingOutriggers = pressed,
                      ),
                      const SizedBox(width: 4),
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_outrigger_retract'),
                        icon: Icons.vertical_align_top,
                        label: 'OUT UP',
                        width: 74,
                        height: 34,
                        iconSize: 13,
                        fontSize: 8.0,
                        onHoldChanged: (pressed) =>
                            th.isRetractingOutriggers = pressed,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            ChamferedConsoleFrame(
              title: 'PANEL 04 • BOOM & FORK',
              borderColor: IndustrialPalette.constructionOrange.withAlpha(150),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_boom_up'),
                        icon: Icons.arrow_upward,
                        label: 'BOOM UP',
                        width: 48,
                        height: 36,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) => th.isRaisingBoom = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_boom_dn'),
                        icon: Icons.arrow_downward,
                        label: 'BOOM DN',
                        width: 48,
                        height: 36,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) => th.isLoweringBoom = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_boom_ext'),
                        icon: Icons.east,
                        label: 'EXTEND',
                        width: 46,
                        height: 36,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            th.isExtendingBoom = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_boom_ret'),
                        icon: Icons.west,
                        label: 'RETRACT',
                        width: 46,
                        height: 36,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            th.isRetractingBoom = pressed,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_fork_up'),
                        icon: Icons.rotate_left,
                        label: 'FK UP',
                        width: 50,
                        height: 34,
                        iconSize: 13,
                        fontSize: 8.0,
                        onHoldChanged: (pressed) =>
                            th.isTiltingForkUp = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('th_btn_fork_dn'),
                        icon: Icons.rotate_right,
                        label: 'FK DN',
                        width: 50,
                        height: 34,
                        iconSize: 13,
                        fontSize: 8.0,
                        onHoldChanged: (pressed) =>
                            th.isTiltingForkDown = pressed,
                      ),
                      const SizedBox(width: 5),
                      _ActionPillButton(
                        key: const ValueKey('th_btn_interact'),
                        icon: Icons.pan_tool_alt,
                        label: th.isCarryingPayload ? 'PLACE' : 'PICKUP',
                        isActive: th.isCarryingPayload,
                        onTap: game.world.performTelehandlerInteract,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildBackhoeLoaderControlPads() {
    final bh = game.world.backhoeLoader;
    return ValueListenableBuilder<ExcavatorTelemetry>(
      valueListenable: game.telemetryNotifier,
      builder: (context, telemetry, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(115),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.yellowAccent.withAlpha(150)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HoldControlButton(
                    key: const ValueKey('bh_btn_reverse'),
                    icon: Icons.arrow_back,
                    label: 'REV',
                    width: 48,
                    height: 46,
                    onHoldChanged: (pressed) => bh.input.moveReverse = pressed,
                  ),
                  const SizedBox(width: 4),
                  _HoldControlButton(
                    key: const ValueKey('bh_btn_forward'),
                    icon: Icons.arrow_forward,
                    label: 'FWD',
                    width: 48,
                    height: 46,
                    onHoldChanged: (pressed) => bh.input.moveForward = pressed,
                  ),
                  const SizedBox(width: 4),
                  _HoldControlButton(
                    key: const ValueKey('bh_btn_stab'),
                    icon: Icons.vertical_align_bottom,
                    label: bh.isStabilizerDeployed ? 'STAB ON' : 'STAB OFF',
                    width: 58,
                    height: 46,
                    onHoldChanged: (pressed) {
                      if (pressed) {
                        bh.input.deployStabilizers = !bh.isStabilizerDeployed;
                        bh.input.retractStabilizers =
                            !bh.input.deployStabilizers;
                      }
                    },
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: Colors.black.withAlpha(115),
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.yellowAccent.withAlpha(150)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_farm_up'),
                        icon: Icons.arrow_upward,
                        label: 'F-UP',
                        width: 46,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8.5,
                        onHoldChanged: (pressed) =>
                            bh.input.frontArmUp = pressed,
                      ),
                      const SizedBox(width: 3),
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_farm_dn'),
                        icon: Icons.arrow_downward,
                        label: 'F-DN',
                        width: 46,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8.5,
                        onHoldChanged: (pressed) =>
                            bh.input.frontArmDown = pressed,
                      ),
                      const SizedBox(width: 3),
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_fbkt_crl'),
                        icon: Icons.close_fullscreen,
                        label: 'F-CRL',
                        width: 48,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8.5,
                        onHoldChanged: (pressed) =>
                            bh.input.frontBucketCurl = pressed,
                      ),
                      const SizedBox(width: 3),
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_fbkt_dump'),
                        icon: Icons.unarchive,
                        label: 'F-DUMP',
                        width: 52,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8.5,
                        onHoldChanged: (pressed) =>
                            bh.input.frontBucketDump = pressed,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_rboom_up'),
                        icon: Icons.arrow_upward,
                        label: 'R-UP',
                        width: 42,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8,
                        onHoldChanged: (pressed) =>
                            bh.input.rearBoomUp = pressed,
                      ),
                      const SizedBox(width: 3),
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_rboom_dn'),
                        icon: Icons.arrow_downward,
                        label: 'R-DN',
                        width: 42,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8,
                        onHoldChanged: (pressed) =>
                            bh.input.rearBoomDown = pressed,
                      ),
                      const SizedBox(width: 3),
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_rdip_ext'),
                        icon: Icons.unfold_more,
                        label: 'R-EXT',
                        width: 44,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8,
                        onHoldChanged: (pressed) =>
                            bh.input.rearDipperExtend = pressed,
                      ),
                      const SizedBox(width: 3),
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_rdip_ret'),
                        icon: Icons.unfold_less,
                        label: 'R-RET',
                        width: 44,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8,
                        onHoldChanged: (pressed) =>
                            bh.input.rearDipperRetract = pressed,
                      ),
                      const SizedBox(width: 3),
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_rbkt_crl'),
                        icon: Icons.hardware,
                        label: 'R-DIG',
                        width: 44,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8,
                        onHoldChanged: (pressed) =>
                            bh.input.rearBucketCurl = pressed,
                      ),
                      const SizedBox(width: 3),
                      _HoldControlButton(
                        key: const ValueKey('bh_btn_rbkt_dmp'),
                        icon: Icons.south,
                        label: 'R-DMP',
                        width: 44,
                        height: 36,
                        iconSize: 13,
                        fontSize: 8,
                        onHoldChanged: (pressed) =>
                            bh.input.rearBucketDump = pressed,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildHeavyHaulControlPads() {
    final hh = game.world.heavyHaul;
    return ValueListenableBuilder<ExcavatorTelemetry>(
      valueListenable: game.telemetryNotifier,
      builder: (context, telemetry, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ChamferedConsoleFrame(
              title: 'PANEL 03 • TRACTOR',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MechanicalHoldButton(
                    key: const ValueKey('hh_btn_reverse'),
                    icon: Icons.arrow_back,
                    label: 'REV',
                    width: 46,
                    height: 44,
                    onHoldChanged: (pressed) => hh.input.moveReverse = pressed,
                  ),
                  const SizedBox(width: 3),
                  MechanicalHoldButton(
                    key: const ValueKey('hh_btn_forward'),
                    icon: Icons.arrow_forward,
                    label: 'FWD',
                    width: 46,
                    height: 44,
                    onHoldChanged: (pressed) => hh.input.moveForward = pressed,
                  ),
                  const SizedBox(width: 3),
                  MechanicalHoldButton(
                    key: const ValueKey('hh_btn_steer_l'),
                    icon: Icons.rotate_left,
                    label: 'L',
                    width: 38,
                    height: 44,
                    onHoldChanged: (pressed) => hh.input.steerLeft = pressed,
                  ),
                  const SizedBox(width: 3),
                  MechanicalHoldButton(
                    key: const ValueKey('hh_btn_steer_r'),
                    icon: Icons.rotate_right,
                    label: 'R',
                    width: 38,
                    height: 44,
                    onHoldChanged: (pressed) => hh.input.steerRight = pressed,
                  ),
                ],
              ),
            ),
            ChamferedConsoleFrame(
              title: 'PANEL 04 • LOWBOY & CARGO',
              borderColor: IndustrialPalette.constructionOrange.withAlpha(150),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _HoldControlButton(
                        key: const ValueKey('hh_btn_ramp_dn'),
                        icon: Icons.south,
                        label: 'RAMP DN',
                        width: 58,
                        height: 38,
                        iconSize: 13,
                        fontSize: 8.5,
                        onHoldChanged: (pressed) =>
                            hh.input.deployRamps = pressed,
                      ),
                      const SizedBox(width: 4),
                      _HoldControlButton(
                        key: const ValueKey('hh_btn_ramp_up'),
                        icon: Icons.north,
                        label: 'RAMP UP',
                        width: 58,
                        height: 38,
                        iconSize: 13,
                        fontSize: 8.5,
                        onHoldChanged: (pressed) =>
                            hh.input.retractRamps = pressed,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _ActionPillButton(
                        key: const ValueKey('hh_btn_select_cargo'),
                        icon: Icons.category,
                        label: hh.selectedCargoType.displayName,
                        isActive: !hh.isCargoLoaded,
                        onTap: () {
                          hh.cycleCargoType();
                        },
                      ),
                      const SizedBox(width: 4),
                      _ActionPillButton(
                        key: const ValueKey('hh_btn_load'),
                        icon: Icons.add_box,
                        label: 'LOAD EQ',
                        isActive: hh.isRampFullyDeployed && !hh.isCargoLoaded,
                        onTap: game.world.performHeavyHaulLoadEquipment,
                      ),
                      const SizedBox(width: 4),
                      _ActionPillButton(
                        key: const ValueKey('hh_btn_secure'),
                        icon: Icons.lock,
                        label: hh.isCargoSecured ? 'SECURED' : 'SECURE',
                        isActive: hh.isCargoSecured,
                        onTap: () {
                          hh.toggleCargoSecuring(!hh.isCargoSecured);
                        },
                      ),
                      const SizedBox(width: 4),
                      _ActionPillButton(
                        key: const ValueKey('hh_btn_unload'),
                        icon: Icons.unarchive,
                        label: 'UNLOAD',
                        isActive:
                            hh.isCargoLoaded &&
                            !hh.isCargoSecured &&
                            hh.isRampFullyDeployed,
                        onTap: game.world.performHeavyHaulUnloadEquipment,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildMobileCraneControlPads() {
    final mc = game.world.mobileCrane;
    return ValueListenableBuilder<ExcavatorTelemetry>(
      valueListenable: game.telemetryNotifier,
      builder: (context, telemetry, _) {
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            ChamferedConsoleFrame(
              title: 'PANEL 03 • CARRIER & STAB',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MechanicalHoldButton(
                    key: const ValueKey('mc_btn_reverse'),
                    icon: Icons.arrow_back,
                    label: 'REV',
                    width: 44,
                    height: 44,
                    onHoldChanged: (pressed) => mc.input.moveReverse = pressed,
                  ),
                  const SizedBox(width: 3),
                  MechanicalHoldButton(
                    key: const ValueKey('mc_btn_forward'),
                    icon: Icons.arrow_forward,
                    label: 'FWD',
                    width: 44,
                    height: 44,
                    onHoldChanged: (pressed) => mc.input.moveForward = pressed,
                  ),
                  const SizedBox(width: 3),
                  MechanicalHoldButton(
                    key: const ValueKey('mc_btn_brake'),
                    icon: Icons.stop_circle_outlined,
                    label: 'BRAKE',
                    width: 46,
                    height: 44,
                    activeColor: IndustrialPalette.statusDanger,
                    onHoldChanged: (pressed) => mc.input.brake = pressed,
                  ),
                  const SizedBox(width: 3),
                  MechanicalHoldButton(
                    key: const ValueKey('mc_btn_stab'),
                    icon: Icons.vertical_align_bottom,
                    label: mc.isOutriggerDeployed ? 'STAB ON' : 'STAB OFF',
                    width: 54,
                    height: 44,
                    onHoldChanged: (pressed) {
                      if (pressed) {
                        mc.input.deployOutriggers = !mc.isOutriggerDeployed;
                        mc.input.retractOutriggers = !mc.input.deployOutriggers;
                      }
                    },
                  ),
                ],
              ),
            ),
            ChamferedConsoleFrame(
              title: 'PANEL 04 • CRANE & WINCH',
              borderColor: IndustrialPalette.constructionOrange.withAlpha(150),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MechanicalHoldButton(
                        key: const ValueKey('mc_btn_rot_l'),
                        icon: Icons.rotate_left,
                        label: 'ROT L',
                        width: 42,
                        height: 34,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            mc.input.rotateLeft = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('mc_btn_rot_r'),
                        icon: Icons.rotate_right,
                        label: 'ROT R',
                        width: 42,
                        height: 34,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            mc.input.rotateRight = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('mc_btn_boom_up'),
                        icon: Icons.arrow_upward,
                        label: 'BM UP',
                        width: 42,
                        height: 34,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            mc.input.raiseBoom = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('mc_btn_boom_dn'),
                        icon: Icons.arrow_downward,
                        label: 'BM DN',
                        width: 42,
                        height: 34,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            mc.input.lowerBoom = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('mc_btn_boom_ext'),
                        icon: Icons.east,
                        label: 'EXT',
                        width: 38,
                        height: 34,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            mc.input.extendBoom = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('mc_btn_boom_ret'),
                        icon: Icons.west,
                        label: 'RET',
                        width: 38,
                        height: 34,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            mc.input.retractBoom = pressed,
                      ),
                    ],
                  ),
                  const SizedBox(height: 3),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MechanicalHoldButton(
                        key: const ValueKey('mc_btn_hook_dn'),
                        icon: Icons.south,
                        label: 'HOOK DN',
                        width: 50,
                        height: 34,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            mc.input.lowerHook = pressed,
                      ),
                      const SizedBox(width: 3),
                      MechanicalHoldButton(
                        key: const ValueKey('mc_btn_hook_up'),
                        icon: Icons.north,
                        label: 'HOOK UP',
                        width: 50,
                        height: 34,
                        iconSize: 13,
                        fontSize: 7.5,
                        onHoldChanged: (pressed) =>
                            mc.input.raiseHook = pressed,
                      ),
                      const SizedBox(width: 5),
                      _ActionPillButton(
                        key: const ValueKey('mc_btn_hook_cargo'),
                        icon: mc.isCarryingCargo
                            ? Icons.lock_open
                            : Icons.anchor,
                        label: mc.isCarryingCargo ? 'RELEASE' : 'ATTACH',
                        isActive: mc.isCarryingCargo,
                        onTap: game.world.performMobileCraneHookAction,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildCementMixerControlPads() {
    final cmx = game.world.cementMixer;
    return ValueListenableBuilder<ExcavatorTelemetry>(
      valueListenable: game.telemetryNotifier,
      builder: (context, telemetry, _) {
        final isDrumRunning = cmx.drumState != CementMixerDrumState.stopped;
        final isMixing = cmx.drumState == CementMixerDrumState.mixing ||
            cmx.drumState == CementMixerDrumState.slow ||
            cmx.drumState == CementMixerDrumState.fast;
        final isUnloading =
            cmx.drumState == CementMixerDrumState.reverseUnloading;
        return Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xBB141A21),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF455A64)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _HoldControlButton(
                    key: const ValueKey('cmx_btn_rev'),
                    icon: Icons.arrow_back,
                    label: 'REV',
                    width: 48,
                    height: 40,
                    iconSize: 14,
                    fontSize: 9,
                    onHoldChanged: (p) => cmx.input.driveReverse = p,
                  ),
                  const SizedBox(width: 5),
                  _HoldControlButton(
                    key: const ValueKey('cmx_btn_fwd'),
                    icon: Icons.arrow_forward,
                    label: 'FWD',
                    width: 48,
                    height: 40,
                    iconSize: 14,
                    fontSize: 9,
                    onHoldChanged: (p) => cmx.input.driveForward = p,
                  ),
                  const SizedBox(width: 5),
                  _HoldControlButton(
                    key: const ValueKey('cmx_btn_brake'),
                    icon: Icons.stop_circle_outlined,
                    label: 'BRAKE',
                    width: 50,
                    height: 40,
                    iconSize: 14,
                    fontSize: 9,
                    onHoldChanged: (p) => cmx.input.brake = p,
                  ),
                ],
              ),
            ),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
              decoration: BoxDecoration(
                color: const Color(0xBB141A21),
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: const Color(0xFF455A64)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _ActionPillButton(
                    key: const ValueKey('cmx_btn_start_stop'),
                    icon: isDrumRunning ? Icons.pause : Icons.play_arrow,
                    label: isDrumRunning ? 'STOP' : 'START',
                    isActive: isDrumRunning,
                    onTap: () => isDrumRunning ? cmx.stopDrum() : cmx.startDrum(),
                  ),
                  const SizedBox(width: 5),
                  _ActionPillButton(
                    key: const ValueKey('cmx_btn_mix'),
                    icon: Icons.cyclone,
                    label: 'MIX',
                    isActive: isMixing,
                    onTap: () =>
                        cmx.setDrumState(CementMixerDrumState.mixing),
                  ),
                  const SizedBox(width: 5),
                  _ActionPillButton(
                    key: const ValueKey('cmx_btn_speed'),
                    icon: Icons.speed,
                    label: cmx.drumState.name.toUpperCase(),
                    isActive: cmx.drumState == CementMixerDrumState.fast,
                    onTap: cmx.cycleDrumSpeed,
                  ),
                  const SizedBox(width: 5),
                  _ActionPillButton(
                    key: const ValueKey('cmx_btn_unload'),
                    icon: Icons.water_drop,
                    label: isUnloading ? 'STOP UNLOAD' : 'UNLOAD',
                    isActive: isUnloading,
                    onTap: () => isUnloading
                        ? cmx.finishUnloading()
                        : cmx.beginUnloading(),
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _buildExcavatorControlPads() {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        // PANEL 03: Physical Drive & Traction Console
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            ValueListenableBuilder<ExcavatorTelemetry>(
              valueListenable: game.telemetryNotifier,
              builder: (context, telemetry, _) {
                final isDriving = telemetry.velocityX.abs() > 1.0;
                return Container(
                  margin: const EdgeInsets.only(bottom: 3),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 2,
                  ),
                  decoration: IndustrialTokens.panelDecoration(
                    borderColor: isDriving
                        ? IndustrialPalette.constructionOrange
                        : IndustrialPalette.hairlineBorder,
                  ),
                  child: Text(
                    'TRACK ${telemetry.velocityX.toStringAsFixed(0)} px/s | X:${telemetry.worldX.toStringAsFixed(0)}',
                    style: IndustrialTokens.telemetryValue.copyWith(
                      color: isDriving
                          ? IndustrialPalette.constructionOrange
                          : IndustrialPalette.textPrimary,
                      fontSize: 8.5,
                    ),
                  ),
                );
              },
            ),
            ChamferedConsoleFrame(
              title: 'PANEL 03 • TRACTION',
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  MechanicalHoldButton(
                    key: const ValueKey('op_btn_reverse'),
                    icon: Icons.arrow_back,
                    label: 'REV',
                    width: 58,
                    height: 48,
                    onHoldChanged: (pressed) => game.setOperatorControl(
                      OperatorControlAction.moveReverse,
                      pressed,
                    ),
                  ),
                  const SizedBox(width: 6),
                  MechanicalHoldButton(
                    key: const ValueKey('op_btn_forward'),
                    icon: Icons.arrow_forward,
                    label: 'FWD',
                    width: 58,
                    height: 48,
                    onHoldChanged: (pressed) => game.setOperatorControl(
                      OperatorControlAction.moveForward,
                      pressed,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),

        // PANEL 04: Ergonomic Kinetic Machinery Controls
        Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                ValueListenableBuilder<ExcavatorTelemetry>(
                  valueListenable: game.telemetryNotifier,
                  builder: (context, telemetry, _) {
                    final pct = telemetry.bucketFillPercentage.clamp(
                      0.0,
                      100.0,
                    );
                    final isDig = telemetry.isDiggingActive;
                    final isDump = telemetry.isDumpingActive;
                    final needTilt =
                        isDump &&
                        telemetry.bucketSoilVolume > 0.0 &&
                        !telemetry.isBucketDumpOriented;
                    final Color statusColor = isDig
                        ? IndustrialPalette.constructionOrange
                        : (needTilt
                              ? Colors.amberAccent
                              : (isDump
                                    ? IndustrialPalette.statusSuccess
                                    : IndustrialPalette.textSecondary));
                    final String statusLabel = isDig
                        ? 'DIG'
                        : (needTilt
                              ? 'TILT'
                              : (isDump
                                    ? 'POUR'
                                    : '${pct.toStringAsFixed(0)}%'));

                    return Container(
                      width: 60,
                      margin: const EdgeInsets.only(bottom: 3),
                      padding: const EdgeInsets.symmetric(
                        horizontal: 5,
                        vertical: 2,
                      ),
                      decoration: IndustrialTokens.panelDecoration(
                        borderColor: (isDig || isDump)
                            ? statusColor
                            : IndustrialPalette.hairlineBorder,
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            statusLabel,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              color: statusColor,
                              fontSize: 8,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                          const SizedBox(height: 2),
                          ClipRRect(
                            borderRadius: BorderRadius.circular(2),
                            child: LinearProgressIndicator(
                              value: pct / 100.0,
                              minHeight: 3,
                              backgroundColor: Colors.white12,
                              valueColor: AlwaysStoppedAnimation<Color>(
                                pct >= 95.0
                                    ? IndustrialPalette.constructionOrange
                                    : Colors.amberAccent,
                              ),
                            ),
                          ),
                        ],
                      ),
                    );
                  },
                ),
                ChamferedConsoleFrame(
                  borderColor: IndustrialPalette.constructionOrange
                      .withAlpha(150),
                  padding: const EdgeInsets.all(5),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      MechanicalHoldButton(
                        key: const ValueKey('op_btn_dig'),
                        icon: Icons.hardware,
                        label: 'DIG',
                        width: 52,
                        height: 44,
                        iconSize: 16,
                        fontSize: 9,
                        activeColor: IndustrialPalette.constructionOrange,
                        onHoldChanged: (pressed) => game.setOperatorControl(
                          OperatorControlAction.dig,
                          pressed,
                        ),
                      ),
                      const SizedBox(height: 4),
                      MechanicalHoldButton(
                        key: const ValueKey('op_btn_dump'),
                        icon: Icons.arrow_downward,
                        label: 'DUMP',
                        width: 52,
                        height: 44,
                        iconSize: 16,
                        fontSize: 9,
                        activeColor: IndustrialPalette.statusSuccess,
                        onHoldChanged: (pressed) => game.setOperatorControl(
                          OperatorControlAction.dump,
                          pressed,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(width: 6),
            ChamferedConsoleFrame(
              title: 'PANEL 04 • KINETIC ARM',
              padding: const EdgeInsets.all(5),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPairGroup(
                        title: 'SLEW',
                        leftKey: const ValueKey('op_btn_cabin_left'),
                        leftIcon: Icons.rotate_left,
                        leftLabel: 'L',
                        onLeft: (p) => game.setOperatorControl(
                          OperatorControlAction.cabinLeft,
                          p,
                        ),
                        rightKey: const ValueKey('op_btn_cabin_right'),
                        rightIcon: Icons.rotate_right,
                        rightLabel: 'R',
                        onRight: (p) => game.setOperatorControl(
                          OperatorControlAction.cabinRight,
                          p,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _buildPairGroup(
                        title: 'BOOM',
                        leftKey: const ValueKey('op_btn_boom_up'),
                        leftIcon: Icons.arrow_upward,
                        leftLabel: 'UP',
                        onLeft: (p) => game.setOperatorControl(
                          OperatorControlAction.boomRaise,
                          p,
                        ),
                        rightKey: const ValueKey('op_btn_boom_down'),
                        rightIcon: Icons.arrow_downward,
                        rightLabel: 'DN',
                        onRight: (p) => game.setOperatorControl(
                          OperatorControlAction.boomLower,
                          p,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      _buildPairGroup(
                        title: 'STICK',
                        leftKey: const ValueKey('op_btn_stick_extend'),
                        leftIcon: Icons.unfold_more,
                        leftLabel: 'OUT',
                        onLeft: (p) => game.setOperatorControl(
                          OperatorControlAction.stickExtend,
                          p,
                        ),
                        rightKey: const ValueKey('op_btn_stick_retract'),
                        rightIcon: Icons.unfold_less,
                        rightLabel: 'IN',
                        onRight: (p) => game.setOperatorControl(
                          OperatorControlAction.stickRetract,
                          p,
                        ),
                      ),
                      const SizedBox(width: 6),
                      _buildPairGroup(
                        title: 'BUCKET',
                        leftKey: const ValueKey('op_btn_bucket_open'),
                        leftIcon: Icons.open_in_full,
                        leftLabel: 'OPN',
                        onLeft: (p) => game.setOperatorControl(
                          OperatorControlAction.bucketOpen,
                          p,
                        ),
                        rightKey: const ValueKey('op_btn_bucket_curl'),
                        rightIcon: Icons.close_fullscreen,
                        rightLabel: 'CRL',
                        onRight: (p) => game.setOperatorControl(
                          OperatorControlAction.bucketCurl,
                          p,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildPairGroup({
    required String title,
    required Key leftKey,
    required IconData leftIcon,
    required String leftLabel,
    required ValueChanged<bool> onLeft,
    required Key rightKey,
    required IconData rightIcon,
    required String rightLabel,
    required ValueChanged<bool> onRight,
  }) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: Colors.amberAccent,
            fontSize: 8,
            fontWeight: FontWeight.bold,
            fontFamily: 'monospace',
          ),
        ),
        const SizedBox(height: 2),
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            _HoldControlButton(
              key: leftKey,
              icon: leftIcon,
              label: leftLabel,
              width: 48,
              height: 38,
              iconSize: 15,
              fontSize: 8.5,
              onHoldChanged: onLeft,
            ),
            const SizedBox(width: 3),
            _HoldControlButton(
              key: rightKey,
              icon: rightIcon,
              label: rightLabel,
              width: 48,
              height: 38,
              iconSize: 15,
              fontSize: 8.5,
              onHoldChanged: onRight,
            ),
          ],
        ),
      ],
    );
  }
}

/// Touchscreen hold pad that guarantees release cleanup on pointer up, cancel, or unmount.
class _HoldControlButton extends StatefulWidget {
  const _HoldControlButton({
    required this.icon,
    required this.label,
    required this.onHoldChanged,
    this.width = 56,
    this.height = 46,
    this.iconSize = 16,
    this.fontSize = 9.5,
    super.key,
  });

  final IconData icon;
  final String label;
  final ValueChanged<bool> onHoldChanged;
  final double width;
  final double height;
  final double iconSize;
  final double fontSize;

  @override
  State<_HoldControlButton> createState() => _HoldControlButtonState();
}

class _HoldControlButtonState extends State<_HoldControlButton> {
  final Set<int> _activePointers = <int>{};

  bool get _isHeld => _activePointers.isNotEmpty;

  void _handleDown(PointerDownEvent event) {
    final wasHeld = _isHeld;
    setState(() {
      _activePointers.add(event.pointer);
    });
    if (!wasHeld) {
      widget.onHoldChanged(true);
    }
  }

  void _handleRelease(int pointerId) {
    if (!_activePointers.contains(pointerId)) return;
    setState(() {
      _activePointers.remove(pointerId);
    });
    if (!_isHeld) {
      widget.onHoldChanged(false);
    }
  }

  @override
  void dispose() {
    if (_activePointers.isNotEmpty) {
      _activePointers.clear();
      widget.onHoldChanged(false);
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final held = _isHeld;
    return Semantics(
      button: true,
      selected: held,
      label: widget.label,
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: _handleDown,
        onPointerUp: (e) => _handleRelease(e.pointer),
        onPointerCancel: (e) => _handleRelease(e.pointer),
        child: AnimatedScale(
          scale: held ? 0.94 : 1.0,
          duration: (MediaQuery.maybeDisableAnimationsOf(context) ?? false)
              ? Duration.zero
              : const Duration(milliseconds: 65),
          child: Container(
            width: widget.width,
            height: widget.height,
            decoration: BoxDecoration(
              color: held
                  ? Colors.amber.withAlpha(225)
                  : const Color(0xFF1A222D).withAlpha(148),
              borderRadius: BorderRadius.circular(7),
              border: Border.all(
                color: held ? Colors.amberAccent : Colors.white30,
                width: held ? 2.0 : 1.0,
              ),
              boxShadow: held
                  ? [
                      BoxShadow(
                        color: Colors.amber.withAlpha(130),
                        blurRadius: 8,
                        spreadRadius: 0.5,
                      ),
                    ]
                  : null,
            ),
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.center,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: 2.0,
                  vertical: 1.0,
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      widget.icon,
                      size: widget.iconSize,
                      color: held ? Colors.black : Colors.amberAccent,
                    ),
                    Text(
                      widget.label,
                      style: TextStyle(
                        color: held ? Colors.black : Colors.white,
                        fontSize: widget.fontSize,
                        fontWeight: FontWeight.bold,
                        fontFamily: 'monospace',
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _InterlockWarningPill extends StatelessWidget {
  const _InterlockWarningPill({
    required this.notifier,
    required this.compact,
  });

  final ValueNotifier<String?> notifier;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return ValueListenableBuilder<String?>(
      valueListenable: notifier,
      builder: (context, message, _) {
        final Widget content;
        if (message == null || message.isEmpty) {
          content = const SizedBox.shrink(key: ValueKey('interlock_empty'));
        } else {
          content = FittedBox(
            key: ValueKey('interlock_pill_$message'),
            fit: BoxFit.scaleDown,
            child: Container(
              key: const ValueKey('interlock_warning_pill'),
              padding: EdgeInsets.symmetric(
                horizontal: compact ? 10.0 : 14.0,
                vertical: compact ? 5.0 : 7.0,
              ),
              decoration: BoxDecoration(
                color: const Color(0xEA141B24),
                borderRadius: BorderRadius.circular(18),
                border: Border.all(
                  color: Colors.amberAccent,
                  width: 1.5,
                ),
                boxShadow: const [
                  BoxShadow(
                    color: Colors.black54,
                    blurRadius: 6,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.warning_amber_rounded,
                    color: Colors.amberAccent,
                    size: compact ? 14.0 : 16.0,
                  ),
                  const SizedBox(width: 6),
                  Text(
                    message,
                    maxLines: 1,
                    style: TextStyle(
                      color: Colors.white,
                      fontSize: compact ? 10.5 : 12.0,
                      fontWeight: FontWeight.bold,
                      letterSpacing: 0.6,
                      fontFamily: 'monospace',
                    ),
                  ),
                ],
              ),
            ),
          );
        }

        return AnimatedSwitcher(
          duration:
              reducedMotion ? Duration.zero : const Duration(milliseconds: 180),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, anim) {
            if (reducedMotion) return child;
            return FadeTransition(
              opacity: anim,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.94, end: 1.0).animate(anim),
                child: child,
              ),
            );
          },
          child: content,
        );
      },
    );
  }
}

class _ActionPillButton extends StatelessWidget {
  const _ActionPillButton({
    required this.icon,
    required this.label,
    required this.isActive,
    required this.onTap,
    super.key,
  });

  final IconData icon;
  final String label;
  final bool isActive;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(6),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
        decoration: BoxDecoration(
          color: isActive
              ? Colors.amber.withAlpha(205)
              : Colors.black.withAlpha(135),
          borderRadius: BorderRadius.circular(6),
          border: Border.all(
            color: isActive ? Colors.amberAccent : Colors.white30,
          ),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              icon,
              size: 13,
              color: isActive ? Colors.black : Colors.amberAccent,
            ),
            const SizedBox(width: 4),
            Text(
              label,
              style: TextStyle(
                color: isActive ? Colors.black : Colors.white,
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ),
      ),
    );
  }
}
