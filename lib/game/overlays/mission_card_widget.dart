import 'package:flutter/material.dart';

import '../missions/campaign_manager.dart';
import '../missions/campaign_state.dart';

/// Reusable campaign mission card displaying status badge, objective targets,
/// unlock requirements for locked missions, historical BEST RESULT, and select action.
class MissionCardWidget extends StatelessWidget {
  const MissionCardWidget({
    required this.data,
    required this.onSelect,
    this.width = 242.0,
    super.key,
  });

  final MissionSelectionCardData data;
  final VoidCallback? onSelect;

  /// Card width, shrunk on narrow landscape screens so all missions fit.
  final double width;

  @override
  Widget build(BuildContext context) {
    final cfg = data.config;
    final entry = data.entry;
    final status = data.status;
    final isLocked = status == MissionCardStatus.locked;
    final isCompleted = status == MissionCardStatus.completed;
    final isInProgress = status == MissionCardStatus.inProgress;

    final Color accent;
    final IconData statusIcon;
    switch (status) {
      case MissionCardStatus.locked:
        accent = Colors.white38;
        statusIcon = Icons.lock_outline;
      case MissionCardStatus.unlocked:
        accent = Colors.amber;
        statusIcon = Icons.play_circle_outline;
      case MissionCardStatus.inProgress:
        accent = Colors.cyanAccent;
        statusIcon = Icons.construction;
      case MissionCardStatus.completed:
        accent = Colors.lightGreenAccent;
        statusIcon = Icons.check_circle_outline;
    }

    final actionLabel = isLocked
        ? 'LOCKED'
        : (isInProgress ? 'RESUME' : (isCompleted ? 'REPLAY' : 'SELECT'));

    final best = entry.bestResult;

    return Container(
      width: width,
      padding: const EdgeInsets.all(9),
      decoration: BoxDecoration(
        color: isLocked ? const Color(0xCC11161E) : const Color(0xEB18222E),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(
          color: data.isSelected && !isLocked
              ? Colors.amberAccent
              : accent.withAlpha(isLocked ? 85 : 170),
          width: data.isSelected && !isLocked ? 1.8 : 1.2,
        ),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
                decoration: BoxDecoration(
                  color: accent.withAlpha(34),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  cfg.missionNumber.toString().padLeft(2, '0'),
                  style: TextStyle(
                    color: accent,
                    fontSize: 9.5,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  // Compact campaign title keeps the full name readable at the
                  // narrow card widths used on phone landscape screens.
                  cfg.shortTitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: isLocked ? Colors.white54 : Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Icon(statusIcon, size: 12, color: accent),
              const SizedBox(width: 4),
              Text(
                status.displayLabel,
                style: TextStyle(
                  color: accent,
                  fontSize: 8.5,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
              const Spacer(),
              Flexible(
                child: Text(
                  entry.rewardClaimed
                      ? 'CLAIMED'
                      : '+${cfg.rewardCoins} COINS',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: entry.rewardClaimed
                        ? Colors.lightGreenAccent
                        : (isLocked ? Colors.white38 : Colors.amberAccent),
                    fontSize: 8.5,
                    fontWeight: FontWeight.bold,
                    fontFamily: 'monospace',
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          Text(
            cfg.objectiveSummary,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              color: isLocked ? Colors.white38 : Colors.white70,
              fontSize: 9.0,
              height: 1.25,
            ),
          ),
          const SizedBox(height: 5),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
            decoration: BoxDecoration(
              color: Colors.black26,
              borderRadius: BorderRadius.circular(5),
            ),
            child: (cfg.customObjectives != null &&
                    cfg.customObjectives!.isNotEmpty &&
                    cfg.missionNumber != 6)
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Tasks ${cfg.customObjectives!.length}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isLocked ? Colors.white38 : Colors.white70,
                            fontSize: 8.5,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          'Level ${cfg.missionNumber}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isLocked ? Colors.white38 : Colors.white70,
                            fontSize: 8.5,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Flexible(
                        child: Text(
                          'Depth ${cfg.requiredDepthPx.toInt()}px',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isLocked ? Colors.white38 : Colors.white70,
                            fontSize: 8.5,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                      Flexible(
                        child: Text(
                          'Soil ${cfg.requiredVolume.toInt()}',
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: isLocked ? Colors.white38 : Colors.white70,
                            fontSize: 8.5,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
          if (isLocked) ...[
            const SizedBox(height: 5),
            Text(
              data.unlockRequirementText,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: Colors.orangeAccent,
                fontSize: 8.5,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ] else if (best.hasAttemptData) ...[
            const SizedBox(height: 5),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
              decoration: BoxDecoration(
                color: Colors.lightGreenAccent.withAlpha(14),
                borderRadius: BorderRadius.circular(4),
                border: Border.all(
                  color: Colors.lightGreenAccent.withAlpha(65),
                ),
              ),
              // Two compact lines keep depth, volume, AND replay count visible
              // inside the narrow phone-landscape card instead of ellipsizing.
              child: Text(
                'BEST ${best.maxDepthPx.toStringAsFixed(0)}px  |  '
                '${best.disposedVolume.toStringAsFixed(0)} vol\n'
                'Replays: ${entry.replayCount}',
                maxLines: 2,
                style: const TextStyle(
                  color: Colors.lightGreenAccent,
                  fontSize: 8.5,
                  height: 1.2,
                  fontFamily: 'monospace',
                ),
              ),
            ),
          ],
          const SizedBox(height: 7),
          ElevatedButton.icon(
            key: ValueKey('mission_card_btn_${cfg.missionId}'),
            onPressed: isLocked ? null : onSelect,
            icon: Icon(
              isLocked
                  ? Icons.lock
                  : (isCompleted ? Icons.replay : Icons.arrow_forward),
              size: 16,
            ),
            label: Text(
              actionLabel,
              style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
            style: ElevatedButton.styleFrom(
              backgroundColor: accent,
              foregroundColor: Colors.black,
              disabledBackgroundColor: Colors.white12,
              disabledForegroundColor: Colors.white38,
              padding: const EdgeInsets.symmetric(vertical: 8),
              // Comfortable thumb target on a phone held in landscape.
              minimumSize: const Size(0, 44),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
          ),
        ],
      ),
    );
  }
}
