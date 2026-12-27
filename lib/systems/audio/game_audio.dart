import 'dart:async';

import 'package:flutter/services.dart';

/// Centralized, restrained audio feedback controller using Flutter's built-in
/// [SystemSound] (no external audio assets or plugins exist in this project).
///
/// Strictly enforces [soundEnabled] and throttles rapid consecutive cues so
/// repeated listener updates or button taps never overlap.
class GameAudioController {
  GameAudioController({
    bool soundEnabled = false,
    Duration minInterval = const Duration(milliseconds: 60),
    Future<void> Function(SystemSoundType type)? soundPlayer,
  }) : _soundEnabled = soundEnabled,
       _minInterval = minInterval,
       _soundPlayer = soundPlayer ?? SystemSound.play;

  bool _soundEnabled;
  final Duration _minInterval;
  final Future<void> Function(SystemSoundType type) _soundPlayer;
  DateTime? _lastPlayedAt;

  int _playedCount = 0;
  String? _lastEventName;

  bool get soundEnabled => _soundEnabled;
  int get playedCount => _playedCount;
  String? get lastEventName => _lastEventName;

  void setSoundEnabled(bool enabled) {
    _soundEnabled = enabled;
  }

  /// Plays a restrained UI/event cue if [soundEnabled] is true and outside
  /// the throttle window.
  bool playCue(String eventName) {
    if (!_soundEnabled) return false;
    final now = DateTime.now();
    if (_lastPlayedAt != null &&
        now.difference(_lastPlayedAt!) < _minInterval) {
      return false;
    }
    _lastPlayedAt = now;
    _playedCount++;
    _lastEventName = eventName;
    unawaited(_soundPlayer(SystemSoundType.click));
    return true;
  }
}
