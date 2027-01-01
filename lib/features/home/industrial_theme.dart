import 'package:flutter/material.dart';

/// Stage 20.1–20.3 industrial visual palette: matte charcoal/graphite with restrained construction orange.
class IndustrialPalette {
  IndustrialPalette._();

  static const Color bgPrimary = Color(0xFF0B0E12);
  static const Color surfaceSecondary = Color(0xFF141A22);
  static const Color surfaceGunmetal = Color(0xFF1A222C);
  static const Color surfaceTranslucent = Color(0xCC121820);
  static const Color hairlineBorder = Color(0xFF283240);
  static const Color steelHighlight = Color(0xFF3A4758);
  static const Color constructionOrange = Color(0xFFF57C00);
  static const Color constructionOrangeMuted = Color(0x33F57C00);
  static const Color textPrimary = Color(0xFFF2F5F8);
  static const Color textSecondary = Color(0xFF8C9BAE);
  static const Color statusSuccess = Color(0xFF4CAF50);
  static const Color statusDanger = Color(0xFFE53935);
}

/// Stage 20.1–20.3 industrial spacing, radii, typography, and motion tokens.
class IndustrialTokens {
  IndustrialTokens._();

  static const double radiusSm = 4.0;
  static const double radiusMd = 6.0;

  static const double spaceXs = 4.0;
  static const double spaceSm = 8.0;
  static const double spaceMd = 12.0;

  static const Duration fastTransition = Duration(milliseconds: 140);

  static BoxDecoration panelDecoration({
    Color color = IndustrialPalette.surfaceTranslucent,
    Color borderColor = IndustrialPalette.hairlineBorder,
    double radius = radiusSm,
    double borderWidth = 1.0,
  }) {
    return BoxDecoration(
      color: color,
      borderRadius: BorderRadius.circular(radius),
      border: Border.all(color: borderColor, width: borderWidth),
    );
  }

  static const TextStyle telemetryLabel = TextStyle(
    color: IndustrialPalette.textSecondary,
    fontSize: 9.0,
    fontWeight: FontWeight.w600,
    fontFamily: 'monospace',
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );

  static const TextStyle telemetryValue = TextStyle(
    color: IndustrialPalette.textPrimary,
    fontSize: 9.5,
    fontWeight: FontWeight.w800,
    fontFamily: 'monospace',
    fontFeatures: <FontFeature>[FontFeature.tabularFigures()],
  );
}

/// Slim industrial top bar with hairline bottom divider and optional wallet/trailing slot.
class IndustrialHeaderBar extends StatelessWidget {
  const IndustrialHeaderBar({
    required this.title,
    this.subtitle,
    this.onBack,
    this.walletBalance,
    this.trailing,
    super.key,
  });

  final String title;
  final String? subtitle;
  final VoidCallback? onBack;
  final int? walletBalance;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
      decoration: const BoxDecoration(
        color: IndustrialPalette.surfaceSecondary,
        border: Border(
          bottom: BorderSide(color: IndustrialPalette.hairlineBorder),
        ),
      ),
      child: Row(
        children: [
          if (onBack != null) ...[
            InkWell(
              key: const ValueKey('screen_btn_back'),
              onTap: onBack,
              borderRadius: BorderRadius.circular(IndustrialTokens.radiusSm),
              child: Container(
                padding: const EdgeInsets.all(6),
                decoration: IndustrialTokens.panelDecoration(
                  color: IndustrialPalette.bgPrimary,
                ),
                child: const Icon(
                  Icons.arrow_back,
                  color: IndustrialPalette.textPrimary,
                  size: 16,
                ),
              ),
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: IndustrialPalette.textPrimary,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w900,
                    letterSpacing: 1.2,
                  ),
                ),
                if (subtitle != null)
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: IndustrialTokens.telemetryLabel.copyWith(
                      fontSize: 9.0,
                    ),
                  ),
              ],
            ),
          ),
          if (walletBalance != null) ...[
            const SizedBox(width: 8),
            IndustrialWalletBadge(balance: walletBalance!),
          ],
          if (trailing != null) ...[
            const SizedBox(width: 8),
            trailing!,
          ],
        ],
      ),
    );
  }
}

/// Compact tabular wallet readout with finite count-up transition.
class IndustrialWalletBadge extends StatelessWidget {
  const IndustrialWalletBadge({required this.balance, super.key});

  final int balance;

  @override
  Widget build(BuildContext context) {
    final reducedMotion = MediaQuery.maybeDisableAnimationsOf(context) ?? false;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: IndustrialTokens.panelDecoration(
        color: IndustrialPalette.constructionOrangeMuted,
        borderColor: IndustrialPalette.constructionOrange,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(
            Icons.monetization_on_outlined,
            color: IndustrialPalette.constructionOrange,
            size: 13,
          ),
          const SizedBox(width: 5),
          TweenAnimationBuilder<int>(
            tween: IntTween(begin: balance, end: balance),
            duration: reducedMotion
                ? Duration.zero
                : const Duration(milliseconds: 350),
            builder: (context, val, _) {
              return Text(
                '$val COINS',
                style: IndustrialTokens.telemetryValue.copyWith(
                  color: IndustrialPalette.constructionOrange,
                  fontSize: 10.5,
                ),
              );
            },
          ),
        ],
      ),
    );
  }
}

/// Compact industrial key-value telemetry chip.
class IndustrialTelemetryChip extends StatelessWidget {
  const IndustrialTelemetryChip({
    required this.label,
    required this.value,
    this.accent = IndustrialPalette.textPrimary,
    super.key,
  });

  final String label;
  final String value;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: IndustrialTokens.panelDecoration(
        color: IndustrialPalette.bgPrimary,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text('$label ', style: IndustrialTokens.telemetryLabel),
          Text(
            value,
            style: IndustrialTokens.telemetryValue.copyWith(color: accent),
          ),
        ],
      ),
    );
  }
}

/// Compact uppercase industrial section header with hairline rule.
class IndustrialSectionLabel extends StatelessWidget {
  const IndustrialSectionLabel({required this.title, super.key});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Row(
        children: [
          Container(
            width: 3,
            height: 11,
            color: IndustrialPalette.constructionOrange,
          ),
          const SizedBox(width: 6),
          Flexible(
            child: Text(
              title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(
                color: IndustrialPalette.textSecondary,
                fontSize: 10,
                fontWeight: FontWeight.w800,
                letterSpacing: 1.1,
                fontFamily: 'monospace',
              ),
            ),
          ),
          const SizedBox(width: 8),
          const Expanded(
            child: Divider(
              height: 1,
              thickness: 1,
              color: IndustrialPalette.hairlineBorder,
            ),
          ),
        ],
      ),
    );
  }
}

/// Recessed mechanical-looking industrial action button.
class IndustrialActionButton extends StatelessWidget {
  const IndustrialActionButton({
    required this.label,
    required this.icon,
    required this.onTap,
    this.subtitle,
    this.primary = false,
    super.key,
  });

  final String label;
  final String? subtitle;
  final IconData icon;
  final VoidCallback onTap;
  final bool primary;

  @override
  Widget build(BuildContext context) {
    final bg = primary
        ? IndustrialPalette.constructionOrange
        : IndustrialPalette.surfaceSecondary;
    final fg = primary ? Colors.black : IndustrialPalette.textPrimary;
    final sub = primary ? Colors.black87 : IndustrialPalette.textSecondary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(IndustrialTokens.radiusSm),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
          decoration: IndustrialTokens.panelDecoration(
            color: bg,
            borderColor: primary
                ? IndustrialPalette.constructionOrange
                : IndustrialPalette.hairlineBorder,
          ),
          child: Row(
            children: [
              Icon(
                icon,
                size: 17,
                color: primary ? Colors.black : IndustrialPalette.constructionOrange,
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      label,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        color: fg,
                        fontSize: 11.5,
                        fontWeight: FontWeight.w900,
                        letterSpacing: 0.6,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: sub,
                          fontSize: 9.0,
                          fontFamily: 'monospace',
                        ),
                      ),
                  ],
                ),
              ),
              Icon(Icons.chevron_right, size: 16, color: sub),
            ],
          ),
        ),
      ),
    );
  }
}

/// Industrial confirmation dialog matching matte gunmetal & construction-orange aesthetic.
Future<bool> showIndustrialConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  required String confirmLabel,
  Key? confirmKey,
  bool destructive = false,
}) async {
  final accent = destructive
      ? IndustrialPalette.statusDanger
      : IndustrialPalette.constructionOrange;
  final confirmed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: IndustrialPalette.surfaceSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(IndustrialTokens.radiusMd),
        side: BorderSide(color: accent, width: 1.2),
      ),
      title: Text(
        title,
        style: TextStyle(
          color: accent,
          fontSize: 13.5,
          fontWeight: FontWeight.w900,
          letterSpacing: 0.8,
        ),
      ),
      content: Text(
        message,
        style: const TextStyle(
          color: IndustrialPalette.textSecondary,
          fontSize: 12,
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(ctx).pop(false),
          child: const Text(
            'CANCEL',
            style: TextStyle(
              color: IndustrialPalette.textSecondary,
              fontWeight: FontWeight.w700,
            ),
          ),
        ),
        FilledButton(
          key: confirmKey,
          onPressed: () => Navigator.of(ctx).pop(true),
          style: FilledButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: destructive ? Colors.white : Colors.black,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(IndustrialTokens.radiusSm),
            ),
          ),
          child: Text(
            confirmLabel,
            style: const TextStyle(fontWeight: FontWeight.w900),
          ),
        ),
      ],
    ),
  );
  return confirmed ?? false;
}
