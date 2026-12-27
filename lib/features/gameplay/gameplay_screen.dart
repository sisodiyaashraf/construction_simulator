import 'package:flame/game.dart';
import 'package:flutter/material.dart';

import '../../core/constants/game_constants.dart';
import '../../game/components/ui/debug_overlay.dart';
import '../../game/components/ui/operator_controls_overlay.dart';
import '../../game/construction_game.dart';
import '../../game/overlays/mission_briefing_overlay.dart';
import '../../game/overlays/mission_completed_overlay.dart';
import '../../game/overlays/mission_hud_overlay.dart';
import '../../game/overlays/mission_selection_overlay.dart';
import 'pause_overlay.dart';

/// Hosts the Flame [GameWidget] and all gameplay overlays including [PauseOverlayWidget].
class GameplayScreen extends StatelessWidget {
  const GameplayScreen({
    required this.game,
    required this.onOpenCampaign,
    required this.onOpenHome,
    required this.onOpenSettings,
    super.key,
  });

  final ConstructionGame game;
  final VoidCallback onOpenCampaign;
  final VoidCallback onOpenHome;
  final VoidCallback onOpenSettings;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      body: GameWidget<ConstructionGame>(
        game: game,
        overlayBuilderMap: {
          GameConstants.operatorOverlayKey: (context, g) {
            return OperatorControlsOverlayWidget(game: g);
          },
          GameConstants.missionHudOverlayKey: (context, g) {
            return MissionHudOverlayWidget(game: g);
          },
          GameConstants.missionBriefingOverlayKey: (context, g) {
            return MissionBriefingOverlayWidget(game: g);
          },
          GameConstants.missionCompletedOverlayKey: (context, g) {
            return MissionCompletedOverlayWidget(
              game: g,
              onReturnCampaign: onOpenCampaign,
              onReturnHome: onOpenHome,
            );
          },
          GameConstants.missionSelectionOverlayKey: (context, g) {
            return MissionSelectionOverlayWidget(game: g);
          },
          GameConstants.debugOverlayKey: (context, g) {
            return DebugOverlayWidget(game: g);
          },
          GameConstants.pauseOverlayKey: (context, g) {
            return PauseOverlayWidget(
              game: g,
              onOpenCampaign: onOpenCampaign,
              onOpenHome: onOpenHome,
              onOpenSettings: onOpenSettings,
            );
          },
        },
        initialActiveOverlays: [
          if (game.config.showOperatorControls) GameConstants.operatorOverlayKey,
          if (game.config.showOperatorControls)
            GameConstants.missionHudOverlayKey,
          if (game.missionUiNotifier.value.isBriefingVisible)
            GameConstants.missionBriefingOverlayKey,
          if (game.missionUiNotifier.value.isCompletionModalVisible)
            GameConstants.missionCompletedOverlayKey,
          if (game.campaignUiNotifier.value.isSelectionVisible)
            GameConstants.missionSelectionOverlayKey,
          if (game.config.showDebugOverlay) GameConstants.debugOverlayKey,
          if (game.isGameplayPaused) GameConstants.pauseOverlayKey,
        ],
      ),
    );
  }
}
