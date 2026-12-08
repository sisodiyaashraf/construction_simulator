import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';
import '../../components/excavator/excavator_bucket_soil.dart';

/// Deterministic world-space deposited soil mound built from dumped bucket volume.
///
/// Uses a smooth cosine-bell profile whose cross-sectional area (`height * halfWidth`)
/// matches [volume] in world `px^2` units up to visual height/width bounds.
class SoilDeposit {
  SoilDeposit({
    required double worldX,
    required double baseGroundY,
    required double volume,
    this.category = SoilCategory.mixed,
  })  : assert(volume > 0.0),
        _worldX = worldX,
        _baseGroundY = baseGroundY,
        _volume = volume;

  static const double reposeAspectRatio = 0.55;
  static const double minHalfWidth = 14.0;
  static const double maxHalfWidth = 110.0;
  static const double maxHeight = 82.0;

  double _worldX;
  double _baseGroundY;
  double _volume;
  SoilCategory category;

  double _halfWidth = minHalfWidth;
  double _height = 2.0;
  Path? _cachedFillPath;
  Path? _cachedOutlinePath;
  Path? _cachedLowerBandPath;
  bool _geometryDirty = true;

  double get worldX => _worldX;
  double get baseGroundY => _baseGroundY;
  double get volume => _volume;

  double get halfWidth {
    _ensureGeometry();
    return _halfWidth;
  }

  double get height {
    _ensureGeometry();
    return _height;
  }

  double get minX => _worldX - halfWidth;
  double get maxX => _worldX + halfWidth;
  double get peakY => _baseGroundY - height;

  /// Evaluates deterministic pile elevation (upward offset above [baseGroundY]) at [x].
  double heightOffsetAt(double x) {
    _ensureGeometry();
    final dx = (x - _worldX).abs();
    if (dx >= _halfWidth) return 0.0;
    return _height * 0.5 * (1.0 + math.cos(math.pi * dx / _halfWidth));
  }

  /// Adds [addedVolume] at [pourX], conserving total soil volume and shifting
  /// the mound centroid proportionally.
  void mergeVolume({
    required double pourX,
    required double pourGroundY,
    required double addedVolume,
    SoilCategory? addedCategory,
  }) {
    if (!addedVolume.isFinite || addedVolume <= 0.0) return;
    final nextVolume = _volume + addedVolume;
    _worldX = (_worldX * _volume + pourX * addedVolume) / nextVolume;
    _baseGroundY = math.max(_baseGroundY, pourGroundY);
    _volume = nextVolume;
    if (addedCategory != null && addedCategory != category) {
      category = SoilCategory.mixed;
    }
    _geometryDirty = true;
  }

  void _ensureGeometry() {
    if (!_geometryDirty && _cachedFillPath != null) return;

    final rawHalfWidth = math.sqrt(_volume / reposeAspectRatio);
    _halfWidth = rawHalfWidth.clamp(minHalfWidth, maxHalfWidth);
    _height = (_volume / _halfWidth).clamp(2.0, maxHeight);

    const steps = 18;
    final fillPath = Path()..moveTo(_worldX - _halfWidth, _baseGroundY + 1.5);
    final outlinePath = Path();
    final lowerBandPath = Path()
      ..moveTo(_worldX - _halfWidth, _baseGroundY + 1.5);

    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = (_worldX - _halfWidth) + t * (_halfWidth * 2.0);
      final bell = 0.5 * (1.0 + math.cos(math.pi * (t * 2.0 - 1.0)));
      final y = _baseGroundY - _height * bell;
      final lowerY = _baseGroundY - (_height * 0.42) * bell;
      fillPath.lineTo(x, y);
      lowerBandPath.lineTo(x, lowerY);
      if (i == 0) {
        outlinePath.moveTo(x, y);
      } else {
        outlinePath.lineTo(x, y);
      }
    }

    fillPath
      ..lineTo(_worldX + _halfWidth, _baseGroundY + 1.5)
      ..close();
    lowerBandPath
      ..lineTo(_worldX + _halfWidth, _baseGroundY + 1.5)
      ..close();

    _cachedFillPath = fillPath;
    _cachedOutlinePath = outlinePath;
    _cachedLowerBandPath = lowerBandPath;
    _geometryDirty = false;
  }

  static final Paint _topsoilPaint = Paint()..color = const Color(0xFF795548);
  static final Paint _subsoilPaint = Paint()..color = const Color(0xFF5D4037);
  static final Paint _clodPaint = Paint()..color = const Color(0xFF4E342E);
  static final Paint _pebblePaint = Paint()..color = const Color(0xFF8C867E);
  static final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF263238)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  void render(Canvas canvas, {bool showDebug = false}) {
    _ensureGeometry();
    canvas.drawPath(_cachedFillPath!, _topsoilPaint);
    canvas.drawPath(_cachedLowerBandPath!, _subsoilPaint);

    // Deterministic clods & pebbles scaled safely inside pile interior
    if (_height >= 8.0) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(_worldX - _halfWidth * 0.24, _baseGroundY - _height * 0.34),
          width: math.min(8.0, _halfWidth * 0.18),
          height: math.min(4.2, _height * 0.18),
        ),
        _clodPaint,
      );
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(_worldX + _halfWidth * 0.18, _baseGroundY - _height * 0.45),
          width: math.min(6.0, _halfWidth * 0.14),
          height: math.min(3.5, _height * 0.15),
        ),
        _pebblePaint,
      );
    }

    canvas.drawPath(_cachedOutlinePath!, _outlinePaint);

    if (showDebug) {
      final tp = TextPainter(
        text: TextSpan(
          text: 'Pile ${_volume.toStringAsFixed(0)}',
          style: const TextStyle(
            color: Colors.amberAccent,
            fontSize: 9,
            fontFamily: 'monospace',
            fontWeight: FontWeight.bold,
            backgroundColor: Color(0xCC000000),
          ),
        ),
        textDirection: TextDirection.ltr,
      )..layout();
      tp.paint(canvas, Offset(_worldX - tp.width * 0.5, peakY - 14.0));
    }
  }
}

/// Bounded world-space store for persistent deposited soil piles.
///
/// Keeps deposits sorted by `worldX` for fast local spatial lookup and viewport
/// culling, merges nearby pours, and enforces [maxDeposits] without ever losing
/// deposited soil volume.
class SoilDepositStore {
  SoilDepositStore({
    this.maxDeposits = GameConstants.defaultMaxSoilDeposits,
    this.mergeDistance = GameConstants.defaultDepositMergeDistance,
  })  : assert(maxDeposits >= 2),
        assert(mergeDistance >= 0.0);

  final int maxDeposits;
  final double mergeDistance;
  final List<SoilDeposit> _deposits = <SoilDeposit>[];
  int _compactionCount = 0;
  double _cumulativeAddedVolume = 0.0;

  int get activePileCount => _deposits.length;
  int get compactionCount => _compactionCount;
  double get cumulativeAddedVolume => _cumulativeAddedVolume;

  List<SoilDeposit> get deposits => List.unmodifiable(_deposits);

  /// Exact conserved sum of all deposited soil volumes across all piles.
  double get totalDepositedVolume {
    double sum = 0.0;
    for (final p in _deposits) {
      sum += p.volume;
    }
    return sum;
  }

  /// Deposits [volume] at world coordinate ([worldX], [baseGroundY]).
  ///
  /// Merges into an existing nearby pile if within [mergeDistance] (or the
  /// existing pile's overlap core). If [maxDeposits] is reached, merges the
  /// closest adjacent pair first so memory remains bounded with zero soil loss.
  SoilDeposit? addDeposit({
    required double worldX,
    required double baseGroundY,
    required double volume,
    SoilCategory category = SoilCategory.mixed,
  }) {
    if (!worldX.isFinite || !baseGroundY.isFinite || !volume.isFinite || volume <= 0.0) {
      return null;
    }
    _cumulativeAddedVolume += volume;

    final nearestIdx = _findNearestMergeCandidate(worldX);
    if (nearestIdx != null) {
      final target = _deposits[nearestIdx];
      target.mergeVolume(
        pourX: worldX,
        pourGroundY: baseGroundY,
        addedVolume: volume,
        addedCategory: category,
      );
      _repositionSorted(nearestIdx);
      return target;
    }

    if (_deposits.length >= maxDeposits) {
      _mergeClosestAdjacentPair();
      // Re-check merge candidate after compaction in case merged pile now covers worldX
      final retryIdx = _findNearestMergeCandidate(worldX);
      if (retryIdx != null) {
        final target = _deposits[retryIdx];
        target.mergeVolume(
          pourX: worldX,
          pourGroundY: baseGroundY,
          addedVolume: volume,
          addedCategory: category,
        );
        _repositionSorted(retryIdx);
        return target;
      }
    }

    final created = SoilDeposit(
      worldX: worldX,
      baseGroundY: baseGroundY,
      volume: volume,
      category: category,
    );
    final insertAt = _lowerBound(worldX);
    _deposits.insert(insertAt, created);
    return created;
  }

  /// Returns the index of the closest pile eligible for merging with [worldX], or null.
  int? _findNearestMergeCandidate(double worldX) {
    if (_deposits.isEmpty) return null;
    final idx = _lowerBound(worldX);
    int? bestIdx;
    double bestDist = double.infinity;

    for (final candidate in [idx - 1, idx]) {
      if (candidate < 0 || candidate >= _deposits.length) continue;
      final pile = _deposits[candidate];
      final dist = (pile.worldX - worldX).abs();
      final threshold = math.max(mergeDistance, pile.halfWidth * 0.6);
      if (dist <= threshold && dist < bestDist) {
        bestDist = dist;
        bestIdx = candidate;
      }
    }
    return bestIdx;
  }

  void _mergeClosestAdjacentPair() {
    if (_deposits.length < 2) return;
    int bestLeft = 0;
    double bestGap = double.infinity;
    for (int i = 0; i < _deposits.length - 1; i++) {
      final gap = (_deposits[i + 1].worldX - _deposits[i].worldX).abs();
      if (gap < bestGap) {
        bestGap = gap;
        bestLeft = i;
      }
    }
    final right = _deposits.removeAt(bestLeft + 1);
    _deposits[bestLeft].mergeVolume(
      pourX: right.worldX,
      pourGroundY: right.baseGroundY,
      addedVolume: right.volume,
      addedCategory: right.category,
    );
    _compactionCount++;
  }

  void _repositionSorted(int index) {
    final item = _deposits[index];
    while (index > 0 && _deposits[index - 1].worldX > item.worldX) {
      _deposits[index] = _deposits[index - 1];
      index--;
    }
    while (index < _deposits.length - 1 &&
        _deposits[index + 1].worldX < item.worldX) {
      _deposits[index] = _deposits[index + 1];
      index++;
    }
    _deposits[index] = item;
  }

  int _lowerBound(double worldX) {
    int lo = 0;
    int hi = _deposits.length;
    while (lo < hi) {
      final mid = (lo + hi) >> 1;
      if (_deposits[mid].worldX < worldX) {
        lo = mid + 1;
      } else {
        hi = mid;
      }
    }
    return lo;
  }

  /// Renders only piles overlapping `[minX, maxX]` using binary search bounds.
  void renderRange(
    Canvas canvas, {
    required double minX,
    required double maxX,
    bool showDebug = false,
  }) {
    if (_deposits.isEmpty) return;
    int start = _lowerBound(minX - SoilDeposit.maxHalfWidth);
    if (start < 0) start = 0;
    for (int i = start; i < _deposits.length; i++) {
      final pile = _deposits[i];
      if (pile.minX > maxX) break;
      if (pile.maxX >= minX) {
        pile.render(canvas, showDebug: showDebug);
      }
    }
  }

  void clear() {
    _deposits.clear();
    _compactionCount = 0;
    _cumulativeAddedVolume = 0.0;
  }
}

/// World-space Flame component rendering persistent [SoilDepositStore] piles above terrain.
class SoilDepositComponent extends PositionComponent {
  SoilDepositComponent({
    required this.store,
    this.showDebug = false,
    super.priority = 3,
  }) : super(position: Vector2.zero());

  final SoilDepositStore store;
  final bool showDebug;

  double _viewMinX = -GameConstants.logicalWidth;
  double _viewMaxX = GameConstants.logicalWidth;

  void updateCameraSpan(double cameraCenterX, double viewportWidth) {
    final halfW = viewportWidth * 0.5 + 160.0;
    _viewMinX = cameraCenterX - halfW;
    _viewMaxX = cameraCenterX + halfW;
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    store.renderRange(
      canvas,
      minX: _viewMinX,
      maxX: _viewMaxX,
      showDebug: showDebug,
    );
  }
}
