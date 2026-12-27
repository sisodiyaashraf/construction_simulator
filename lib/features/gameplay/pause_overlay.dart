import 'dart:async';

import 'package:flutter/material.dart';

import '../../game/construction_game.dart';
import '../home/app_theme.dart';

/// In-game Pause Overlay displayed over the paused Flame world.
class PauseOverlayWidget extends StatefulWidget {
  const PauseOverlayWidget({
    required this.game,
    required this.onOpenCampaign,
    required this.onOpenHome,
    this.onOpenSettings,
    super.key,
  });

  final ConstructionGame game;
  final VoidCallback onOpenCampaign;
  final VoidCallback onOpenHome;
  final VoidCallback? onOpenSettings;

  @override
  State<PauseOverlayWidget> createState() => _PauseOverlayWidgetState();
}

class _PauseOverlayWidgetState extends State<PauseOverlayWidget> {
  bool _actionInFlight = false;

  Future<void> _confirmAndRestart() async {
    if (_actionInFlight) return;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppUiPalette.surfaceGraphite,
        title: const Text(
          'Restart Current Mission?',
          style: TextStyle(color: AppUiPalette.textPrimary),
        ),
        content: const Text(
          'This resets the current mission progress and vehicle position without duplicating rewards.',
          style: TextStyle(color: AppUiPalette.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            key: const ValueKey('pause_confirm_restart_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: AppUiPalette.accentYellow,
              foregroundColor: const Color(0xFF11151B),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('RESTART'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    _actionInFlight = true;
    try {
      final missionId = widget.game.campaignManager.selectedMissionId;
      if (missionId != null) {
        widget.game.campaignManager.selectMission(
          missionId,
          openBriefingPanel: true,
        );
      } else {
        widget.game.missionManager.restartMission();
      }
      widget.game.resumeGameplay();
    } finally {
      _actionInFlight = false;
    }
  }

  void _exitTo(VoidCallback destination) {
    if (_actionInFlight) return;
    _actionInFlight = true;
    widget.game.releaseAllInputs();
    unawaited(widget.game.saveAndFlushTerrainArchive());
    widget.game.resumeGameplay();
    destination();
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Container(
        color: const Color(0xB8080D14),
        child: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 380),
              child: Material(
                color: AppUiPalette.surfaceGraphite,
                elevation: 12,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                  side: const BorderSide(
                    color: AppUiPalette.accentYellow,
                    width: 1.5,
                  ),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(18),
                  child: SingleChildScrollView(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'GAME PAUSED',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: AppUiPalette.accentYellow,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                            letterSpacing: 1.2,
                          ),
                        ),
                        const SizedBox(height: 14),
                        FilledButton.icon(
                          key: const ValueKey('pause_btn_resume'),
                          onPressed: widget.game.resumeGameplay,
                          icon: const Icon(Icons.play_arrow),
                          label: const Text('RESUME'),
                          style: FilledButton.styleFrom(
                            backgroundColor: AppUiPalette.accentYellow,
                            foregroundColor: const Color(0xFF11151B),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: const ValueKey('pause_btn_restart'),
                          onPressed: _confirmAndRestart,
                          icon: const Icon(Icons.refresh),
                          label: const Text('RESTART MISSION'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppUiPalette.textPrimary,
                            side: const BorderSide(
                              color: AppUiPalette.borderSubtle,
                            ),
                          ),
                        ),
                        if (widget.onOpenSettings != null) ...[
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            key: const ValueKey('pause_btn_settings'),
                            onPressed: widget.onOpenSettings,
                            icon: const Icon(Icons.settings),
                            label: const Text('SETTINGS'),
                            style: OutlinedButton.styleFrom(
                              foregroundColor: AppUiPalette.textPrimary,
                              side: const BorderSide(
                                color: AppUiPalette.borderSubtle,
                              ),
                            ),
                          ),
                        ],
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: const ValueKey('pause_btn_campaign'),
                          onPressed: () => _exitTo(widget.onOpenCampaign),
                          icon: const Icon(Icons.map_outlined),
                          label: const Text('RETURN TO CAMPAIGN'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppUiPalette.textPrimary,
                            side: const BorderSide(
                              color: AppUiPalette.borderSubtle,
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        OutlinedButton.icon(
                          key: const ValueKey('pause_btn_home'),
                          onPressed: () => _exitTo(widget.onOpenHome),
                          icon: const Icon(Icons.home_outlined),
                          label: const Text('RETURN TO HOME'),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AppUiPalette.textSecondary,
                            side: const BorderSide(
                              color: AppUiPalette.borderSubtle,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
