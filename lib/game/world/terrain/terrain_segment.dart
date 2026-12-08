import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Deterministic surface detail element (pebble, soil clod, grass tuft) inside a segment.
class TerrainVisualDetail {
  const TerrainVisualDetail({
    required this.worldX,
    required this.worldY,
    required this.radiusX,
    required this.radiusY,
    required this.color,
    required this.kind,
  });

  final double worldX;
  final double worldY;
  final double radiusX;
  final double radiusY;
  final Color color;
  final int kind; // 0 = pebble, 1 = soil patch, 2 = grass tuft
}

/// One horizontal chunk of continuous deformable side-view construction terrain.
///
/// Adjacent segments share identical boundary heights (`surfaceHeights.last == next.surfaceHeights.first`)
/// and cache a recorded [ui.Picture] invalidated selectively when samples change.
class TerrainSegment {
  TerrainSegment({
    required this.index,
    required this.startX,
    required this.endX,
    required this.baseGroundY,
    required this.soilDepth,
    required this.surfaceHeights,
    required this.topsoilStrataHeights,
    required this.subsoilStrataHeights,
    required this.details,
  }) : width = endX - startX;

  final int index;
  final double startX;
  final double endX;
  final double width;
  final double baseGroundY;
  final double soilDepth;

  /// Active world Y coordinates evenly spaced from [startX] to [endX].
  final List<double> surfaceHeights;
  final List<double> topsoilStrataHeights;
  final List<double> subsoilStrataHeights;
  final List<TerrainVisualDetail> details;

  ui.Picture? _cachedPicture;
  int _pictureBuildCount = 0;
  bool _disposed = false;

  bool get hasCachedPicture => _cachedPicture != null;
  int get pictureBuildCount => _pictureBuildCount;
  double get startHeight => surfaceHeights.first;
  double get endHeight => surfaceHeights.last;

  /// Linearly interpolates the surface Y coordinate at [worldX] within this segment.
  double sampleHeightAt(double worldX) {
    if (surfaceHeights.isEmpty) return baseGroundY;
    if (surfaceHeights.length == 1 || width <= 0) return surfaceHeights.first;
    final t = ((worldX - startX) / width).clamp(0.0, 1.0);
    final scaled = t * (surfaceHeights.length - 1);
    final idx0 = scaled.floor().clamp(0, surfaceHeights.length - 2);
    final frac = scaled - idx0;
    return surfaceHeights[idx0] +
        (surfaceHeights[idx0 + 1] - surfaceHeights[idx0]) * frac;
  }

  /// Updates a single local sample vertex height and invalidates the cached [ui.Picture].
  void setLocalHeight(int localIdx, double newWorldY) {
    if (localIdx < 0 || localIdx >= surfaceHeights.length) return;
    if ((surfaceHeights[localIdx] - newWorldY).abs() < 1e-4) return;
    surfaceHeights[localIdx] = newWorldY;
    invalidateGeometryCache();
  }

  /// Disposes only this segment's cached [ui.Picture] so the next render rebuilds it.
  void invalidateGeometryCache() {
    _cachedPicture?.dispose();
    _cachedPicture = null;
  }

  /// Renders the cached static terrain geometry, recording on first paint or after invalidation.
  void render(
    Canvas canvas, {
    bool showDebugBounds = false,
    bool showModifiedSamples = false,
  }) {
    if (_disposed) return;

    if (_cachedPicture == null) {
      _cachedPicture = _recordPicture();
      _pictureBuildCount++;
    }
    canvas.drawPicture(_cachedPicture!);

    if (showModifiedSamples) {
      _renderModifiedSampleMarkers(canvas);
    }
    if (showDebugBounds) {
      _renderDebugOverlay(canvas);
    }
  }

  ui.Picture _recordPicture() {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    final bottomY = baseGroundY + soilDepth;
    final count = surfaceHeights.length;
    final step = count > 1 ? width / (count - 1) : width;

    // Build exact top soil contour clip so excavated trenches cut cleanly through
    // every layer (grass, lane, topsoil, subsoil, gravel, and stones) with zero floating bits.
    final soilClip = Path()..moveTo(startX, surfaceHeights.first);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      soilClip.lineTo(x, surfaceHeights[i]);
    }
    soilClip
      ..lineTo(endX + 0.5, bottomY)
      ..lineTo(startX, bottomY)
      ..close();

    c.save();
    c.clipPath(soilClip);

    // 1. Deep bedrock / gravel layer (bottom)
    c.drawRect(
      Rect.fromLTRB(startX, baseGroundY + 95, endX + 0.5, bottomY),
      Paint()..color = const Color(0xFF3E2B22),
    );

    // 2. Subsoil middle band bounded continuously by strata curves
    final midLoamPath = Path()..moveTo(startX, topsoilStrataHeights.first);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      midLoamPath.lineTo(x, topsoilStrataHeights[i]);
    }
    for (int i = count - 1; i >= 0; i--) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      midLoamPath.lineTo(x, subsoilStrataHeights[i]);
    }
    midLoamPath.close();
    c.drawPath(midLoamPath, Paint()..color = const Color(0xFF5D4037));

    // 3. Upper compacted soil bounded continuously at top by active surfaceHeights
    final upperSoilPath = Path()..moveTo(startX, surfaceHeights.first);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      upperSoilPath.lineTo(x, surfaceHeights[i]);
    }
    for (int i = count - 1; i >= 0; i--) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      upperSoilPath.lineTo(x, topsoilStrataHeights[i]);
    }
    upperSoilPath.close();
    c.drawPath(upperSoilPath, Paint()..color = const Color(0xFF795548));

    // Undisturbed surface grass shoulder & roadbed lane (clipped away naturally inside excavated trenches!)
    c.drawRect(
      Rect.fromLTRB(startX, baseGroundY, endX + 0.5, baseGroundY + 14.0),
      Paint()..color = const Color(0xFF689F38),
    );
    c.drawRect(
      Rect.fromLTRB(startX, baseGroundY + 2.0, endX + 0.5, baseGroundY + 9.0),
      Paint()..color = const Color(0xFFB39B73),
    );

    // Subtle shaded trench rim along excavated edges
    final trenchRimPath = Path()..moveTo(startX, surfaceHeights.first);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      trenchRimPath.lineTo(x, surfaceHeights[i]);
    }
    for (int i = count - 1; i >= 0; i--) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      final dugRimY = (surfaceHeights[i] > baseGroundY + 1.5)
          ? surfaceHeights[i] + 6.0
          : surfaceHeights[i];
      trenchRimPath.lineTo(x, dugRimY);
    }
    trenchRimPath.close();
    c.drawPath(trenchRimPath, Paint()..color = const Color(0xFF4E342E));

    // Strata separator lines
    final strataStroke = Paint()
      ..color = const Color(0xFF2B1D16).withAlpha(110)
      ..strokeWidth = 2.0
      ..style = PaintingStyle.stroke;

    final topsoilStrokePath = Path()..moveTo(startX, topsoilStrataHeights.first);
    final subsoilStrokePath = Path()..moveTo(startX, subsoilStrataHeights.first);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      topsoilStrokePath.lineTo(x, topsoilStrataHeights[i]);
      subsoilStrokePath.lineTo(x, subsoilStrataHeights[i]);
    }
    c.drawPath(topsoilStrokePath, strataStroke);
    c.drawPath(subsoilStrokePath, strataStroke);

    // Embedded rocks/clods strictly below active surface
    for (final d in details) {
      if (d.kind == 2) continue;
      final surfaceYHere = sampleHeightAt(d.worldX);
      if (d.worldY - d.radiusY < surfaceYHere + 2.0) continue;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(d.worldX, d.worldY),
          width: d.radiusX * 2,
          height: d.radiusY * 2,
        ),
        Paint()..color = d.color,
      );
    }

    c.restore();

    // Grass tufts rendered strictly along untouched ground grade
    for (final d in details) {
      if (d.kind != 2) continue;
      final surfaceYHere = sampleHeightAt(d.worldX);
      if ((surfaceYHere - baseGroundY).abs() > 1.5) continue;
      final path = Path()
        ..moveTo(d.worldX - d.radiusX, baseGroundY + 1.0)
        ..lineTo(d.worldX, baseGroundY - d.radiusY)
        ..lineTo(d.worldX + d.radiusX, baseGroundY + 1.0)
        ..close();
      c.drawPath(path, Paint()..color = d.color);
    }

    // Crisp cartoon-style dark ground outline following active surface continuously
    final surfaceLinePath = Path()..moveTo(startX, surfaceHeights.first);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      surfaceLinePath.lineTo(x, surfaceHeights[i]);
    }
    c.drawPath(
      surfaceLinePath,
      Paint()
        ..color = const Color(0xFF263238)
        ..strokeWidth = 2.4
        ..style = PaintingStyle.stroke,
    );

    return recorder.endRecording();
  }

  void _renderModifiedSampleMarkers(Canvas canvas) {
    final count = surfaceHeights.length;
    final step = count > 1 ? width / (count - 1) : width;
    final dotPaint = Paint()..color = Colors.deepOrangeAccent;
    for (int i = 0; i < count; i++) {
      if (surfaceHeights[i] > baseGroundY + 0.25) {
        final x = i == count - 1 ? endX : startX + i * step;
        canvas.drawCircle(Offset(x, surfaceHeights[i]), 3.0, dotPaint);
      }
    }
  }

  void _renderDebugOverlay(Canvas canvas) {
    final borderPaint = Paint()
      ..color = Colors.amberAccent.withAlpha(200)
      ..strokeWidth = 1.8
      ..style = PaintingStyle.stroke;

    canvas.drawLine(
      Offset(startX, baseGroundY - 24),
      Offset(startX, baseGroundY + soilDepth),
      borderPaint,
    );

    final tp = TextPainter(
      text: TextSpan(
        text: 'Seg #$index [${startX.toStringAsFixed(0)}..${endX.toStringAsFixed(0)}] '
            'Y:${startHeight.toStringAsFixed(1)} Builds:$_pictureBuildCount',
        style: const TextStyle(
          color: Colors.amberAccent,
          fontSize: 10,
          fontFamily: 'monospace',
          fontWeight: FontWeight.bold,
          backgroundColor: Color(0xCC000000),
        ),
      ),
      textDirection: TextDirection.ltr,
    )..layout();
    tp.paint(canvas, Offset(startX + 8, baseGroundY + 18));
  }

  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _cachedPicture?.dispose();
    _cachedPicture = null;
  }
}
