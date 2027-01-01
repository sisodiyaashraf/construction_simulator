import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../../game/missions/campaign_manager.dart';
import '../home/app_theme.dart';
import '../home/industrial_theme.dart';

/// Stage 20.3 industrial 30-level Campaign Dispatch & Mission Briefing screen.
///
/// All 30 missions remain unlocked and selectable in any order.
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

class _CampaignScreenState extends State<CampaignScreen>
    with SingleTickerProviderStateMixin {
  int _selectedChapter = 0; // 0 = All 30, 1..4 = chapters
  String? _briefingMissionId;

  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
  );
  bool _initialized = false;

  static const _chapterLabels = <String>[
    'ALL (30)',
    'CH 1 (1–8)',
    'CH 2 (9–16)',
    'CH 3 (17–24)',
    'CH 4 (25–30)',
  ];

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

  List<MissionSelectionCardData> _filterCards(
    List<MissionSelectionCardData> cards,
  ) {
    if (_selectedChapter == 0) return cards;
    return cards.where((c) {
      final n = c.config.missionNumber;
      switch (_selectedChapter) {
        case 1:
          return n >= 1 && n <= 8;
        case 2:
          return n >= 9 && n <= 16;
        case 3:
          return n >= 17 && n <= 24;
        case 4:
          return n >= 25 && n <= 30;
        default:
          return true;
      }
    }).toList(growable: false);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: IndustrialPalette.bgPrimary,
      body: SafeArea(
        child: ValueListenableBuilder<CampaignUiState>(
          valueListenable: widget.game.campaignUiNotifier,
          builder: (context, ui, _) {
            final filteredCards = _filterCards(ui.cards);
            final completedCount = ui.progress.completedCount;
            final totalCount = ui.totalMissions;
            final allCompleted = totalCount > 0 && completedCount >= totalCount;
            final progressFraction = totalCount > 0
                ? (completedCount / totalCount).clamp(0.0, 1.0)
                : 0.0;

            final briefingCard = _briefingMissionId == null
                ? null
                : ui.cards
                      .where((c) => c.config.missionId == _briefingMissionId)
                      .firstOrNull;

            return FadeTransition(
              opacity: CurvedAnimation(
                parent: _entranceController,
                curve: Curves.easeOutCubic,
              ),
              child: briefingCard != null
                  ? _MissionBriefingPanel(
                      key: ValueKey(
                        'campaign_briefing_${briefingCard.config.missionId}',
                      ),
                      card: briefingCard,
                      walletBalance: ui.walletBalance,
                      onBack: () => setState(() => _briefingMissionId = null),
                      onDeploy: () {
                        final id = briefingCard.config.missionId;
                        setState(() => _briefingMissionId = null);
                        widget.onLaunchMission(id);
                      },
                    )
                  : Column(
                      key: const ValueKey('campaign_grid_view'),
                      children: [
                        IndustrialHeaderBar(
                          title: 'CAMPAIGN — ALL $totalCount LEVELS',
                          subtitle:
                              '$completedCount/$totalCount COMPLETED • ALL LEVELS UNLOCKED',
                          walletBalance: ui.walletBalance,
                          onBack: widget.onBack,
                        ),
                        // Slim progress + chapter filter bar
                        Container(
                          padding: const EdgeInsets.fromLTRB(14, 8, 14, 8),
                          decoration: const BoxDecoration(
                            color: IndustrialPalette.surfaceSecondary,
                            border: Border(
                              bottom: BorderSide(
                                color: IndustrialPalette.hairlineBorder,
                              ),
                            ),
                          ),
                          child: Column(
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(2),
                                      child: LinearProgressIndicator(
                                        value: progressFraction,
                                        minHeight: 4,
                                        backgroundColor:
                                            IndustrialPalette.bgPrimary,
                                        valueColor:
                                            const AlwaysStoppedAnimation<Color>(
                                              IndustrialPalette
                                                  .constructionOrange,
                                            ),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '$completedCount/$totalCount DONE',
                                    style: IndustrialTokens.telemetryValue
                                        .copyWith(
                                          color: IndustrialPalette
                                              .constructionOrange,
                                        ),
                                  ),
                                ],
                              ),
                              if (allCompleted) ...[
                                const SizedBox(height: 6),
                                Container(
                                  key: const ValueKey(
                                    'campaign_all_completed_banner',
                                  ),
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 5,
                                  ),
                                  decoration: IndustrialTokens.panelDecoration(
                                    color: IndustrialPalette.statusSuccess
                                        .withAlpha(24),
                                    borderColor:
                                        IndustrialPalette.statusSuccess,
                                  ),
                                  child: const Row(
                                    children: [
                                      Icon(
                                        Icons.verified_rounded,
                                        size: 14,
                                        color: IndustrialPalette.statusSuccess,
                                      ),
                                      SizedBox(width: 6),
                                      Expanded(
                                        child: Text(
                                          '30/30 CAMPAIGN MASTERED — ALL MISSIONS REPLAYABLE',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: TextStyle(
                                            color:
                                                IndustrialPalette.statusSuccess,
                                            fontSize: 9.5,
                                            fontWeight: FontWeight.w800,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: [
                                    for (
                                      var i = 0;
                                      i < _chapterLabels.length;
                                      i++
                                    ) ...[
                                      if (i > 0) const SizedBox(width: 6),
                                      InkWell(
                                        key: ValueKey('campaign_chapter_$i'),
                                        onTap: () => setState(
                                          () => _selectedChapter = i,
                                        ),
                                        borderRadius: BorderRadius.circular(
                                          IndustrialTokens.radiusSm,
                                        ),
                                        child: Container(
                                          padding: const EdgeInsets.symmetric(
                                            horizontal: 10,
                                            vertical: 5,
                                          ),
                                          decoration:
                                              IndustrialTokens.panelDecoration(
                                                color: _selectedChapter == i
                                                    ? IndustrialPalette
                                                          .constructionOrange
                                                    : IndustrialPalette
                                                          .bgPrimary,
                                                borderColor:
                                                    _selectedChapter == i
                                                    ? IndustrialPalette
                                                          .constructionOrange
                                                    : IndustrialPalette
                                                          .hairlineBorder,
                                              ),
                                          child: Text(
                                            _chapterLabels[i],
                                            style: TextStyle(
                                              color: _selectedChapter == i
                                                  ? Colors.black
                                                  : IndustrialPalette
                                                        .textPrimary,
                                              fontSize: 9.5,
                                              fontWeight: FontWeight.w800,
                                              fontFamily: 'monospace',
                                            ),
                                          ),
                                        ),
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                        Expanded(
                          child: LayoutBuilder(
                            builder: (context, constraints) {
                              final w = constraints.maxWidth;
                              final cols = w >= 2000
                                  ? 5
                                  : (w >= 1100
                                        ? 4
                                        : (w >= 850
                                              ? 3
                                              : (w >= 640 ? 2 : 1)));
                              final tileW =
                                  (w - 28.0 - (cols - 1) * 8.0) / cols;
                              final aspect = (tileW / 108.0).clamp(1.6, 3.0);

                              return GridView.builder(
                                padding: const EdgeInsets.all(14),
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                      crossAxisCount: cols,
                                      crossAxisSpacing: 8,
                                      mainAxisSpacing: 8,
                                      childAspectRatio: aspect,
                                    ),
                                itemCount: filteredCards.length,
                                itemBuilder: (context, index) {
                                  final card = filteredCards[index];
                                  final cfg = card.config;
                                  final isCompleted = card.entry.completed;
                                  final isSelected =
                                      cfg.missionId == ui.selectedMissionId;
                                  final vehicleName =
                                      VehicleRegistry.definitionForType(
                                        cfg.resolvedAssignedVehicle,
                                      ).displayName;

                                  return Material(
                                    color: Colors.transparent,
                                    child: InkWell(
                                      key: ValueKey(
                                        'campaign_card_${cfg.missionId}',
                                      ),
                                      onTap: () => setState(
                                        () =>
                                            _briefingMissionId = cfg.missionId,
                                      ),
                                      borderRadius: BorderRadius.circular(
                                        IndustrialTokens.radiusSm,
                                      ),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration:
                                            IndustrialTokens.panelDecoration(
                                              color: IndustrialPalette
                                                  .surfaceSecondary,
                                              borderColor: isSelected
                                                  ? IndustrialPalette
                                                        .constructionOrange
                                                  : (isCompleted
                                                        ? IndustrialPalette
                                                              .statusSuccess
                                                              .withAlpha(150)
                                                        : IndustrialPalette
                                                              .hairlineBorder),
                                            ),
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Row(
                                              children: [
                                                Text(
                                                  'LVL ${cfg.missionNumber.toString().padLeft(2, '0')}',
                                                  style: IndustrialTokens
                                                      .telemetryValue
                                                      .copyWith(
                                                        color: IndustrialPalette
                                                            .constructionOrange,
                                                        fontSize: 9.5,
                                                      ),
                                                ),
                                                const Spacer(),
                                                Container(
                                                  padding:
                                                      const EdgeInsets.symmetric(
                                                        horizontal: 5,
                                                        vertical: 1.5,
                                                      ),
                                                  decoration: IndustrialTokens.panelDecoration(
                                                    color: isCompleted
                                                        ? IndustrialPalette
                                                              .statusSuccess
                                                              .withAlpha(24)
                                                        : IndustrialPalette
                                                              .bgPrimary,
                                                    borderColor: isCompleted
                                                        ? IndustrialPalette
                                                              .statusSuccess
                                                        : IndustrialPalette
                                                              .hairlineBorder,
                                                  ),
                                                  child: Text(
                                                    isCompleted
                                                        ? 'COMPLETED'
                                                        : 'AVAILABLE',
                                                    style: TextStyle(
                                                      color: isCompleted
                                                          ? IndustrialPalette
                                                                .statusSuccess
                                                          : IndustrialPalette
                                                                .textSecondary,
                                                      fontSize: 7.5,
                                                      fontWeight:
                                                          FontWeight.w800,
                                                      fontFamily: 'monospace',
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
                                                color: IndustrialPalette
                                                    .textPrimary,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                              ),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              '$vehicleName • ${cfg.environment.displayName}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: IndustrialTokens
                                                  .telemetryLabel
                                                  .copyWith(fontSize: 8.5),
                                            ),
                                            const Spacer(),
                                            Row(
                                              children: [
                                                Text(
                                                  '+${cfg.rewardCoins} CR',
                                                  style: IndustrialTokens
                                                      .telemetryValue
                                                      .copyWith(
                                                        color: IndustrialPalette
                                                            .constructionOrange,
                                                        fontSize: 9.5,
                                                      ),
                                                ),
                                                const Spacer(),
                                                InkWell(
                                                  key: ValueKey(
                                                    'campaign_launch_${cfg.missionId}',
                                                  ),
                                                  onTap: () => widget
                                                      .onLaunchMission(
                                                        cfg.missionId,
                                                      ),
                                                  child: Container(
                                                    padding:
                                                        const EdgeInsets.symmetric(
                                                          horizontal: 10,
                                                          vertical: 4,
                                                        ),
                                                    decoration: BoxDecoration(
                                                      color: IndustrialPalette
                                                          .constructionOrange,
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                            3,
                                                          ),
                                                    ),
                                                    child: Text(
                                                      isCompleted
                                                          ? 'REPLAY'
                                                          : 'PLAY',
                                                      style: const TextStyle(
                                                        color: Colors.black,
                                                        fontSize: 9,
                                                        fontWeight:
                                                            FontWeight.w900,
                                                        fontFamily: 'monospace',
                                                      ),
                                                    ),
                                                  ),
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
                        ),
                      ],
                    ),
            );
          },
        ),
      ),
    );
  }
}

class _MissionBriefingPanel extends StatelessWidget {
  const _MissionBriefingPanel({
    required this.card,
    required this.walletBalance,
    required this.onBack,
    required this.onDeploy,
    super.key,
  });

  final MissionSelectionCardData card;
  final int walletBalance;
  final VoidCallback onBack;
  final VoidCallback onDeploy;

  @override
  Widget build(BuildContext context) {
    final cfg = card.config;
    final vehicleName = VehicleRegistry.definitionForType(
      cfg.resolvedAssignedVehicle,
    ).displayName;
    final companions = cfg.companionVehicles
        .map((v) => VehicleRegistry.definitionForType(v).displayName)
        .join(', ');
    final vehicleLabel = companions.isEmpty
        ? vehicleName
        : '$vehicleName (+ $companions)';
    final objectives = <String>[
      if (cfg.customObjectives != null && cfg.customObjectives!.isNotEmpty)
        for (final obj in cfg.customObjectives!) obj.title
      else ...[
        'Excavate pit to ${cfg.requiredDepthPx.toInt()} px depth',
        'Excavate ${cfg.requiredVolume.toInt()} soil volume',
        'Dispose soil at ${cfg.disposalZone.label}',
      ],
    ];

    return Column(
      key: const ValueKey('campaign_briefing_panel'),
      children: [
        IndustrialHeaderBar(
          title: 'LEVEL ${cfg.missionNumber} — MISSION BRIEFING',
          subtitle: cfg.title,
          walletBalance: walletBalance,
          onBack: onBack,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 400;
              return Padding(
                padding: EdgeInsets.all(compact ? 10 : 14),
                child: Row(
                  children: [
                    // Left: Vehicle & Site preview
                    Expanded(
                      flex: 5,
                      child: Container(
                        padding: EdgeInsets.all(compact ? 10 : 14),
                        decoration: IndustrialTokens.panelDecoration(
                          color: IndustrialPalette.surfaceSecondary,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            IndustrialSectionLabel(
                              title:
                                  'SITE: ${cfg.environment.displayName.toUpperCase()}',
                            ),
                            Expanded(
                              child: Center(
                                child: VehicleShowcaseArtwork(
                                  vehicleType: cfg.resolvedAssignedVehicle,
                                  height: compact ? 105 : 185,
                                ),
                              ),
                            ),
                            Text(
                              'ASSIGNED: ${vehicleLabel.toUpperCase()}',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: IndustrialTokens.telemetryValue.copyWith(
                                color: IndustrialPalette.constructionOrange,
                                fontSize: 10,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: compact ? 10 : 14),
                    // Right: Objectives, Reward & Deploy
                    Expanded(
                      flex: 6,
                      child: Container(
                        padding: EdgeInsets.all(compact ? 10 : 14),
                        decoration: IndustrialTokens.panelDecoration(
                          color: IndustrialPalette.surfaceSecondary,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const IndustrialSectionLabel(
                              title: 'MISSION OBJECTIVES',
                            ),
                            Expanded(
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      cfg.objectiveSummary,
                                      style: const TextStyle(
                                        color: IndustrialPalette.textSecondary,
                                        fontSize: 11,
                                        height: 1.35,
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    for (
                                      var i = 0;
                                      i < math.min(5, objectives.length);
                                      i++
                                    )
                                      Padding(
                                        padding: const EdgeInsets.only(
                                          bottom: 4,
                                        ),
                                        child: Row(
                                          children: [
                                            Text(
                                              '0${i + 1}',
                                              style: IndustrialTokens
                                                  .telemetryValue
                                                  .copyWith(
                                                    color: IndustrialPalette
                                                        .constructionOrange,
                                                  ),
                                            ),
                                            const SizedBox(width: 8),
                                            Expanded(
                                              child: Text(
                                                objectives[i],
                                                style: const TextStyle(
                                                  color: IndustrialPalette
                                                      .textPrimary,
                                                  fontSize: 10.5,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 8),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
                              spacing: 8,
                              runSpacing: 6,
                              children: [
                                IndustrialTelemetryChip(
                                  label: 'REWARD',
                                  value: '+${cfg.rewardCoins} COINS',
                                  accent: IndustrialPalette.constructionOrange,
                                ),
                                Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    OutlinedButton(
                                      key: const ValueKey(
                                        'campaign_briefing_back_btn',
                                      ),
                                      onPressed: onBack,
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor:
                                            IndustrialPalette.textPrimary,
                                        side: const BorderSide(
                                          color:
                                              IndustrialPalette.hairlineBorder,
                                        ),
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            IndustrialTokens.radiusSm,
                                          ),
                                        ),
                                      ),
                                      child: const Text('BACK'),
                                    ),
                                    const SizedBox(width: 8),
                                    FilledButton.icon(
                                      key: const ValueKey(
                                        'campaign_briefing_play_btn',
                                      ),
                                      onPressed: onDeploy,
                                      style: FilledButton.styleFrom(
                                        backgroundColor: IndustrialPalette
                                            .constructionOrange,
                                        foregroundColor: Colors.black,
                                        shape: RoundedRectangleBorder(
                                          borderRadius: BorderRadius.circular(
                                            IndustrialTokens.radiusSm,
                                          ),
                                        ),
                                      ),
                                      icon: const Icon(
                                        Icons.play_arrow_rounded,
                                        size: 16,
                                      ),
                                      label: Text(
                                        card.entry.completed
                                            ? 'REPLAY'
                                            : 'DEPLOY',
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w900,
                                        ),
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
                  ],
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
