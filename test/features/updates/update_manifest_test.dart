import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:xml/xml.dart';

const _androidNs = 'http://schemas.android.com/apk/res/android';

String? _attr(XmlElement element, String name) =>
    element.getAttribute(name, namespaceUri: _androidNs);

void main() {
  group('Android update installer manifest & FileProvider', () {
    final manifest = XmlDocument.parse(
      File('android/app/src/main/AndroidManifest.xml').readAsStringSync(),
    ).rootElement;
    final application = manifest.getElement('application')!;

    test('declares REQUEST_INSTALL_PACKAGES permission', () {
      final permissions = manifest
          .findElements('uses-permission')
          .map((e) => _attr(e, 'name'))
          .toSet();
      expect(
        permissions,
        contains('android.permission.REQUEST_INSTALL_PACKAGES'),
      );
    });

    test(
      'configures non-exported FileProvider scoped to update_file_paths',
      () {
        final provider = application
            .findElements('provider')
            .singleWhere(
              (p) => _attr(p, 'name') == 'androidx.core.content.FileProvider',
            );
        expect(
          _attr(provider, 'authorities'),
          r'${applicationId}.update_file_provider',
        );
        expect(_attr(provider, 'exported'), 'false');
        expect(_attr(provider, 'grantUriPermissions'), 'true');

        final meta = provider.findElements('meta-data').single;
        expect(_attr(meta, 'name'), 'android.support.FILE_PROVIDER_PATHS');
        expect(_attr(meta, 'resource'), '@xml/update_file_paths');
      },
    );

    test('update_file_paths.xml exposes only cache-path updates/', () {
      final file = File('android/app/src/main/res/xml/update_file_paths.xml');
      expect(file.existsSync(), isTrue);
      final paths = XmlDocument.parse(file.readAsStringSync()).rootElement;
      final children = paths.childElements.toList();
      expect(children, hasLength(1));
      expect(children.single.localName, 'cache-path');
      expect(children.single.getAttribute('name'), 'updates');
      expect(children.single.getAttribute('path'), 'updates/');
    });
  });
}
