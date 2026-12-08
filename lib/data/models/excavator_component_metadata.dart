import 'dart:convert';
import 'package:flame/components.dart';

/// Immutable normalized `[0.0, 1.0]` and integer pixel pivot coordinate pair.
class ComponentPivot {
  const ComponentPivot({
    required this.normalizedX,
    required this.normalizedY,
    required this.pixelX,
    required this.pixelY,
  });

  final double normalizedX;
  final double normalizedY;
  final int pixelX;
  final int pixelY;

  bool get isNormalizedWithinBounds =>
      normalizedX >= 0.0 &&
      normalizedX <= 1.0 &&
      normalizedY >= 0.0 &&
      normalizedY <= 1.0;

  Anchor get toAnchor => Anchor(normalizedX, normalizedY);

  Vector2 toRenderPixel(Vector2 renderSize) {
    return Vector2(normalizedX * renderSize.x, normalizedY * renderSize.y);
  }

  bool agreesWithDimensions(int width, int height, {int tolerancePx = 1}) {
    if (width <= 0 || height <= 0 || !isNormalizedWithinBounds) return false;
    final expectedX = (normalizedX * width).round();
    final expectedY = (normalizedY * height).round();
    return (expectedX - pixelX).abs() <= tolerancePx &&
        (expectedY - pixelY).abs() <= tolerancePx;
  }

  factory ComponentPivot.fromMap(Map<String, dynamic> map) {
    return ComponentPivot(
      normalizedX: (map['normalized_x'] as num).toDouble(),
      normalizedY: (map['normalized_y'] as num).toDouble(),
      pixelX: (map['pixel_x'] as num).toInt(),
      pixelY: (map['pixel_y'] as num).toInt(),
    );
  }
}

/// Verified metadata record for a single approved modular excavator PNG component.
class ExcavatorComponentMetadata {
  const ExcavatorComponentMetadata({
    required this.componentType,
    required this.outputFilename,
    required this.metadataFilename,
    required this.flutterAssetPath,
    required this.width,
    required this.height,
    required this.primaryPivot,
    required this.secondaryPivots,
    required this.facingDirection,
    required this.componentStatus,
    required this.qaStatus,
    this.sha256 = '',
    this.sourceImageId,
    this.sourceFilename = '',
  });

  final String componentType;
  final String outputFilename;
  final String metadataFilename;
  final String flutterAssetPath;
  final int width;
  final int height;
  final ComponentPivot primaryPivot;
  final Map<String, ComponentPivot> secondaryPivots;
  final String facingDirection;
  final String componentStatus;
  final String qaStatus;
  final String sha256;
  final int? sourceImageId;
  final String sourceFilename;

  double get aspectRatio => height == 0 ? 1.0 : width / height;

  Vector2 get rawSize => Vector2(width.toDouble(), height.toDouble());

  Vector2 scaledSize(double uniformScale) =>
      Vector2(width * uniformScale, height * uniformScale);

  /// Validates that dimensions are positive, primary/secondary pivots are inside [0, 1],
  /// and pixel coordinates match normalized coordinates within rounding tolerance.
  bool isMetadataConsistent() {
    if (width <= 0 || height <= 0) return false;
    if (!primaryPivot.agreesWithDimensions(width, height)) return false;
    for (final sec in secondaryPivots.values) {
      if (!sec.agreesWithDimensions(width, height)) return false;
    }
    return true;
  }

  Vector2? secondaryLocalPixel(String key, Vector2 renderSize) {
    final sec = secondaryPivots[key];
    return sec?.toRenderPixel(renderSize);
  }

  factory ExcavatorComponentMetadata.fromManifestEntry(
    Map<String, dynamic> map,
  ) {
    final dims = map['dimensions'] as Map<String, dynamic>? ?? {};
    final width = (dims['width'] as num? ?? map['width'] as num? ?? 0).toInt();
    final height =
        (dims['height'] as num? ?? map['height'] as num? ?? 0).toInt();

    final primaryPivot = ComponentPivot(
      normalizedX: (map['pivot_norm_x'] as num).toDouble(),
      normalizedY: (map['pivot_norm_y'] as num).toDouble(),
      pixelX: (map['pivot_pixel_x'] as num).toInt(),
      pixelY: (map['pivot_pixel_y'] as num).toInt(),
    );

    final rawSec = map['secondary_pivots'] as Map<String, dynamic>? ?? {};
    final secondaryPivots = <String, ComponentPivot>{};
    for (final entry in rawSec.entries) {
      if (entry.value is Map<String, dynamic>) {
        secondaryPivots[entry.key] =
            ComponentPivot.fromMap(entry.value as Map<String, dynamic>);
      }
    }

    return ExcavatorComponentMetadata(
      componentType: map['component_type'] as String,
      outputFilename: map['output_filename'] as String,
      metadataFilename: map['metadata_filename'] as String? ?? '',
      flutterAssetPath: map['flutter_asset_path'] as String,
      width: width,
      height: height,
      primaryPivot: primaryPivot,
      secondaryPivots: secondaryPivots,
      facingDirection: map['facing_direction'] as String? ?? 'right',
      componentStatus: map['component_status'] as String? ?? 'Available',
      qaStatus: map['qa_status'] as String? ?? 'Pass',
      sha256: map['sha256'] as String? ?? '',
      sourceImageId: (map['source_image_id'] as num?)?.toInt(),
      sourceFilename: map['source_filename'] as String? ?? '',
    );
  }
}

/// Complete Stage 13.3 manifest of approved modular excavator component assets.
class ExcavatorComponentsManifest {
  const ExcavatorComponentsManifest({
    required this.manifestVersion,
    required this.referenceCompleteExcavator,
    required this.targetComponentOrder,
    required this.components,
  });

  final String manifestVersion;
  final String referenceCompleteExcavator;
  final List<String> targetComponentOrder;
  final Map<String, ExcavatorComponentMetadata> components;

  ExcavatorComponentMetadata? operator [](String componentType) =>
      components[componentType];

  bool get hasAllEightComponents =>
      targetComponentOrder.length == 8 &&
      targetComponentOrder.every(components.containsKey);

  bool get allMetadataConsistent =>
      components.values.every((c) => c.isMetadataConsistent());

  static ExcavatorComponentsManifest parseJson(String jsonSource) {
    final decoded = jsonDecode(jsonSource);
    if (decoded is! Map<String, dynamic>) {
      throw const FormatException(
          'Excavator components manifest root must be a JSON object');
    }
    final rawList = decoded['components'];
    if (rawList is! List) {
      throw const FormatException('Manifest missing "components" array');
    }

    final map = <String, ExcavatorComponentMetadata>{};
    for (final item in rawList) {
      if (item is! Map<String, dynamic>) continue;
      final meta = ExcavatorComponentMetadata.fromManifestEntry(item);
      if (!meta.isMetadataConsistent()) {
        throw FormatException(
          'Inconsistent metadata dimensions/pivots for ${meta.componentType}',
        );
      }
      map[meta.componentType] = meta;
    }

    final order = (decoded['target_component_order'] as List?)
            ?.map((e) => e.toString())
            .toList() ??
        map.keys.toList();

    return ExcavatorComponentsManifest(
      manifestVersion: decoded['manifest_version'] as String? ?? '13.3.0',
      referenceCompleteExcavator:
          decoded['reference_complete_excavator'] as String? ??
              'assets/images/excavator/excavator_custom_manual_name.png',
      targetComponentOrder: order,
      components: map,
    );
  }
}
