import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';

import '../../core/config/game_config.dart';

/// Immutable persisted user settings backed only by real supported [GameConfig] flags.
class GameSettings {
  const GameSettings({
    this.soundEnabled = false,
    this.cameraFollowEnabled = true,
    this.showFps = false,
    this.showCoordinates = false,
    this.developerDebugMode = false,
    this.joystickSensitivity = 1.0,
  });

  final bool soundEnabled;
  final bool cameraFollowEnabled;
  final bool showFps;
  final bool showCoordinates;
  final bool developerDebugMode;
  final double joystickSensitivity;

  GameSettings copyWith({
    bool? soundEnabled,
    bool? cameraFollowEnabled,
    bool? showFps,
    bool? showCoordinates,
    bool? developerDebugMode,
    double? joystickSensitivity,
  }) {
    return GameSettings(
      soundEnabled: soundEnabled ?? this.soundEnabled,
      cameraFollowEnabled: cameraFollowEnabled ?? this.cameraFollowEnabled,
      showFps: showFps ?? this.showFps,
      showCoordinates: showCoordinates ?? this.showCoordinates,
      developerDebugMode: developerDebugMode ?? this.developerDebugMode,
      joystickSensitivity: (joystickSensitivity ?? this.joystickSensitivity)
          .clamp(0.5, 1.5),
    );
  }

  GameConfig applyToConfig(GameConfig base) => base.copyWith(
    soundEnabled: soundEnabled,
    cameraFollowEnabled: cameraFollowEnabled,
    showFps: showFps,
    showCoordinates: showCoordinates,
    developerDebugMode: developerDebugMode,
    joystickSensitivity: joystickSensitivity,
  );

  Map<String, dynamic> toJsonMap() => {
    'sound_enabled': soundEnabled,
    'camera_follow_enabled': cameraFollowEnabled,
    'show_fps': showFps,
    'show_coordinates': showCoordinates,
    'developer_debug_mode': developerDebugMode,
    'joystick_sensitivity': joystickSensitivity,
  };

  static bool _readBool(Object? raw, bool fallback) =>
      raw is bool ? raw : fallback;

  static double _readDouble(Object? raw, double fallback) =>
      raw is num ? raw.toDouble().clamp(0.5, 1.5) : fallback;

  static GameSettings fromJsonMap(Map<String, dynamic> map) => GameSettings(
    soundEnabled: _readBool(map['sound_enabled'], false),
    cameraFollowEnabled: _readBool(map['camera_follow_enabled'], true),
    showFps: _readBool(map['show_fps'], false),
    showCoordinates: _readBool(map['show_coordinates'], false),
    developerDebugMode: _readBool(map['developer_debug_mode'], false),
    joystickSensitivity: _readDouble(map['joystick_sensitivity'], 1.0),
  );
}

/// Persists and publishes real user settings using `ValueNotifier`.
class SettingsController {
  SettingsController({
    Directory? storageDirectory,
    GameSettings initialSettings = const GameSettings(),
  }) : _storageDirectory = storageDirectory,
       settingsNotifier = ValueNotifier<GameSettings>(initialSettings);

  final Directory? _storageDirectory;
  final ValueNotifier<GameSettings> settingsNotifier;

  GameSettings get settings => settingsNotifier.value;

  File? get _settingsFile => _storageDirectory == null
      ? null
      : File('${_storageDirectory.path}${Platform.pathSeparator}settings.json');

  Future<void> initialize() async {
    final file = _settingsFile;
    if (file == null || !await file.exists()) return;
    try {
      final raw = await file.readAsString();
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        settingsNotifier.value = GameSettings.fromJsonMap(decoded);
      }
    } catch (_) {
      // Keep default settings if file is unreadable or corrupt.
    }
  }

  Future<void> updateSettings(GameSettings next) async {
    settingsNotifier.value = next;
    final file = _settingsFile;
    if (file == null) return;
    try {
      if (!await file.parent.exists()) {
        await file.parent.create(recursive: true);
      }
      await file.writeAsString(jsonEncode(next.toJsonMap()));
    } catch (_) {
      // Ignore write failures in read-only environments.
    }
  }

  Future<void> resetToDefaults() => updateSettings(const GameSettings());

  void dispose() {
    settingsNotifier.dispose();
  }
}
