import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../components/vehicles/vehicle_registry.dart';
import '../construction_game.dart';
import '../missions/mission_manager.dart';
import '../missions/mission_state.dart';

/// Compact responsive floating mission briefing card.
///
/// Leaves outer screen edges and bottom operator controls unblocked so
/// operators can inspect controls or close/revisit the briefing smoothly.
class MissionBriefingOverlayWidget extends StatelessWidget {
  const MissionBriefingOverlayWidget({
    required this.game,
    super.key,
  });

  final ConstructionGame game;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: const Alignment(0.0, -0.22),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = math.min(440.0, constraints.maxWidth * 0.70);
          final maxH = math.max(195.0, constraints.maxHeight - 115.0);

          return ValueListenableBuilder<MissionUiState>(
            valueListenable: game.missionUiNotifier,
            builder: (context, ui, _) {
              final cfg = ui.config;
              final zone = cfg.excavationZone;
              final disp = cfg.disposalZone;
              final isStarted = ui.progress.state != MissionState.briefing;
              final primaryVehicle = VehicleRegistry.definitionForType(
                cfg.resolvedAssignedVehicle,
              ).displayName;
              final companionNames = cfg.companionVehicles
                  .map((v) => VehicleRegistry.definitionForType(v).displayName)
                  .join(', ');
              final vehicleText = companionNames.isEmpty
                  ? primaryVehicle
                  : '$primaryVehicle (+ $companionNames)';

              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxW,
                  maxHeight: maxH,
                ),
                child: Material(
                  color: const Color(0xEC161F2A),
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(color: Colors.amber, width: 1.5),
                  ),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Icon(
                              Icons.assignment,
                              color: Colors.amber,
                              size: 15,
                            ),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                cfg.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: Colors.amber,
                                  fontSize: 11.5,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                            ),
                            InkWell(
                              key: const ValueKey('mission_btn_close_briefing'),
                              onTap: game.missionManager.closeBriefing,
                              child: const Padding(
                                padding: EdgeInsets.all(2),
                                child: Icon(
                                  Icons.close,
                                  size: 15,
                                  color: Colors.white70,
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Flexible(
                          child: SingleChildScrollView(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              children: [
                                Text(
                                  cfg.objectiveSummary,
                                  style: const TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10.0,
                                    height: 1.25,
                                  ),
                                ),
                                const SizedBox(height: 6),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 5,
                                  ),
                                  decoration: BoxDecoration(
                                    color: Colors.black26,
                                    borderRadius: BorderRadius.circular(6),
                                    border: Border.all(color: Colors.white12),
                                  ),
                                  child: (cfg.customObjectives != null &&
                                          cfg.customObjectives!.isNotEmpty)
                                      ? Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.stretch,
                                          children: [
                                            _BriefingRow(
                                              label: 'Vehicle',
                                              value: vehicleText,
                                            ),
                                            _BriefingRow(
                                              label: 'Site',
                                              value:
                                                  cfg.environment.displayName,
                                            ),
                                            _BriefingRow(
                                              label: 'Work Area',
                                              value:
                                                  'X ${zone.minX.toInt()}..${disp.maxX.toInt()}',
                                            ),
                                            _BriefingRow(
                                              label: 'Reward',
                                              value: ui.isReplayAttempt
                                                  ? 'REPLAY (CLAIMED)'
                                                  : '${cfg.rewardCoins} COINS',
                                              valueColor: ui.isReplayAttempt
                                                  ? Colors.lightGreenAccent
                                                  : Colors.amberAccent,
                                            ),
                                            const Divider(
                                              height: 8,
                                              color: Colors.white12,
                                            ),
                                            for (final obj in cfg.objectives)
                                              Padding(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                      vertical: 1.0,
                                                    ),
                                                child: Text(
                                                  '• ${obj.title}',
                                                  maxLines: 1,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: Colors.white70,
                                                    fontSize: 9.0,
                                                    fontFamily: 'monospace',
                                                  ),
                                                ),
                                              ),
                                          ],
                                        )
                                      : Column(
                                          children: [
                                            _BriefingRow(
                                              label: 'Vehicle',
                                              value: vehicleText,
                                            ),
                                            _BriefingRow(
                                              label: 'Site',
                                              value:
                                                  cfg.environment.displayName,
                                            ),
                                            _BriefingRow(
                                              label: 'Excavation Target',
                                              value:
                                                  'X ${zone.minX.toInt()}..${zone.maxX.toInt()} (${zone.width.toInt()} px)',
                                            ),
                                            _BriefingRow(
                                              label: 'Required Depth',
                                              value:
                                                  '${cfg.requiredDepthPx.toInt()} px',
                                            ),
                                            _BriefingRow(
                                              label: 'Required Soil',
                                              value:
                                                  '${cfg.requiredVolume.toInt()} units',
                                            ),
                                            _BriefingRow(
                                              label: 'Disposal Area',
                                              value:
                                                  '${disp.label} (X ${disp.minX.toInt()}..${disp.maxX.toInt()})',
                                            ),
                                            _BriefingRow(
                                              label: 'Reward',
                                              value: ui.isReplayAttempt
                                                  ? 'REPLAY (CLAIMED)'
                                                  : '${cfg.rewardCoins} COINS',
                                              valueColor: ui.isReplayAttempt
                                                  ? Colors.lightGreenAccent
                                                  : Colors.amberAccent,
                                            ),
                                          ],
                                        ),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 6),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              key: const ValueKey('mission_btn_briefing_select'),
                              onPressed: game.campaignManager.openSelection,
                              icon: const Icon(
                                Icons.map_rounded,
                                size: 13,
                                color: Colors.amberAccent,
                              ),
                              label: const Text(
                                'MISSIONS',
                                style: TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 6,
                                  vertical: 5,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                            Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                TextButton(
                                  onPressed: game.missionManager.closeBriefing,
                                  style: TextButton.styleFrom(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 10,
                                      vertical: 5,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                  child: const Text(
                                    'CLOSE',
                                    style: TextStyle(
                                      color: Colors.white70,
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                ElevatedButton.icon(
                                  key: const ValueKey('mission_btn_start'),
                                  onPressed: () {
                                    game.audioController.playCue(
                                      isStarted
                                          ? 'briefing_resume'
                                          : 'mission_start',
                                    );
                                    if (isStarted) {
                                      game.missionManager.closeBriefing();
                                    } else {
                                      game.missionManager.startMission();
                                    }
                                  },
                                  icon: Icon(
                                    isStarted
                                        ? Icons.play_arrow
                                        : Icons.construction,
                                    size: 14,
                                  ),
                                  label: Text(
                                    isStarted
                                        ? 'RESUME WORK'
                                        : (ui.isReplayAttempt
                                            ? 'START REPLAY'
                                            : 'START MISSION'),
                                    style: const TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.bold,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                  style: ElevatedButton.styleFrom(
                                    backgroundColor: Colors.amber,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 6,
                                    ),
                                    minimumSize: Size.zero,
                                    tapTargetSize:
                                        MaterialTapTargetSize.shrinkWrap,
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}

class _BriefingRow extends StatelessWidget {
  const _BriefingRow({
    required this.label,
    required this.value,
    this.valueColor = Colors.white,
  });

  final String label;
  final String value;
  final Color valueColor;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white60,
              fontSize: 9.5,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: TextStyle(
                color: valueColor,
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
