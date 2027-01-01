import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import '../../environment/terrain_surface_profile.dart';

typedef TerrainTextureResolver = ui.Image? Function(TerrainSurfaceProfile profile);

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
  final int
  kind; // 0 = pebble, 1 = soil patch, 2 = grass tuft, 3 = surface gravel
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
    this.surfaceProfile = TerrainSurfaceProfile.foundation,
    this.surfaceProfileProvider,
    this.terrainTextureResolver,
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

  /// Visual-only terrain skin (Stage 16.0). Heights/deformation are unaffected.
  final TerrainSurfaceProfile surfaceProfile;
  final TerrainSurfaceProfile Function()? surfaceProfileProvider;
  final TerrainTextureResolver? terrainTextureResolver;

  TerrainSurfaceProfile get effectiveSurfaceProfile =>
      surfaceProfileProvider?.call() ?? surfaceProfile;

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

  Path _buildTopContourPath(double step, int count) {
    final path = Path()..moveTo(startX, surfaceHeights.first);
    if (count <= 2) {
      for (int i = 1; i < count; i++) {
        final x = i == count - 1 ? endX + 0.5 : startX + i * step;
        path.lineTo(x, surfaceHeights[i]);
      }
      return path;
    }
    for (int i = 1; i < count - 1; i++) {
      final xi = startX + i * step;
      final yi = surfaceHeights[i];
      final xNext = (i + 1 == count - 1) ? endX + 0.5 : startX + (i + 1) * step;
      final yNext = surfaceHeights[i + 1];
      path.quadraticBezierTo(xi, yi, (xi + xNext) * 0.5, (yi + yNext) * 0.5);
    }
    path.lineTo(endX + 0.5, surfaceHeights.last);
    return path;
  }

  static final Paint _trenchRimPaint = Paint()..color = const Color(0xFF422C24);
  static final Paint _surfaceBandPaint = Paint();
  static final Paint _topsoilPaint = Paint();
  static final Paint _subsoilPaint = Paint();
  static final Paint _bedrockPaintDyn = Paint();
  static final Paint _grassVergePaint = Paint()
    ..color = const Color(0xFF689F38);
  static final Paint _roadbedPaint = Paint()..color = const Color(0xFFB39B73);
  static final Paint _asphaltDashPaint = Paint()
    ..color = const Color(0xFFFFD54F);
  static final Paint _deepAggregateBandPaint = Paint()
    ..color = const Color(0xFF33221B);
  static final Paint _siltyClayTransitionPaint = Paint()
    ..color = const Color(0xFF4D352C);
  static final Paint _strataStrokePaint = Paint()
    ..color = const Color(0xFF2B1D16).withAlpha(115)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;
  static final Paint _surfaceOutlinePaint = Paint()
    ..color = const Color(0xFF263238)
    ..strokeWidth = 2.4
    ..style = PaintingStyle.stroke;

  ui.Picture _recordPicture() {
    final recorder = ui.PictureRecorder();
    final c = Canvas(recorder);
    final bottomY = baseGroundY + soilDepth;
    final count = surfaceHeights.length;
    final step = count > 1 ? width / (count - 1) : width;

    // Build smoothly curved top soil contour clip so excavated trenches cut cleanly
    // through every layer without jagged V-notches or floating bits.
    final soilClip = _buildTopContourPath(step, count)
      ..lineTo(endX + 0.5, bottomY)
      ..lineTo(startX, bottomY)
      ..close();

    final profile = effectiveSurfaceProfile;

    c.save();
    c.clipPath(soilClip);

    final texImg = terrainTextureResolver?.call(profile);
    if (texImg != null && texImg.height > 0 && texImg.width > 0) {
      // Aspect-preserved seamless horizontal tile shader anchored in world space
      // so adjacent segments join cleanly with zero seams or horizontal stretch.
      final scale = soilDepth / texImg.height.toDouble();
      final matrix = Float64List.fromList(<double>[
        scale, 0.0, 0.0, 0.0,
        0.0, scale, 0.0, 0.0,
        0.0, 0.0, 1.0, 0.0,
        0.0, baseGroundY, 0.0, 1.0,
      ]);
      final texPaint = Paint()
        ..filterQuality = FilterQuality.medium
        ..shader = ui.ImageShader(
          texImg,
          TileMode.repeated,
          TileMode.clamp,
          matrix,
        );
      c.drawRect(
        Rect.fromLTRB(startX, baseGroundY - 48.0, endX + 0.5, bottomY),
        texPaint,
      );
      // Add subtle dug-trench bevel rim so excavated walls remain crisp.
      final trenchRimPath = Path()..moveTo(startX, surfaceHeights.first);
      for (int i = 1; i < count; i++) {
        final x = i == count - 1 ? endX + 0.5 : startX + i * step;
        trenchRimPath.lineTo(x, surfaceHeights[i]);
      }
      for (int i = count - 1; i >= 0; i--) {
        final x = i == count - 1 ? endX + 0.5 : startX + i * step;
        final depthHere = surfaceHeights[i] - baseGroundY;
        final rimThickness = depthHere > 1.5
            ? (4.5 + (depthHere * 0.06).clamp(0.0, 5.5))
            : 0.0;
        trenchRimPath.lineTo(x, surfaceHeights[i] + rimThickness);
      }
      trenchRimPath.close();
      c.drawPath(trenchRimPath, _trenchRimPaint);

      c.restore();

      final surfaceLinePath = _buildTopContourPath(step, count);
      c.drawPath(surfaceLinePath, _surfaceOutlinePaint);
      return recorder.endRecording();
    }

    // Profile-driven strata colours (visual skin only; geometry unchanged).
    if (_activeProfileId != profile.id) {
      _activeProfileId = profile.id;
      _topsoilPaint.color = profile.topsoilColor;
      _subsoilPaint.color = profile.subsoilColor;
      _bedrockPaintDyn.color = profile.bedrockColor;
      _surfaceBandPaint.color = profile.surfaceBandColor;
    }

    // 1. Deep bedrock & lower gravelly aggregate stratum
    c.drawRect(
      Rect.fromLTRB(startX, baseGroundY + 95, endX + 0.5, bottomY),
      _bedrockPaintDyn,
    );
    c.drawRect(
      Rect.fromLTRB(startX, baseGroundY + 190, endX + 0.5, bottomY),
      _deepAggregateBandPaint,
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
    c.drawPath(midLoamPath, _subsoilPaint);

    // Subtle deeper clay shelf transition near bottom of mid-loam band
    final clayBandPath = Path()
      ..moveTo(startX, subsoilStrataHeights.first - 14.0);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      clayBandPath.lineTo(x, subsoilStrataHeights[i] - 14.0);
    }
    for (int i = count - 1; i >= 0; i--) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      clayBandPath.lineTo(x, subsoilStrataHeights[i]);
    }
    clayBandPath.close();
    c.drawPath(clayBandPath, _siltyClayTransitionPaint);

    // 3. Upper compacted topsoil bounded continuously at top by active surfaceHeights
    final upperSoilPath = _buildTopContourPath(step, count);
    for (int i = count - 1; i >= 0; i--) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      upperSoilPath.lineTo(x, topsoilStrataHeights[i]);
    }
    upperSoilPath.close();
    c.drawPath(upperSoilPath, _topsoilPaint);

    // Undisturbed surface band (clipped away naturally inside excavated trenches!).
    // Asphalt for roadside, gravel-mix for clearance, bare soil + grass for foundation.
    final bandH = profile.surfaceBandHeight;
    if (profile.showGrassVerge) {
      c.drawRect(
        Rect.fromLTRB(
          startX,
          baseGroundY,
          endX + 0.5,
          baseGroundY + bandH + 5.0,
        ),
        _grassVergePaint,
      );
    }
    c.drawRect(
      Rect.fromLTRB(startX, baseGroundY, endX + 0.5, baseGroundY + bandH),
      _surfaceBandPaint,
    );
    if (profile.surfaceBandStyle == TerrainSurfaceBandStyle.asphalt) {
      // Painted centre dashes every 90px, clipped by the soil contour so
      // they vanish inside the trench.
      for (double dx = startX; dx < endX; dx += 90.0) {
        c.drawRect(
          Rect.fromLTWH(dx, baseGroundY + 5.0, 34.0, 3.0),
          _asphaltDashPaint,
        );
      }
      c.drawRect(
        Rect.fromLTRB(
          startX,
          baseGroundY + bandH - 2.0,
          endX + 0.5,
          baseGroundY + bandH,
        ),
        _roadbedPaint,
      );
    } else if (profile.surfaceBandStyle ==
        TerrainSurfaceBandStyle.gravelMixed) {
      c.drawRect(
        Rect.fromLTRB(
          startX,
          baseGroundY + bandH - 3.0,
          endX + 0.5,
          baseGroundY + bandH,
        ),
        _trenchRimPaint,
      );
    }

    // Subtle shaded trench rim along excavated edges & cut-bank bevel
    final trenchRimPath = Path()..moveTo(startX, surfaceHeights.first);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      trenchRimPath.lineTo(x, surfaceHeights[i]);
    }
    for (int i = count - 1; i >= 0; i--) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      final depthHere = surfaceHeights[i] - baseGroundY;
      final rimThickness = depthHere > 1.5
          ? (4.5 + (depthHere * 0.06).clamp(0.0, 5.5))
          : 0.0;
      trenchRimPath.lineTo(x, surfaceHeights[i] + rimThickness);
    }
    trenchRimPath.close();
    c.drawPath(trenchRimPath, _trenchRimPaint);

    // Strata separator lines
    final topsoilStrokePath = Path()
      ..moveTo(startX, topsoilStrataHeights.first);
    final subsoilStrokePath = Path()
      ..moveTo(startX, subsoilStrataHeights.first);
    for (int i = 1; i < count; i++) {
      final x = i == count - 1 ? endX + 0.5 : startX + i * step;
      topsoilStrokePath.lineTo(x, topsoilStrataHeights[i]);
      subsoilStrokePath.lineTo(x, subsoilStrataHeights[i]);
    }
    c.drawPath(topsoilStrokePath, _strataStrokePaint);
    c.drawPath(subsoilStrokePath, _strataStrokePaint);

    // Embedded rocks/clods/roadbed gravel strictly respecting active excavated surface
    final detailPaint = Paint();
    for (final d in details) {
      if (d.kind == 2) continue;
      final surfaceYHere = sampleHeightAt(d.worldX);
      if (d.kind == 3) {
        if ((surfaceYHere - baseGroundY).abs() > 1.5) continue;
      } else if (d.worldY - d.radiusY < surfaceYHere + 2.0) {
        continue;
      }
      detailPaint.color = d.color;
      c.drawOval(
        Rect.fromCenter(
          center: Offset(d.worldX, d.worldY),
          width: d.radiusX * 2,
          height: d.radiusY * 2,
        ),
        detailPaint,
      );
    }

    c.restore();

    // Grass tufts rendered strictly along untouched ground grade (foundation only).
    if (profile.showGrassTufts) {
      for (final d in details) {
        if (d.kind != 2) continue;
        final surfaceYHere = sampleHeightAt(d.worldX);
        if ((surfaceYHere - baseGroundY).abs() > 1.5) continue;
        detailPaint.color = d.color;
        final path = Path()
          ..moveTo(d.worldX - d.radiusX, baseGroundY + 1.0)
          ..lineTo(d.worldX, baseGroundY - d.radiusY)
          ..lineTo(d.worldX + d.radiusX, baseGroundY + 1.0)
          ..close();
        c.drawPath(path, detailPaint);
      }
    }

    // Crisp cartoon-style dark ground outline following active surface continuously
    final surfaceLinePath = _buildTopContourPath(step, count);
    c.drawPath(surfaceLinePath, _surfaceOutlinePaint);

    return recorder.endRecording();
  }

  static String _activeProfileId = '';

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
        text:
            'Seg #$index [${startX.toStringAsFixed(0)}..${endX.toStringAsFixed(0)}] '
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
