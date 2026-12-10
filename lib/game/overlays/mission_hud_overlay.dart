import 'package:flutter/material.dart';

import '../../core/config/game_config.dart';
import '../construction_game.dart';
import '../missions/mission_manager.dart';
import '../missions/mission_state.dart';

/// Compact, collapsible landscape HUD tracking real Mission 01 progress.
///
/// Positioned at top-left in Operator Mode and docks automatically below the
/// top-right bar when Developer Debug Mode opens the debug panel on the left.
class MissionHudOverlayWidget extends StatelessWidget {
  const MissionHudOverlayWidget({
    required this.game,
    super.key,
  });

  final ConstructionGame game;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<GameConfig>(
      valueListenable: game.configNotifier,
      builder: (context, config, _) {
        final topOffset = config.showDebugOverlay ? 44.0 : 8.0;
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
                    ? Colors.lightGreenAccent
                    : (isBriefing ? Colors.amberAccent : Colors.amber);

                return Container(
                  width: 242,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 6,
                  ),
                  decoration: BoxDecoration(
                    color: const Color(0xD4121922),
                    borderRadius: BorderRadius.circular(8),
                    border: Border.all(
                      color: accent.withAlpha(170),
                      width: 1.2,
                    ),
                    boxShadow: const [
                      BoxShadow(
                        color: Colors.black45,
                        blurRadius: 4,
                        offset: Offset(0, 2),
                      ),
                    ],
                  ),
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
                      Row(
                        children: [
                          Expanded(
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(3),
                              child: LinearProgressIndicator(
                                value: ui.overallProgress,
                                minHeight: 5,
                                backgroundColor: Colors.white12,
                                valueColor: AlwaysStoppedAnimation<Color>(accent),
                              ),
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text(
                            '${ui.overallPercent}%',
                            style: TextStyle(
                              color: accent,
                              fontSize: 9,
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ],
                      ),
                      if (!ui.isHudCollapsed) ...[
                        const SizedBox(height: 5),
                        if (cfg.customObjectives != null && cfg.customObjectives!.isNotEmpty) ...[
                          for (final obj in game.missionManager.mission.objectiveTracker.progressList) ...[
                            _MetricRow(
                              label: obj.isMandatory ? obj.title : '${obj.title} [OPT]',
                              value: obj.formattedStatus,
                              done: obj.isCompleted,
                              isLocked: obj.isLocked,
                            ),
                            const SizedBox(height: 2),
                          ],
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
                    ],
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

class _MetricRow extends StatelessWidget {
  const _MetricRow({
    required this.label,
    required this.value,
    required this.done,
    this.isLocked = false,
  });

  final String label;
  final String value;
  final bool done;
  final bool isLocked;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Expanded(
          child: Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isLocked ? Colors.white38 : Colors.white70,
              fontSize: 8.5,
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
                    : (done ? Colors.lightGreenAccent : Colors.white),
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
              const Icon(
                Icons.lock_outline,
                size: 10,
                color: Colors.white38,
              ),
            ],
          ],
        ),
      ],
    );
  }
}
