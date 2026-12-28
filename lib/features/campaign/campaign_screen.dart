import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../../game/missions/campaign_manager.dart';
import '../home/app_theme.dart';

/// Dedicated 30-level Campaign Screen backed by [CampaignConfig.thirtyLevels()].
///
/// Organizes levels into chapters for clarity without introducing any unlock gates.
class CampaignScreen extends StatefulWidget {
  const CampaignScreen({
    required this.game,
    required this.onBack,
    required this.onLaunchMission,
    super.key,
  });

  final ConstructionGame game;
  final VoidCallback onBack;
  final ValueChanged<String> onLaunchMission;

  @override
  State<CampaignScreen> createState() => _CampaignScreenState();
}

class _CampaignScreenState extends State<CampaignScreen> {
  int _selectedChapter = 0; // 0 = All 30, 1..4 = chapters

  static const _chapterLabels = <String>[
    'ALL (30)',
    'CH 1 (1–8)',
    'CH 2 (9–16)',
    'CH 3 (17–24)',
    'CH 4 (25–30)',
  ];

  bool _matchesChapter(int missionNumber) {
    switch (_selectedChapter) {
      case 1:
        return missionNumber >= 1 && missionNumber <= 8;
      case 2:
        return missionNumber >= 9 && missionNumber <= 16;
      case 3:
        return missionNumber >= 17 && missionNumber <= 24;
      case 4:
        return missionNumber >= 25 && missionNumber <= 30;
      default:
        return true;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppUiPalette.bgDark,
      body: SafeArea(
        child: ValueListenableBuilder<CampaignUiState>(
          valueListenable: widget.game.campaignUiNotifier,
          builder: (context, ui, _) {
            final filteredCards = ui.cards
                .where((c) => _matchesChapter(c.config.missionNumber))
                .toList(growable: false);

            return Column(
              children: [
                AppScreenHeader(
                  title: 'CAMPAIGN — ALL ${ui.totalMissions} LEVELS',
                  subtitle:
                      '${ui.completedCount}/${ui.totalMissions} COMPLETED • ALL LEVELS IMMEDIATELY PLAYABLE',
                  walletBalance: ui.walletBalance,
                  onBack: widget.onBack,
                ),
                if (ui.totalMissions > 0 &&
                    ui.completedCount >= ui.totalMissions)
                  Container(
                    key: const ValueKey('campaign_all_completed_banner'),
                    width: double.infinity,
                    margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: const Color(0x284CAF50),
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: AppUiPalette.statusSuccess,
                        width: 1.2,
                      ),
                    ),
                    child: Row(
                      children: [
                        const Icon(
                          Icons.emoji_events,
                          color: AppUiPalette.accentYellow,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'CAMPAIGN COMPLETED — ALL ${ui.completedCount}/${ui.totalMissions} MISSIONS MASTERED',
                            style: const TextStyle(
                              color: AppUiPalette.statusSuccess,
                              fontSize: 12,
                              fontWeight: FontWeight.w800,
                              letterSpacing: 0.6,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(12, 8, 12, 4),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        for (int i = 0; i < _chapterLabels.length; i++) ...[
                          if (i > 0) const SizedBox(width: 8),
                          Material(
                            color: _selectedChapter == i
                                ? AppUiPalette.accentYellow
                                : AppUiPalette.surfaceGraphite,
                            borderRadius: BorderRadius.circular(8),
                            child: InkWell(
                              key: ValueKey('campaign_chapter_$i'),
                              onTap: () {
                                setState(() => _selectedChapter = i);
                              },
                              borderRadius: BorderRadius.circular(8),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 12,
                                  vertical: 7,
                                ),
                                decoration: BoxDecoration(
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _selectedChapter == i
                                        ? AppUiPalette.accentYellow
                                        : AppUiPalette.borderSubtle,
                                  ),
                                ),
                                child: Text(
                                  _chapterLabels[i],
                                  style: TextStyle(
                                    color: _selectedChapter == i
                                        ? const Color(0xFF11151B)
                                        : AppUiPalette.textPrimary,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
                Expanded(
                  child: LayoutBuilder(
                    builder: (context, constraints) {
                      final w = constraints.maxWidth;
                      final crossAxisCount = w < 850
                          ? 2
                          : (w < 1150 ? 3 : (w < 1600 ? 4 : 5));
                      final textScale = MediaQuery.textScalerOf(context)
                          .scale(14.0) /
                          14.0;
                      final cardExtent =
                          textScale > 1.2 ? 182.0 : 158.0;
                      return GridView.builder(
                        padding: const EdgeInsets.all(12),
                        gridDelegate:
                            SliverGridDelegateWithFixedCrossAxisCount(
                          crossAxisCount: crossAxisCount,
                          mainAxisExtent: cardExtent,
                          crossAxisSpacing: 10,
                          mainAxisSpacing: 10,
                        ),
                        itemCount: filteredCards.length,
                    itemBuilder: (context, index) {
                      final card = filteredCards[index];
                      final cfg = card.config;
                      final primaryName = VehicleRegistry.definitionForType(
                        cfg.resolvedAssignedVehicle,
                      ).displayName;
                      final companionNames = cfg.companionVehicles
                          .map(
                            (v) =>
                                VehicleRegistry.definitionForType(v).displayName,
                          )
                          .join(', ');
                      final completed = card.entry.completed;

                      return Container(
                        key: ValueKey('campaign_card_${cfg.missionId}'),
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: AppUiPalette.surfaceGraphite,
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(
                            color: card.isSelected
                                ? AppUiPalette.accentYellow
                                : AppUiPalette.borderSubtle,
                            width: card.isSelected ? 1.5 : 1,
                          ),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Expanded(
                                  child: Text(
                                    'LEVEL ${cfg.missionNumber}',
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      color: AppUiPalette.accentYellow,
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ),
                                const SizedBox(width: 4),
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 6,
                                    vertical: 2,
                                  ),
                                  decoration: BoxDecoration(
                                    color: completed
                                        ? const Color(0x334CAF50)
                                        : AppUiPalette.surfaceElevated,
                                    borderRadius: BorderRadius.circular(4),
                                  ),
                                  child: Text(
                                    completed ? 'COMPLETED' : 'AVAILABLE',
                                    style: TextStyle(
                                      color: completed
                                          ? AppUiPalette.statusSuccess
                                          : AppUiPalette.textSecondary,
                                      fontSize: 9,
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 4),
                            Text(
                              cfg.shortTitle,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppUiPalette.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 3),
                            Text(
                              companionNames.isEmpty
                                  ? 'Vehicle: $primaryName'
                                  : 'Vehicle: $primaryName + $companionNames',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppUiPalette.textSecondary,
                                fontSize: 10,
                              ),
                            ),
                            const Spacer(),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '${cfg.rewardCoins} COINS',
                                  style: const TextStyle(
                                    color: AppUiPalette.accentYellow,
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                                FilledButton(
                                  key: ValueKey(
                                    'campaign_launch_${cfg.missionId}',
                                  ),
                                  onPressed: () =>
                                      widget.onLaunchMission(cfg.missionId),
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppUiPalette.accentYellow,
                                    foregroundColor: const Color(0xFF11151B),
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 12,
                                      vertical: 4,
                                    ),
                                    minimumSize: const Size(0, 30),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                  ),
                                  child: Text(
                                    completed ? 'REPLAY' : 'PLAY',
                                    style: const TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      );
                    },
                  );
                },
              ),
            ),
              ],
            );
          },
        ),
      ),
    );
  }
}
