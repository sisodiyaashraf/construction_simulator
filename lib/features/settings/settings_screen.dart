import 'package:flutter/material.dart';

import '../../game/construction_game.dart';
import '../home/industrial_theme.dart';
import 'settings_controller.dart';

/// Stage 20.3 industrial Settings console backed by [SettingsController].
class SettingsScreen extends StatefulWidget {
  const SettingsScreen({
    required this.game,
    required this.settingsController,
    required this.onBack,
    super.key,
  });

  final ConstructionGame game;
  final SettingsController settingsController;
  final VoidCallback onBack;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _entranceController = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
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

  Future<void> _confirmResetWorld() async {
    final confirmed = await showIndustrialConfirmDialog(
      context,
      title: 'RESET CAMPAIGN & WORLD SAVE?',
      message:
          'This clears saved terrain deformation, mission completion, and wallet coins.',
      confirmLabel: 'RESET SAVE',
      confirmKey: const ValueKey('settings_confirm_reset_btn'),
      destructive: true,
    );
    if (!confirmed || !mounted) return;
    await widget.game.resetWorldSafely();
  }

  Future<void> _confirmResetSettings() async {
    final confirmed = await showIndustrialConfirmDialog(
      context,
      title: 'RESET SETTINGS TO DEFAULTS?',
      message:
          'Restores audio, camera, telemetry, and joystick sensitivity to factory defaults. Campaign progress is preserved.',
      confirmLabel: 'RESET DEFAULTS',
      confirmKey: const ValueKey('settings_confirm_reset_settings_btn'),
    );
    if (!confirmed || !mounted) return;
    await widget.settingsController.resetToDefaults();
    widget.game.updateConfig(
      widget.settingsController.settings.applyToConfig(widget.game.config),
    );
  }

  void _apply(GameSettings next) {
    widget.settingsController.updateSettings(next);
    widget.game.updateConfig(next.applyToConfig(widget.game.config));
  }

  @override
  Widget build(BuildContext context) {
    final monetization = widget.game.monetizationService;
    return Scaffold(
      backgroundColor: IndustrialPalette.bgPrimary,
      body: SafeArea(
        child: ValueListenableBuilder<GameSettings>(
          valueListenable: widget.settingsController.settingsNotifier,
          builder: (context, settings, _) {
            return FadeTransition(
              opacity: CurvedAnimation(
                parent: _entranceController,
                curve: Curves.easeOutCubic,
              ),
              child: Column(
                children: [
                  ValueListenableBuilder(
                    valueListenable: widget.game.campaignUiNotifier,
                    builder: (context, ui, _) {
                      return IndustrialHeaderBar(
                        title: 'SETTINGS',
                        subtitle: 'AUDIO, CAMERA, CONTROLS & HUD',
                        onBack: widget.onBack,
                        walletBalance: ui.walletBalance,
                      );
                    },
                  ),
                  Expanded(
                    child: ListView(
                      padding: const EdgeInsets.all(14),
                      children: [
                        const IndustrialSectionLabel(title: 'AUDIO & CAMERA'),
                        _IndustrialSwitchRow(
                          switchKey: const ValueKey('settings_switch_sound'),
                          icon: Icons.volume_up_outlined,
                          title: 'Sound Effects',
                          subtitle:
                              'Enable or mute vehicle and construction sound effects.',
                          value: settings.soundEnabled,
                          onChanged: (v) =>
                              _apply(settings.copyWith(soundEnabled: v)),
                        ),
                        const SizedBox(height: 6),
                        _IndustrialSwitchRow(
                          switchKey: const ValueKey(
                            'settings_switch_cam_follow',
                          ),
                          icon: Icons.videocam_outlined,
                          title: 'Camera Follow',
                          subtitle:
                              'Automatically pan camera to track the active vehicle.',
                          value: settings.cameraFollowEnabled,
                          onChanged: (v) =>
                              _apply(settings.copyWith(cameraFollowEnabled: v)),
                        ),
                        const SizedBox(height: 12),
                        const IndustrialSectionLabel(
                          title: 'CONTROLS & TELEMETRY',
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 8,
                          ),
                          decoration: IndustrialTokens.panelDecoration(
                            color: IndustrialPalette.surfaceSecondary,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  const Icon(
                                    Icons.gamepad_outlined,
                                    size: 16,
                                    color:
                                        IndustrialPalette.constructionOrange,
                                  ),
                                  const SizedBox(width: 8),
                                  const Expanded(
                                    child: Text(
                                      'Joystick Sensitivity',
                                      style: TextStyle(
                                        color: IndustrialPalette.textPrimary,
                                        fontSize: 11.5,
                                        fontWeight: FontWeight.w800,
                                      ),
                                    ),
                                  ),
                                  Text(
                                    '${settings.joystickSensitivity.toStringAsFixed(2)}x',
                                    style: IndustrialTokens.telemetryValue
                                        .copyWith(
                                          color: IndustrialPalette
                                              .constructionOrange,
                                        ),
                                  ),
                                ],
                              ),
                              Slider(
                                key: const ValueKey(
                                  'settings_slider_sensitivity',
                                ),
                                value: settings.joystickSensitivity.clamp(
                                  0.5,
                                  1.5,
                                ),
                                min: 0.5,
                                max: 1.5,
                                divisions: 10,
                                activeColor:
                                    IndustrialPalette.constructionOrange,
                                inactiveColor: IndustrialPalette.hairlineBorder,
                                onChanged: (v) => _apply(
                                  settings.copyWith(joystickSensitivity: v),
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 6),
                        _IndustrialSwitchRow(
                          switchKey: const ValueKey('settings_switch_fps'),
                          icon: Icons.speed_outlined,
                          title: 'Show FPS Counter',
                          subtitle: 'Display live frame rate in Gameplay HUD.',
                          value: settings.showFps,
                          onChanged: (v) =>
                              _apply(settings.copyWith(showFps: v)),
                        ),
                        const SizedBox(height: 6),
                        _IndustrialSwitchRow(
                          switchKey: const ValueKey('settings_switch_coords'),
                          icon: Icons.my_location_outlined,
                          title: 'Show World Coordinates',
                          subtitle:
                              'Display machine X position in Gameplay HUD.',
                          value: settings.showCoordinates,
                          onChanged: (v) =>
                              _apply(settings.copyWith(showCoordinates: v)),
                        ),
                        const SizedBox(height: 12),
                        const IndustrialSectionLabel(title: 'PRIVACY & DATA'),
                        if (monetization != null &&
                            monetization.snapshot.privacyOptionsRequired) ...[
                          _IndustrialActionRow(
                            buttonKey: const ValueKey(
                              'settings_btn_privacy_options',
                            ),
                            icon: Icons.privacy_tip_outlined,
                            title: 'Ad Privacy Choices',
                            subtitle:
                                'Manage advertising consent preferences.',
                            buttonLabel: 'MANAGE',
                            onPressed: monetization.reviewPrivacyChoices,
                          ),
                          const SizedBox(height: 6),
                        ],
                        _IndustrialActionRow(
                          buttonKey: const ValueKey(
                            'settings_btn_reset_settings',
                          ),
                          icon: Icons.restore_outlined,
                          title: 'Reset Settings to Defaults',
                          subtitle:
                              'Restore audio, camera, HUD, and sensitivity defaults.',
                          buttonLabel: 'RESET SETTINGS',
                          onPressed: _confirmResetSettings,
                        ),
                        const SizedBox(height: 6),
                        _IndustrialActionRow(
                          buttonKey: const ValueKey('settings_btn_reset'),
                          icon: Icons.delete_forever_outlined,
                          title: 'Reset Campaign & World Save',
                          subtitle:
                              'Clear saved mission progress, terrain, and wallet.',
                          buttonLabel: 'RESET SAVE',
                          destructive: true,
                          onPressed: _confirmResetWorld,
                        ),
                      ],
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

class _IndustrialSwitchRow extends StatelessWidget {
  const _IndustrialSwitchRow({
    required this.switchKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.value,
    required this.onChanged,
  });

  final Key switchKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: IndustrialTokens.panelDecoration(
        color: IndustrialPalette.surfaceSecondary,
        borderColor: value
            ? IndustrialPalette.constructionOrange.withAlpha(150)
            : IndustrialPalette.hairlineBorder,
      ),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: value
                ? IndustrialPalette.constructionOrange
                : IndustrialPalette.textSecondary,
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: IndustrialPalette.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: IndustrialPalette.textSecondary,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
          Switch(
            key: switchKey,
            value: value,
            activeThumbColor: IndustrialPalette.constructionOrange,
            activeTrackColor: IndustrialPalette.constructionOrangeMuted,
            onChanged: onChanged,
          ),
        ],
      ),
    );
  }
}

class _IndustrialActionRow extends StatelessWidget {
  const _IndustrialActionRow({
    required this.buttonKey,
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.buttonLabel,
    required this.onPressed,
    this.destructive = false,
  });

  final Key buttonKey;
  final IconData icon;
  final String title;
  final String subtitle;
  final String buttonLabel;
  final VoidCallback onPressed;
  final bool destructive;

  @override
  Widget build(BuildContext context) {
    final accent = destructive
        ? IndustrialPalette.statusDanger
        : IndustrialPalette.constructionOrange;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
      decoration: IndustrialTokens.panelDecoration(
        color: IndustrialPalette.surfaceSecondary,
      ),
      child: Row(
        children: [
          Icon(icon, size: 16, color: accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: const TextStyle(
                    color: IndustrialPalette.textPrimary,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                Text(
                  subtitle,
                  style: const TextStyle(
                    color: IndustrialPalette.textSecondary,
                    fontSize: 9.5,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          OutlinedButton(
            key: buttonKey,
            onPressed: onPressed,
            style: OutlinedButton.styleFrom(
              foregroundColor: accent,
              side: BorderSide(color: accent),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(IndustrialTokens.radiusSm),
              ),
            ),
            child: Text(
              buttonLabel,
              style: const TextStyle(
                fontSize: 9.5,
                fontWeight: FontWeight.w900,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
