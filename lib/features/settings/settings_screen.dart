import 'package:flutter/material.dart';

import '../../core/monetization/monetization_service.dart';
import '../../game/construction_game.dart';
import '../home/app_theme.dart';
import '../home/ui_components.dart';
import 'settings_controller.dart';

/// Stage 19.4 modern Settings screen exposing only real supported configuration options.
class SettingsScreen extends StatelessWidget {
  const SettingsScreen({
    required this.game,
    required this.settingsController,
    required this.onBack,
    super.key,
  });

  final ConstructionGame game;
  final SettingsController settingsController;
  final VoidCallback onBack;

  Future<void> _applySettings(GameSettings next) async {
    await settingsController.updateSettings(next);
    game.updateConfig(next.applyToConfig(game.config));
  }

  Future<void> _confirmResetWorld(BuildContext context) async {
    final confirmed = await showGameConfirmDialog(
      context: context,
      title: 'Reset World & Campaign?',
      message:
          'This resets terrain deformation, vehicle positions, and saved campaign progress back to defaults.',
      confirmLabel: 'CONFIRM RESET',
      confirmKey: const ValueKey('settings_confirm_reset_btn'),
      destructive: true,
    );
    if (confirmed && game.world.isReady) {
      await game.world.resetWorldSafely();
    }
  }

  Future<void> _confirmResetSettings(BuildContext context) async {
    final confirmed = await showGameConfirmDialog(
      context: context,
      title: 'Reset Settings to Defaults?',
      message:
          'This restores audio, camera, and HUD telemetry preferences to defaults without affecting your campaign progress or coins.',
      confirmLabel: 'RESET SETTINGS',
      confirmKey: const ValueKey('settings_confirm_reset_settings_btn'),
    );
    if (confirmed) {
      await settingsController.resetToDefaults();
      game.updateConfig(
        settingsController.settings.applyToConfig(game.config),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Scaffold(
      backgroundColor: AppUiPalette.bgDark,
      body: SafeArea(
        child: ValueListenableBuilder(
          valueListenable: game.campaignUiNotifier,
          builder: (context, ui, _) {
            return Column(
              children: [
                AppScreenHeader(
                  title: 'SETTINGS',
                  subtitle: 'AUDIO, CAMERA & HUD PREFERENCES',
                  walletBalance: ui.walletBalance,
                  onBack: onBack,
                ),
                Expanded(
                  child: TweenAnimationBuilder<double>(
                    tween: Tween<double>(begin: 0.0, end: 1.0),
                    duration: reducedMotion
                        ? Duration.zero
                        : const Duration(milliseconds: 240),
                    curve: Curves.easeOutCubic,
                    builder: (context, enter, child) {
                      return Opacity(
                        opacity: enter,
                        child: Transform.translate(
                          offset: Offset(0, (1.0 - enter) * 8.0),
                          child: child,
                        ),
                      );
                    },
                    child: ValueListenableBuilder<GameSettings>(
                      valueListenable: settingsController.settingsNotifier,
                      builder: (context, s, _) {
                        return ListView(
                          padding: const EdgeInsets.all(14),
                          children: [
                            const GameSectionHeading(label: 'AUDIO & CAMERA'),
                            const SizedBox(height: 8),
                            _SettingSwitchTile(
                              key: const ValueKey('settings_switch_sound'),
                              title: 'Sound Effects',
                              subtitle:
                                  'Enable or mute vehicle and construction sound effects.',
                              icon: Icons.volume_up_rounded,
                              value: s.soundEnabled,
                              reducedMotion: reducedMotion,
                              onChanged: (v) =>
                                  _applySettings(s.copyWith(soundEnabled: v)),
                            ),
                            const SizedBox(height: 8),
                            _SettingSwitchTile(
                              key: const ValueKey('settings_switch_cam_follow'),
                              title: 'Camera Follow',
                              subtitle:
                                  'Automatically pan camera to track the active vehicle.',
                              icon: Icons.videocam_rounded,
                              value: s.cameraFollowEnabled,
                              reducedMotion: reducedMotion,
                              onChanged: (v) => _applySettings(
                                s.copyWith(cameraFollowEnabled: v),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const GameSectionHeading(label: 'HUD TELEMETRY'),
                            const SizedBox(height: 8),
                            _SettingSwitchTile(
                              key: const ValueKey('settings_switch_fps'),
                              title: 'Show FPS Counter',
                              subtitle:
                                  'Display frame rate telemetry in debug overlay.',
                              icon: Icons.speed_rounded,
                              value: s.showFps,
                              reducedMotion: reducedMotion,
                              onChanged: (v) =>
                                  _applySettings(s.copyWith(showFps: v)),
                            ),
                            const SizedBox(height: 8),
                            _SettingSwitchTile(
                              key: const ValueKey('settings_switch_coords'),
                              title: 'Show World Coordinates',
                              subtitle:
                                  'Display vehicle X/Y coordinates in debug overlay.',
                              icon: Icons.my_location_rounded,
                              value: s.showCoordinates,
                              reducedMotion: reducedMotion,
                              onChanged: (v) => _applySettings(
                                s.copyWith(showCoordinates: v),
                              ),
                            ),
                            const SizedBox(height: 14),
                            const GameSectionHeading(label: 'PRIVACY & DATA'),
                            const SizedBox(height: 8),
                            if (game.monetizationService != null)
                              ValueListenableBuilder<MonetizationSnapshot>(
                                valueListenable:
                                    game.monetizationService!.stateNotifier,
                                builder: (context, monSnap, _) {
                                  if (!monSnap.privacyOptionsRequired) {
                                    return const SizedBox.shrink();
                                  }
                                  return Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: _SettingsActionCard(
                                      title: 'Ad Privacy Choices',
                                      subtitle:
                                          'Review or update your advertising consent preferences.',
                                      buttonKey: const ValueKey(
                                        'settings_btn_privacy_options',
                                      ),
                                      buttonLabel: 'PRIVACY',
                                      accentColor: AppUiPalette.accentYellow,
                                      onPressed: () => game.monetizationService!
                                          .reviewPrivacyChoices(),
                                    ),
                                  );
                                },
                              ),
                            _SettingsActionCard(
                              title: 'Reset Settings to Defaults',
                              subtitle:
                                  'Preserves campaign completion, wallet coins, and garage data.',
                              buttonKey: const ValueKey(
                                'settings_btn_reset_settings',
                              ),
                              buttonLabel: 'RESET SETTINGS',
                              accentColor: AppUiPalette.accentYellow,
                              onPressed: () => _confirmResetSettings(context),
                            ),
                            const SizedBox(height: 10),
                            _SettingsActionCard(
                              title: 'Reset Campaign & World Save',
                              subtitle:
                                  'Requires explicit confirmation before clearing progress.',
                              buttonKey: const ValueKey('settings_btn_reset'),
                              buttonLabel: 'RESET SAVE',
                              accentColor: AppUiPalette.statusDanger,
                              onPressed: () => _confirmResetWorld(context),
                            ),
                          ],
                        );
                      },
                    ),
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

class _SettingSwitchTile extends StatelessWidget {
  const _SettingSwitchTile({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.value,
    required this.reducedMotion,
    required this.onChanged,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final bool value;
  final bool reducedMotion;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return AnimatedContainer(
      duration: reducedMotion ? Duration.zero : const Duration(milliseconds: 160),
      decoration: BoxDecoration(
        gradient: AppDesignTokens.surfaceGradient,
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
        border: Border.all(
          color: value
              ? AppUiPalette.accentYellow.withAlpha(140)
              : AppUiPalette.borderSubtle,
        ),
        boxShadow: AppDesignTokens.panelShadow,
      ),
      child: SwitchListTile(
        secondary: Icon(
          icon,
          color: value ? AppUiPalette.accentYellow : AppUiPalette.textSecondary,
          size: 20,
        ),
        title: Text(
          title,
          style: const TextStyle(
            color: AppUiPalette.textPrimary,
            fontSize: 13,
            fontWeight: FontWeight.w700,
          ),
        ),
        subtitle: Text(
          subtitle,
          style: const TextStyle(
            color: AppUiPalette.textSecondary,
            fontSize: 11,
          ),
        ),
        activeThumbColor: AppUiPalette.accentYellow,
        value: value,
        onChanged: onChanged,
      ),
    );
  }
}

class _SettingsActionCard extends StatelessWidget {
  const _SettingsActionCard({
    required this.title,
    required this.subtitle,
    required this.buttonKey,
    required this.buttonLabel,
    required this.accentColor,
    required this.onPressed,
  });

  final String title;
  final String subtitle;
  final Key buttonKey;
  final String buttonLabel;
  final Color accentColor;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) {
    return GamePanelCard(
      padding: const EdgeInsets.all(12),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: AppUiPalette.textPrimary,
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: AppUiPalette.textSecondary,
                    fontSize: 11,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: buttonKey,
            style: OutlinedButton.styleFrom(
              foregroundColor: accentColor,
              side: BorderSide(color: accentColor),
            ),
            onPressed: onPressed,
            child: Text(buttonLabel),
          ),
        ],
      ),
    );
  }
}
