import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/release_checkout.dart';
import '../support/scratch_files.dart';

/// Linux's app for a download (S585, S651; ruddr_flutter/linux/release.sh):
/// which version it's of and whose changes it carries, for a release and for
/// none, and the WebKit that draws its pages (A485). Its changelog is real; its flutter is a stand-in that says what it
/// was asked and builds an app of the changes alone, and its objdump one that
/// says the app asks for Ubuntu 22.04's C library.
void main() {
  group(
    'Given a checkout whose changelog\'s newest release is 1.0.0, with a fix that landed since, "Opens tide.", not in it yet,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout('linux-release', release: '1.0.0');
        await writeFiles('$root/checkout', {
          'changelog.d/20261224080000-L80.md': '- fix: Opens tide.\n',
        });
      });

      group('when 1.0.0 is released,', () {
        late ProcessResult released;

        setUp(() async {
          released = await _release(root, version: '1.0.0');
        });

        test(
          "then its archive holds an app with the release's one line alone.",
          () {
            expect(
              [released.exitCode, _changesIn('$root/out/$_archive')],
              [
                0,
                ["Draws atlas's maps."],
              ],
            );
          },
        );

        test(
          "then flutter built it as 1.0.0, numbered as the checkout's second commit, and told it both and that commit.",
          () {
            expect(
              textAt('$root/flutter-ran'),
              'build linux --release --build-name=1.0.0 --build-number=2'
              ' --dart-define=RUDDR_BUILD=${headOf('$root/checkout')}'
              ' --dart-define=RUDDR_VERSION=1.0.0'
              ' --dart-define=RUDDR_BUILD_NUMBER=2\n',
            );
          },
        );
      });

      test(
        'when 1.1.0 is released, '
        "then no archive is made, as the changelog's newest is 1.0.0.",
        () async {
          final released = await _release(root, version: '1.1.0');

          expect(
            (
              released.exitCode,
              released.stderr,
              File('$root/flutter-ran').existsSync(),
              File('$root/out/$_archive').existsSync(),
            ),
            (
              1,
              "release.sh: the changelog's newest release is 1.0.0, not "
                  '1.1.0; no archive was made.\n',
              false,
              false,
            ),
          );
        },
      );

      test(
        'when it runs for no release, '
        'then its archive holds an app with what landed, and no line of the release.',
        () async {
          final released = await _release(root);

          expect(
            [released.exitCode, _changesIn('$root/out/$_archive')],
            [
              0,
              ['Opens tide.'],
            ],
          );
        },
      );
    },
  );

  group('Given a checkout with no WebKit staged,', () {
    late String root;

    setUp(() async {
      root = await _checkout('linux-release', release: '1.0.0');
      await Directory(
        '$root/checkout/ruddr_flutter/webkit',
      ).delete(recursive: true);
    });

    test(
      'when 1.0.0 is released, '
      'then no archive is made, and it names what stages one.',
      () async {
        final released = await _release(root, version: '1.0.0');

        expect(
          (
            released.exitCode,
            released.stderr,
            File('$root/out/$_archive').existsSync(),
          ),
          (
            1,
            'release.sh: no WebKit is staged in '
                '$root/checkout/ruddr_flutter/webkit: '
                'run ruddr_flutter/linux/webkit/stage.sh first; '
                'no archive was made.\n',
            false,
          ),
        );
      },
    );

    test(
      'when it runs for a build that asks for none, '
      'then its archive is made.',
      () async {
        final released = await _release(root, webKit: 'none');

        expect(
          (released.exitCode, File('$root/out/$_archive').existsSync()),
          (0, true),
        );
      },
    );
  });

  group('Given a checkout that pins Flutter 9.9.9, which fvm has,', () {
    late String root;

    setUp(() async {
      root = await _checkout('linux-release-pin', release: '1.0.0');
      await writeFiles(
        root,
        {
          'checkout/.fvmrc': '{\n  "flutter": "9.9.9"\n}\n',
          'home/fvm/versions/9.9.9/bin/flutter':
              '#!/bin/sh\n'
              'touch "$root/pinned-ran"\n'
              'exec "$root/tools/flutter" "\$@"\n',
        },
        runnable: {'home/fvm/versions/9.9.9/bin/flutter'},
      );
    });

    test(
      'when 1.0.0 is released, '
      "then fvm's 9.9.9 builds it, over PATH's own Flutter.",
      () async {
        final released = await _release(root, version: '1.0.0');

        expect(
          (released.exitCode, File('$root/pinned-ran').existsSync()),
          (0, true),
        );
      },
    );
  });

  group(
    "Given a checkout that pins Flutter 9.9.9, which fvm hasn't, and 3.0.0 on PATH,",
    () {
      late String root;

      setUp(() async {
        root = await _checkout('linux-release-other', release: '1.0.0');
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
        'then it is refused, naming both versions, with nothing built.',
        () async {
          final released = await _release(root, version: '1.0.0');

          expect(
            (
              released.exitCode,
              released.stderr,
              File('$root/flutter-ran').existsSync(),
            ),
            (
              1,
              "release.sh: it builds with Flutter 9.9.9 alone, which fvm hasn't, "
                  "and PATH's is 3.0.0: run fvm install 9.9.9; no archive was made.\n",
              false,
            ),
          );
        },
      );
    },
  );

  group(
    'Given a checkout that pins Flutter 9.9.9, the one on PATH, where an older Dart stands before its own,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout('linux-release-path', release: '1.0.0');
        final flutter = flutterOf(
          '9.9.9',
          root: root,
          builds: textAt('$root/tools/flutter')!,
        );
        await writeFiles(
          root,
          {
            'checkout/.fvmrc': '{\n  "flutter": "9.9.9"\n}\n',
            'tools/flutter': flutter,
            'sdk/bin/flutter': flutter,
          },
          runnable: {'tools/flutter', 'sdk/bin/flutter'},
        );
        // Its own Dart, then the older one in its place on PATH.
        await Link('$root/tools/dart').rename('$root/sdk/bin/dart');
        await writeFiles(
          root,
          {'tools/dart': '#!/bin/sh\ntouch "$root/older-dart-ran"\nexit 1\n'},
          runnable: {'tools/dart'},
        );
      });

      test(
        'when 1.0.0 is released, '
        'then that Flutter builds it, and its own Dart writes its changes, never the older one.',
        () async {
          final released = await _release(root, version: '1.0.0');

          expect(
            (
              released.exitCode,
              File('$root/flutter-ran').existsSync(),
              File('$root/older-dart-ran').existsSync(),
            ),
            (0, true, false),
          );
        },
      );
    },
  );
}

const _archive = 'Ruddr-linux-x64.tar.gz';

/// The text of each change the app in [archive] carries.
List<Object?> _changesIn(String archive) {
  final read = Process.runSync('tar', [
    ...['-xzOf', archive],
    'ruddr/data/flutter_assets/assets/changes.json',
  ]);
  return [
    for (final change in jsonDecode(read.stdout as String) as List)
      (change as Map)['text'],
  ];
}

/// A scratch folder, named for [prefix], with `checkout`, whose changelog's
/// newest release is [release] ([cutRelease]) and whose app has a server and
/// a WebKit staged and all that release.sh packs; and `tools`, with its stand-ins,
/// whose flutter says what it was asked, in `flutter-ran`.
Future<String> _checkout(String prefix, {required String release}) async {
  final root = await newScratch(prefix);
  const scripts = [
    'ruddr_flutter/linux/release.sh',
    'ruddr_flutter/tool/release_steps.sh',
  ];
  await writeFiles(
    root,
    {
      for (final path in scripts)
        'checkout/$path': await File('../$path').readAsString(),
      'checkout/ruddr_flutter/linux/install.sh': '#!/bin/sh\n',
      'checkout/ruddr_flutter/server/ruddr.tar.gz': 'the server\n',
      'checkout/ruddr_flutter/webkit/carried/webkit-1/NOTICES': 'its notices\n',
      'checkout/ruddr_flutter/assets/.keep': '',
      'checkout/ruddr_flutter/macos/Runner/Assets.xcassets/AppIcon.appiconset/app_icon_512.png':
          'the icon\n',
      'tools/flutter':
          '#!/bin/sh\n'
          'echo "\$*" > "$root/flutter-ran"\n'
          'made=build/linux/x64/release/bundle\n'
          'mkdir -p "\$made/data/flutter_assets/assets"\n'
          'cp assets/changes.json "\$made/data/flutter_assets/assets/"\n'
          'echo "the app" > "\$made/ruddr"\n'
          'chmod 755 "\$made/ruddr"\n',
      'tools/objdump': '#!/bin/sh\necho "0000 (GLIBC_2.35) strlen"\n',
    },
    runnable: {
      'checkout/ruddr_flutter/linux/release.sh',
      'tools/flutter',
      'tools/objdump',
    },
  );
  await cutRelease('$root/checkout', version: release, tools: '$root/tools');
  return root;
}

/// Runs [root]'s release.sh into `<root>/out`, with the stand-ins first on
/// PATH, for the release [version], or for none, with the WebKit [webKit]
/// asks for, else the one staged.
Future<ProcessResult> _release(
  String root, {
  String? version,
  String? webKit,
}) => Process.run(
  '$root/checkout/ruddr_flutter/linux/release.sh',
  ['$root/out'],
  environment: {
    'PATH': '$root/tools:/usr/bin:/bin',
    'HOME': '$root/home',
    'RUDDR_RELEASE': ?version,
    'RUDDR_WEBKIT': ?webKit,
  },
  includeParentEnvironment: false,
);
