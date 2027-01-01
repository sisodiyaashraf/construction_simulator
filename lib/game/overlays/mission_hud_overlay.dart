import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

import '../../core/config/game_config.dart';
import '../../features/home/industrial_theme.dart';
import '../components/ui/mechanical_console.dart';
import '../components/vehicles/vehicle_type.dart';
import '../construction_game.dart';
import '../missions/mission_manager.dart';
import '../missions/mission_state.dart';

/// Compact, collapsible landscape HUD tracking real Mission 01 progress.
///
/// Positioned at top-left in Operator Mode and docks automatically below the
/// top-right bar when Developer Debug Mode opens the debug panel on the left.
class MissionHudOverlayWidget extends StatelessWidget {
  const MissionHudOverlayWidget({required this.game, super.key});

  final ConstructionGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<GameConfig>(
      valueListenable: game.configNotifier,
      builder: (context, config, _) {
        // Always dock below the top bar (y >= 46) so MENU is never covered.
        const topOffset = 46.0;
        return Positioned(
          top: topOffset,
          left: config.showDebugOverlay ? null : 10.0,
          right: config.showDebugOverlay ? 10.0 : null,
          child: SafeArea(
            child: ValueListenableBuilder<MissionUiState>(
              valueListenable: game.missionUiNotifier,
              builder: (context, ui, _) {
                final cfg = ui.config;
                final p = ui.progress;
                final isDone = p.state == MissionState.completed;
                final isBriefing = p.state == MissionState.briefing;
                final accent = isDone
                    ? IndustrialPalette.statusSuccess
                    : (isBriefing
                          ? IndustrialPalette.constructionOrange
                          : IndustrialPalette.constructionOrange);
                final reducedMotion =
                    MediaQuery.maybeDisableAnimationsOf(context) ?? false;

                return TweenAnimationBuilder<double>(
                  tween: Tween<double>(begin: 0.0, end: 1.0),
                  duration: reducedMotion
                      ? Duration.zero
                      : const Duration(milliseconds: 280),
                  curve: Curves.easeOutCubic,
                  builder: (context, enter, child) {
                    return Opacity(
                      opacity: enter,
                      child: Transform.translate(
                        offset: Offset(0, (1.0 - enter) * -6.0),
                        child: child,
                      ),
                    );
                  },
                  child: SizedBox(
                    key: const ValueKey('mission_hud_card'),
                    width: 244,
                    child: ChamferedConsoleFrame(
                      title: 'PANEL 01 • MISSION RADAR',
                      borderColor: accent.withAlpha(180),
                      accentColor: accent,
                      padding: const EdgeInsets.fromLTRB(8, 7, 8, 7),
                      child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Icon(
                            isDone ? Icons.verified : Icons.flag_rounded,
                            size: 12,
                            color: accent,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              cfg.shortTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: accent,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                          InkWell(
                            key: const ValueKey('mission_btn_open_selection'),
                            onTap: game.campaignManager.openSelection,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.amber.withAlpha(30),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'MISSIONS',
                                style: TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            key: const ValueKey('mission_btn_open_briefing'),
                            onTap: game.missionManager.openBriefing,
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 5,
                                vertical: 1.5,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white10,
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text(
                                'INFO',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 8,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          InkWell(
                            key: const ValueKey('mission_btn_toggle_hud'),
                            onTap: game.missionManager.toggleHudCollapsed,
                            child: Icon(
                              ui.isHudCollapsed
                                  ? Icons.expand_more
                                  : Icons.expand_less,
                              size: 15,
                              color: Colors.white70,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      TweenAnimationBuilder<double>(
                        tween: Tween<double>(
                          begin: ui.overallProgress,
                          end: ui.overallProgress,
                        ),
                        duration: reducedMotion
                            ? Duration.zero
                            : const Duration(milliseconds: 260),
                        curve: Curves.easeOutCubic,
                        builder: (context, animProgress, _) {
                          return Row(
                            children: [
                              SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  value: animProgress.clamp(0.0, 1.0),
                                  strokeWidth: 2.5,
                                  backgroundColor: Colors.white12,
                                  valueColor:
                                      AlwaysStoppedAnimation<Color>(accent),
                                ),
                              ),
                              const SizedBox(width: 6),
                              Expanded(
                                child: ClipRRect(
                                  borderRadius: BorderRadius.circular(2),
                                  child: LinearProgressIndicator(
                                    value: animProgress.clamp(0.0, 1.0),
                                    minHeight: 5,
                                    backgroundColor: Colors.white12,
                                    valueColor:
                                        AlwaysStoppedAnimation<Color>(accent),
                                  ),
                                ),
                              ),
                              const SizedBox(width: 6),
                              TweenAnimationBuilder<int>(
                                tween: IntTween(
                                  begin: ui.overallPercent,
                                  end: ui.overallPercent,
                                ),
                                duration: reducedMotion
                                    ? Duration.zero
                                    : const Duration(milliseconds: 260),
                                builder: (context, animPct, _) {
                                  return Text(
                                    '$animPct%',
                                    style: TextStyle(
                                      color: accent,
                                      fontSize: 9,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'monospace',
                                    ),
                                  );
                                },
                              ),
                            ],
                          );
                        },
                      ),
                      if (!ui.isHudCollapsed) ...[
                        const SizedBox(height: 5),
                        ConstrainedBox(
                          constraints: BoxConstraints(
                            maxHeight: MediaQuery.sizeOf(context).height < 400
                                ? 96.0
                                : 155.0,
                          ),
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                if (cfg.customObjectives != null &&
                                    cfg.customObjectives!.isNotEmpty) ...[
                                  () {
                                    final list = game
                                        .missionManager
                                        .mission
                                        .objectiveTracker
                                        .progressList;
                                    String? activeId;
                                    for (final o in list) {
                                      if (!o.isCompleted && !o.isLocked) {
                                        activeId = o.objectiveId;
                                        break;
                                      }
                                    }
                                    return Column(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        for (final obj in list) ...[
                                          _MetricRow(
                                            label: obj.isMandatory
                                                ? obj.title
                                                : '${obj.title} [OPT]',
                                            value: obj.formattedStatus,
                                            done: obj.isCompleted,
                                            isLocked: obj.isLocked,
                                            isActive:
                                                obj.objectiveId == activeId,
                                          ),
                                          const SizedBox(height: 2),
                                        ],
                                      ],
                                    );
                                  }(),
                                  _VehicleTelemetryHudStrip(
                                    assignedVehicle:
                                        cfg.resolvedAssignedVehicle,
                                    telemetryListenable: game.telemetryNotifier,
                                  ),
                                ] else ...[
                                  _MetricRow(
                                    label: 'Depth',
                                    value:
                                        '${p.maxDepthAchievedPx.toStringAsFixed(0)} / ${cfg.requiredDepthPx.toStringAsFixed(0)} px',
                                    done: p.isDepthMet(cfg),
                                  ),
                                  const SizedBox(height: 2),
                                  _MetricRow(
                                    label: 'Soil Removed',
                                    value:
                                        '${p.excavatedVolume.toStringAsFixed(0)} / ${cfg.requiredVolume.toStringAsFixed(0)}',
                                    done: p.isExcavationVolumeMet(cfg),
                                  ),
                                  const SizedBox(height: 2),
                                  _MetricRow(
                                    label: 'Soil Disposed',
                                    value:
                                        '${p.disposedVolume.toStringAsFixed(0)} / ${cfg.requiredVolume.toStringAsFixed(0)}',
                                    done: p.isDisposalVolumeMet(cfg),
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Text(
                                '${p.state.displayLabel} (${ui.completedMissions}/${ui.totalMissions})',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: accent,
                                  fontSize: 8.5,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                            const SizedBox(width: 6),
                            Text(
                              'COINS ${ui.totalCoins}',
                              style: const TextStyle(
                                color: Colors.amberAccent,
                                fontSize: 8.5,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ],
                      if (config.showFps || config.showCoordinates) ...[
                        const SizedBox(height: 4),
                        _SettingsTelemetryBadge(
                          showFps: config.showFps,
                          showCoordinates: config.showCoordinates,
                          fpsListenable: game.fpsNotifier,
                          telemetryListenable: game.telemetryNotifier,
                        ),
                      ],
                    ],
                  ),
                    ),
                  ),
                );
            },
          ),
          ),
        );
      },
    );
  }
}

class _SettingsTelemetryBadge extends StatelessWidget {
  const _SettingsTelemetryBadge({
    required this.showFps,
    required this.showCoordinates,
    required this.fpsListenable,
    required this.telemetryListenable,
  });

  final bool showFps;
  final bool showCoordinates;
  final ValueListenable<double> fpsListenable;
  final ValueListenable<ExcavatorTelemetry> telemetryListenable;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<double>(
      valueListenable: fpsListenable,
      builder: (context, fps, _) {
        return ValueListenableBuilder<ExcavatorTelemetry>(
          valueListenable: telemetryListenable,
          builder: (context, t, _) {
            final parts = <String>[
              if (showFps) 'FPS: ${fps.toStringAsFixed(0)}',
              if (showCoordinates)
                'X: ${t.worldX.toStringAsFixed(0)} Y: ${t.worldY.toStringAsFixed(0)}',
            ];
            return Container(
              key: const ValueKey('hud_settings_telemetry_badge'),
              padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
              decoration: BoxDecoration(
                color: Colors.black38,
                borderRadius: BorderRadius.circular(4),
                border: Border.all(color: Colors.white12),
              ),
              child: Text(
                parts.join('  |  '),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 8.0,
                  fontFamily: 'monospace',
                ),
              ),
            );
          },
        );
      },
    );
  }
}

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.done,
    this.isLocked = false,
    this.isActive = false,
  });

  final String label;
  final String value;
  final bool done;
  final bool isLocked;
  final bool isActive;

  @override
  Widget build(BuildContext context) {
    final labelColor = isLocked
        ? Colors.white38
        : (done
              ? Colors.lightGreenAccent
              : (isActive ? Colors.amberAccent : Colors.white70));
    return Container(
      padding: isActive
          ? const EdgeInsets.symmetric(horizontal: 4, vertical: 1.5)
          : EdgeInsets.zero,
      decoration: isActive
          ? BoxDecoration(
              color: Colors.amber.withAlpha(22),
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: Colors.amber.withAlpha(90), width: 0.8),
            )
          : null,
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          if (isActive) ...[
            const Icon(Icons.play_arrow, size: 10, color: Colors.amberAccent),
            const SizedBox(width: 2),
          ],
          Expanded(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                color: labelColor,
                fontSize: 8.5,
                fontWeight: isActive ? FontWeight.bold : FontWeight.normal,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 4),
          Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                value,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: isLocked
                      ? Colors.white38
                      : (done
                            ? Colors.lightGreenAccent
                            : (isActive ? Colors.amberAccent : Colors.white)),
                  fontSize: 8.5,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
              if (done) ...[
                const SizedBox(width: 3),
                const Icon(
                  Icons.check_circle,
                  size: 10,
                  color: Colors.lightGreenAccent,
                ),
              ] else if (isLocked) ...[
                const SizedBox(width: 3),
                const Icon(Icons.lock_outline, size: 10, color: Colors.white38),
              ],
            ],
          ),
        ],
      ),
    );
  }
}

class _VehicleTelemetryHudStrip extends StatelessWidget {
  const _VehicleTelemetryHudStrip({
    required this.assignedVehicle,
    required this.telemetryListenable,
  });

  final VehicleType assignedVehicle;
  final ValueListenable<ExcavatorTelemetry> telemetryListenable;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<ExcavatorTelemetry>(
      valueListenable: telemetryListenable,
      builder: (context, t, _) {
        final String summary;
        switch (assignedVehicle) {
          case VehicleType.dumpTruck:
            summary =
                'Truck: ${t.truckCargoVolume.toStringAsFixed(0)}/${t.truckCargoCapacity.toStringAsFixed(0)} | Bed: ${t.truckBedAngleDeg.toStringAsFixed(0)}°';
          case VehicleType.telehandler:
            summary =
                'Boom: ${t.telehandlerBoomPitchDeg.toStringAsFixed(0)}° (${t.telehandlerExtensionPercent.toStringAsFixed(0)}%) | Load: ${t.telehandlerPayloadId ?? "NONE"}';
          case VehicleType.backhoeLoader:
            summary =
                'Stab: ${t.backhoeStabilizersDeployed ? "ON" : "OFF"} | R:${t.backhoeRearSoilVolume.toStringAsFixed(0)} F:${t.backhoeFrontSoilVolume.toStringAsFixed(0)}';
          case VehicleType.heavyHaul:
            summary =
                'Ramp: ${t.heavyHaulRampsDeployed ? "DN" : "UP"} | Cargo: ${t.heavyHaulCargoLoaded ? (t.heavyHaulCargoSecured ? "SECURED" : "LOADED") : "EMPTY"}';
          case VehicleType.mobileCrane:
            summary =
                'Outrig: ${t.craneOutriggersDeployed ? "ON" : "OFF"} | Cable:${t.craneCableLengthPx.toStringAsFixed(0)} | Load:${t.craneCargoId ?? "NONE"}';
          case VehicleType.excavator:
          case VehicleType.cementMixer:
            return const SizedBox.shrink();
        }
        return Container(
          margin: const EdgeInsets.only(top: 3),
          padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
          decoration: BoxDecoration(
            color: Colors.black38,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: Colors.white12),
          ),
          child: Text(
            summary,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.amberAccent,
              fontSize: 8.0,
              fontFamily: 'monospace',
            ),
          ),
        );
      },
    );
  }
}
