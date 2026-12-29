import 'package:flutter/material.dart';

import '../../core/monetization/monetization_service.dart';
import '../../game/construction_game.dart';
import '../home/app_theme.dart';
import 'settings_controller.dart';

/// Dedicated Settings screen exposing only real supported configuration options.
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppUiPalette.surfaceGraphite,
        title: const Text(
          'Reset World & Campaign?',
          style: TextStyle(color: AppUiPalette.textPrimary),
        ),
        content: const Text(
          'This resets terrain deformation, vehicle positions, and saved campaign progress back to defaults.',
          style: TextStyle(color: AppUiPalette.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            key: const ValueKey('settings_confirm_reset_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: AppUiPalette.statusDanger,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('CONFIRM RESET'),
          ),
        ],
      ),
    );
    if (confirmed == true && game.world.isReady) {
      await game.world.resetWorldSafely();
    }
  }

  Future<void> _confirmResetSettings(BuildContext context) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppUiPalette.surfaceGraphite,
        title: const Text(
          'Reset Settings to Defaults?',
          style: TextStyle(color: AppUiPalette.textPrimary),
        ),
        content: const Text(
          'This restores audio, camera, and HUD telemetry preferences to defaults without affecting your campaign progress or coins.',
          style: TextStyle(color: AppUiPalette.textSecondary, fontSize: 13),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            key: const ValueKey('settings_confirm_reset_settings_btn'),
            style: FilledButton.styleFrom(
              backgroundColor: AppUiPalette.accentYellow,
              foregroundColor: const Color(0xFF11151B),
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('RESET SETTINGS'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await settingsController.resetToDefaults();
      game.updateConfig(
        settingsController.settings.applyToConfig(game.config),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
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
                  child: ValueListenableBuilder<GameSettings>(
                    valueListenable: settingsController.settingsNotifier,
                    builder: (context, s, _) {
                      return ListView(
                        padding: const EdgeInsets.all(14),
                        children: [
                          _SettingSwitchTile(
                            key: const ValueKey('settings_switch_sound'),
                            title: 'Sound Effects',
                            subtitle:
                                'Enable or mute vehicle and construction sound effects.',
                            value: s.soundEnabled,
                            onChanged: (v) =>
                                _applySettings(s.copyWith(soundEnabled: v)),
                          ),
                          const SizedBox(height: 8),
                          _SettingSwitchTile(
                            key: const ValueKey('settings_switch_cam_follow'),
                            title: 'Camera Follow',
                            subtitle:
                                'Automatically pan camera to track the active vehicle.',
                            value: s.cameraFollowEnabled,
                            onChanged: (v) => _applySettings(
                              s.copyWith(cameraFollowEnabled: v),
                            ),
                          ),
                          const SizedBox(height: 8),
                          _SettingSwitchTile(
                            key: const ValueKey('settings_switch_fps'),
                            title: 'Show FPS Counter',
                            subtitle:
                                'Display frame rate telemetry in debug overlay.',
                            value: s.showFps,
                            onChanged: (v) =>
                                _applySettings(s.copyWith(showFps: v)),
                          ),
                          const SizedBox(height: 8),
                          _SettingSwitchTile(
                            key: const ValueKey('settings_switch_coords'),
                            title: 'Show World Coordinates',
                            subtitle:
                                'Display vehicle X/Y coordinates in debug overlay.',
                            value: s.showCoordinates,
                            onChanged: (v) =>
                                _applySettings(s.copyWith(showCoordinates: v)),
                          ),
                          const SizedBox(height: 14),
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
                                  child: Container(
                                    padding: const EdgeInsets.all(12),
                                    decoration: BoxDecoration(
                                      color: AppUiPalette.surfaceGraphite,
                                      borderRadius: BorderRadius.circular(10),
                                      border: Border.all(
                                        color: AppUiPalette.borderSubtle,
                                      ),
                                    ),
                                    child: Row(
                                      children: [
                                        const Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                'Ad Privacy Choices',
                                                style: TextStyle(
                                                  color:
                                                      AppUiPalette.textPrimary,
                                                  fontSize: 13,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                              Text(
                                                'Review or update your advertising consent preferences.',
                                                style: TextStyle(
                                                  color: AppUiPalette
                                                      .textSecondary,
                                                  fontSize: 11,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        OutlinedButton(
                                          key: const ValueKey(
                                            'settings_btn_privacy_options',
                                          ),
                                          style: OutlinedButton.styleFrom(
                                            foregroundColor:
                                                AppUiPalette.accentYellow,
                                            side: const BorderSide(
                                              color: AppUiPalette.accentYellow,
                                            ),
                                          ),
                                          onPressed: () => game
                                              .monetizationService!
                                              .reviewPrivacyChoices(),
                                          child: const Text('PRIVACY'),
                                        ),
                                      ],
                                    ),
                                  ),
                                );
                              },
                            ),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppUiPalette.surfaceGraphite,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppUiPalette.borderSubtle,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Reset Settings to Defaults',
                                        style: TextStyle(
                                          color: AppUiPalette.textPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Preserves campaign completion, wallet coins, and garage data.',
                                        style: TextStyle(
                                          color: AppUiPalette.textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton(
                                  key: const ValueKey(
                                    'settings_btn_reset_settings',
                                  ),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppUiPalette.accentYellow,
                                    side: const BorderSide(
                                      color: AppUiPalette.accentYellow,
                                    ),
                                  ),
                                  onPressed: () =>
                                      _confirmResetSettings(context),
                                  child: const Text('RESET SETTINGS'),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          Container(
                            padding: const EdgeInsets.all(12),
                            decoration: BoxDecoration(
                              color: AppUiPalette.surfaceGraphite,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                color: AppUiPalette.borderSubtle,
                              ),
                            ),
                            child: Row(
                              children: [
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Reset Campaign & World Save',
                                        style: TextStyle(
                                          color: AppUiPalette.textPrimary,
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        'Requires explicit confirmation before clearing progress.',
                                        style: TextStyle(
                                          color: AppUiPalette.textSecondary,
                                          fontSize: 11,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                OutlinedButton(
                                  key: const ValueKey('settings_btn_reset'),
                                  style: OutlinedButton.styleFrom(
                                    foregroundColor: AppUiPalette.statusDanger,
                                    side: const BorderSide(
                                      color: AppUiPalette.statusDanger,
                                    ),
                                  ),
                                  onPressed: () => _confirmResetWorld(context),
                                  child: const Text('RESET SAVE'),
                                ),
                              ],
                            ),
                          ),
                        ],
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

class _SettingSwitchTile extends StatelessWidget {
  const _SettingSwitchTile({
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
    super.key,
  });

  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppUiPalette.surfaceGraphite,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppUiPalette.borderSubtle),
      ),
      child: SwitchListTile(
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
