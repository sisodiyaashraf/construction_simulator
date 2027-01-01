import 'package:flutter/material.dart';

import '../../game/construction_game.dart';
import '../home/industrial_theme.dart';

/// Stage 20.3 compact industrial Pause Menu fitting cleanly inside 360 dp height.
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

class _PauseOverlayWidgetState extends State<PauseOverlayWidget>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
  );
  bool _initialized = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initialized) return;
    _initialized = true;
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reducedMotion) {
      _entranceController.value = 1.0;
    } else {
      _entranceController.forward();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  Future<void> _confirmAndRestart() async {
    final confirmed = await showIndustrialConfirmDialog(
      context,
      title: 'RESTART MISSION?',
      message:
          'Reset the active mission site and restart from the briefing? '
          'Completed campaign levels and wallet coins remain safe.',
      confirmLabel: 'RESTART',
      confirmKey: const ValueKey('pause_confirm_restart_btn'),
    );
    if (!confirmed || !mounted) return;
    widget.game.resumeGameplay();
    widget.game.campaignManager.selectMission(
      widget.game.campaignManager.selectedMissionId,
      openBriefingPanel: true,
    );
  }

  @override
  Widget build(BuildContext context) {
    final curve = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );

    return SizedBox.expand(
      child: Material(
        color: const Color(0xBA070A0E),
        child: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: curve,
              child: ScaleTransition(
                scale: Tween<double>(begin: 0.96, end: 1.0).animate(curve),
                child: Container(
                  width: 360,
                  margin: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 10,
                  ),
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  decoration: IndustrialTokens.panelDecoration(
                    color: IndustrialPalette.surfaceSecondary,
                    borderColor: IndustrialPalette.constructionOrange,
                    borderWidth: 1.3,
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          const Text(
                            'GAME PAUSED',
                            style: TextStyle(
                              color: IndustrialPalette.constructionOrange,
                              fontSize: 15,
                              fontWeight: FontWeight.w900,
                              letterSpacing: 1.1,
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: ValueListenableBuilder(
                              valueListenable: widget.game.missionUiNotifier,
                              builder: (context, ui, _) {
                                return Text(
                                  '${ui.config.shortTitle.toUpperCase()} • ${ui.overallPercent}% COMPLETE',
                                  textAlign: TextAlign.right,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: IndustrialTokens.telemetryLabel,
                                );
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      FilledButton.icon(
                        key: const ValueKey('pause_btn_resume'),
                        onPressed: widget.game.resumeGameplay,
                        icon: const Icon(Icons.play_arrow_rounded, size: 18),
                        label: const Text(
                          'RESUME',
                          style: TextStyle(fontWeight: FontWeight.w900),
                        ),
                        style: FilledButton.styleFrom(
                          backgroundColor: IndustrialPalette.constructionOrange,
                          foregroundColor: Colors.black,
                          padding: const EdgeInsets.symmetric(vertical: 11),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(
                              IndustrialTokens.radiusSm,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const ValueKey('pause_btn_restart'),
                              onPressed: _confirmAndRestart,
                              icon: const Icon(Icons.refresh, size: 15),
                              label: const Text(
                                'RESTART',
                                style: TextStyle(fontSize: 10.5),
                              ),
                              style: _secondaryStyle(),
                            ),
                          ),
                          if (widget.onOpenSettings != null) ...[
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                key: const ValueKey('pause_btn_settings'),
                                onPressed: widget.onOpenSettings,
                                icon: const Icon(Icons.settings, size: 15),
                                label: const Text(
                                  'SETTINGS',
                                  style: TextStyle(fontSize: 10.5),
                                ),
                                style: _secondaryStyle(),
                              ),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const ValueKey('pause_btn_campaign'),
                              onPressed: () {
                                widget.game.resumeGameplay();
                                widget.onOpenCampaign();
                              },
                              icon: const Icon(Icons.map_outlined, size: 15),
                              label: const Text(
                                'CAMPAIGN',
                                style: TextStyle(fontSize: 10.5),
                              ),
                              style: _secondaryStyle(),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: OutlinedButton.icon(
                              key: const ValueKey('pause_btn_home'),
                              onPressed: () {
                                widget.game.resumeGameplay();
                                widget.onOpenHome();
                              },
                              icon: const Icon(Icons.home_outlined, size: 15),
                              label: const Text(
                                'HOME',
                                style: TextStyle(fontSize: 10.5),
                              ),
                              style: _secondaryStyle(),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  ButtonStyle _secondaryStyle() {
    return OutlinedButton.styleFrom(
      foregroundColor: IndustrialPalette.textPrimary,
      backgroundColor: IndustrialPalette.bgPrimary,
      side: const BorderSide(color: IndustrialPalette.hairlineBorder),
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(IndustrialTokens.radiusSm),
      ),
    );
  }
}
