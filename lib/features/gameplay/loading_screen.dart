import 'dart:async';

import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../home/app_theme.dart';

/// Loading screen driven by real world & asset readiness (no fake percentages).
class LoadingScreen extends StatefulWidget {
  const LoadingScreen({
    required this.game,
    required this.onReady,
    this.targetMissionId,
    super.key,
  });

  final ConstructionGame game;
  final String? targetMissionId;
  final VoidCallback onReady;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  String _statusLabel = 'Initializing construction site...';
  bool _completed = false;

  @override
  void initState() {
    super.initState();
    unawaited(_prepareAndEnter());
  }

  Future<void> _prepareAndEnter() async {
    try {
      await widget.game.world.readyFuture;
      if (!mounted) return;

      final missionId = widget.targetMissionId;
      if (missionId != null &&
          widget.game.campaignManager.selectedMissionId != missionId) {
        setState(() => _statusLabel = 'Preparing mission & vehicle...');
        widget.game.campaignManager.selectMission(
          missionId,
          openBriefingPanel: true,
        );
      }

      if (mounted) {
        setState(() => _statusLabel = 'Loading vehicle & site assets...');
      }
      final activeType = widget.game.world.vehicleManager.activeVehicleType;
      await widget.game.world.ensureVehicleAssetsReady(activeType);
      await widget.game.environmentV21PreloadFuture;
    } catch (_) {
      // Proceed once world readiness settles even if optional preload skipped.
    }

    if (!mounted || _completed) return;
    _completed = true;
    widget.onReady();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppUiPalette.bgDark,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 520),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: ValueListenableBuilder(
                valueListenable: widget.game.campaignUiNotifier,
                builder: (context, ui, _) {
                  final mission =
                      (widget.targetMissionId != null
                          ? ui.config.registry.findById(widget.targetMissionId!)
                          : null) ??
                      ui.config.registry.findById(ui.selectedMissionId);
                  final vehicleName = mission == null
                      ? 'Excavator'
                      : VehicleRegistry.definitionForType(
                          mission.resolvedAssignedVehicle,
                        ).displayName;

                  return Container(
                    padding: const EdgeInsets.all(20),
                    decoration: BoxDecoration(
                      color: AppUiPalette.surfaceGraphite,
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: AppUiPalette.accentYellow,
                        width: 1.5,
                      ),
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'CONSTRUCTION SIMULATOR',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppUiPalette.accentYellow,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.4,
                          ),
                        ),
                        const SizedBox(height: 12),
                        if (mission != null) ...[
                          Text(
                            mission.title,
                            textAlign: TextAlign.center,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppUiPalette.textPrimary,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'Assigned Machine: $vehicleName',
                            textAlign: TextAlign.center,
                            style: const TextStyle(
                              color: AppUiPalette.textSecondary,
                              fontSize: 12,
                            ),
                          ),
                          const SizedBox(height: 14),
                        ],
                        ValueListenableBuilder<double?>(
                          valueListenable: widget.game.loadingProgressNotifier,
                          builder: (context, progress, _) {
                            return ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: LinearProgressIndicator(
                                value: progress,
                                minHeight: 8,
                                backgroundColor: AppUiPalette.surfaceElevated,
                                valueColor: const AlwaysStoppedAnimation<Color>(
                                  AppUiPalette.accentYellow,
                                ),
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 10),
                        Text(
                          _statusLabel,
                          key: const ValueKey('loading_status_text'),
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                            color: AppUiPalette.textSecondary,
                            fontSize: 11,
                            fontFamily: 'monospace',
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      ),
    );
  }
}
