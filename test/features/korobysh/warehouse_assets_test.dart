import 'dart:typed_data';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'The client bundles the warehouse and viewer for local rendering',
    () async {
      const root = 'assets/korobysh';
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      expect(
        manifest.listAssets(),
        containsAll([
          '$root/THREE-LICENSE.txt',
          '$root/catalog.webp',
          '$root/zones.webp',
          '$root/hud.webp',
          for (final model in ['warehouse', 'dragon', 'visit', 'helped'])
            '$root/$model.png',
        ]),
      );
      for (final model in ['warehouse', 'dragon', 'visit']) {
        final bytes = await rootBundle.load('$root/$model.glb');
        expect(bytes.getUint32(0), 0x676c5446);
        expect(bytes.getUint32(8, Endian.little), bytes.lengthInBytes);
      }
      for (final name in ['stage', 'viewer']) {
        final page = await rootBundle.loadString('$root/$name.html');
        expect(page.contains('/*KOROBYSH_BOOT*/'), isTrue);
        expect(page.contains('Content-Security-Policy'), isTrue);
        expect(page.contains('127.0.0.1'), isFalse);
        expect(page.contains('localhost:'), isFalse);
        expect(page.contains('<script type="importmap">'), isFalse);
      }
    },
  );
}
