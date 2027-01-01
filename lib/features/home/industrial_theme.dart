import 'package:flutter/material.dart';

/// Stage 20.1 industrial visual palette: matte charcoal/graphite with restrained construction orange.
class IndustrialPalette {
  IndustrialPalette._();

  static const Color bgPrimary = Color(0xFF0B0E12);
  static const Color surfaceSecondary = Color(0xFF141A22);
  static const Color surfaceTranslucent = Color(0xCC121820);
  static const Color hairlineBorder = Color(0xFF283240);
  static const Color constructionOrange = Color(0xFFF57C00);
  static const Color constructionOrangeMuted = Color(0x33F57C00);
  static const Color textPrimary = Color(0xFFF2F5F8);
  static const Color textSecondary = Color(0xFF8C9BAE);
  static const Color statusSuccess = Color(0xFF4CAF50);
  static const Color statusDanger = Color(0xFFE53935);
}

/// Stage 20.1 industrial spacing, radii, typography, and motion tokens.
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
