import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/android_builds.dart';
import '../support/programs.dart';

// android/upload_key.sh (A377), which makes the upload key that signs what
// goes up to Google Play, its passwords in the .properties beside it: run
// in a scratch home, never yours. With the phone's tests, which the CI's
// app part runs (tool/ci/app.sh), as test/android's Gradle builds don't.

void main() {
  group('Given no key at the path upload_key.sh is given,', () {
    late String home;

    setUpAll(() async {
      home = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(home).delete(recursive: true));
    });

    group('when it makes the key,', () {
      late String key;
      late String properties;
      late Ran made;
      late Map<String, String> written;
      late Ran listed;

      setUpAll(() async {
        key = '$home/keys/upload.jks';
        properties = '$home/keys/upload.properties';
        made = await runUploadKey(home: home, arguments: [key], named: null);
        written = propertiesOf(properties);
        listed = await listedKey(key);
      });

      test('then it exits 0, naming the key and its properties.', () {
        expect(
          (made.exit, made.output),
          (0, 'made: $key, its passwords in $properties\n'),
        );
      });

      test('then the key and its properties are open to you alone.', () {
        expect(
          [
            FileStat.statSync(key).modeString(),
            FileStat.statSync(properties).modeString(),
          ],
          ['rw-------', 'rw-------'],
        );
      });

      test('then its output holds none of the password.', () {
        expect(made.output, isNot(contains(written['storePassword'])));
      });

      test(
        "then its properties' password opens the key, as the upload alias's private key.",
        () {
          expect(listed.exit, 0);
          expect(
            listed.output,
            matches(RegExp(r'^upload, .*, PrivateKeyEntry,', multiLine: true)),
          );
        },
      );
    });
  });

  group('Given a home with no key at either of two paths,', () {
    late String home;

    setUpAll(() async {
      home = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(home).delete(recursive: true));
    });

    group('when upload_key.sh makes a key at each,', () {
      late List<Map<String, String>> written;

      setUpAll(() async {
        for (final name in ['first', 'second']) {
          await runUploadKey(
            home: home,
            arguments: ['$home/$name/upload.jks'],
            named: null,
          );
        }
        written = [
          propertiesOf('$home/first/upload.properties'),
          propertiesOf('$home/second/upload.properties'),
        ];
      });

      test('then their passwords differ, each drawn at random.', () {
        expect(
          written.first['storePassword'],
          allOf(hasLength(32), isNot(written.last['storePassword'])),
        );
      });
    });
  });

  group('Given a home with no key, and no RUDDR_UPLOAD_KEY,', () {
    late String home;

    setUp(() async {
      home = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(home).delete(recursive: true));
    });

    test(
      'when upload_key.sh runs with no key named, '
      "then it makes the home's .config/ruddr/upload.jks and its upload.properties.",
      () async {
        final made = await runUploadKey(
          home: home,
          arguments: const [],
          named: null,
        );

        expect(made.exit, 0);
        expect(
          [
            for (final file in Directory('$home/.config/ruddr').listSync())
              file.uri.pathSegments.last,
          ]..sort(),
          ['upload.jks', 'upload.properties'],
        );
      },
    );
  });

  group("Given RUDDR_UPLOAD_KEY naming a key that isn't there,", () {
    late String home;
    late String named;

    setUp(() async {
      home = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(home).delete(recursive: true));
      named = '$home/named/play.jks';
    });

    test(
      'when upload_key.sh runs with no key named, '
      'then it makes that key, and its play.properties beside it, and nothing in the home.',
      () async {
        final made = await runUploadKey(
          home: home,
          arguments: const [],
          named: named,
        );

        expect(
          (
            made.exit,
            File(named).existsSync(),
            File('$home/named/play.properties').existsSync(),
            Directory('$home/.config').existsSync(),
          ),
          (0, true, true, false),
        );
      },
    );
  });

  group('Given a key already made by upload_key.sh,', () {
    late String home;
    late String key;
    late List<List<int>> before;

    setUp(() async {
      home = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(home).delete(recursive: true));
      key = '$home/upload.jks';
      await runUploadKey(home: home, arguments: [key], named: null);
      before = [
        File(key).readAsBytesSync(),
        File('$home/upload.properties').readAsBytesSync(),
      ];
    });

    test(
      'when upload_key.sh is run again for it, '
      'then it exits 1, saying so, and keeps the key and its properties as they were.',
      () async {
        final again = await runUploadKey(
          home: home,
          arguments: [key],
          named: null,
        );

        expect(again.exit, 1);
        expect(
          again.output,
          startsWith('kept: $key or $home/upload.properties is there already'),
        );
        expect([
          File(key).readAsBytesSync(),
          File('$home/upload.properties').readAsBytesSync(),
        ], before);
      },
    );
  });

  group("Given a path that isn't a .jks keystore,", () {
    late String home;

    setUp(() async {
      home = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(home).delete(recursive: true));
    });

    test('when upload_key.sh is given it, '
        'then it exits 2, saying so, and makes nothing.', () async {
      final refused = await runUploadKey(
        home: home,
        arguments: ['$home/upload.p12'],
        named: null,
      );

      expect(
        (refused.exit, refused.output),
        (2, "refused: $home/upload.p12 isn't a .jks keystore\n"),
      );
      expect(Directory(home).listSync(), isEmpty);
    });
  });

  group('Given a key named by a relative path, keys/atlas.jks,', () {
    late String home;

    setUp(() async {
      home = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(home).delete(recursive: true));
    });

    test(
      'when upload_key.sh is given it, '
      "then it exits 2, saying it isn't a whole path, and makes nothing.",
      () async {
        final refused = await runUploadKey(
          home: home,
          arguments: const ['keys/atlas.jks'],
          named: null,
        );

        expect(
          (refused.exit, refused.output),
          (
            2,
            "refused: keys/atlas.jks isn't a whole path: name the keystore from /, "
                'as the Android build reads it\n',
          ),
        );
        expect(File('keys/atlas.jks').existsSync(), isFalse);
      },
    );

    test(
      'when RUDDR_UPLOAD_KEY names it and upload_key.sh runs with no key named, '
      "then it exits 2, saying it isn't a whole path, and makes nothing.",
      () async {
        final refused = await runUploadKey(
          home: home,
          arguments: const [],
          named: 'keys/atlas.jks',
        );

        expect(
          (refused.exit, refused.output),
          (
            2,
            "refused: keys/atlas.jks isn't a whole path: name the keystore from /, "
                'as the Android build reads it\n',
          ),
        );
        expect(File('keys/atlas.jks').existsSync(), isFalse);
      },
    );
  });

  group('Given a git checkout with no ignore rules,', () {
    late String checkout;

    setUp(() async {
      checkout = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(checkout).delete(recursive: true));
      await runProgram('git', ['init', '-q', checkout]);
    });

    test(
      'when upload_key.sh is given a key in it, '
      "then it exits 2, saying git doesn't ignore the key, and makes nothing.",
      () async {
        final refused = await runUploadKey(
          home: checkout,
          arguments: ['$checkout/android/app/.release/atlas.jks'],
          named: null,
        );

        expect(
          (refused.exit, refused.output),
          (
            2,
            'refused: $checkout/android/app/.release/atlas.jks is in a git checkout '
                "that doesn't ignore it: make the key outside it\n",
          ),
        );
        expect(Directory('$checkout/android').existsSync(), isFalse);
      },
    );
  });

  group('Given a git checkout that ignores the .jks keystores alone,', () {
    late String checkout;

    setUp(() async {
      checkout = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(checkout).delete(recursive: true));
      await runProgram('git', ['init', '-q', checkout]);
      File('$checkout/.gitignore').writeAsStringSync('*.jks\n');
    });

    test(
      'when upload_key.sh is given a key in it, '
      "then it exits 2, saying git doesn't ignore the key's properties, and makes nothing.",
      () async {
        final refused = await runUploadKey(
          home: checkout,
          arguments: ['$checkout/keys/atlas.jks'],
          named: null,
        );

        expect(
          (refused.exit, refused.output),
          (
            2,
            'refused: $checkout/keys/atlas.properties is in a git checkout '
                "that doesn't ignore it: make the key outside it\n",
          ),
        );
        expect(Directory('$checkout/keys').existsSync(), isFalse);
      },
    );
  });

  group('Given a git checkout that ignores its keys folder,', () {
    late String checkout;

    setUp(() async {
      checkout = (await Directory.systemTemp.createTemp('upload-key.')).path;
      addTearDown(() => Directory(checkout).delete(recursive: true));
      await runProgram('git', ['init', '-q', checkout]);
      File('$checkout/.gitignore').writeAsStringSync('keys/\n');
    });

    test('when upload_key.sh is given a key in that folder, '
        'then it makes the key and its properties there.', () async {
      final made = await runUploadKey(
        home: checkout,
        arguments: ['$checkout/keys/atlas.jks'],
        named: null,
      );

      expect(made.exit, 0);
      expect(
        [
          for (final file in Directory('$checkout/keys').listSync())
            file.uri.pathSegments.last,
        ]..sort(),
        ['atlas.jks', 'atlas.properties'],
      );
    });
  });
}
