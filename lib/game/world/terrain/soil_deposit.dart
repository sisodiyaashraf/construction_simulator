import 'dart:math' as math;
import 'package:flame/components.dart';
import 'package:flutter/material.dart';
import '../../../core/constants/game_constants.dart';
import '../../components/excavator/excavator_bucket_soil.dart';
import 'soil_state_archive.dart';

class _PileSpeck {
  const _PileSpeck({
    required this.x,
    required this.y,
    required this.rx,
    required this.ry,
    required this.isPebble,
  });

  final double x;
  final double y;
  final double rx;
  final double ry;
  final bool isPebble;
}

/// Deterministic world-space deposited soil mound built from dumped bucket volume.
///
/// Uses a smooth cosine-bell profile whose cross-sectional area (`height * halfWidth`)
/// matches [volume] in world `px^2` units up to visual height/width bounds.
class SoilDeposit {
  SoilDeposit({
    String? id,
    required double worldX,
    required double baseGroundY,
    this.groundRelativeOffset = 0.0,
    required double volume,
    this.category = SoilCategory.mixed,
    int? visualSeed,
  })  : assert(volume > 0.0),
        id = id ?? 'dep_${worldX.round()}',
        _worldX = worldX,
        _baseGroundY = baseGroundY,
        _volume = volume,
        visualSeed =
            visualSeed ?? ((worldX.round() * 31337) & 0x7fffffff);

  static const double reposeAspectRatio = 0.55;
  static const double minHalfWidth = 14.0;
  static const double maxHalfWidth = 110.0;
  static const double maxHeight = 82.0;

  final String id;
  final int visualSeed;
  double _worldX;
  double _baseGroundY;
  double groundRelativeOffset;
  double _volume;
  SoilCategory category;

  double _halfWidth = minHalfWidth;
  double _height = 2.0;
  Path? _cachedFillPath;
  Path? _cachedOutlinePath;
  Path? _cachedLowerBandPath;
  Path? _cachedCoreShadowPath;
  final List<_PileSpeck> _cachedSpecks = <_PileSpeck>[];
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

    final seedBase = visualSeed ^ (category.index * 7919);
    final phase = (seedBase % 360) * math.pi / 180.0;

    const steps = 20;
    final fillPath = Path()..moveTo(_worldX - _halfWidth, _baseGroundY + 1.5);
    final outlinePath = Path();
    final lowerBandPath = Path()
      ..moveTo(_worldX - _halfWidth, _baseGroundY + 1.5);
    final coreShadowPath = Path()
      ..moveTo(_worldX - _halfWidth * 0.72, _baseGroundY + 1.5);

    for (int i = 0; i <= steps; i++) {
      final t = i / steps;
      final x = (_worldX - _halfWidth) + t * (_halfWidth * 2.0);
      final bell = 0.5 * (1.0 + math.cos(math.pi * (t * 2.0 - 1.0)));
      // Subtle organic repose shoulder variation tapering cleanly to 0 at edges
      final ripple = 1.0 + 0.055 * math.sin(t * math.pi * 3.0 + phase) * bell;
      final y = _baseGroundY - (_height * bell * ripple);
      final lowerY = _baseGroundY - (_height * 0.46) * bell;
      fillPath.lineTo(x, y);
      lowerBandPath.lineTo(x, lowerY);
      if (i == 0) {
        outlinePath.moveTo(x, y);
      } else {
        outlinePath.lineTo(x, y);
      }
    }

    for (int i = 0; i <= 12; i++) {
      final t = i / 12.0;
      final x = (_worldX - _halfWidth * 0.72) + t * (_halfWidth * 1.44);
      final bell = 0.5 * (1.0 + math.cos(math.pi * (t * 2.0 - 1.0)));
      coreShadowPath.lineTo(x, _baseGroundY - (_height * 0.22) * bell);
    }

    fillPath
      ..lineTo(_worldX + _halfWidth, _baseGroundY + 1.5)
      ..close();
    lowerBandPath
      ..lineTo(_worldX + _halfWidth, _baseGroundY + 1.5)
      ..close();
    coreShadowPath
      ..lineTo(_worldX + _halfWidth * 0.72, _baseGroundY + 1.5)
      ..close();

    _cachedFillPath = fillPath;
    _cachedOutlinePath = outlinePath;
    _cachedLowerBandPath = lowerBandPath;
    _cachedCoreShadowPath = coreShadowPath;

    _cachedSpecks.clear();
    if (_height >= 6.0) {
      final rng = math.Random(seedBase & 0x7fffffff);
      for (int i = 0; i < 6; i++) {
        final normX = (rng.nextDouble() - 0.5) * 1.15;
        final x = _worldX + normX * _halfWidth;
        final env = 0.5 * (1.0 + math.cos(math.pi * normX.clamp(-0.9, 0.9)));
        final maxRise = _height * env * 0.76;
        if (maxRise < 3.0) continue;
        final y = _baseGroundY - (2.0 + rng.nextDouble() * (maxRise - 2.0));
        _cachedSpecks.add(
          _PileSpeck(
            x: x,
            y: y,
            rx: math.min(5.5, _halfWidth * (0.05 + rng.nextDouble() * 0.06)),
            ry: math.min(3.2, math.max(1.4, _height * (0.05 + rng.nextDouble() * 0.05))),
            isPebble: i.isOdd,
          ),
        );
      }
    }

    _geometryDirty = false;
  }

  static final Paint _topsoilPaint = Paint()..color = const Color(0xFF795548);
  static final Paint _subsoilPaint = Paint()..color = const Color(0xFF5D4037);
  static final Paint _coreShadowPaint = Paint()..color = const Color(0xFF473026);
  static final Paint _clodPaint = Paint()..color = const Color(0xFF4E342E);
  static final Paint _pebblePaint = Paint()..color = const Color(0xFF8C867E);
  static final Paint _rimHighlightPaint = Paint()
    ..color = const Color(0xFFA1887F).withAlpha(140)
    ..strokeWidth = 1.4
    ..style = PaintingStyle.stroke;
  static final Paint _outlinePaint = Paint()
    ..color = const Color(0xFF263238)
    ..strokeWidth = 2.0
    ..style = PaintingStyle.stroke;

  void render(Canvas canvas, {bool showDebug = false}) {
    _ensureGeometry();
    canvas.drawPath(_cachedFillPath!, _topsoilPaint);
    canvas.drawPath(_cachedLowerBandPath!, _subsoilPaint);
    if (_cachedCoreShadowPath != null) {
      canvas.drawPath(_cachedCoreShadowPath!, _coreShadowPaint);
    }

    for (final speck in _cachedSpecks) {
      canvas.drawOval(
        Rect.fromCenter(
          center: Offset(speck.x, speck.y),
          width: speck.rx * 2.0,
          height: speck.ry * 2.0,
        ),
        speck.isPebble ? _pebblePaint : _clodPaint,
      );
    }

    canvas.drawPath(_cachedOutlinePath!, _rimHighlightPaint);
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
  int _nextDepositSeq = 1;
  int _stateVersion = 0;
  double _cumulativeAddedVolume = 0.0;

  int get activePileCount => _deposits.length;
  int get compactionCount => _compactionCount;
  int get nextDepositSeq => _nextDepositSeq;
  int get stateVersion => _stateVersion;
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
    double groundRelativeOffset = 0.0,
    SoilCategory category = SoilCategory.mixed,
  }) {
    if (!worldX.isFinite || !baseGroundY.isFinite || !volume.isFinite || volume <= 0.0) {
      return null;
    }
    _cumulativeAddedVolume += volume;
    _stateVersion++;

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

    final seq = _nextDepositSeq++;
    final created = SoilDeposit(
      id: 'dep_$seq',
      worldX: worldX,
      baseGroundY: baseGroundY,
      groundRelativeOffset: groundRelativeOffset,
      volume: volume,
      category: category,
      visualSeed: ((worldX.round() * 31337) ^ (seq * 7919)) & 0x7fffffff,
    );
    final insertAt = _lowerBound(worldX);
    _deposits.insert(insertAt, created);
    return created;
  }

  /// Exports bounded persisted records with up-to-date ground-relative offsets.
  List<PersistedSoilDeposit> toPersistedDeposits({
    double Function(double worldX)? evaluateReferenceSurfaceY,
  }) {
    return [
      for (final d in _deposits)
        PersistedSoilDeposit(
          id: d.id,
          worldX: d.worldX,
          baseGroundY: d.baseGroundY,
          groundRelativeOffset: evaluateReferenceSurfaceY != null
              ? (d.baseGroundY - evaluateReferenceSurfaceY(d.worldX))
              : d.groundRelativeOffset,
          volume: d.volume,
          category: d.category,
          visualSeed: d.visualSeed,
        ),
    ];
  }

  /// Restores persisted soil deposits cleanly, preserving IDs, seeds, sort order,
  /// and strictly enforcing [maxDeposits] via volume-conserving compaction if exceeded.
  void restoreDeposits({
    required List<PersistedSoilDeposit> deposits,
    required int nextDepositSeq,
    double cumulativeAddedVolume = 0.0,
    double Function(double worldX)? evaluateReferenceSurfaceY,
  }) {
    _deposits.clear();
    _compactionCount = 0;
    _nextDepositSeq = math.max(nextDepositSeq, deposits.length + 1);
    _cumulativeAddedVolume = cumulativeAddedVolume;

    for (final d in deposits) {
      final baseY = evaluateReferenceSurfaceY != null
          ? evaluateReferenceSurfaceY(d.worldX) + d.groundRelativeOffset
          : d.baseGroundY;
      _deposits.add(
        SoilDeposit(
          id: d.id,
          worldX: d.worldX,
          baseGroundY: baseY,
          groundRelativeOffset: d.groundRelativeOffset,
          volume: d.volume,
          category: d.category,
          visualSeed: d.visualSeed,
        ),
      );
    }

    _deposits.sort((a, b) => a.worldX.compareTo(b.worldX));
    while (_deposits.length > maxDeposits) {
      _mergeClosestAdjacentPair();
    }
    _stateVersion++;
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
    _nextDepositSeq = 1;
    _cumulativeAddedVolume = 0.0;
    _stateVersion++;
  }
}

class _SoilPourParticle {
  bool active = false;
  double x = 0.0;
  double y = 0.0;
  double vx = 0.0;
  double vy = 0.0;
  double radius = 2.0;
  int tone = 0;
  double age = 0.0;
  double maxAge = 0.7;
  double groundY = 120.0;
}

/// Lightweight, fixed-pool falling soil particle component synchronized strictly
/// with actual transferred dump volume from [ConstructionWorld].
class SoilPourParticleSystem extends PositionComponent {
  SoilPourParticleSystem({
    this.poolCapacity = 48,
    this.volumePerParticle = 55.0,
    super.priority = 6,
  })  : assert(poolCapacity >= 4),
        assert(volumePerParticle > 0.0),
        _pool = List<_SoilPourParticle>.generate(
          poolCapacity,
          (_) => _SoilPourParticle(),
          growable: false,
        ),
        super(position: Vector2.zero());

  final int poolCapacity;
  final double volumePerParticle;
  final List<_SoilPourParticle> _pool;
  final math.Random _rng = math.Random(1535);

  double _volumeCarry = 0.0;
  double _totalVolumeRepresented = 0.0;
  int _totalEmittedCount = 0;
  int _activeCount = 0;

  int get activeParticleCount => _activeCount;
  int get totalEmittedCount => _totalEmittedCount;
  double get totalVolumeRepresented => _totalVolumeRepresented;

  static final Paint _soilLightPaint = Paint()..color = const Color(0xFF795548);
  static final Paint _soilDarkPaint = Paint()..color = const Color(0xFF4E342E);
  static final Paint _pebbleTonePaint = Paint()..color = const Color(0xFF8D857B);

  /// Emits falling soil clods strictly proportional to real [transferredVolume].
  /// Returns 0 without allocating when [transferredVolume] is <= 0 (empty/idle bucket).
  int emitForTransfer({
    required Vector2 mouthWorld,
    required double transferredVolume,
    required double groundY,
    double initialVx = 0.0,
  }) {
    if (!transferredVolume.isFinite || transferredVolume <= 0.0) {
      return 0;
    }
    _totalVolumeRepresented += transferredVolume;
    _volumeCarry += transferredVolume;

    int toSpawn = (_volumeCarry / volumePerParticle).floor();
    if (toSpawn <= 0) return 0;
    _volumeCarry -= toSpawn * volumePerParticle;
    if (toSpawn > 4) toSpawn = 4;

    int spawned = 0;
    for (int i = 0; i < poolCapacity && spawned < toSpawn; i++) {
      final p = _pool[i];
      if (p.active) continue;
      p.active = true;
      p.x = mouthWorld.x + (_rng.nextDouble() - 0.5) * 10.0;
      p.y = mouthWorld.y + _rng.nextDouble() * 4.0;
      p.vx = initialVx * 0.2 + (_rng.nextDouble() - 0.5) * 28.0;
      p.vy = 22.0 + _rng.nextDouble() * 28.0;
      p.radius = 1.8 + _rng.nextDouble() * 1.9;
      p.tone = (_totalEmittedCount + spawned) % 3;
      p.age = 0.0;
      p.maxAge = 0.85;
      p.groundY = groundY;
      _activeCount++;
      _totalEmittedCount++;
      spawned++;
    }
    return spawned;
  }

  /// Advances active pooled particles with gravity until impact or expiry.
  void step(double dt) {
    if (_activeCount == 0) return;
    final safeDt = dt.clamp(0.0, 0.05);
    if (safeDt <= 0.0) return;

    int alive = 0;
    for (int i = 0; i < poolCapacity; i++) {
      final p = _pool[i];
      if (!p.active) continue;
      p.age += safeDt;
      p.vy += 460.0 * safeDt;
      p.x += p.vx * safeDt;
      p.y += p.vy * safeDt;
      if (p.y >= p.groundY || p.age >= p.maxAge) {
        p.active = false;
      } else {
        alive++;
      }
    }
    _activeCount = alive;
  }

  void clear() {
    for (int i = 0; i < poolCapacity; i++) {
      _pool[i].active = false;
    }
    _activeCount = 0;
    _volumeCarry = 0.0;
  }

  @override
  void update(double dt) {
    super.update(dt);
    step(dt);
  }

  @override
  void render(Canvas canvas) {
    super.render(canvas);
    if (_activeCount == 0) return;
    for (int i = 0; i < poolCapacity; i++) {
      final p = _pool[i];
      if (!p.active) continue;
      final paint = p.tone == 0
          ? _soilLightPaint
          : (p.tone == 1 ? _soilDarkPaint : _pebbleTonePaint);
      canvas.drawCircle(Offset(p.x, p.y), p.radius, paint);
    }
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
