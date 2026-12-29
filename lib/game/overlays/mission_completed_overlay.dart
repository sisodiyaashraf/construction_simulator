import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/monetization/monetization_service.dart';
import '../construction_game.dart';
import '../missions/mission_manager.dart';
import '../missions/mission_state.dart';
import '../missions/player_wallet.dart';

/// Compact reward & completion dialog shown once all Mission 01 objectives pass.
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
    extends State<MissionCompletedOverlayWidget> {
  bool _isLoadingAd = false;
  bool _isExitingWithInterstitial = false;
  bool _watchedRewardedAdThisCompletion = false;
  String? _adFeedback;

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
        _adFeedback =
            '+${result.rewardAmount} BONUS COINS CREDITED';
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
    return Align(
      alignment: const Alignment(0.0, -0.08),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final maxW = math.min(440.0, constraints.maxWidth * 0.68);
          final maxH = math.max(170.0, constraints.maxHeight - 130.0);

          return ValueListenableBuilder<MissionUiState>(
            valueListenable: game.missionUiNotifier,
            builder: (context, ui, _) {
              final cfg = ui.config;
              final p = ui.progress;

              return ConstrainedBox(
                constraints: BoxConstraints(
                  maxWidth: maxW,
                  maxHeight: maxH,
                ),
                child: Material(
                  color: const Color(0xEE132018),
                  elevation: 8,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: const BorderSide(
                      color: Colors.lightGreenAccent,
                      width: 1.6,
                    ),
                  ),
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 10,
                    ),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Row(
                          children: [
                            Icon(
                              Icons.emoji_events,
                              color: Colors.amberAccent,
                              size: 18,
                            ),
                            SizedBox(width: 6),
                            Text(
                              'MISSION COMPLETED',
                              style: TextStyle(
                                color: Colors.lightGreenAccent,
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          cfg.title,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 10.5,
                            fontWeight: FontWeight.bold,
                            fontFamily: 'monospace',
                          ),
                        ),
                        const SizedBox(height: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.black26,
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(color: Colors.white12),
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
                                    for (final o in game.missionManager.mission
                                        .objectiveTracker.progressList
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
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.amber.withAlpha(28),
                            borderRadius: BorderRadius.circular(6),
                            border: Border.all(
                              color: Colors.amberAccent.withAlpha(150),
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                ui.lastCompletionCoinsGranted > 0
                                    ? 'REWARD'
                                    : 'REPLAY',
                                style: const TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              const SizedBox(width: 8),
                              Flexible(
                                child: Text(
                                  ui.lastCompletionCoinsGranted > 0
                                      ? '+${ui.lastCompletionCoinsGranted} COINS (TOTAL ${ui.totalCoins})'
                                      : 'NO DUPLICATE REWARD (TOTAL ${ui.totalCoins})',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  textAlign: TextAlign.right,
                                  style: const TextStyle(
                                    color: Colors.amberAccent,
                                    fontSize: 10.0,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (ui.unlockedNextMissionTitle != null) ...[
                          const SizedBox(height: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 4,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.lightGreenAccent.withAlpha(22),
                              borderRadius: BorderRadius.circular(5),
                              border: Border.all(
                                color: Colors.lightGreenAccent.withAlpha(120),
                              ),
                            ),
                            child: Text(
                              'UNLOCKED: ${ui.unlockedNextMissionTitle}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                color: Colors.lightGreenAccent,
                                fontSize: 9.5,
                                fontWeight: FontWeight.bold,
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                        if (game.monetizationService != null &&
                            p.state == MissionState.completed) ...[
                          const SizedBox(height: 8),
                          () {
                            final txId =
                                PlayerWallet.rewardedAdBonusTransactionId(
                              cfg.missionId,
                              game.campaignManager.worldGeneration,
                            );
                            final claimed = game.campaignManager
                                .hasClaimedRewardedAdBonus(txId);
                            return Container(
                              key: const ValueKey('rewarded_bonus_card'),
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 6,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.black26,
                                borderRadius: BorderRadius.circular(6),
                                border: Border.all(
                                  color: claimed
                                      ? Colors.lightGreenAccent.withAlpha(140)
                                      : Colors.amberAccent.withAlpha(120),
                                ),
                              ),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.stretch,
                                children: [
                                  Wrap(
                                    alignment: WrapAlignment.spaceBetween,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    spacing: 8,
                                    runSpacing: 6,
                                    children: [
                                      Text(
                                        claimed
                                            ? 'BONUS CLAIMED (+${MonetizationService.defaultRewardedBonusCoins} COINS)'
                                            : 'BONUS: +${MonetizationService.defaultRewardedBonusCoins} COINS',
                                        style: TextStyle(
                                          color: claimed
                                              ? Colors.lightGreenAccent
                                              : Colors.amberAccent,
                                          fontSize: 9.5,
                                          fontWeight: FontWeight.bold,
                                          fontFamily: 'monospace',
                                        ),
                                      ),
                                      FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: OutlinedButton.icon(
                                          key: const ValueKey(
                                            'mission_btn_watch_bonus_ad',
                                          ),
                                          onPressed: (claimed || _isLoadingAd)
                                              ? null
                                              : () => _onWatchRewardedAd(
                                                    cfg.missionId,
                                                    txId,
                                                  ),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor: Colors.amberAccent,
                                            side: BorderSide(
                                              color: claimed
                                                  ? Colors.white24
                                                  : Colors.amberAccent,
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
                                                  child:
                                                      CircularProgressIndicator(
                                                    strokeWidth: 1.8,
                                                    color: Colors.amberAccent,
                                                  ),
                                                )
                                              : Icon(
                                                  claimed
                                                      ? Icons.check_circle
                                                      : Icons.ondemand_video,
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
                                      key: const ValueKey(
                                        'rewarded_bonus_feedback',
                                      ),
                                      style: TextStyle(
                                        color: claimed
                                            ? Colors.lightGreenAccent
                                            : Colors.white70,
                                        fontSize: 9,
                                        fontFamily: 'monospace',
                                      ),
                                    ),
                                  ],
                                ],
                              ),
                            );
                          }(),
                        ],
                        const SizedBox(height: 8),
                        FittedBox(
                          fit: BoxFit.scaleDown,
                          child: ConstrainedBox(
                            constraints: BoxConstraints(
                              minWidth: math.max(0.0, maxW - 28.0),
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            TextButton.icon(
                              key: const ValueKey(
                                'mission_btn_completed_select',
                              ),
                              onPressed: () {
                                _continueWithOptionalInterstitial(
                                  missionId: cfg.missionId,
                                  isCompleted: p.state == MissionState.completed,
                                  proceed: () {
                                    game.missionManager.dismissCompletionModal();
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
                                color: Colors.amberAccent,
                              ),
                              label: const Text(
                                'MISSIONS',
                                style: TextStyle(
                                  color: Colors.amberAccent,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                            TextButton.icon(
                              key: const ValueKey('mission_btn_replay'),
                              onPressed: () {
                                _continueWithOptionalInterstitial(
                                  missionId: cfg.missionId,
                                  isCompleted: p.state == MissionState.completed,
                                  proceed: () {
                                    game.missionManager.dismissCompletionModal();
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
                                color: Colors.white70,
                              ),
                              label: const Text(
                                'REPLAY',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
                              ),
                              style: TextButton.styleFrom(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 8,
                                  vertical: 6,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                            ),
                            if (onReturnHome != null)
                              TextButton.icon(
                                key: const ValueKey('mission_btn_completed_home'),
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
                                  color: Colors.white70,
                                ),
                                label: const Text(
                                  'HOME',
                                  style: TextStyle(
                                    color: Colors.white70,
                                    fontSize: 10,
                                    fontWeight: FontWeight.bold,
                                    fontFamily: 'monospace',
                                  ),
                                ),
                                style: TextButton.styleFrom(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 8,
                                    vertical: 6,
                                  ),
                                  minimumSize: Size.zero,
                                  tapTargetSize:
                                      MaterialTapTargetSize.shrinkWrap,
                                ),
                              ),
                            ElevatedButton(
                              key: const ValueKey('mission_btn_continue'),
                              onPressed: () {
                                _continueWithOptionalInterstitial(
                                  missionId: cfg.missionId,
                                  isCompleted: p.state == MissionState.completed,
                                  proceed:
                                      game.missionManager.dismissCompletionModal,
                                );
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.lightGreenAccent,
                                foregroundColor: Colors.black,
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 14,
                                  vertical: 7,
                                ),
                                minimumSize: Size.zero,
                                tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                              ),
                              child: const Text(
                                'CONTINUE',
                                style: TextStyle(
                                  fontSize: 10.5,
                                  fontWeight: FontWeight.bold,
                                  fontFamily: 'monospace',
                                ),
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
              );
            },
          );
        },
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
      padding: const EdgeInsets.symmetric(vertical: 1.5),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 9.5,
              fontFamily: 'monospace',
            ),
          ),
          const SizedBox(width: 8),
          Flexible(
            child: Text(
              value,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              textAlign: TextAlign.right,
              style: const TextStyle(
                color: Colors.lightGreenAccent,
                fontSize: 9.5,
                fontWeight: FontWeight.bold,
                fontFamily: 'monospace',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
