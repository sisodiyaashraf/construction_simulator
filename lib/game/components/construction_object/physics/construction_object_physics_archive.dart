import 'dart:convert';

import '../../../world/terrain/soil_state_archive.dart';
import 'construction_object_physical_state.dart';

/// Persistence archive container for physical interactive construction object states.
class ConstructionObjectPhysicsArchive {
  const ConstructionObjectPhysicsArchive({
    this.schemaVersion = currentSchemaVersion,
    required this.objectStates,
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final Map<String, ConstructionObjectPhysicalState> objectStates;

  List<Map<String, dynamic>> _statesPayload() =>
      objectStates.values.map((s) => s.toJson()).toList();

  Map<String, dynamic> _corePayloadMap() => {
        'schema_version': schemaVersion,
        'object_states': _statesPayload(),
      };

  /// Serializes archive with FNV-1a integrity checksum.
  String encodeJson() {
    final payload = _corePayloadMap();
    final canonical = jsonEncode(payload);
    final checksum = SoilStateSnapshot.computeChecksum(canonical);
    return jsonEncode({
      ...payload,
      'checksum': checksum,
    });
  }

  /// Decodes and validates [rawJson], throwing [FormatException] on corruption or checksum mismatch.
  static ConstructionObjectPhysicsArchive decodeJson(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Object physics archive root must be a JSON object.');
    }

    final version = decoded['schema_version'];
    if (version is! int || version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported object physics schema version: $version');
    }

    final checksum = decoded['checksum'];
    if (checksum is! String || checksum.isEmpty) {
      throw const FormatException('Missing object physics archive checksum.');
    }

    final copy = Map<String, dynamic>.from(decoded)..remove('checksum');
    final expected = SoilStateSnapshot.computeChecksum(jsonEncode(copy));
    if (checksum != expected) {
      throw FormatException('Object physics archive checksum mismatch.');
    }

    final rawStates = decoded['object_states'];
    final Map<String, ConstructionObjectPhysicalState> parsedStates = {};
    if (rawStates is List) {
      for (final item in rawStates) {
        if (item is Map<String, dynamic>) {
          final s = ConstructionObjectPhysicalState.fromJson(item);
          parsedStates[s.id] = s;
        }
      }
    }

    return ConstructionObjectPhysicsArchive(
      schemaVersion: version,
      objectStates: parsedStates,
    );
  }
}
