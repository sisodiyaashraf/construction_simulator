import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../construction_game.dart';
import '../missions/campaign_manager.dart';
import 'campaign_header_widget.dart';
import 'mission_card_widget.dart';

/// Responsive landscape campaign mission selection overlay.
///
/// Displays campaign wallet balance, completion count, locked/unlocked/in-progress/
/// completed mission cards, best results, and replay/select actions cleanly.
class MissionSelectionOverlayWidget extends StatelessWidget {
  const MissionSelectionOverlayWidget({required this.game, super.key});

  final ConstructionGame game;

  @override
  Widget build(BuildContext context) {
    // Opaque hit test keeps mission-select taps from reaching the operator
    // controls rendered underneath this modal scrim.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: () {},
      child: Container(
        color: const Color(0x9A080D14),
        child: SafeArea(
          child: Center(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final maxW = math.min(790.0, constraints.maxWidth - 20.0);
                final maxH = math.max(200.0, constraints.maxHeight - 20.0);

                return ValueListenableBuilder<CampaignUiState>(
                  valueListenable: game.campaignUiNotifier,
                  builder: (context, ui, _) {
                    final cardCount = ui.cards.length;
                    const cardGap = 8.0;
                    const innerPadding = 24.0;
                    final availableInner = maxW - innerPadding;
                    final cardWidth = cardCount == 0
                        ? 242.0
                        : ((availableInner - cardGap * (cardCount - 1)) /
                                  cardCount)
                              .clamp(180.0, 242.0);
                    return ConstrainedBox(
                      constraints: BoxConstraints(
                        minWidth: maxW,
                        maxWidth: maxW,
                        maxHeight: maxH,
                      ),
                      child: Material(
                        color: const Color(0xF0121922),
                        elevation: 10,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: const BorderSide(
                            color: Colors.amber,
                            width: 1.5,
                          ),
                        ),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 10,
                          ),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              CampaignHeaderWidget(
                                campaignTitle: ui.config.title,
                                completedCount: ui.completedCount,
                                totalMissions: ui.totalMissions,
                                walletBalance: ui.walletBalance,
                                onClose: game.campaignManager.closeSelection,
                              ),
                              const SizedBox(height: 8),
                              Flexible(
                                child: SingleChildScrollView(
                                  child: SingleChildScrollView(
                                    scrollDirection: Axis.horizontal,
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        for (
                                          int i = 0;
                                          i < ui.cards.length;
                                          i++
                                        ) ...[
                                          if (i > 0)
                                            const SizedBox(width: cardGap),
                                          MissionCardWidget(
                                            data: ui.cards[i],
                                            width: cardWidth,
                                            onSelect: () => game.campaignManager
                                                .selectMission(
                                                  ui.cards[i].config.missionId,
                                                  openBriefingPanel:
                                                      !ui.cards[i].isSelected ||
                                                      ui
                                                          .cards[i]
                                                          .entry
                                                          .completed ||
                                                      !ui
                                                          .progress
                                                          .activeAttemptProgress
                                                          .missionStarted,
                                                ),
                                          ),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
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
          ),
        ),
      ),
    );
  }
}
