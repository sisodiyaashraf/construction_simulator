import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const root = 'assets/images/vehicles/cement_mixer_truck_v1_2';

  group('Phase 17.8 — Cement Mixer Truck V1.2 Transfer & Integrity Audit', () {
    test('39/39 components, manifests, and metadata exist with exact dimensions and no extra previews/reports', () async {
      final transferManFile = File('$root/manifests/flutter_transfer_manifest.json');
      final integrityManFile = File('$root/manifests/v1_2_sha256_integrity_manifest.json');
      final pkgManFile = File('$root/manifests/cement_mixer_package_manifest.json');
      final compMetaFile = File('$root/metadata/cement_mixer_component_manifest.json');
      final connMetaFile = File('$root/metadata/cement_mixer_connections_and_pivots.json');

      expect(transferManFile.existsSync(), isTrue);
      expect(integrityManFile.existsSync(), isTrue);
      expect(pkgManFile.existsSync(), isTrue);
      expect(compMetaFile.existsSync(), isTrue);
      expect(connMetaFile.existsSync(), isTrue);

      // Ensure previews, reports, and master were NOT transferred
      expect(Directory('$root/previews').existsSync(), isFalse);
      expect(Directory('$root/reports').existsSync(), isFalse);
      expect(Directory('$root/master').existsSync(), isFalse);

      final transferDoc =
          jsonDecode(transferManFile.readAsStringSync()) as Map<String, dynamic>;
      expect(transferDoc['expected_count'], 39);
      expect(transferDoc['transferred_count'], 39);
      expect(transferDoc['hash_verified_count'], 39);
      expect(transferDoc['all_sha256_matched'], isTrue);

      final components =
          (transferDoc['components'] as List<dynamic>).cast<Map<String, dynamic>>();
      expect(components.length, 39);

      final seenIds = <String>{};
      final seenFiles = <String>{};
      for (final c in components) {
        final id = c['component_id'] as String;
        final fn = c['filename'] as String;
        final path = c['destination_path'] as String;
        final w = c['width'] as int;
        final h = c['height'] as int;
        final bytesLen = c['bytes'] as int;

        expect(seenIds.add(id), isTrue, reason: 'Duplicate component_id $id');
        expect(seenFiles.add(fn), isTrue, reason: 'Duplicate filename $fn');

        final file = File(path);
        expect(file.existsSync(), isTrue, reason: 'Missing $path');
        final bytes = await file.readAsBytes();
        expect(bytes.length, bytesLen, reason: 'Size mismatch for $fn');

        final codec = await ui.instantiateImageCodec(bytes);
        final frame = await codec.getNextFrame();
        expect(frame.image.width, w, reason: 'Width mismatch for $fn');
        expect(frame.image.height, h, reason: 'Height mismatch for $fn');
        frame.image.dispose();
        codec.dispose();
      }

      // Drum & key articulated components are present and independently addressable
      expect(seenIds, contains('cmx_mixing_drum'));
      expect(seenIds, contains('cmx_chassis_frame'));
      expect(seenIds, contains('cmx_cabin_body'));
      expect(seenIds, contains('cmx_loading_hopper'));
      expect(seenIds, contains('cmx_discharge_chute_main'));
      expect(seenIds, contains('cmx_discharge_chute_extension'));
      expect(seenIds, contains('cmx_chute_hydraulic_barrel'));
      expect(seenIds, contains('cmx_chute_hydraulic_piston'));
    });
  });
}
