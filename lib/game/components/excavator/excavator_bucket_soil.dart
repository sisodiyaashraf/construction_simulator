import 'dart:math' as math;
import '../../../core/constants/game_constants.dart';

/// Broad visual soil category carried in the excavator bucket.
enum SoilCategory {
  topsoil,
  subsoil,
  mixed,
}

/// Bounded world-space soil storage model for an excavator bucket.
///
/// Volume is expressed in consistent 2D cross-sectional world units (`world px^2`,
/// matching [TerrainDigResult.removedVolume]). Never permits negative volume or
/// volume exceeding [maxCapacity].
class ExcavatorBucketSoil {
  ExcavatorBucketSoil({
    double maxCapacity = GameConstants.defaultBucketCapacity,
    double initialVolume = 0.0,
    this.category = SoilCategory.mixed,
  })  : assert(maxCapacity > 0.0),
        _maxCapacity = maxCapacity,
        _currentVolume = initialVolume.clamp(0.0, maxCapacity);

  double _maxCapacity;
  double _currentVolume;

  /// Visual soil category currently stored.
  SoilCategory category;

  double get currentVolume => _currentVolume;
  double get maxCapacity => _maxCapacity;
  double get remainingCapacity => math.max(0.0, _maxCapacity - _currentVolume);

  /// Normalized fill ratio in `[0.0, 1.0]`.
  double get fillRatio =>
      _maxCapacity <= 0.0 ? 0.0 : (_currentVolume / _maxCapacity).clamp(0.0, 1.0);

  /// Fill percentage in `[0.0, 100.0]`.
  double get fillPercentage => fillRatio * 100.0;

  bool get isEmpty => _currentVolume <= 1e-6;
  bool get isFull => remainingCapacity <= 1e-6;
  bool get hasSoil => !isEmpty;

  /// Collects up to [remainingCapacity] from [volume] and returns the actual
  /// volume stored in the bucket. Any excess beyond capacity is not collected.
  double collect(double volume, {SoilCategory? soilCategory}) {
    if (!volume.isFinite || volume <= 0.0 || isFull) {
      return 0.0;
    }
    final added = math.min(volume, remainingCapacity);
    _currentVolume = (_currentVolume + added).clamp(0.0, _maxCapacity);
    if (added > 0.0 && soilCategory != null) {
      category = _currentVolume <= added + 1e-6
          ? soilCategory
          : (category == soilCategory ? category : SoilCategory.mixed);
    }
    return added;
  }

  /// Removes up to [_currentVolume] matching [requestedVolume] and returns the
  /// exact volume removed (never negative).
  double remove(double requestedVolume) {
    if (!requestedVolume.isFinite || requestedVolume <= 0.0 || isEmpty) {
      return 0.0;
    }
    final removed = math.min(requestedVolume, _currentVolume);
    _currentVolume = (_currentVolume - removed).clamp(0.0, _maxCapacity);
    return removed;
  }

  /// Reconfigures bucket capacity and clamps any excess stored soil.
  void setCapacity(double newMaxCapacity) {
    if (!newMaxCapacity.isFinite || newMaxCapacity <= 0.0) {
      throw ArgumentError.value(
        newMaxCapacity,
        'newMaxCapacity',
        'Bucket capacity must be positive and finite',
      );
    }
    _maxCapacity = newMaxCapacity;
    _currentVolume = _currentVolume.clamp(0.0, _maxCapacity);
  }

  void clear() {
    _currentVolume = 0.0;
    category = SoilCategory.mixed;
  }

  /// Restores persisted bucket volume safely clamped within `[0, maxCapacity]`.
  void restoreState({
    required double volume,
    double? capacity,
    SoilCategory soilCategory = SoilCategory.mixed,
  }) {
    if (capacity != null && capacity.isFinite && capacity > 0.0) {
      _maxCapacity = capacity;
    }
    _currentVolume =
        volume.isFinite ? volume.clamp(0.0, _maxCapacity).toDouble() : 0.0;
    category = _currentVolume > 1e-6 ? soilCategory : SoilCategory.mixed;
  }
}
