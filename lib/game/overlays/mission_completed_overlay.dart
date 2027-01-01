import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/monetization/monetization_service.dart';
import '../../features/home/industrial_theme.dart';
import '../components/vehicles/vehicle_registry.dart';
import '../construction_game.dart';
import '../missions/mission_manager.dart';
import '../missions/mission_state.dart';
import '../missions/player_wallet.dart';

/// Stage 20.3 industrial mission completion & reward debrief overlay.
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
    with SingleTickerProviderStateMixin {
  bool _isLoadingAd = false;
  bool _isExitingWithInterstitial = false;
  bool _watchedRewardedAdThisCompletion = false;
  String? _adFeedback;

  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 240),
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

  @override
  Widget build(BuildContext context) {
    final game = widget.game;
    final onReturnCampaign = widget.onReturnCampaign;
    final onReturnHome = widget.onReturnHome;
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;

    return Align(
      alignment: Alignment.center,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final isCompact = constraints.maxHeight < 420;
          final maxW = math.min(
            520.0,
            constraints.maxWidth * (constraints.maxWidth < 850 ? 0.88 : 0.68),
          );
          final maxH = math.max(
            200.0,
            constraints.maxHeight - (isCompact ? 32.0 : 80.0),
          );

          return ValueListenableBuilder<MissionUiState>(
            valueListenable: game.missionUiNotifier,
            builder: (context, ui, _) {
              final cfg = ui.config;
              final p = ui.progress;
              final vehicleName = VehicleRegistry.definitionForType(
                cfg.resolvedAssignedVehicle,
              ).displayName;

              return FadeTransition(
                opacity: CurvedAnimation(
                  parent: _entranceController,
                  curve: Curves.easeOutCubic,
                ),
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: maxW, maxHeight: maxH),
                  child: Container(
                    decoration: IndustrialTokens.panelDecoration(
                      color: IndustrialPalette.surfaceSecondary,
                      borderColor: IndustrialPalette.statusSuccess,
                      borderWidth: 1.4,
                    ),
                    child: Material(
                      color: Colors.transparent,
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(
                          horizontal: isCompact ? 14 : 18,
                          vertical: isCompact ? 12 : 14,
                        ),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            Row(
                              children: [
                                Container(
                                  padding: const EdgeInsets.all(6),
                                  decoration: IndustrialTokens.panelDecoration(
                                    color: IndustrialPalette.statusSuccess
                                        .withAlpha(28),
                                    borderColor:
                                        IndustrialPalette.statusSuccess,
                                  ),
                                  child: const Icon(
                                    Icons.verified_rounded,
                                    color: IndustrialPalette.statusSuccess,
                                    size: 18,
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
                                          color:
                                              IndustrialPalette.statusSuccess,
                                          fontSize: 14,
                                          fontWeight: FontWeight.w900,
                                          letterSpacing: 1.0,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                      Text(
                                        cfg.title,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          color: IndustrialPalette.textPrimary,
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                const SizedBox(width: 8),
                                IndustrialTelemetryChip(
                                  label: 'UNIT',
                                  value: vehicleName.toUpperCase(),
                                  accent: IndustrialPalette.constructionOrange,
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: IndustrialTokens.panelDecoration(
                                color: IndustrialPalette.bgPrimary,
                              ),
                              child: (cfg.customObjectives != null &&
                                      cfg.customObjectives!.isNotEmpty)
                                  ? Column(
                                      children: [
                                        _StatLine(
                                          label: 'Objectives Completed',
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
                            const SizedBox(height: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 8,
                              ),
                              decoration: IndustrialTokens.panelDecoration(
                                color: IndustrialPalette.constructionOrangeMuted,
                                borderColor:
                                    IndustrialPalette.constructionOrange,
                              ),
                              child: Wrap(
                                alignment: WrapAlignment.spaceBetween,
                                crossAxisAlignment: WrapCrossAlignment.center,
                                spacing: 8,
                                runSpacing: 6,
                                children: [
                                  Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        ui.lastCompletionCoinsGranted > 0
                                            ? 'MISSION REWARD'
                                            : 'REPLAY COMPLETE',
                                        style: IndustrialTokens.telemetryLabel,
                                      ),
                                      TweenAnimationBuilder<int>(
                                        tween: IntTween(
                                          begin: 0,
                                          end: ui.lastCompletionCoinsGranted,
                                        ),
                                        duration: reducedMotion
                                            ? Duration.zero
                                            : const Duration(
                                                milliseconds: 450,
                                              ),
                                        builder: (context, val, _) {
                                          return Text(
                                            ui.lastCompletionCoinsGranted > 0
                                                ? '+$val COINS'
                                                : 'NO DUPLICATE REWARD',
                                            style: IndustrialTokens
                                                .telemetryValue
                                                .copyWith(
                                                  color: IndustrialPalette
                                                      .constructionOrange,
                                                  fontSize: 12,
                                                ),
                                          );
                                        },
                                      ),
                                    ],
                                  ),
                                  IndustrialWalletBadge(balance: ui.totalCoins),
                                ],
                              ),
                            ),
                            if (game.monetizationService != null &&
                                p.state == MissionState.completed) ...[
                              const SizedBox(height: 8),
                              _buildRewardedBonusCard(cfg.missionId, game),
                            ],
                            const SizedBox(height: 10),
                            Wrap(
                              alignment: WrapAlignment.spaceBetween,
                              crossAxisAlignment: WrapCrossAlignment.center,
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
                                      isCompleted:
                                          p.state == MissionState.completed,
                                      proceed: () {
                                        game.missionManager
                                            .dismissCompletionModal();
                                        if (onReturnCampaign != null) {
                                          onReturnCampaign();
                                        } else {
                                          game.campaignManager.openSelection();
                                        }
                                      },
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.map_rounded,
                                    size: 14,
                                    color: IndustrialPalette.constructionOrange,
                                  ),
                                  label: const Text(
                                    'MISSIONS',
                                    style: TextStyle(
                                      color:
                                          IndustrialPalette.constructionOrange,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      fontFamily: 'monospace',
                                    ),
                                  ),
                                ),
                                TextButton.icon(
                                  key: const ValueKey('mission_btn_replay'),
                                  onPressed: () {
                                    _continueWithOptionalInterstitial(
                                      missionId: cfg.missionId,
                                      isCompleted:
                                          p.state == MissionState.completed,
                                      proceed: () {
                                        game.missionManager
                                            .dismissCompletionModal();
                                        game.campaignManager.selectMission(
                                          cfg.missionId,
                                          openBriefingPanel: true,
                                        );
                                      },
                                    );
                                  },
                                  icon: const Icon(
                                    Icons.replay,
                                    size: 14,
                                    color: IndustrialPalette.textSecondary,
                                  ),
                                  label: const Text(
                                    'REPLAY',
                                    style: TextStyle(
                                      color: IndustrialPalette.textSecondary,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      fontFamily: 'monospace',
                                    ),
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
                                        isCompleted:
                                            p.state == MissionState.completed,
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
                                      color: IndustrialPalette.textSecondary,
                                    ),
                                    label: const Text(
                                      'HOME',
                                      style: TextStyle(
                                        color: IndustrialPalette.textSecondary,
                                        fontSize: 10,
                                        fontWeight: FontWeight.w800,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ),
                                FilledButton(
                                  key: const ValueKey('mission_btn_continue'),
                                  onPressed: () {
                                    _continueWithOptionalInterstitial(
                                      missionId: cfg.missionId,
                                      isCompleted:
                                          p.state == MissionState.completed,
                                      proceed: game
                                          .missionManager
                                          .dismissCompletionModal,
                                    );
                                  },
                                  style: FilledButton.styleFrom(
                                    backgroundColor:
                                        IndustrialPalette.statusSuccess,
                                    foregroundColor: Colors.black,
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 14,
                                      vertical: 8,
                                    ),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(
                                        IndustrialTokens.radiusSm,
                                      ),
                                    ),
                                  ),
                                  child: const Text(
                                    'CONTINUE',
                                    style: TextStyle(
                                      fontSize: 10.5,
                                      fontWeight: FontWeight.w900,
                                      fontFamily: 'monospace',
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
      decoration: IndustrialTokens.panelDecoration(
        color: IndustrialPalette.bgPrimary,
        borderColor: claimed
            ? IndustrialPalette.statusSuccess
            : IndustrialPalette.constructionOrange,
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
                      ? IndustrialPalette.statusSuccess
                      : IndustrialPalette.constructionOrange,
                  fontSize: 10,
                  fontWeight: FontWeight.w800,
                  fontFamily: 'monospace',
                ),
              ),
              OutlinedButton.icon(
                key: const ValueKey('mission_btn_watch_bonus_ad'),
                onPressed: (claimed || _isLoadingAd)
                    ? null
                    : () => _onWatchRewardedAd(missionId, txId),
                style: OutlinedButton.styleFrom(
                  foregroundColor: IndustrialPalette.constructionOrange,
                  side: BorderSide(
                    color: claimed
                        ? IndustrialPalette.hairlineBorder
                        : IndustrialPalette.constructionOrange,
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
                          color: IndustrialPalette.constructionOrange,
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
                    fontWeight: FontWeight.w800,
                    fontFamily: 'monospace',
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
                    ? IndustrialPalette.statusSuccess
                    : IndustrialPalette.textSecondary,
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

class _StatLine extends StatelessWidget {
  const _StatLine({required this.label, required this.value});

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
              style: IndustrialTokens.telemetryLabel,
            ),
          ),
          const SizedBox(width: 8),
          Text(
            value,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            textAlign: TextAlign.right,
            style: IndustrialTokens.telemetryValue.copyWith(
              color: IndustrialPalette.statusSuccess,
            ),
          ),
        ],
      ),
    );
  }
}
