import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/release_checkout.dart';
import '../support/scratch_files.dart';

/// Android's release for Google Play (S638; ruddr_flutter/android/release.sh),
/// run on a scratch checkout with an upload key and a Firebase project of its
/// own, never yours, whose flutter is a stand-in that says what it was asked.
/// The changelog it reads, the bundles it checks and their signatures are
/// real: where there's no Android SDK, whose tools make and read a bundle,
/// those tests are skipped.
void main() {
  group('Given a keys folder with everything but google-services.json,', () {
    late String root;

    setUpAll(() async {
      root = await _checkout('android-release-no-push', flutter: 'exit 0\n');
      await writeFiles('$root/keys', {
        'upload.jks': 'made up',
        'upload.properties': 'made up',
      });
      await _run('chmod', ['700', '$root/keys']);
    });

    group('when the release runs,', () {
      late ProcessResult released;

      setUpAll(() async {
        released = await _release(root, version: '1.0.0');
      });

      test('then it is refused, naming that file.', () {
        expect(
          (released.exitCode, released.stderr),
          (
            1,
            'release.sh: $root/keys lacks google-services.json; nothing changed.\n',
          ),
        );
      });

      test('then it made no folder and no build.', () {
        expect(_made(root), (folder: false, build: false));
      });
    });
  });

  group('Given a keys folder that others can read,', () {
    late String root;

    setUp(() async {
      root = await _checkout('android-release-open-keys', flutter: 'exit 0\n');
      await _madeUpKeys(root);
      await _run('chmod', ['755', '$root/keys']);
    });

    test(
      'when the release runs, '
      'then it is refused, saying how to close the folder.',
      () async {
        final released = await _release(root, version: '1.0.0');

        expect(
          (released.exitCode, released.stderr),
          (
            1,
            'release.sh: others can read $root/keys: chmod 700 it; nothing changed.\n',
          ),
        );
      },
    );
  });

  group("Given a checkout whose changelog's newest release is 1.0.0,", () {
    group('when the release runs with a server named to the build,', () {
      late String root;
      late ProcessResult released;

      setUpAll(() async {
        root = await _checkout('android-release-server', flutter: 'exit 0\n');
        await _madeUpKeys(root);
        released = await _release(
          root,
          version: '1.0.0',
          more: ['--dart-define=RUDDR_SERVER=http://atlas.example:8740'],
        );
      });

      test("then it is refused, as a store's build names none.", () {
        expect(
          (released.exitCode, released.stderr),
          (
            1,
            "release.sh: a store's build names no server; nothing changed.\n",
          ),
        );
      });

      test('then it made no folder and no build.', () {
        expect(_made(root), (folder: false, build: false));
      });
    });

    group('when the release runs for version 1.1.0,', () {
      late String root;
      late ProcessResult released;

      setUpAll(() async {
        root = await _checkout('android-release-older', flutter: 'exit 0\n');
        await _madeUpKeys(root);
        released = await _release(root, version: '1.1.0');
      });

      test('then it fails at its changes step, naming both versions.', () {
        expect(
          (released.exitCode, textAt('$root/out/failed')),
          (1, "changes: the changelog's newest release is 1.0.0, not 1.1.0\n"),
        );
      });

      test('then nothing was built.', () {
        expect(_made(root), (folder: true, build: false));
      });
    });

    group('when the release runs, and its build fails,', () {
      late String root;
      late ProcessResult released;

      setUpAll(() async {
        root = await _checkout(
          'android-release-build-fails',
          flutter: 'exit 1\n',
        );
        await _madeUpKeys(root);
        released = await _release(root, version: '1.0.0');
      });

      test('then it fails at its build step, saying so.', () {
        expect(
          (released.exitCode, textAt('$root/out/failed')),
          (1, 'build: flutter build appbundle failed\n'),
        );
      });

      test(
        'then flutter built the bundle as 1.0.0, numbered as the checkout\'s second commit, and told the app both and that commit.',
        () {
          expect(
            textAt('$root/flutter-ran'),
            'build appbundle --release --build-name=1.0.0 --build-number=2'
            ' --dart-define=RUDDR_VERSION=1.0.0'
            ' --dart-define=RUDDR_BUILD_NUMBER=2'
            ' --dart-define=RUDDR_BUILD=${headOf('$root/checkout')}\n',
          );
        },
      );

      test("then the build had the run's own keys.", () {
        expect(
          textAt('$root/keys-at-build'),
          '$root/keys/upload.jks $root/keys/google-services.json\n',
        );
      });

      test(
        "then the app carried the release's one line, and no install's.",
        () {
          final changes = jsonDecode(textAt('$root/changes-at-build')!) as List;

          expect(
            [for (final change in changes) (change as Map)['text']],
            ["Draws atlas's maps."],
          );
        },
      );

      test('then there is neither Ruddr.aab nor done.', () {
        expect(_handedOut(root), (aab: false, done: false));
      });
    });

    group('when the release runs with a build number of its own, 2600,', () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'android-release-own-number',
          flutter: 'exit 1\n',
        );
        await _madeUpKeys(root);
        await _release(root, version: '1.0.0', more: ['--build-number=2600']);
      });

      test('then the build and the app take that number.', () {
        expect(
          textAt('$root/flutter-ran'),
          'build appbundle --release --build-name=1.0.0 --build-number=2600'
          ' --dart-define=RUDDR_VERSION=1.0.0'
          ' --dart-define=RUDDR_BUILD_NUMBER=2600'
          ' --dart-define=RUDDR_BUILD=${headOf('$root/checkout')}\n',
        );
      });
    });
  });

  group(
    'Given a build whose bundle is signed and named as Google Play takes it,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'android-release-ends-well',
          flutter: _bundles(),
        );
        await _makeKey('$root/keys');
      });

      group('when the release runs,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root, version: '1.0.0', sdk: _sdk!);
        });

        test('then it ends well, with Ruddr.aab and its digest in done.', () {
          final digest = Process.runSync('shasum', [
            '-a',
            '256',
            '$root/out/Ruddr.aab',
          ]).stdout.toString().split(' ').first;

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              textAt('$root/out/done'),
            ),
            (0, null, '$digest  Ruddr.aab\n'),
          );
        });

        test("then it printed nothing of the key's.", () {
          final password = RegExp(
            r'^storePassword=(.*)$',
            multiLine: true,
          ).firstMatch(textAt('$root/keys/upload.properties')!)![1]!;

          expect(
            '${released.stdout}${released.stderr}',
            isNot(contains(password)),
          );
        });
      });
    },
    skip: _noSdk,
  );

  group(
    'Given a build whose bundle is numbered 1, open to a debugger, with no settings of a push,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'android-release-number',
          flutter: _bundles(number: '1', debuggable: true, push: false),
        );
        await _makeKey('$root/keys');
      });

      test(
        'when the release runs, '
        'then it fails at its check step, naming all three.',
        () async {
          final released = await _release(root, version: '1.0.0', sdk: _sdk!);

          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (
              1,
              "check: its build number is 1, not 2; it's open to a debugger; it has no push's settings\n",
            ),
          );
        },
      );
    },
    skip: _noSdk,
  );

  group(
    'Given a build whose bundle is signed by another key,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'android-release-other-key',
          flutter: _bundles(signer: r'$ROOT/other/upload.jks'),
        );
        await _makeKey('$root/keys');
        await _makeKey('$root/other');
      });

      test(
        'when the release runs, '
        'then it fails at its check step, handing out nothing.',
        () async {
          final released = await _release(root, version: '1.0.0', sdk: _sdk!);

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              _handedOut(root),
            ),
            (
              1,
              'check: not signed by the upload key\n',
              (aab: false, done: false),
            ),
          );
        },
      );
    },
    skip: _noSdk,
  );

  group(
    'Given a build whose bundle is not signed,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'android-release-unsigned',
          flutter: _bundles(signer: null),
        );
        await _makeKey('$root/keys');
      });

      test(
        'when the release runs, '
        'then it fails at its check step, saying so.',
        () async {
          final released = await _release(root, version: '1.0.0', sdk: _sdk!);

          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (
              1,
              "check: its signature doesn't verify; not signed by the upload key\n",
            ),
          );
        },
      );
    },
    skip: _noSdk,
  );

  group(
    'Given a build whose code holds the address http://atlas.example:8740,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'android-release-names-server',
          flutter: _bundles(code: 'made up, http://atlas.example:8740'),
        );
        await _makeKey('$root/keys');
      });

      test(
        'when the release runs, '
        'then it fails at its check step, saying it names a server and not which.',
        () async {
          final released = await _release(root, version: '1.0.0', sdk: _sdk!);

          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (1, 'check: it names a server\n'),
          );
        },
      );
    },
    skip: _noSdk,
  );

  group(
    "Given a checkout that pins Flutter 9.9.9, which fvm hasn't, and 3.0.0 on PATH,",
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'android-release-other-flutter',
          flutter: 'exit 0\n',
        );
        await _madeUpKeys(root);
        await writeFiles(
          root,
          {
            'checkout/.fvmrc': '{\n  "flutter": "9.9.9"\n}\n',
            'tools/flutter': flutterOf('3.0.0', root: root),
          },
          runnable: {'tools/flutter'},
        );
      });

      test(
        'when 1.0.0 is released, '
        'then it fails at its changes step, naming both versions, with nothing built.',
        () async {
          final released = await _release(root, version: '1.0.0');

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              File('$root/flutter-ran').existsSync(),
            ),
            (
              1,
              "changes: it builds with Flutter 9.9.9 alone, which fvm hasn't, "
                  "and PATH's is 3.0.0: run fvm install 9.9.9\n",
              false,
            ),
          );
        },
      );
    },
  );
}

/// The Android SDK of this machine; null where there's none.
final String? _sdk = switch (Platform.environment['ANDROID_HOME']) {
  final home? when Directory('$home/build-tools').existsSync() => home,
  _ => null,
};

/// Why a test that makes a bundle is skipped, or false.
final Object _noSdk = _sdk == null
    ? 'needs the Android SDK that ANDROID_HOME names'
    : false;

/// A scratch folder, named for [prefix], with `checkout`, whose changelog's
/// newest release is 1.0.0 ([cutRelease]), and Android's scripts as they are
/// here, as release.sh reaches them; and `tools`, whose flutter says what it
/// was asked, in `flutter-ran`, with the keys it was given and the changes
/// the app carries, then runs [flutter], a script, in the app's folder.
Future<String> _checkout(String prefix, {required String flutter}) async {
  final root = await Directory(await newScratch(prefix)).resolveSymbolicLinks();
  const scripts = [
    'ruddr_flutter/android/release.sh',
    'ruddr_flutter/android/check_bundle.sh',
    'ruddr_flutter/android/upload_key.sh',
    'ruddr_flutter/tool/release_steps.sh',
  ];
  await writeFiles(
    root,
    {
      for (final path in scripts)
        'checkout/$path': await File('../$path').readAsString(),
      'checkout/ruddr_flutter/assets/.keep': '',
      'sdk/build-tools/.keep': '',
      'tools/flutter':
          '#!/bin/sh\n'
          'ROOT="$root"\n'
          'echo "\$*" > "\$ROOT/flutter-ran"\n'
          'echo "\$RUDDR_UPLOAD_KEY \$RUDDR_GOOGLE_SERVICES" > "\$ROOT/keys-at-build"\n'
          'cp assets/changes.json "\$ROOT/changes-at-build"\n'
          '$flutter',
    },
    runnable: {
      for (final path in scripts) 'checkout/$path',
      'tools/flutter',
    },
  );
  await cutRelease('$root/checkout', version: '1.0.0', tools: '$root/tools');
  return root;
}

/// Files under the names release.sh takes [root]'s keys by, which open
/// nothing: for a run that never reaches its check.
Future<void> _madeUpKeys(String root) async {
  await writeFiles('$root/keys', {
    'upload.jks': 'made up',
    'upload.properties': 'made up',
    'google-services.json': 'made up',
  });
  await _run('chmod', ['700', '$root/keys']);
}

/// A new upload key in [folder], as upload_key.sh makes it, and a made-up
/// google-services.json.
Future<void> _makeKey(String folder) async {
  await _run('../ruddr_flutter/android/upload_key.sh', ['$folder/upload.jks']);
  await writeFiles(folder, {'google-services.json': 'made up'});
  await _run('chmod', ['700', folder]);
}

/// A build that makes version 1.0.0's bundle where flutter does, with the
/// SDK's own aapt2: its build [number], 2 as the checkout's commit counts;
/// whether it's [debuggable] and has a [push]'s settings; its app's [code];
/// and the key that signs it, [signer], the one the build was given unless
/// it names another, or null for no signature.
String _bundles({
  String number = '2',
  bool debuggable = false,
  bool push = true,
  String code = 'made up',
  String? signer = r'$RUDDR_UPLOAD_KEY',
}) =>
    '''
set -e
newest() { ls "\$1" | sort -V | tail -n 1; }
aapt2="\$ANDROID_HOME/build-tools/\$(newest "\$ANDROID_HOME/build-tools")/aapt2"
platform="\$ANDROID_HOME/platforms/\$(newest "\$ANDROID_HOME/platforms")/android.jar"
bundle=\$PWD/build/app/outputs/bundle/release/app-release.aab
work=\$PWD/build/work
mkdir -p "\$(dirname "\$bundle")" "\$work/res/values" "\$work/base/manifest" "\$work/base/lib/arm64-v8a"
cd "\$work"
cat > AndroidManifest.xml << 'XML'
<manifest xmlns:android="http://schemas.android.com/apk/res/android" package="sh.ruddr.app" android:versionCode="$number" android:versionName="1.0.0">
  <application android:label="@string/label" android:debuggable="$debuggable"/>
</manifest>
XML
cat > res/values/strings.xml << 'XML'
<resources><string name="label">Ruddr</string>${push ? '<string name="google_app_id">1:111122223333:android:atlas0001</string>' : ''}</resources>
XML
"\$aapt2" compile -o strings.zip --dir res
"\$aapt2" link --proto-format -o app.apk -I "\$platform" --manifest AndroidManifest.xml strings.zip
unzip -q app.apk -d apk
mv apk/AndroidManifest.xml base/manifest/
mv apk/resources.pb base/
printf '%s' '$code' > base/lib/arm64-v8a/libapp.so
zip -q -r "\$bundle" base
${signer == null ? '' : '''
key="$signer"
password=\$(sed -n 's/^storePassword=//p' "\${key%.jks}.properties")
PASSWORD=\$password jarsigner -keystore "\$key" -storepass:env PASSWORD "\$bundle" upload > /dev/null 2>&1
'''}''';

/// Whether [root]'s release made its folder, and whether it built.
({bool folder, bool build}) _made(String root) => (
  folder: Directory('$root/out').existsSync(),
  build: File('$root/flutter-ran').existsSync(),
);

/// Whether [root]'s release handed out the bundle, and said so.
({bool aab, bool done}) _handedOut(String root) => (
  aab: File('$root/out/Ruddr.aab').existsSync(),
  done: File('$root/out/done').existsSync(),
);

/// Runs [root]'s release.sh for [version] with [more] arguments, its keys
/// `<root>/keys` and its folder `<root>/out`, its flutter the stand-in, and
/// its Android SDK [sdk], or an empty one.
Future<ProcessResult> _release(
  String root, {
  required String version,
  List<String> more = const [],
  String? sdk,
}) => Process.run(
  '$root/checkout/ruddr_flutter/android/release.sh',
  ['$root/keys', '$root/out', '--build-name=$version', ...more],
  environment: {
    'PATH': '$root/tools:${Platform.environment['PATH']}',
    'HOME': root,
    'ANDROID_HOME': sdk ?? '$root/sdk',
  },
  includeParentEnvironment: false,
);

/// Runs [executable] with [arguments], failing the setup when it fails.
Future<void> _run(String executable, List<String> arguments) async {
  final ran = await Process.run(executable, arguments);
  if (ran.exitCode != 0) {
    throw StateError('$executable ${arguments.join(' ')}: ${ran.stderr}');
  }
}
