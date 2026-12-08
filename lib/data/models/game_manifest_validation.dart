import 'dart:convert';
import 'dart:typed_data';
import '../../core/utils/asset_path_resolver.dart';

/// Allowed metadata vocabularies for exported `game_assets_manifest` records.
class GameManifestRules {
  GameManifestRules._();

  static const Set<String> validCategories = {
    'environment',
    'other',
    'Unclassified',
    'vehicle',
    'excavator',
    'ui',
    'terrain',
    'object',
  };

  static const Set<String> validQaTiers = {
    'clean',
    'warning',
  };

  static const Set<String> validSyncStatuses = {
    'already_synced',
    'copied_verified',
    'exported',
  };
}

/// Validated JSON entry from `assets/metadata/game_assets_manifest.json`.
class GameManifestEntry {
  const GameManifestEntry({
    required this.assetId,
    required this.path,
    required this.originalFilename,
    required this.category,
    required this.qaTier,
    required this.width,
    required this.height,
    required this.md5,
    required this.status,
  });

  final int assetId;
  final String path;
  final String originalFilename;
  final String category;
  final String qaTier;
  final int width;
  final int height;
  final String md5;
  final String status;

  factory GameManifestEntry.fromJson(Map<String, dynamic> map, int index) {
    const requiredKeys = [
      'asset_id',
      'path',
      'original_filename',
      'category',
      'qa_tier',
      'width',
      'height',
      'md5',
      'status',
    ];
    for (final key in requiredKeys) {
      if (!map.containsKey(key) || map[key] == null) {
        throw FormatException('Manifest entry #$index missing required "$key".');
      }
    }

    final assetId = (map['asset_id'] as num).toInt();
    final path = (map['path'] as String).trim();
    final originalFilename = (map['original_filename'] as String).trim();
    final category = (map['category'] as String).trim();
    final qaTier = (map['qa_tier'] as String).trim();
    final width = (map['width'] as num).toInt();
    final height = (map['height'] as num).toInt();
    final md5 = (map['md5'] as String).trim();
    final status = (map['status'] as String).trim();

    if (!path.startsWith('assets/') || !AssetPathResolver.isValidPath(path)) {
      throw FormatException(
          'Manifest entry #$index has invalid path outside assets/: "$path".');
    }
    if (originalFilename.isEmpty) {
      throw FormatException('Manifest entry #$index has empty original_filename.');
    }
    if (!GameManifestRules.validCategories.contains(category)) {
      throw FormatException(
          'Manifest entry #$index has invalid category "$category".');
    }
    if (!GameManifestRules.validQaTiers.contains(qaTier)) {
      throw FormatException(
          'Manifest entry #$index has invalid qa_tier "$qaTier".');
    }
    if (!GameManifestRules.validSyncStatuses.contains(status)) {
      throw FormatException(
          'Manifest entry #$index has invalid status "$status".');
    }
    if (width <= 0 || height <= 0) {
      throw FormatException(
          'Manifest entry #$index has non-positive dimensions ${width}x$height.');
    }
    if (md5.isEmpty) {
      throw FormatException('Manifest entry #$index has empty md5 hash.');
    }

    return GameManifestEntry(
      assetId: assetId,
      path: path,
      originalFilename: originalFilename,
      category: category,
      qaTier: qaTier,
      width: width,
      height: height,
      md5: md5,
      status: status,
    );
  }
}

/// Parsed and validated root `game_assets_manifest.json` document.
class GameManifestDocument {
  const GameManifestDocument({
    required this.generatedAt,
    required this.targetRoot,
    required this.declaredCount,
    required this.entries,
    required this.duplicateAssetIds,
    required this.duplicatePaths,
  });

  final String generatedAt;
  final String targetRoot;
  final int declaredCount;
  final List<GameManifestEntry> entries;
  final List<int> duplicateAssetIds;
  final List<String> duplicatePaths;

  bool get hasCountMatch => declaredCount == entries.length;
  bool get hasNoDuplicates =>
      duplicateAssetIds.isEmpty && duplicatePaths.isEmpty;

  static GameManifestDocument parseAndValidate(String jsonSource) {
    final decoded = jsonDecode(jsonSource);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException('Manifest root must be a JSON object.');
    }
    final rawCount = decoded['count'];
    final rawList = decoded['assets'];
    if (rawCount is! num || rawList is! List) {
      throw const FormatException(
          'Manifest root must contain integer "count" and list "assets".');
    }

    final entries = <GameManifestEntry>[];
    final seenIds = <int>{};
    final seenPaths = <String>{};
    final dupIds = <int>[];
    final dupPaths = <String>[];

    for (int i = 0; i < rawList.length; i++) {
      final raw = rawList[i];
      if (raw is! Map<String, dynamic>) {
        throw FormatException('Manifest entry #$i must be a JSON object.');
      }
      final entry = GameManifestEntry.fromJson(raw, i);
      if (!seenIds.add(entry.assetId)) {
        dupIds.add(entry.assetId);
      }
      if (!seenPaths.add(entry.path)) {
        dupPaths.add(entry.path);
      }
      entries.add(entry);
    }

    final declared = rawCount.toInt();
    if (declared != entries.length) {
      throw FormatException(
        'Manifest declared count ($declared) does not match actual record count (${entries.length}).',
      );
    }
    if (dupIds.isNotEmpty || dupPaths.isNotEmpty) {
      throw FormatException(
        'Duplicate manifest records found: ids=$dupIds, paths=$dupPaths',
      );
    }

    return GameManifestDocument(
      generatedAt: decoded['generated_at'] as String? ?? '',
      targetRoot: decoded['target_root'] as String? ?? '',
      declaredCount: declared,
      entries: entries,
      duplicateAssetIds: dupIds,
      duplicatePaths: dupPaths,
    );
  }
}

/// Parsed row from `assets/metadata/game_assets_manifest.csv`.
class CsvManifestRow {
  const CsvManifestRow({
    required this.relativePath,
    required this.originalFilename,
    required this.category,
    required this.qaTier,
    required this.width,
    required this.height,
    required this.md5,
    required this.status,
    required this.exportDate,
    this.assetId,
  });

  final String relativePath;
  final String originalFilename;
  final String category;
  final String qaTier;
  final int width;
  final int height;
  final String md5;
  final String status;
  final String exportDate;
  final int? assetId;

  static List<CsvManifestRow> parseCsv(String csvSource) {
    final lines = const LineSplitter()
        .convert(csvSource)
        .where((l) => l.trim().isNotEmpty)
        .toList();
    if (lines.length < 2) {
      throw const FormatException('CSV manifest must contain header and rows.');
    }

    final headers = _splitCsvLine(lines.first);
    final idxMap = <String, int>{
      for (int i = 0; i < headers.length; i++) headers[i].trim(): i,
    };

    const expectedCols = [
      'relative_path',
      'original_filename',
      'category',
      'qa_tier',
      'width',
      'height',
      'md5',
      'status',
      'export_date',
    ];
    for (final col in expectedCols) {
      if (!idxMap.containsKey(col)) {
        throw FormatException('CSV manifest missing required column "$col".');
      }
    }

    final rows = <CsvManifestRow>[];
    for (int i = 1; i < lines.length; i++) {
      final cols = _splitCsvLine(lines[i]);
      if (cols.length < headers.length) {
        throw FormatException('CSV row $i has fewer columns than header.');
      }
      rows.add(
        CsvManifestRow(
          relativePath: cols[idxMap['relative_path']!].trim(),
          originalFilename: cols[idxMap['original_filename']!].trim(),
          category: cols[idxMap['category']!].trim(),
          qaTier: cols[idxMap['qa_tier']!].trim(),
          width: int.parse(cols[idxMap['width']!].trim()),
          height: int.parse(cols[idxMap['height']!].trim()),
          md5: cols[idxMap['md5']!].trim(),
          status: cols[idxMap['status']!].trim(),
          exportDate: cols[idxMap['export_date']!].trim(),
          assetId: idxMap.containsKey('asset_id')
              ? int.tryParse(cols[idxMap['asset_id']!].trim())
              : null,
        ),
      );
    }
    return rows;
  }

  static List<String> _splitCsvLine(String line) {
    final out = <String>[];
    final buf = StringBuffer();
    bool inQuotes = false;
    for (int i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == ',' && !inQuotes) {
        out.add(buf.toString());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    out.add(buf.toString());
    return out;
  }
}

/// Comparison report between JSON and CSV manifests.
class JsonCsvConsistencyReport {
  const JsonCsvConsistencyReport({
    required this.jsonCount,
    required this.csvCount,
    required this.hasCsvAssetIdColumn,
    required this.discrepancies,
  });

  final int jsonCount;
  final int csvCount;
  final bool hasCsvAssetIdColumn;
  final List<String> discrepancies;

  bool get isConsistentAcrossSharedFields =>
      jsonCount == csvCount && discrepancies.isEmpty;

  static JsonCsvConsistencyReport compare(
    GameManifestDocument jsonDoc,
    List<CsvManifestRow> csvRows,
  ) {
    final diffs = <String>[];
    if (jsonDoc.entries.length != csvRows.length) {
      diffs.add(
        'Record count mismatch: JSON=${jsonDoc.entries.length}, CSV=${csvRows.length}',
      );
    }

    final csvByPath = <String, CsvManifestRow>{};
    for (final row in csvRows) {
      if (csvByPath.containsKey(row.relativePath)) {
        diffs.add('Duplicate CSV path: ${row.relativePath}');
      }
      csvByPath[row.relativePath] = row;
    }

    bool hasIdCol = false;
    for (final entry in jsonDoc.entries) {
      final csv = csvByPath[entry.path];
      if (csv == null) {
        diffs.add('Missing in CSV: ${entry.path}');
        continue;
      }
      if (csv.assetId != null) {
        hasIdCol = true;
        if (csv.assetId != entry.assetId) {
          diffs.add(
              'asset_id mismatch on ${entry.path}: JSON=${entry.assetId}, CSV=${csv.assetId}');
        }
      }
      if (csv.originalFilename != entry.originalFilename) {
        diffs.add(
            'original_filename mismatch on ${entry.path}: JSON=${entry.originalFilename}, CSV=${csv.originalFilename}');
      }
      if (csv.category != entry.category) {
        diffs.add(
            'category mismatch on ${entry.path}: JSON=${entry.category}, CSV=${csv.category}');
      }
      if (csv.qaTier != entry.qaTier) {
        diffs.add(
            'qa_tier mismatch on ${entry.path}: JSON=${entry.qaTier}, CSV=${csv.qaTier}');
      }
      if (csv.status != entry.status) {
        diffs.add(
            'status mismatch on ${entry.path}: JSON=${entry.status}, CSV=${csv.status}');
      }
      if (csv.width != entry.width || csv.height != entry.height) {
        diffs.add(
            'dimensions mismatch on ${entry.path}: JSON=${entry.width}x${entry.height}, CSV=${csv.width}x${csv.height}');
      }
    }

    return JsonCsvConsistencyReport(
      jsonCount: jsonDoc.entries.length,
      csvCount: csvRows.length,
      hasCsvAssetIdColumn: hasIdCol,
      discrepancies: diffs,
    );
  }
}

/// Fast structural PNG verification (`signature + IHDR dimensions + IEND trailer`)
/// avoiding redundant full pixel decoding in repeated checks.
({bool isValid, int width, int height, String? error}) inspectPngStructure(
  Uint8List bytes,
) {
  if (bytes.length < 33) {
    return (isValid: false, width: 0, height: 0, error: 'File too small');
  }
  const sig = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  for (int i = 0; i < 8; i++) {
    if (bytes[i] != sig[i]) {
      return (isValid: false, width: 0, height: 0, error: 'Bad PNG signature');
    }
  }
  // Check IHDR chunk type at bytes 12..15
  if (bytes[12] != 0x49 ||
      bytes[13] != 0x48 ||
      bytes[14] != 0x44 ||
      bytes[15] != 0x52) {
    return (isValid: false, width: 0, height: 0, error: 'Missing IHDR chunk');
  }
  final bd = ByteData.sublistView(bytes, 16, 24);
  final width = bd.getUint32(0, Endian.big);
  final height = bd.getUint32(4, Endian.big);
  if (width <= 0 || height <= 0) {
    return (isValid: false, width: 0, height: 0, error: 'Invalid IHDR size');
  }
  // Check IEND trailer (last 12 bytes: 00 00 00 00 49 45 4E 44 AE 42 60 82)
  const iend = [
    0x00, 0x00, 0x00, 0x00, 0x49, 0x45, 0x4E, 0x44, 0xAE, 0x42, 0x60, 0x82,
  ];
  final start = bytes.length - 12;
  for (int i = 0; i < 12; i++) {
    if (bytes[start + i] != iend[i]) {
      return (isValid: false, width: width, height: height, error: 'Missing IEND');
    }
  }
  return (isValid: true, width: width, height: height, error: null);
}
