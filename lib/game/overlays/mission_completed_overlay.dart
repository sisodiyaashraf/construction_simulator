import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/monetization/monetization_service.dart';
import '../../features/home/app_theme.dart';
import '../../features/home/ui_components.dart';
import '../components/vehicles/vehicle_registry.dart';
import '../construction_game.dart';
import '../missions/mission_manager.dart';
import '../missions/mission_state.dart';
import '../missions/player_wallet.dart';

/// Modernized mission completion & reward summary overlay using Stage 19.0–19.4 tokens.
class MissionCompletedOverlayWidget extends StatefulWidget {
  const MissionCompletedOverlayWidget({
    required this.game,
    this.onReturnCampaign,
    this.onReturnHome,
    super.key,
  });

  final ConstructionGame game;
  final VoidCallback? onReturnCampaign;
  final VoidCallback? onReturnHome;

  @override
  State<MissionCompletedOverlayWidget> createState() =>
      _MissionCompletedOverlayWidgetState();
}

class _MissionCompletedOverlayWidgetState
    extends State<MissionCompletedOverlayWidget>
    with TickerProviderStateMixin {
  bool _isLoadingAd = false;
  bool _isExitingWithInterstitial = false;
  bool _watchedRewardedAdThisCompletion = false;
  String? _adFeedback;

  late final AnimationController _entranceController;
  late final AnimationController _particleController;
  bool _animationsInitialized = false;

  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 520),
    );
    _particleController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1200),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_animationsInitialized) return;
    _animationsInitialized = true;
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    if (reducedMotion) {
      _entranceController.value = 1.0;
      _particleController.value = 1.0;
    } else {
      _entranceController.forward();
      _particleController.forward();
    }
  }

  @override
  void dispose() {
    _entranceController.dispose();
    _particleController.dispose();
    super.dispose();
  }

  Future<void> _onWatchRewardedAd(String missionId, String txId) async {
    final monetization = widget.game.monetizationService;
    if (_isLoadingAd || _isExitingWithInterstitial || monetization == null) {
      return;
    }
    setState(() {
      _isLoadingAd = true;
      _adFeedback = null;
    });

    final result = await monetization.showRewardedBonusAd(
      transactionId: txId,
      isAlreadyClaimed: widget.game.campaignManager.hasClaimedRewardedAdBonus,
      onVerifiedReward: (id, amount) {
        final granted = widget.game.campaignManager.grantRewardedAdBonus(
          missionId: missionId,
          transactionId: id,
          amount: amount,
        );
        if (granted) {
          widget.game.missionManager.notifyUiChanged();
        }
        return granted;
      },
    );

    if (!mounted) return;
    setState(() {
      _isLoadingAd = false;
      if (result.shown) {
        _watchedRewardedAdThisCompletion = true;
      }
      if (result.rewardEarned) {
        _adFeedback = '+${result.rewardAmount} BONUS COINS CREDITED';
      } else if (result.shown && !result.rewardEarned) {
        _adFeedback = 'Ad dismissed before reward was earned.';
      } else {
        _adFeedback = result.errorMessage ?? 'Rewarded ad unavailable.';
      }
    });
  }

  Future<void> _continueWithOptionalInterstitial({
    required String missionId,
    required bool isCompleted,
    required VoidCallback proceed,
  }) async {
    if (_isLoadingAd || _isExitingWithInterstitial) return;
    final monetization = widget.game.monetizationService;
    if (monetization != null &&
        isCompleted &&
        !_watchedRewardedAdThisCompletion) {
      setState(() {
        _isExitingWithInterstitial = true;
      });
      try {
        await monetization.maybeShowInterstitialAfterCompletion(
          completionInstanceId:
              widget.game.campaignManager.completionInstanceIdFor(missionId),
          isMissionCompleted: isCompleted,
          isInActiveGameplay: false,
          rewardedAdShownForCompletion: _watchedRewardedAdThisCompletion,
        );
      } finally {
        if (mounted) {
          setState(() {
            _isExitingWithInterstitial = false;
          });
        }
      }
    }
    if (!mounted) return;
    proceed();
  }

  Animation<double> _staggeredFade(double begin, double end) {
    return CurvedAnimation(
      parent: _entranceController,
      curve: Interval(begin, end, curve: Curves.easeOutCubic),
    );
  }

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final onReturnCampaign = widget.onReturnCampaign;
    final onReturnHome = widget.onReturnHome;
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Align(
      alignment: const Alignment(0.0, -0.04),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxHeight < 430;
          final maxW = math.min(
            520.0,
            constraints.maxWidth * (constraints.maxWidth < 850 ? 0.86 : 0.68),
          );
          final maxH = math.max(200.0, constraints.maxHeight - (isCompact ? 48.0 : 96.0));

          return ValueListenableBuilder<MissionUiState>(
            valueListenable: game.missionUiNotifier,
            builder: (context, ui, _) {
              final cfg = ui.config;
              final p = ui.progress;
              final vehicleType = cfg.resolvedAssignedVehicle;
              final vehicleName = VehicleRegistry.catalog
                      .where((d) => d.type == vehicleType)
                      .firstOrNull
                      ?.displayName ??
                  vehicleType.name.toUpperCase();

              return FadeTransition(
                opacity: _staggeredFade(0.0, 0.5),
                child: ScaleTransition(
                  scale: Tween<double>(begin: 0.94, end: 1.0).animate(
                    _staggeredFade(0.0, 0.6),
                  ),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: maxW,
                      maxHeight: maxH,
                    ),
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: AppDesignTokens.surfaceGradient,
                        borderRadius: BorderRadius.circular(AppDesignTokens.radiusLg),
                        border: Border.all(
                          color: AppUiPalette.statusSuccess.withAlpha(200),
                          width: 1.6,
                        ),
                        boxShadow: AppDesignTokens.panelShadow,
                      ),
                      child: ClipRRect(
                        borderRadius:
                            BorderRadius.circular(AppDesignTokens.radiusLg),
                        child: Stack(
                          children: [
                            if (!reducedMotion)
                              Positioned.fill(
                                child: IgnorePointer(
                                  child: AnimatedBuilder(
                                    animation: _particleController,
                                    builder: (context, _) {
                                      return CustomPaint(
                                        painter: _CelebrationParticlesPainter(
                                          progress: _particleController.value,
                                        ),
                                      );
                                    },
                                  ),
                                ),
                              ),
                            Material(
                              color: Colors.transparent,
                              child: SingleChildScrollView(
                                padding: EdgeInsets.symmetric(
                                  horizontal: isCompact ? 14 : 18,
                                  vertical: isCompact ? 12 : 16,
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  crossAxisAlignment: CrossAxisAlignment.stretch,
                                  children: [
                                    // Header + Verified Completion Emblem
                                    FadeTransition(
                                      opacity: _staggeredFade(0.0, 0.45),
                                      child: Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.all(8),
                                            decoration: BoxDecoration(
                                              color: AppUiPalette.statusSuccess
                                                  .withAlpha(36),
                                              borderRadius:
                                                  BorderRadius.circular(10),
                                              border: Border.all(
                                                color: AppUiPalette
                                                    .statusSuccess
                                                    .withAlpha(160),
                                              ),
                                            ),
                                            child: const Icon(
                                              Icons.emoji_events_rounded,
                                              color: AppUiPalette.accentYellow,
                                              size: 22,
                                            ),
                                          ),
                                          const SizedBox(width: 10),
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                const Text(
                                                  'MISSION COMPLETED',
                                                  style: TextStyle(
                                                    color: AppUiPalette
                                                        .statusSuccess,
                                                    fontSize: 15,
                                                    fontWeight: FontWeight.w800,
                                                    letterSpacing: 1.0,
                                                    fontFamily: 'monospace',
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                Text(
                                                  cfg.title,
                                                  maxLines: 2,
                                                  overflow:
                                                      TextOverflow.ellipsis,
                                                  style: const TextStyle(
                                                    color: AppUiPalette
                                                        .textPrimary,
                                                    fontSize: 11.5,
                                                    fontWeight: FontWeight.w700,
                                                    fontFamily: 'monospace',
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Container(
                                            padding: const EdgeInsets.symmetric(
                                              horizontal: 8,
                                              vertical: 4,
                                            ),
                                            decoration: BoxDecoration(
                                              color: AppUiPalette.accentYellowMuted,
                                              borderRadius:
                                                  BorderRadius.circular(6),
                                              border: Border.all(
                                                color: AppUiPalette.accentYellow
                                                    .withAlpha(140),
                                              ),
                                            ),
                                            child: Text(
                                              '${ui.overallPercent}%',
                                              style: const TextStyle(
                                                color:
                                                    AppUiPalette.accentYellow,
                                                fontSize: 11,
                                                fontWeight: FontWeight.w800,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 8),
                                    // Assigned Vehicle Pill
                                    FadeTransition(
                                      opacity: _staggeredFade(0.12, 0.55),
                                      child: Wrap(
                                        spacing: 8,
                                        runSpacing: 6,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        children: [
                                          _InfoChip(
                                            icon: Icons.precision_manufacturing,
                                            label: vehicleName.toUpperCase(),
                                          ),
                                          _InfoChip(
                                            icon: Icons.verified_rounded,
                                            label:
                                                p.completionStatus.displayLabel,
                                            accentColor:
                                                AppUiPalette.statusSuccess,
                                          ),
                                        ],
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    // Statistics Card
                                    FadeTransition(
                                      opacity: _staggeredFade(0.22, 0.68),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: Colors.black26,
                                          borderRadius: BorderRadius.circular(
                                            AppDesignTokens.radiusSm,
                                          ),
                                          border: Border.all(
                                            color: AppUiPalette.borderSubtle,
                                          ),
                                        ),
                                        child: (cfg.customObjectives != null &&
                                                cfg.customObjectives!
                                                    .isNotEmpty)
                                            ? Column(
                                                children: [
                                                  _StatLine(
                                                    label:
                                                        'Objectives Completed',
                                                    value:
                                                        '${game.missionManager.mission.objectiveTracker.progressList.where((o) => o.isCompleted).length} / ${cfg.customObjectives!.length}',
                                                  ),
                                                  for (final o in game
                                                      .missionManager
                                                      .mission
                                                      .objectiveTracker
                                                      .progressList
                                                      .take(4))
                                                    _StatLine(
                                                      label: o.title,
                                                      value: o.formattedStatus,
                                                    ),
                                                ],
                                              )
                                            : Column(
                                                children: [
                                                  _StatLine(
                                                    label: 'Max Pit Depth',
                                                    value:
                                                        '${p.maxDepthAchievedPx.toStringAsFixed(0)} / ${cfg.requiredDepthPx.toInt()} px',
                                                  ),
                                                  _StatLine(
                                                    label: 'Soil Excavated',
                                                    value:
                                                        '${p.excavatedVolume.toStringAsFixed(0)} / ${cfg.requiredVolume.toInt()}',
                                                  ),
                                                  _StatLine(
                                                    label: 'Soil Disposed',
                                                    value:
                                                        '${p.disposedVolume.toStringAsFixed(0)} / ${cfg.requiredVolume.toInt()}',
                                                  ),
                                                ],
                                              ),
                                      ),
                                    ),
                                    const SizedBox(height: 10),
                                    // Reward & Wallet Balance Card
                                    FadeTransition(
                                      opacity: _staggeredFade(0.38, 0.85),
                                      child: Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 8,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppUiPalette.accentYellowMuted,
                                          borderRadius: BorderRadius.circular(
                                            AppDesignTokens.radiusSm,
                                          ),
                                          border: Border.all(
                                            color: AppUiPalette.accentYellow
                                                .withAlpha(160),
                                          ),
                                        ),
                                        child: Wrap(
                                          alignment:
                                              WrapAlignment.spaceBetween,
                                          crossAxisAlignment:
                                              WrapCrossAlignment.center,
                                          spacing: 8,
                                          runSpacing: 6,
                                          children: [
                                            Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Text(
                                                  ui.lastCompletionCoinsGranted >
                                                          0
                                                      ? 'MISSION REWARD'
                                                      : 'REPLAY COMPLETE',
                                                  style: const TextStyle(
                                                    color: AppUiPalette
                                                        .textSecondary,
                                                    fontSize: 9.5,
                                                    fontWeight: FontWeight.w700,
                                                    fontFamily: 'monospace',
                                                  ),
                                                ),
                                                const SizedBox(height: 2),
                                                TweenAnimationBuilder<int>(
                                                  tween: IntTween(
                                                    begin: 0,
                                                    end: ui
                                                        .lastCompletionCoinsGranted,
                                                  ),
                                                  duration: reducedMotion
                                                      ? Duration.zero
                                                      : const Duration(
                                                          milliseconds: 650,
                                                        ),
                                                  builder: (context, val, _) {
                                                    return Text(
                                                      ui.lastCompletionCoinsGranted >
                                                              0
                                                          ? '+$val COINS'
                                                          : 'NO DUPLICATE REWARD',
                                                      style: const TextStyle(
                                                        color: AppUiPalette
                                                            .accentYellow,
                                                        fontSize: 12.5,
                                                        fontWeight:
                                                            FontWeight.w800,
                                                        fontFamily: 'monospace',
                                                      ),
                                                    );
                                                  },
                                                ),
                                              ],
                                            ),
                                            AnimatedWalletBadge(
                                              balance: ui.totalCoins,
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                    if (ui.unlockedNextMissionTitle !=
                                        null) ...[
                                      const SizedBox(height: 8),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 10,
                                          vertical: 6,
                                        ),
                                        decoration: BoxDecoration(
                                          color: AppUiPalette.statusSuccess
                                              .withAlpha(24),
                                          borderRadius:
                                              BorderRadius.circular(6),
                                          border: Border.all(
                                            color: AppUiPalette.statusSuccess
                                                .withAlpha(120),
                                          ),
                                        ),
                                        child: Text(
                                          'UNLOCKED: ${ui.unlockedNextMissionTitle}',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppUiPalette.statusSuccess,
                                            fontSize: 10,
                                            fontWeight: FontWeight.bold,
                                            fontFamily: 'monospace',
                                          ),
                                        ),
                                      ),
                                    ],
                                    if (game.monetizationService != null &&
                                        p.state == MissionState.completed) ...[
                                      const SizedBox(height: 8),
                                      _buildRewardedBonusCard(
                                        cfg.missionId,
                                        game,
                                      ),
                                    ],
                                    const SizedBox(height: 12),
                                    // Navigation Actions
                                    FadeTransition(
                                      opacity: _staggeredFade(0.55, 1.0),
                                      child: Wrap(
                                        alignment: WrapAlignment.spaceBetween,
                                        crossAxisAlignment:
                                            WrapCrossAlignment.center,
                                        spacing: 8,
                                        runSpacing: 8,
                                        children: [
                                          TextButton.icon(
                                            key: const ValueKey(
                                              'mission_btn_completed_select',
                                            ),
                                            onPressed: () {
                                              _continueWithOptionalInterstitial(
                                                missionId: cfg.missionId,
                                                isCompleted: p.state ==
                                                    MissionState.completed,
                                                proceed: () {
                                                  game.missionManager
                                                      .dismissCompletionModal();
                                                  if (onReturnCampaign !=
                                                      null) {
                                                    onReturnCampaign();
                                                  } else {
                                                    game.campaignManager
                                                        .openSelection();
                                                  }
                                                },
                                              );
                                            },
                                            icon: const Icon(
                                              Icons.map_rounded,
                                              size: 14,
                                              color: AppUiPalette.accentYellow,
                                            ),
                                            label: const Text(
                                              'MISSIONS',
                                              style: TextStyle(
                                                color:
                                                    AppUiPalette.accentYellow,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 6,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                          ),
                                          TextButton.icon(
                                            key: const ValueKey(
                                              'mission_btn_replay',
                                            ),
                                            onPressed: () {
                                              _continueWithOptionalInterstitial(
                                                missionId: cfg.missionId,
                                                isCompleted: p.state ==
                                                    MissionState.completed,
                                                proceed: () {
                                                  game.missionManager
                                                      .dismissCompletionModal();
                                                  game.campaignManager
                                                      .selectMission(
                                                    cfg.missionId,
                                                    openBriefingPanel: true,
                                                  );
                                                },
                                              );
                                            },
                                            icon: const Icon(
                                              Icons.replay,
                                              size: 14,
                                              color:
                                                  AppUiPalette.textSecondary,
                                            ),
                                            label: const Text(
                                              'REPLAY',
                                              style: TextStyle(
                                                color:
                                                    AppUiPalette.textSecondary,
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.bold,
                                                fontFamily: 'monospace',
                                              ),
                                            ),
                                            style: TextButton.styleFrom(
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 8,
                                                vertical: 6,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                          ),
                                          if (onReturnHome != null)
                                            TextButton.icon(
                                              key: const ValueKey(
                                                'mission_btn_completed_home',
                                              ),
                                              onPressed: () {
                                                _continueWithOptionalInterstitial(
                                                  missionId: cfg.missionId,
                                                  isCompleted: p.state ==
                                                      MissionState.completed,
                                                  proceed: () {
                                                    game.missionManager
                                                        .dismissCompletionModal();
                                                    onReturnHome();
                                                  },
                                                );
                                              },
                                              icon: const Icon(
                                                Icons.home_outlined,
                                                size: 14,
                                                color:
                                                    AppUiPalette.textSecondary,
                                              ),
                                              label: const Text(
                                                'HOME',
                                                style: TextStyle(
                                                  color: AppUiPalette
                                                      .textSecondary,
                                                  fontSize: 10.5,
                                                  fontWeight: FontWeight.bold,
                                                  fontFamily: 'monospace',
                                                ),
                                              ),
                                              style: TextButton.styleFrom(
                                                padding:
                                                    const EdgeInsets.symmetric(
                                                  horizontal: 8,
                                                  vertical: 6,
                                                ),
                                                minimumSize: Size.zero,
                                                tapTargetSize:
                                                    MaterialTapTargetSize
                                                        .shrinkWrap,
                                              ),
                                            ),
                                          ElevatedButton(
                                            key: const ValueKey(
                                              'mission_btn_continue',
                                            ),
                                            onPressed: () {
                                              _continueWithOptionalInterstitial(
                                                missionId: cfg.missionId,
                                                isCompleted: p.state ==
                                                    MissionState.completed,
                                                proceed: game.missionManager
                                                    .dismissCompletionModal,
                                              );
                                            },
                                            style: ElevatedButton.styleFrom(
                                              backgroundColor:
                                                  AppUiPalette.statusSuccess,
                                              foregroundColor: Colors.black,
                                              padding:
                                                  const EdgeInsets.symmetric(
                                                horizontal: 14,
                                                vertical: 8,
                                              ),
                                              minimumSize: Size.zero,
                                              tapTargetSize:
                                                  MaterialTapTargetSize
                                                      .shrinkWrap,
                                            ),
                                            child: const Text(
                                              'CONTINUE',
                                              style: TextStyle(
                                                fontSize: 10.5,
                                                fontWeight: FontWeight.w800,
                                                fontFamily: 'monospace',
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
                          ],
                        ),
                      ),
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

  Widget _buildRewardedBonusCard(String missionId, ConstructionGame game) {
    final txId = PlayerWallet.rewardedAdBonusTransactionId(
      missionId,
      game.campaignManager.worldGeneration,
    );
    final claimed = game.campaignManager.hasClaimedRewardedAdBonus(txId);
    return Container(
      key: const ValueKey('rewarded_bonus_card'),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: BoxDecoration(
        color: Colors.black26,
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusSm),
        border: Border.all(
          color: claimed
              ? AppUiPalette.statusSuccess.withAlpha(150)
              : AppUiPalette.accentYellow.withAlpha(130),
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 8,
            runSpacing: 6,
            children: [
              Text(
                claimed
                    ? 'BONUS CLAIMED (+${MonetizationService.defaultRewardedBonusCoins} COINS)'
                    : 'BONUS: +${MonetizationService.defaultRewardedBonusCoins} COINS',
                style: TextStyle(
                  color: claimed
                      ? AppUiPalette.statusSuccess
                      : AppUiPalette.accentYellow,
                  fontSize: 10,
                  fontWeight: FontWeight.bold,
                  fontFamily: 'monospace',
                ),
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                child: OutlinedButton.icon(
                  key: const ValueKey('mission_btn_watch_bonus_ad'),
                  onPressed: (claimed || _isLoadingAd)
                      ? null
                      : () => _onWatchRewardedAd(missionId, txId),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppUiPalette.accentYellow,
                    side: BorderSide(
                      color: claimed ? Colors.white24 : AppUiPalette.accentYellow,
                    ),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 4,
                    ),
                    minimumSize: const Size(0, 28),
                  ),
                  icon: _isLoadingAd
                      ? const SizedBox(
                          width: 12,
                          height: 12,
                          child: CircularProgressIndicator(
                            strokeWidth: 1.8,
                            color: AppUiPalette.accentYellow,
                          ),
                        )
                      : Icon(
                          claimed ? Icons.check_circle : Icons.ondemand_video,
                          size: 13,
                        ),
                  label: Text(
                    claimed
                        ? 'CLAIMED'
                        : (_isLoadingAd
                              ? 'LOADING...'
                              : 'Watch Ad for Bonus Coins'),
                    style: const TextStyle(
                      fontSize: 9.5,
                      fontWeight: FontWeight.bold,
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
              ),
            ],
          ),
          if (_adFeedback != null) ...[
            const SizedBox(height: 4),
            Text(
              _adFeedback!,
              key: const ValueKey('rewarded_bonus_feedback'),
              style: TextStyle(
                color: claimed
                    ? AppUiPalette.statusSuccess
                    : AppUiPalette.textSecondary,
                fontSize: 9.5,
                fontFamily: 'monospace',
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  const _InfoChip({
    required this.icon,
    required this.label,
    this.accentColor = AppUiPalette.accentYellow,
  });

  final IconData icon;
  final String label;
  final Color accentColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: accentColor.withAlpha(24),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: accentColor.withAlpha(110)),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 12, color: accentColor),
          const SizedBox(width: 5),
          Text(
            label,
            style: TextStyle(
              color: accentColor,
              fontSize: 9.5,
              fontWeight: FontWeight.w700,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

class _StatLine extends StatelessWidget {
  const _StatLine({
    required this.label,
    required this.value,
  });

  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Flexible(
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: AppUiPalette.textSecondary,
                fontSize: 10,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: const TextStyle(
              color: AppUiPalette.statusSuccess,
              fontSize: 10,
              fontWeight: FontWeight.bold,
              fontFamily: 'monospace',
            ),
          ),
        ],
      ),
    );
  }
}

/// Finite construction-themed spark celebration painted across the top of the card.
class _CelebrationParticlesPainter extends CustomPainter {
  const _CelebrationParticlesPainter({required this.progress});

  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    if (progress <= 0.0 || progress >= 1.0) return;
    final fade = (1.0 - progress).clamp(0.0, 1.0);
    const colors = <Color>[
      AppUiPalette.accentYellow,
      AppUiPalette.statusSuccess,
      Color(0xFFFFE082),
    ];

    for (var i = 0; i < 18; i++) {
      final t = (i / 18.0);
      final angle = -math.pi * (0.1 + 0.8 * t);
      final speed = 55.0 + (i % 4) * 24.0;
      final startX = size.width * (0.15 + 0.7 * t);
      const startY = 26.0;
      final dx = math.cos(angle) * speed * progress * 0.6;
      final dy =
          math.sin(angle) * speed * progress * 0.4 + 42.0 * progress * progress;

      final paint = Paint()
        ..color = colors[i % colors.length].withAlpha((200 * fade).round())
        ..style = PaintingStyle.fill;

      final cx = startX + dx;
      final cy = startY + dy;
      if (i.isEven) {
        canvas.drawCircle(Offset(cx, cy), 2.5, paint);
      } else {
        canvas.drawRect(
          Rect.fromCenter(center: Offset(cx, cy), width: 4.5, height: 3.0),
          paint,
        );
      }
    }
  }

  @override
  bool shouldRepaint(covariant _CelebrationParticlesPainter oldDelegate) =>
      oldDelegate.progress != progress;
}
