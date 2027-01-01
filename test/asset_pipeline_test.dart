import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;
import 'package:construction_simulator/core/utils/asset_path_resolver.dart';
import 'package:construction_simulator/data/models/excavator_component_metadata.dart';
import 'package:construction_simulator/data/models/game_asset_definition.dart';
import 'package:construction_simulator/data/models/game_manifest_validation.dart';
import 'package:construction_simulator/data/repositories/game_asset_repository.dart';
import 'package:construction_simulator/game/components/excavator/excavator_pivot_config.dart';
import 'package:flame/cache.dart';
import 'package:flame/components.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Asset Path Resolution & Safety Tests', () {
    test('Validates safe relative paths with supported extensions', () {
      expect(
        AssetPathResolver.isValidPath('assets/images/excavator/vehicle.png'),
        isTrue,
      );
      expect(
        AssetPathResolver.isValidPath('assets/images/environment/backdrop.webp'),
        isTrue,
      );
      expect(
        AssetPathResolver.isValidPath('assets/metadata/excavator_meta.json'),
        isTrue,
      );
      expect(
        AssetPathResolver.hasStrictPortableFilename(
            'assets/images/excavator/excavator_custom_manual_name.png'),
        isTrue,
      );
      expect(
        AssetPathResolver.hasStrictPortableFilename(
            'assets/images/objects/Gemini_Generated_Image (1).png'),
        isFalse,
      );
    });

    test('Rejects directory traversal and invalid paths', () {
      expect(
        AssetPathResolver.isValidPath('../assets/secret.png'),
        isFalse,
      );
      expect(
        AssetPathResolver.isValidPath('/root/file.png'),
        isFalse,
      );
      expect(
        AssetPathResolver.isValidPath('assets/images/vehicle.exe'),
        isFalse,
      );
      expect(
        AssetPathResolver.isValidPath(''),
        isFalse,
      );
    });

    test('Resolves Flame image cache keys correctly', () {
      expect(
        AssetPathResolver.resolveFlameImageKey(
            'assets/images/excavator/test.png'),
        'excavator/test.png',
      );
      expect(
        AssetPathResolver.resolveFlameImageKey('custom/path.png'),
        'custom/path.png',
      );
      expect(
        () => AssetPathResolver.resolveFlameImageKey('../forbidden.png'),
        throwsArgumentError,
      );
    });
  });

  group('Game Asset Definition & Manifest Parsing Tests', () {
    test('GameAssetDefinition parses, serializes, and computes RAM usage', () {
      const def = GameAssetDefinition(
        id: 'test_asset',
        sourceFilename: 'test.png',
        targetAssetPath: 'assets/images/test.png',
        assetType: GameAssetType.excavatorIllustration,
        width: 1000,
        height: 500,
        hasAlpha: true,
        isTemporaryVisual: true,
        md5: 'abc123',
        qaTier: 'clean',
        metadata: {'author': 'Gemini'},
      );

      expect(def.aspectRatio, 2.0);
      expect(def.decodedMemoryBytes, 1000 * 500 * 4);
      final map = def.toMap();
      expect(map['id'], 'test_asset');
      expect(map['hasAlpha'], isTrue);
      expect(map['isTemporaryVisual'], isTrue);

      final fromMap = GameAssetDefinition.fromMap(map);
      expect(fromMap.id, def.id);
      expect(fromMap.assetType, GameAssetType.excavatorIllustration);
      expect(fromMap.aspectRatio, 2.0);
      expect(fromMap.md5, 'abc123');
    });

    test(
        'GameAssetRepository contains verified 8 excavator components, fallback & backdrop',
        () {
      final repo = GameAssetRepository();
      final allDefs = repo.getAllDefinitions();

      expect(allDefs.length, 363);

      final componentIds = [
        GameAssetRepository.idUndercarriage,
        GameAssetRepository.idChassis,
        GameAssetRepository.idCabin,
        GameAssetRepository.idBoom,
        GameAssetRepository.idStick,
        GameAssetRepository.idBucket,
        GameAssetRepository.idCylinderBarrel,
        GameAssetRepository.idPistonRod,
      ];
      for (final id in componentIds) {
        final def = repo.getAsset(id);
        expect(def, isNotNull, reason: 'Missing component def: $id');
        expect(File(def!.targetAssetPath).existsSync(), isTrue,
            reason: 'Missing PNG on disk: ${def.targetAssetPath}');
        expect(AssetPathResolver.isValidPath(def.targetAssetPath), isTrue);
        expect(def.hasAlpha, isTrue);
      }

      final excavatorDef = repo.getAsset('excavator_full_illustration');
      expect(excavatorDef, isNotNull);
      expect(excavatorDef!.sourceFilename, 'excavator_custom_manual_name.png');
      expect(excavatorDef.width, 2315);
      expect(excavatorDef.height, 1262);
      expect(excavatorDef.hasAlpha, isTrue);
      expect(excavatorDef.isTemporaryVisual, isTrue);

      final backdropDef = repo.getAsset('construction_site_backdrop');
      expect(backdropDef, isNotNull);
      expect(backdropDef!.sourceFilename,
          'construction_site_panoramic_background_15.png');
      expect(backdropDef.width, 2752);
      expect(backdropDef.height, 1536);
      expect(backdropDef.hasAlpha, isFalse);

      expect(repo.totalEstimatedMemoryBytes, greaterThan(0));
    });

    test('Loads and validates Stage 13.3 component manifest and all 8 JSONs',
        () async {
      final manifestFile = File(GameAssetRepository.componentManifestAssetPath);
      expect(manifestFile.existsSync(), isTrue);

      final parsedManifest =
          ExcavatorComponentsManifest.parseJson(manifestFile.readAsStringSync());
      expect(parsedManifest.hasAllEightComponents, isTrue);
      expect(parsedManifest.allMetadataConsistent, isTrue);

      for (final comp in parsedManifest.components.values) {
        final indFile =
            File('assets/metadata/excavator_components/${comp.metadataFilename}');
        expect(indFile.existsSync(), isTrue);
        expect(comp.facingDirection, 'right');
        expect(comp.primaryPivot.isNormalizedWithinBounds, isTrue);
        expect(comp.primaryPivot.agreesWithDimensions(comp.width, comp.height),
            isTrue);
      }
    });

    test('Preloads all 8 sprites once cleanly with texture cache deduplication',
        () async {
      final repo = GameAssetRepository();
      final images = Images();
      final firstLoad = await repo.preloadAssets(images);
      expect(firstLoad.length, 363);

      final spriteSet = repo.getComponentSprites(images);
      expect(spriteSet.hasAllEightComponents, isTrue);
      expect(spriteSet.loadedComponentCount, 8);
      expect(spriteSet.missingComponentKeys, isEmpty);

      // Re-preloading reuses identical cached ui.Image instances
      final secondLoad = await repo.preloadAssets(images);
      expect(
        identical(
          firstLoad[GameAssetRepository.idBoom],
          secondLoad[GameAssetRepository.idBoom],
        ),
        isTrue,
      );
      images.clearCache();
    });

    test('Validates game_assets_manifest.json strictly without hardcoded count',
        () {
      final manifestFile = File('assets/metadata/game_assets_manifest.json');
      expect(manifestFile.existsSync(), isTrue);

      final jsonSource = manifestFile.readAsStringSync();
      final doc = GameManifestDocument.parseAndValidate(jsonSource);
      final parsed = GameAssetRepository.parseExportManifestJson(jsonSource);

      // Manifest-driven count & uniqueness checks (no hardcoded magic count)
      expect(doc.entries, isNotEmpty);
      expect(doc.hasCountMatch, isTrue);
      expect(parsed.length, doc.declaredCount);
      expect(doc.hasNoDuplicates, isTrue);

      final resolvedPaths = parsed.map((a) => a.targetAssetPath).toSet();
      expect(resolvedPaths.length, doc.entries.length);
      for (final def in parsed) {
        expect(def.targetAssetPath.startsWith('assets/'), isTrue);
        expect(AssetPathResolver.isValidPath(def.targetAssetPath), isTrue);
        expect(File(def.targetAssetPath).existsSync(), isTrue,
            reason: 'Missing manifest asset: ${def.targetAssetPath}');
      }
      expect(
        resolvedPaths.contains(
            'assets/images/excavator/excavator_custom_manual_name.png'),
        isTrue,
      );
    });

    test('Rejects invalid, traversal, duplicate or incomplete manifest entries',
        () {
      const badPathManifest = '''
      {
        "count": 1,
        "assets": [{
          "asset_id": 1,
          "path": "../outside/evil.png",
          "original_filename": "evil.png",
          "category": "other",
          "qa_tier": "clean",
          "width": 100,
          "height": 100,
          "md5": "abc",
          "status": "already_synced"
        }]
      }''';
      expect(
        () => GameAssetRepository.parseExportManifestJson(badPathManifest),
        throwsFormatException,
      );

      const dupIdManifest = '''
      {
        "count": 2,
        "assets": [
          {"asset_id": 10, "path": "assets/images/a.png", "original_filename": "a.png", "category": "other", "qa_tier": "clean", "width": 10, "height": 10, "md5": "1", "status": "already_synced"},
          {"asset_id": 10, "path": "assets/images/b.png", "original_filename": "b.png", "category": "other", "qa_tier": "clean", "width": 10, "height": 10, "md5": "2", "status": "already_synced"}
        ]
      }''';
      expect(
        () => GameAssetRepository.parseExportManifestJson(dupIdManifest),
        throwsFormatException,
      );

      const badTierManifest = '''
      {
        "count": 1,
        "assets": [
          {"asset_id": 5, "path": "assets/images/a.png", "original_filename": "a.png", "category": "other", "qa_tier": "corrupt", "width": 10, "height": 10, "md5": "1", "status": "already_synced"}
        ]
      }''';
      expect(
        () => GameAssetRepository.parseExportManifestJson(badTierManifest),
        throwsFormatException,
      );
    });

    test('Validates JSON and CSV manifest consistency across all records', () {
      final jsonDoc = GameManifestDocument.parseAndValidate(
        File('assets/metadata/game_assets_manifest.json').readAsStringSync(),
      );
      final csvRows = CsvManifestRow.parseCsv(
        File('assets/metadata/game_assets_manifest.csv').readAsStringSync(),
      );

      final report = JsonCsvConsistencyReport.compare(jsonDoc, csvRows);
      expect(report.jsonCount, jsonDoc.entries.length);
      expect(report.csvCount, jsonDoc.entries.length);
      expect(report.isConsistentAcrossSharedFields, isTrue,
          reason: 'JSON/CSV discrepancies: ${report.discrepancies}');
      // Document schema difference transparently (CSV stores relative_path & export_date, omits asset_id)
      expect(report.hasCsvAssetIdColumn, isFalse);
    });

    test(
        'Validates all 4 asset groups independently and audits untracked disk PNGs',
        () {
      // Group A: Main Game Manifest Assets
      final jsonDoc = GameManifestDocument.parseAndValidate(
        File('assets/metadata/game_assets_manifest.json').readAsStringSync(),
      );
      final groupAPaths = <String>{};
      for (final entry in jsonDoc.entries) {
        final file = File(entry.path);
        expect(file.existsSync(), isTrue);
        final struct = inspectPngStructure(file.readAsBytesSync());
        expect(struct.isValid, isTrue,
            reason: 'Corrupt PNG header in Group A ${entry.path}: ${struct.error}');
        expect(struct.width, greaterThan(0));
        expect(struct.height, greaterThan(0));
        groupAPaths.add(entry.path);
      }

      // Group B: Approved Stage 13.3 Modular Excavator Components
      final compManifest = ExcavatorComponentsManifest.parseJson(
        File(GameAssetRepository.componentManifestAssetPath).readAsStringSync(),
      );
      final groupBPaths = <String>{};
      for (final comp in compManifest.components.values) {
        final file = File(comp.flutterAssetPath);
        expect(file.existsSync(), isTrue);
        final struct = inspectPngStructure(file.readAsBytesSync());
        expect(struct.isValid, isTrue);
        expect(struct.width, comp.width);
        expect(struct.height, comp.height);
        groupBPaths.add(comp.flutterAssetPath);
      }
      expect(groupBPaths.length, compManifest.targetComponentOrder.length);

      // Group C: Top-level Excavator Illustrations (non-recursive assets/images/excavator/*.png)
      final excavatorTopPngs = Directory('assets/images/excavator')
          .listSync()
          .whereType<File>()
          .map((f) => f.path.replaceAll('\\', '/'))
          .where((p) => p.toLowerCase().endsWith('.png'))
          .toList()
        ..sort();
      expect(excavatorTopPngs.length, 2);
      for (final p in excavatorTopPngs) {
        expect(inspectPngStructure(File(p).readAsBytesSync()).isValid, isTrue);
      }

      // Group D: Spritesheets (assets/spritesheets/*.png)
      final spritesheetPngs = Directory('assets/spritesheets')
          .listSync()
          .whereType<File>()
          .map((f) => f.path.replaceAll('\\', '/'))
          .where((p) => p.toLowerCase().endsWith('.png'))
          .toList()
        ..sort();
      expect(spritesheetPngs.length, 3);
      for (final p in spritesheetPngs) {
        expect(inspectPngStructure(File(p).readAsBytesSync()).isValid, isTrue);
        expect(groupAPaths.contains(p), isTrue,
            reason: 'Expected spritesheet $p to be tracked in manifest');
      }

      // Group E: Approved Phase 17.6 Environment V2.1 Assets (162 files)
      final envTransferFile = File(
        'assets/metadata/environment/flutter_environment_v2_1_transfer_manifest.json',
      );
      expect(envTransferFile.existsSync(), isTrue);
      final envTransferDoc =
          jsonDecode(envTransferFile.readAsStringSync()) as Map<String, dynamic>;
      final envV21Paths = ((envTransferDoc['files'] as List<dynamic>)
              .cast<Map<String, dynamic>>())
          .map((e) => e['flutter_asset_path'] as String)
          .toSet();
      expect(envV21Paths.length, 162);

      // Audit untracked PNGs on disk without modifying or deleting anything
      final allDiskPngs = Directory('assets')
          .listSync(recursive: true)
          .whereType<File>()
          .map((f) => f.path.replaceAll('\\', '/'))
          .where((p) => p.toLowerCase().endsWith('.png'))
          .toList()
        ..sort();
      final outsideMainManifest =
          allDiskPngs.where((p) => !groupAPaths.contains(p)).toList();
      final outsideManifestAndComponents = outsideMainManifest
          .where((p) => !groupBPaths.contains(p))
          .where((p) => !envV21Paths.contains(p))
          .where((p) => !p.startsWith('assets/images/vehicles/'))
          .where((p) => !p.startsWith('assets/images/ui/map_icons/'))
          .toList();

      expect(outsideManifestAndComponents, [
        'assets/images/environment/Gemini_Generated_Image_3s83433s83433s83.png',
        'assets/images/environment/Gemini_Generated_Image_cm9zpfcm9zpfcm9z.png',
        'assets/images/excavator/Gemini_Generated_Image_1pjuvw1pjuvw1pju.png',
      ]);
    });

    test('Full PNG codec decode verification across all assets on disk',
        () async {
      final allDiskPngs = Directory('assets')
          .listSync(recursive: true)
          .whereType<File>()
          .where((f) => f.path.toLowerCase().endsWith('.png'))
          .toList();
      expect(allDiskPngs, isNotEmpty);

      for (final file in allDiskPngs) {
        final bytes = file.readAsBytesSync();
        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, greaterThan(0),
            reason: 'Zero width decode on ${file.path}');
        expect(frame.image.height, greaterThan(0),
            reason: 'Zero height decode on ${file.path}');
        frame.image.dispose();
        codec.dispose();
      }
    }, timeout: const Timeout(Duration(seconds: 120)));

    test('Handles missing assets safely without crashing', () async {
      final repo = GameAssetRepository(
        customManifest: {
          'missing_asset': const GameAssetDefinition(
            id: 'missing_asset',
            sourceFilename: 'does_not_exist.png',
            targetAssetPath: 'assets/images/excavator/does_not_exist.png',
            assetType: GameAssetType.excavatorComponent,
            width: 64,
            height: 64,
          ),
        },
      );
      final images = Images();

      final loaded = await repo.preloadAssets(images);
      expect(loaded, isEmpty);
      expect(repo.isLoaded(images, 'missing_asset'), isFalse);
      expect(repo.getImage(images, 'missing_asset'), isNull);
      expect(repo.isLoaded(images, 'non_existent_asset'), isFalse);
      expect(repo.getImage(images, 'non_existent_asset'), isNull);
    });

    test('Reports all eight isolated excavator parts available for full rigging',
        () {
      const status = GameAssetRepository.excavatorArtworkStatus;
      expect(status.hasCompleteVisual, isTrue);
      expect(status.isReadyForFullRigging, isTrue);
      expect(status.availablePartialParts.length, 8);
      expect(status.missingRequiredParts, isEmpty);
    });
  });

  group('Pivot Configuration & Kinematics Coordinate Tests', () {
    test('Converts normalized coordinates to component-local pixels accurately',
        () {
      const config = ExcavatorPivotConfig();
      final componentSize = Vector2(400, 218);

      final undercarriagePos =
          config.toLocalPixel(config.undercarriageCenter, componentSize);
      expect(undercarriagePos.x, 200.0);
      expect(undercarriagePos.y, 218.0);

      final cabinPos = config.toLocalPixel(config.cabinPivot, componentSize);
      expect(cabinPos.x, closeTo(140.0, 0.1));
      expect(cabinPos.y, closeTo(141.7, 0.1));

      final boomPos = config.toLocalPixel(config.boomBaseJoint, componentSize);
      expect(boomPos.x, closeTo(208.0, 0.1));
      expect(boomPos.y, closeTo(126.44, 0.1));
    });

    test('ExcavatorPivotConfig supports overrides via copyWith', () {
      const config = ExcavatorPivotConfig();
      final updated = config.copyWith(
        showDebugPivots: true,
        undercarriageCenter: const Point2D(0.4, 0.9),
      );

      expect(updated.showDebugPivots, isTrue);
      expect(updated.undercarriageCenter.x, 0.4);
      expect(updated.undercarriageCenter.y, 0.9);
      expect(config.showDebugPivots, isFalse);
    });
  });
}
