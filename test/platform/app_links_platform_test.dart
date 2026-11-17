// Abrir la app al tocar el enlace de la frecu (corte C2): Android e iOS
// asocian `join.frecu.app` a la app.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

File _findFile(String relativePath) {
  final file = File(relativePath);
  if (file.existsSync()) return file;
  final parentRelative = File('../$relativePath');
  if (parentRelative.existsSync()) return parentRelative;
  return file;
}

String _read(String path) => _findFile(path).readAsStringSync();

void main() {
  group('Android', () {
    final manifest = _read('android/app/src/main/AndroidManifest.xml');

    test('AC1: MainActivity abre los enlaces https de join.frecu.app con '
        'App Links verificados, aparte de los de frecu://join', () {
      final activity = RegExp(
        r'<activity\s+android:name="\.MainActivity"[\s\S]*?</activity>',
      ).firstMatch(manifest)?.group(0);
      expect(activity, isNotNull);

      final verified = RegExp(
        r'<intent-filter\s+android:autoVerify="true"\s*>([\s\S]*?)'
        '</intent-filter>',
      ).allMatches(manifest).toList();
      expect(verified, hasLength(1));
      final filter = verified.single.group(0)!;
      expect(activity, contains(filter));

      final body = verified.single.group(1)!;
      expect(
        body,
        contains('<action android:name="android.intent.action.VIEW" />'),
      );
      for (final category in ['DEFAULT', 'BROWSABLE']) {
        expect(
          body,
          contains(
            '<category android:name="android.intent.category.$category" />',
          ),
        );
      }
      expect(body, contains('android:scheme="https"'));
      expect(body, contains('android:host="join.frecu.app"'));
      expect(body, contains('android:pathPrefix="/j/"'));
      expect(body, contains('android:pathPattern="/......"'));
      // autoVerify solo admite http y https: frecu://join va en su filtro.
      expect(body, isNot(contains('android:scheme="frecu"')));
      expect(body, isNot(contains('android:scheme="http"')));

      // Los de frecu://join (VIEW y NDEF_DISCOVERED) siguen en la actividad.
      expect(
        RegExp('android:scheme="frecu" android:host="join"')
            .allMatches(activity!),
        hasLength(2),
      );
      expect(
        activity,
        contains(
          '<action android:name="android.nfc.action.NDEF_DISCOVERED" />',
        ),
      );
    });
  });

  group('iOS', () {
    test('AC2: Runner.entitlements asocia join.frecu.app con Associated '
        'Domains, junto a Hotspot Configuration y NFC', () {
      final entitlements = _read('ios/Runner/Runner.entitlements')
          .replaceAll(RegExp(r'\s+'), '');
      final project = _read('ios/Runner.xcodeproj/project.pbxproj');

      expect(
        entitlements,
        contains(
          '<key>com.apple.developer.associated-domains</key>'
          '<array><string>applinks:join.frecu.app</string></array>',
        ),
      );
      expect(
        entitlements,
        contains(
          '<key>com.apple.developer.networking.HotspotConfiguration</key>',
        ),
      );
      expect(
        entitlements,
        contains('<key>com.apple.developer.nfc.readersession.formats</key>'),
      );
      // Debug, Release y Profile usan los mismos derechos.
      expect(
        'CODE_SIGN_ENTITLEMENTS = Runner/Runner.entitlements;'.allMatches(
          project,
        ),
        hasLength(3),
      );
    });
  });
}
