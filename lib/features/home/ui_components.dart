import 'package:flutter/material.dart';

import 'app_theme.dart';

/// Animated wallet badge that smoothly counts up/down when [balance] changes.
class AnimatedWalletBadge extends StatelessWidget {
  const AnimatedWalletBadge({
    required this.balance,
    super.key,
  });

  final int balance;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
      decoration: BoxDecoration(
        color: AppUiPalette.accentYellowMuted,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppUiPalette.accentYellow, width: 1),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.monetization_on,
            color: AppUiPalette.accentYellow,
            size: 16,
          ),
          const SizedBox(width: 6),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: balance, end: balance),
            duration: reducedMotion
                ? Duration.zero
                : AppDesignTokens.walletCountDuration,
            builder: (context, animatedValue, _) {
              return Text(
                '$animatedValue COINS',
                style: const TextStyle(
                  color: AppUiPalette.accentYellow,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                  fontFamily: 'monospace',
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Tactile primary/secondary industrial action button with press-scale feedback.
class GameActionButton extends StatefulWidget {
  const GameActionButton({
    required this.title,
    required this.subtitle,
    required this.icon,
    required this.onTap,
    this.isPrimary = false,
    this.compact = false,
    super.key,
  });

  final String title;
  final String subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool isPrimary;
  final bool compact;

  @override
  State<GameActionButton> createState() => _GameActionButtonState();
}

class _GameActionButtonState extends State<GameActionButton> {
  bool _pressed = false;

  void _setPressed(bool value) {
    if (_pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final fg = widget.isPrimary
        ? AppUiPalette.textOnAccent
        : AppUiPalette.textPrimary;
    final sub = widget.isPrimary
        ? AppUiPalette.textSubOnAccent
        : AppUiPalette.textSecondary;

    return AnimatedScale(
      scale: (_pressed && !reducedMotion) ? 0.97 : 1.0,
      duration: reducedMotion ? Duration.zero : AppDesignTokens.pressDuration,
      curve: Curves.easeOutCubic,
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
          gradient: widget.isPrimary
              ? AppDesignTokens.primaryButtonGradient
              : AppDesignTokens.surfaceGradient,
          border: Border.all(
            color: widget.isPrimary
                ? AppUiPalette.accentYellow
                : AppUiPalette.borderSubtle,
            width: widget.isPrimary ? 1.4 : 1.0,
          ),
          boxShadow: AppDesignTokens.panelShadow,
        ),
        child: Material(
          color: Colors.transparent,
          borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
          child: InkWell(
            onTap: widget.onTap,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
            child: Padding(
              padding: EdgeInsets.symmetric(
                horizontal: widget.compact ? 12 : 14,
                vertical: widget.compact ? 10 : 12,
              ),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(widget.compact ? 6 : 8),
                    decoration: BoxDecoration(
                      color: widget.isPrimary
                          ? const Color(0x26000000)
                          : AppUiPalette.surfaceElevated,
                      borderRadius:
                          BorderRadius.circular(AppDesignTokens.radiusSm),
                    ),
                    child: Icon(
                      widget.icon,
                      color: widget.isPrimary
                          ? AppUiPalette.textOnAccent
                          : AppUiPalette.accentYellow,
                      size: widget.compact ? 20 : 24,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          widget.title,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: fg,
                            fontSize: widget.compact ? 13 : 14,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.6,
                          ),
                        ),
                        const SizedBox(height: 1),
                        Text(
                          widget.subtitle,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            color: sub,
                            fontSize: widget.compact ? 10.5 : 11,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    color: fg,
                    size: widget.compact ? 20 : 22,
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Reusable rounded dark-graphite container card with controlled gradient.
class GamePanelCard extends StatelessWidget {
  const GamePanelCard({
    required this.child,
    this.padding = const EdgeInsets.all(14),
    this.borderColor = AppUiPalette.borderSubtle,
    super.key,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color borderColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        gradient: AppDesignTokens.surfaceGradient,
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
        border: Border.all(color: borderColor),
        boxShadow: AppDesignTokens.panelShadow,
      ),
      child: child,
    );
  }
}

/// Consistent uppercase industrial section heading with optional trailing badge.
class GameSectionHeading extends StatelessWidget {
  const GameSectionHeading({
    required this.label,
    this.trailing,
    super.key,
  });

  final String label;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: AppUiPalette.accentYellowMuted,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppDesignTokens.sectionTitle,
            ),
          ),
        ),
        if (trailing != null) ...[
          const SizedBox(width: 8),
          trailing!,
        ],
      ],
    );
  }
}

/// Smoothly animated industrial progress indicator.
class AnimatedIndustrialProgress extends StatelessWidget {
  const AnimatedIndustrialProgress({
    required this.value,
    this.height = 6.0,
    super.key,
  });

  final double value;
  final double height;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    final clamped = value.clamp(0.0, 1.0);
    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: clamped, end: clamped),
      duration:
          reducedMotion ? Duration.zero : const Duration(milliseconds: 350),
      curve: Curves.easeOutCubic,
      builder: (context, animatedValue, _) {
        return ClipRRect(
          borderRadius: BorderRadius.circular(height / 2),
          child: LinearProgressIndicator(
            value: animatedValue,
            minHeight: height,
            backgroundColor: AppUiPalette.surfaceElevated,
            valueColor: const AlwaysStoppedAnimation<Color>(
              AppUiPalette.accentYellow,
            ),
          ),
        );
      },
    );
  }
}

/// Consistent industrial confirmation dialog helper.
Future<bool> showGameConfirmDialog({
  required BuildContext context,
  required String title,
  required String message,
  required String confirmLabel,
  Key? confirmKey,
  bool destructive = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: AppUiPalette.surfaceGraphite,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppDesignTokens.radiusMd),
        side: const BorderSide(color: AppUiPalette.borderSubtle),
      ),
      title: Text(
        title,
        style: const TextStyle(color: AppUiPalette.textPrimary),
      ),
      content: Text(
        message,
        style: const TextStyle(color: AppUiPalette.textSecondary, fontSize: 13),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text('CANCEL'),
        ),
        FilledButton(
          key: confirmKey,
          style: FilledButton.styleFrom(
            backgroundColor: destructive
                ? AppUiPalette.statusDanger
                : AppUiPalette.accentYellow,
            foregroundColor: destructive
                ? AppUiPalette.textPrimary
                : AppUiPalette.textOnAccent,
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result == true;
}

/// Smooth fade + subtle horizontal slide transition for [AppShell].
Widget buildGameScreenTransition(Widget child, Animation<double> animation) {
  final curved = CurvedAnimation(
    parent: animation,
    curve: Curves.easeOutCubic,
    reverseCurve: Curves.easeInCubic,
  );
  return FadeTransition(
    opacity: curved,
    child: SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0.02, 0.0),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    ),
  );
}
