import 'dart:convert';

import '../../../world/terrain/soil_state_archive.dart';
import 'excavator_attachment_type.dart';

/// Persistence snapshot for modular excavator attachment selection and state.
class ExcavatorAttachmentState {
  const ExcavatorAttachmentState({
    this.schemaVersion = currentSchemaVersion,
    required this.activeType,
    this.preservedBucketSoilVolume = 0.0,
    this.carriedObjectId,
    this.carriedObjectType,
  });

  static const int currentSchemaVersion = 1;

  final int schemaVersion;
  final ExcavatorAttachmentType activeType;
  final double preservedBucketSoilVolume;
  final String? carriedObjectId;
  final String? carriedObjectType;

  Map<String, dynamic> _corePayloadMap() => {
        'schema_version': schemaVersion,
        'active_type': activeType.name,
        'preserved_bucket_soil_volume': preservedBucketSoilVolume,
        if (carriedObjectId != null) 'carried_object_id': carriedObjectId,
        if (carriedObjectType != null) 'carried_object_type': carriedObjectType,
      };

  /// Serializes attachment state with canonical FNV-1a checksum.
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
  static ExcavatorAttachmentState decodeJson(String rawJson) {
    final dynamic decoded = jsonDecode(rawJson);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Attachment state root must be a JSON object.');
    }

    final version = decoded['schema_version'];
    if (version is! int || version < 1 || version > currentSchemaVersion) {
      throw FormatException('Unsupported attachment schema version: $version');
    }

    final checksum = decoded['checksum'];
    if (checksum is! String || checksum.isEmpty) {
      throw const FormatException('Missing attachment checksum.');
    }

    final copy = Map<String, dynamic>.from(decoded)..remove('checksum');
    final expected = SoilStateSnapshot.computeChecksum(jsonEncode(copy));
    if (checksum != expected) {
      throw FormatException('Attachment checksum mismatch.');
    }

    final typeName = decoded['active_type'];
    final activeType = ExcavatorAttachmentType.values.firstWhere(
      (t) => t.name == typeName,
      orElse: () => ExcavatorAttachmentType.standardBucket,
    );

    final rawSoil = decoded['preserved_bucket_soil_volume'];
    final soilVol = (rawSoil is num && rawSoil.toDouble().isFinite)
        ? rawSoil.toDouble()
        : 0.0;

    final carriedId = decoded['carried_object_id'] as String?;
    final carriedType = decoded['carried_object_type'] as String?;

    return ExcavatorAttachmentState(
      schemaVersion: version,
      activeType: activeType,
      preservedBucketSoilVolume: soilVol,
      carriedObjectId: carriedId,
      carriedObjectType: carriedType,
    );
  }
}
