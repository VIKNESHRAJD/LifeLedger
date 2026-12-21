import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter/services.dart' show CachingAssetBundle, rootBundle;
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:vikneshrajd/about_page.dart';
import 'package:vikneshrajd/app_release.dart';

const manifest = '''
name: lifeledger
version: 9.12.3+75
lifeledger_release_note: "Short release note."
''';

class _TestBundle extends CachingAssetBundle {
  final String manifestText;
  _TestBundle(this.manifestText);

  @override
  Future<ByteData> load(String key) async =>
      ByteData.sublistView(Uint8List.fromList(utf8.encode(manifestText)));
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('release version is parsed, not hard-coded, without build number', () {
    final release = AppRelease.fromPubspec(manifest);
    expect(release.displayVersion, 'V9.12.3');
    expect(release.note, 'Short release note.');
    expect(
      AppRelease.fromPubspec(manifest.replaceAll('+75', '+76')).displayVersion,
      release.displayVersion,
    );
  });

  test('missing or conflicting metadata does not produce a stale version', () {
    expect(() => AppRelease.fromPubspec('name: test'), throwsFormatException);
    expect(
      () => AppRelease.fromPubspec('$manifest\nversion: 2.1.0+1'),
      throwsFormatException,
    );
    expect(
      () => AppRelease.fromPubspec(
        manifest.replaceAll('Short release note.', ''),
      ),
      throwsFormatException,
    );
  });

  test('bundled metadata equals actual project release metadata', () async {
    final actual = AppRelease.fromPubspec(
      File('pubspec.yaml').readAsStringSync(),
    );
    final bundled = AppRelease.fromPubspec(
      await rootBundle.loadString('pubspec.yaml'),
    );
    expect(bundled.displayVersion, actual.displayVersion);
    expect(bundled.note, actual.note);
  });

  for (final brightness in Brightness.values) {
    testWidgets(
      'About renders one version on small ${brightness.name} screen',
      (tester) async {
        tester.view.physicalSize = const Size(320, 640);
        tester.view.devicePixelRatio = 1;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData(brightness: brightness),
            builder: (context, child) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: const TextScaler.linear(1.5)),
              child: child!,
            ),
            home: DefaultAssetBundle(
              bundle: _TestBundle(manifest),
              child: const AboutPage(),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('V9.12.3'), findsOneWidget);
        expect(find.text('V9.12.3+75'), findsNothing);
        expect(find.text('Short release note.'), findsOneWidget);
        expect(tester.takeException(), isNull);
      },
    );
  }

  testWidgets('About does not guess the version if metadata is invalid', (
    tester,
  ) async {
    await tester.pumpWidget(
      MaterialApp(
        home: DefaultAssetBundle(
          bundle: _TestBundle('invalid'),
          child: const AboutPage(),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('app-version')), findsNothing);
    expect(find.text('Release information unavailable.'), findsOneWidget);
  });
}
