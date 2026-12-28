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
    this.onBack,
    super.key,
  });

  final ConstructionGame game;
  final String? targetMissionId;
  final VoidCallback onReady;
  final VoidCallback? onBack;

  @override
  State<LoadingScreen> createState() => _LoadingScreenState();
}

class _LoadingScreenState extends State<LoadingScreen> {
  String _statusLabel = 'Initializing construction site...';
  String? _errorMessage;
  bool _completed = false;
  bool _inFlight = false;

  @override
  void initState() {
    super.initState();
    unawaited(_prepareAndEnter());
  }

  Future<void> _prepareAndEnter() async {
    if (_inFlight || _completed) return;
    _inFlight = true;
    if (mounted && _errorMessage != null) {
      setState(() {
        _errorMessage = null;
        _statusLabel = 'Retrying asset preparation...';
      });
    }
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
    } catch (error) {
      _inFlight = false;
      if (mounted) {
        setState(() {
          _errorMessage = 'Failed to load required site assets: $error';
        });
      }
      return;
    }

    _inFlight = false;
    if (!mounted || _completed) return;
    _completed = true;
    widget.onReady();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppUiPalette.bgDark,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxHeight < 420;
            return SingleChildScrollView(
              child: ConstrainedBox(
                constraints: BoxConstraints(minHeight: constraints.maxHeight),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 520),
                    child: Padding(
                      padding: EdgeInsets.all(compact ? 12 : 24),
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
                        if (_errorMessage != null) ...[
                          Text(
                            _errorMessage!,
                            key: const ValueKey('loading_error_text'),
                            textAlign: TextAlign.center,
                            maxLines: 3,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                              color: AppUiPalette.statusDanger,
                              fontSize: 11,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              if (widget.onBack != null) ...[
                                OutlinedButton(
                                  key: const ValueKey('loading_btn_back'),
                                  onPressed: widget.onBack,
                                  child: const Text('BACK'),
                                ),
                                const SizedBox(width: 10),
                              ],
                              FilledButton(
                                key: const ValueKey('loading_btn_retry'),
                                style: FilledButton.styleFrom(
                                  backgroundColor: AppUiPalette.accentYellow,
                                  foregroundColor: const Color(0xFF11151B),
                                ),
                                onPressed: _prepareAndEnter,
                                child: const Text('RETRY'),
                              ),
                            ],
                          ),
                        ] else ...[
                          ValueListenableBuilder<double?>(
                            valueListenable:
                                widget.game.loadingProgressNotifier,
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
  },
),
      ),
    );
  }
}
