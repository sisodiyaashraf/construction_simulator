import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../game/components/vehicles/vehicle_registry.dart';
import '../../game/construction_game.dart';
import '../../game/missions/campaign_manager.dart';
import '../../game/missions/mission_config.dart';
import '../home/app_theme.dart';
import '../home/ui_components.dart';

/// Stage 19.2 modern 30-level Campaign & Mission Briefing screen.
///
/// Organizes all 30 unlocked levels into chapters with animated mission cards,
/// progress bar, and an in-screen Mission Briefing panel before launch.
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
    with TickerProviderStateMixin {
  int _selectedChapter = 0; // 0 = All 30, 1..4 = chapters
  String? _briefingMissionId;

  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: AppDesignTokens.entranceDuration,
  );

  bool _reducedMotion = false;

  static const _chapterLabels = <String>[
    'ALL (30)',
    'CH 1 (1–8)',
    'CH 2 (9–16)',
    'CH 3 (17–24)',
    'CH 4 (25–30)',
  ];

  @override
  void initState() {
    super.initState();
    _entranceController.forward();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final disableAnims = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (disableAnims != _reducedMotion) {
      _reducedMotion = disableAnims;
      if (_reducedMotion) {
        _entranceController.value = 1.0;
      }
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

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
            final campaignProgress = ui.totalMissions > 0
                ? ui.completedCount / ui.totalMissions
                : 0.0;
            final briefingCard = _briefingMissionId == null
                ? null
                : ui.cards
                    .where((c) => c.config.missionId == _briefingMissionId)
                    .firstOrNull;

            return Stack(
              children: [
                Positioned.fill(
                  child: Opacity(
                    opacity: 0.09,
                    child: Image.asset(
                      'assets/images/environment_v2_1/layers/sky_backdrop.png',
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                AnimatedSwitcher(
                  duration: _reducedMotion
                      ? Duration.zero
                      : AppDesignTokens.transitionDuration,
                  transitionBuilder: _reducedMotion
                      ? AnimatedSwitcher.defaultTransitionBuilder
                      : buildGameScreenTransition,
                  child: briefingCard != null
                      ? _CampaignBriefingView(
                          key: ValueKey(
                            'campaign_briefing_${briefingCard.config.missionId}',
                          ),
                          config: briefingCard.config,
                          isCompleted: briefingCard.entry.completed,
                          walletBalance: ui.walletBalance,
                          reducedMotion: _reducedMotion,
                          onBack: () =>
                              setState(() => _briefingMissionId = null),
                          onPlayMission: () => widget.onLaunchMission(
                            briefingCard.config.missionId,
                          ),
                        )
                      : Column(
                          key: const ValueKey('campaign_grid_view'),
                          children: [
                            AppScreenHeader(
                              title: 'CAMPAIGN — ALL ${ui.totalMissions} LEVELS',
                              subtitle:
                                  '${ui.completedCount}/${ui.totalMissions} COMPLETED • ALL LEVELS IMMEDIATELY PLAYABLE',
                              walletBalance: ui.walletBalance,
                              onBack: widget.onBack,
                            ),
                            Padding(
                              padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
                              child: Row(
                                children: [
                                  Expanded(
                                    child: AnimatedIndustrialProgress(
                                      value: campaignProgress,
                                      height: 5,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Text(
                                    '${ui.completedCount}/${ui.totalMissions} DONE',
                                    style: const TextStyle(
                                      color: AppUiPalette.textSecondary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (ui.totalMissions > 0 &&
                                ui.completedCount >= ui.totalMissions)
                              Container(
                                key: const ValueKey(
                                  'campaign_all_completed_banner',
                                ),
                                width: double.infinity,
                                margin:
                                    const EdgeInsets.fromLTRB(12, 8, 12, 0),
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
                                    for (int i = 0;
                                        i < _chapterLabels.length;
                                        i++) ...[
                                      if (i > 0) const SizedBox(width: 8),
                                      Material(
                                        color: _selectedChapter == i
                                            ? AppUiPalette.accentYellow
                                            : AppUiPalette.surfaceGraphite,
                                        borderRadius: BorderRadius.circular(8),
                                        child: InkWell(
                                          key: ValueKey('campaign_chapter_$i'),
                                          onTap: () {
                                            setState(
                                              () => _selectedChapter = i,
                                            );
                                          },
                                          borderRadius:
                                              BorderRadius.circular(8),
                                          child: AnimatedContainer(
                                            duration: _reducedMotion
                                                ? Duration.zero
                                                : const Duration(
                                                    milliseconds: 160,
                                                  ),
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 12,
                                              vertical: 7,
                                            ),
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(8),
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
                                                    ? AppUiPalette.textOnAccent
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
                                  final textScale =
                                      MediaQuery.textScalerOf(context)
                                              .scale(14.0) /
                                          14.0;
                                  final cardExtent =
                                      textScale > 1.2 ? 196.0 : 170.0;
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
                                      final start =
                                          math.min(0.45, index * 0.03);
                                      final end = math.min(1.0, start + 0.55);
                                      final anim = CurvedAnimation(
                                        parent: _entranceController,
                                        curve: Interval(
                                          start,
                                          end,
                                          curve: Curves.easeOutCubic,
                                        ),
                                      );

                                      return FadeTransition(
                                        opacity: anim,
                                        child: _CampaignMissionCard(
                                          key: ValueKey(
                                            'campaign_card_${cfg.missionId}',
                                          ),
                                          config: cfg,
                                          isSelected: card.isSelected,
                                          completed: card.entry.completed,
                                          reducedMotion: _reducedMotion,
                                          onSelectBriefing: () {
                                            setState(() {
                                              _briefingMissionId =
                                                  cfg.missionId;
                                            });
                                          },
                                          onLaunch: () =>
                                              widget.onLaunchMission(
                                            cfg.missionId,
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
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _CampaignMissionCard extends StatefulWidget {
  const _CampaignMissionCard({
    required this.config,
    required this.isSelected,
    required this.completed,
    required this.reducedMotion,
    required this.onSelectBriefing,
    required this.onLaunch,
    super.key,
  });

  final MissionConfig config;
  final bool isSelected;
  final bool completed;
  final bool reducedMotion;
  final VoidCallback onSelectBriefing;
  final VoidCallback onLaunch;

  @override
  State<_CampaignMissionCard> createState() => _CampaignMissionCardState();
}

class _CampaignMissionCardState extends State<_CampaignMissionCard> {
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final cfg = widget.config;
    final primaryName = VehicleRegistry.definitionForType(
      cfg.resolvedAssignedVehicle,
    ).displayName;
    final companionNames = cfg.companionVehicles
        .map((v) => VehicleRegistry.definitionForType(v).displayName)
        .join(', ');

    return Material(
      color: Colors.transparent,
      borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
      child: InkWell(
        onTap: widget.onSelectBriefing,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
        child: AnimatedScale(
          scale: (_pressed && !widget.reducedMotion) ? 0.98 : 1.0,
          duration: widget.reducedMotion
              ? Duration.zero
              : AppDesignTokens.pressDuration,
          child: Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              gradient: AppDesignTokens.surfaceGradient,
              borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
              border: Border.all(
                color: widget.isSelected
                    ? AppUiPalette.accentYellow
                    : AppUiPalette.borderSubtle,
                width: widget.isSelected ? 1.5 : 1,
              ),
              boxShadow: AppDesignTokens.panelShadow,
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
                        color: widget.completed
                            ? const Color(0x334CAF50)
                            : AppUiPalette.surfaceElevated,
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: Text(
                        widget.completed ? 'COMPLETED' : 'AVAILABLE',
                        style: TextStyle(
                          color: widget.completed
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
                const SizedBox(height: 2),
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
                Text(
                  'Site: ${cfg.environment.displayName}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: AppUiPalette.textSecondary,
                    fontSize: 9.5,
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
                      key: ValueKey('campaign_launch_${cfg.missionId}'),
                      onPressed: widget.onLaunch,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppUiPalette.accentYellow,
                        foregroundColor: AppUiPalette.textOnAccent,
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
                        widget.completed ? 'REPLAY' : 'PLAY',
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
          ),
        ),
      ),
    );
  }
}

/// Modern Mission Briefing Panel opened when selecting a mission card in [CampaignScreen].
class _CampaignBriefingView extends StatelessWidget {
  const _CampaignBriefingView({
    required this.config,
    required this.isCompleted,
    required this.walletBalance,
    required this.reducedMotion,
    required this.onBack,
    required this.onPlayMission,
    super.key,
  });

  final MissionConfig config;
  final bool isCompleted;
  final int walletBalance;
  final bool reducedMotion;
  final VoidCallback onBack;
  final VoidCallback onPlayMission;

  @override
  Widget build(BuildContext context) {
    final primaryDef = VehicleRegistry.definitionForType(
      config.resolvedAssignedVehicle,
    );
    final companionNames = config.companionVehicles
        .map((v) => VehicleRegistry.definitionForType(v).displayName)
        .join(', ');
    final vehicleLabel = companionNames.isEmpty
        ? primaryDef.displayName
        : '${primaryDef.displayName} (+ $companionNames)';
    final objectives = config.objectives;

    return Column(
      key: const ValueKey('campaign_briefing_panel'),
      children: [
        AppScreenHeader(
          title: 'LEVEL ${config.missionNumber} — MISSION BRIEFING',
          subtitle: config.title,
          walletBalance: walletBalance,
          onBack: onBack,
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact = constraints.maxHeight < 420;
              return Padding(
                padding: EdgeInsets.all(compact ? 10 : 16),
                child: Row(
                  children: [
                    // Left: Construction-site & assigned vehicle preview
                    Expanded(
                      flex: 5,
                      child: Container(
                        padding: EdgeInsets.all(compact ? 10 : 14),
                        decoration: BoxDecoration(
                          gradient: AppDesignTokens.showcaseGradient,
                          borderRadius:
                              BorderRadius.circular(AppDesignTokens.radiusMd),
                          border: Border.all(color: AppUiPalette.borderSubtle),
                          boxShadow: AppDesignTokens.panelShadow,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GameSectionHeading(
                              label:
                                  'SITE: ${config.environment.displayName.toUpperCase()}',
                            ),
                            Expanded(
                              child: Center(
                                child: VehicleShowcaseArtwork(
                                  vehicleType: config.resolvedAssignedVehicle,
                                  height: compact ? 105 : 185,
                                ),
                              ),
                            ),
                            Text(
                              'Assigned Vehicle: $vehicleLabel',
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: AppUiPalette.textPrimary,
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Reward: ${config.rewardCoins} COINS${isCompleted ? ' (COMPLETED)' : ''}',
                              style: const TextStyle(
                                color: AppUiPalette.accentYellow,
                                fontSize: 11.5,
                                fontWeight: FontWeight.w800,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(width: compact ? 10 : 16),
                    // Right: Objectives + PLAY MISSION / BACK
                    Expanded(
                      flex: 5,
                      child: GamePanelCard(
                        padding: EdgeInsets.all(compact ? 10 : 14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const GameSectionHeading(
                              label: 'MISSION OBJECTIVES',
                            ),
                            const SizedBox(height: 8),
                            Expanded(
                              child: SingleChildScrollView(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      config.objectiveSummary,
                                      style: const TextStyle(
                                        color: AppUiPalette.textSecondary,
                                        fontSize: 12,
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    for (int i = 0; i < objectives.length; i++)
                                      Padding(
                                        padding:
                                            const EdgeInsets.only(bottom: 6),
                                        child: Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              '${i + 1}.',
                                              style: const TextStyle(
                                                color:
                                                    AppUiPalette.accentYellow,
                                                fontSize: 11.5,
                                                fontWeight: FontWeight.w800,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                objectives[i].title,
                                                style: const TextStyle(
                                                  color:
                                                      AppUiPalette.textPrimary,
                                                  fontSize: 12,
                                                  fontWeight: FontWeight.w600,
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
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 10,
                              runSpacing: 8,
                              alignment: WrapAlignment.end,
                              children: [
                                OutlinedButton(
                                  key: const ValueKey(
                                    'campaign_briefing_back_btn',
                                  ),
                                  onPressed: onBack,
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppUiPalette.textPrimary,
                                    side: const BorderSide(
                                      color: AppUiPalette.borderSubtle,
                                    ),
                                  ),
                                  child: const Text('BACK'),
                                ),
                                FilledButton.icon(
                                  key: const ValueKey(
                                    'campaign_briefing_play_btn',
                                  ),
                                  onPressed: onPlayMission,
                                  style: FilledButton.styleFrom(
                                    backgroundColor: AppUiPalette.accentYellow,
                                    foregroundColor: AppUiPalette.textOnAccent,
                                  ),
                                  icon: const Icon(
                                    Icons.play_arrow_rounded,
                                    size: 18,
                                  ),
                                  label: Text(
                                    isCompleted
                                        ? 'REPLAY MISSION'
                                        : 'PLAY MISSION',
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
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
