import 'dart:convert';

import '../../world/terrain/soil_state_archive.dart';
import 'construction_objective_state.dart';

/// Versioned atomic archive container for persisting objective progress across restarts.
class ConstructionObjectiveArchive {
  const ConstructionObjectiveArchive({
    this.schemaVersion = currentSchemaVersion,
    required this.states,
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final Map<String, ConstructionObjectiveState> states;

  List<Map<String, dynamic>> _statesPayload() =>
      states.values.map((s) => s.toJson()).toList();

  Map<String, dynamic> _corePayloadMap() => {
        'schema_version': schemaVersion,
        'states': _statesPayload(),
      };

  /// Serializes objective archive with canonical FNV-1a checksum.
  String encodeJson() {
    final payload = _corePayloadMap();
    final canonical = jsonEncode(payload);
    final checksum = SoilStateSnapshot.computeChecksum(canonical);
    return jsonEncode({
      ...payload,
      'checksum': checksum,
    });
  }

  /// Decodes and validates [rawJson], returning a valid snapshot or throwing [FormatException].
  static ConstructionObjectiveArchive decodeJson(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Objective archive root must be a JSON object.');
    }

    final version = decoded['schema_version'];
    if (version is! int || version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported objective schema version: $version');
    }

    final checksum = decoded['checksum'];
    if (checksum is! String || checksum.isEmpty) {
      throw const FormatException('Missing objective archive checksum.');
    }

    final copy = Map<String, dynamic>.from(decoded)..remove('checksum');
    final expected = SoilStateSnapshot.computeChecksum(jsonEncode(copy));
    if (checksum != expected) {
      throw FormatException('Objective archive checksum mismatch.');
    }

    final rawStates = decoded['states'];
    final Map<String, ConstructionObjectiveState> parsedStates = {};
    if (rawStates is List) {
      for (final item in rawStates) {
        if (item is Map<String, dynamic>) {
          final s = ConstructionObjectiveState.fromJson(item);
          parsedStates[s.objectiveId] = s;
        }
      }
    }

    return ConstructionObjectiveArchive(
      schemaVersion: version,
      states: parsedStates,
    );
  }
}
