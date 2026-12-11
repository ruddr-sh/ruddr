import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// The Mac app's release (S413; ruddr_flutter/macos/release.sh), run on a
/// scratch checkout whose flutter and xcrun are stand-ins that say when
/// they ran: a step that fails ends the release, naming it, and nothing
/// after it runs, so nothing that wasn't signed, checked and notarized
/// comes out looking finished.
void main() {
  group('Given a checkout whose project names no Team ID,', () {
    late String root;

    setUp(() async {
      root = await _checkout(
        'release-no-team',
        project: '\t\t\t\tCODE_SIGN_IDENTITY = "Developer ID Application";\n',
        flutter: 'exit 0\n',
      );
    });

    test(
      'when the release runs, '
      'then it fails at its team step, saying the project names none, before any build.',
      () async {
        final released = await _release(root);

        expect(
          (
            released.exitCode,
            textAt('$root/out/failed'),
            File('$root/flutter-ran').existsSync(),
          ),
          (1, 'team: the project names no Team ID\n', false),
        );
      },
    );
  });

  group(
    'Given a checkout whose project names team ABCDE12345, and whose build fails,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'release-build-fails',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter: 'exit 1\n',
        );
      });

      group('when the release runs,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root);
        });

        test('then it fails at its build step, saying so.', () {
          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (1, 'build: flutter build macos --release failed\n'),
          );
        });

        test('then flutter built the app for release, for arm64 alone.', () {
          expect(
            textAt('$root/flutter-ran'),
            'arm64 build macos --release\n',
          );
        });

        test('then nothing went to Apple.', () {
          expect(File('$root/xcrun-ran').existsSync(), isFalse);
        });

        test('then there is neither Ruddr.zip nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.zip').existsSync(),
              File('$root/out/done').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
  );

  group(
    'Given a checkout whose project names team ABCDE12345, and whose build makes an app whose program, Contents/MacOS/Ruddr, is signed ad hoc,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'release-ad-hoc',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter:
              'app=build/macos/Build/Products/Release/Ruddr.app\n'
              'mkdir -p "\$app/Contents/MacOS"\n'
              'cp /usr/bin/true "\$app/Contents/MacOS/Ruddr"\n'
              'codesign --force --sign - --options runtime "\$app/Contents/MacOS/Ruddr"\n',
        );
      });

      group('when the release runs,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root);
        });

        test(
          'then it fails at its check step, naming the program and what it lacks.',
          () {
            expect(
              (released.exitCode, textAt('$root/out/failed')),
              (
                1,
                'check: Contents/MacOS/Ruddr: not signed by the Developer ID of team ABCDE12345; no secure timestamp\n',
              ),
            );
          },
        );

        test('then nothing went to Apple.', () {
          expect(File('$root/xcrun-ran').existsSync(), isFalse);
        });

        test('then there is neither Ruddr.zip nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.zip').existsSync(),
              File('$root/out/done').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
    testOn: 'mac-os',
  );

  group(
    'Given a checkout whose project names team ABCDE12345, whose app Apple notarizes, whose Gatekeeper accepts it, and whose zip hashes as 0123abcd,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'release-ends-well',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter: _builtApp,
          tools: _macTools(
            spctl: _acceptedSaying,
            shasum: 'printf \'0123abcd  %s\\n\' "\$3"\n',
          ),
        );
      });

      test(
        'when the release runs, '
        'then it ends well, with Ruddr.zip and its digest in done.',
        () async {
          final released = await _release(root);

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              File('$root/out/Ruddr.zip').existsSync(),
              textAt('$root/out/done'),
            ),
            (0, null, true, '0123abcd  Ruddr.zip\n'),
          );
        },
      );
    },
  );

  group(
    'Given a checkout whose project names team ABCDE12345, whose app Apple notarizes, and whose Gatekeeper says it accepts the app but exits 1,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'release-assess-fails',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter: _builtApp,
          tools: _macTools(
            spctl: '${_acceptedSaying}exit 1\n',
            shasum: 'printf \'0123abcd  %s\\n\' "\$3"\n',
          ),
        );
      });

      group('when the release runs,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root);
        });

        test(
          'then it fails at its assess step, saying Gatekeeper doesn\'t accept the app.',
          () {
            expect(
              (released.exitCode, textAt('$root/out/failed')),
              (1, "assess: Gatekeeper doesn't accept Ruddr.app as notarized\n"),
            );
          },
        );

        test('then there is neither Ruddr.zip nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.zip').existsSync(),
              File('$root/out/done').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
  );

  group(
    'Given a checkout whose project names team ABCDE12345, whose app Apple notarizes and Gatekeeper accepts, and whose zip can\'t be hashed,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'release-hash-fails',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter: _builtApp,
          tools: _macTools(spctl: _acceptedSaying, shasum: 'exit 1\n'),
        );
      });

      group('when the release runs,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root);
        });

        test('then it fails at its zip step, saying the hashing failed.', () {
          expect(
            (released.exitCode, textAt('$root/out/failed')),
            (1, 'zip: hashing the zip failed\n'),
          );
        });

        test('then there is neither Ruddr.zip nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.zip').existsSync(),
              File('$root/out/done').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
  );
}

/// A scratch checkout, named for [prefix], as release.sh reaches it: the
/// Mac project's scripts as they are here, and its project.pbxproj holding
/// [project] alone; a flutter that says how it ran, in `flutter-ran`, then
/// runs [flutter], a script, in the app's folder; and an xcrun that says
/// it ran, in `xcrun-ran`.
Future<String> _checkout(
  String prefix, {
  required String project,
  required String flutter,
  Map<String, String> tools = const {},
}) async {
  final root = await newScratch(prefix);
  await writeFiles(
    '$root/ruddr_flutter/macos',
    {
      'release.sh': await File(
        '../ruddr_flutter/macos/release.sh',
      ).readAsString(),
      'check_signed.sh': await File(
        '../ruddr_flutter/macos/check_signed.sh',
      ).readAsString(),
      'Runner.xcodeproj/project.pbxproj': project,
    },
    runnable: {'release.sh', 'check_signed.sh'},
  );
  await writeFiles(
    root,
    {
      'tools/flutter':
          '#!/bin/sh\n'
          'echo "\$FLUTTER_XCODE_ARCHS \$*" > "$root/flutter-ran"\n'
          '$flutter',
      'tools/xcrun': '#!/bin/sh\ntouch "$root/xcrun-ran"\nexit 1\n',
      for (final MapEntry(:key, :value) in tools.entries)
        'tools/$key': '#!/bin/sh\n$value',
    },
    runnable: {
      'tools/flutter',
      'tools/xcrun',
      for (final name in tools.keys) 'tools/$name',
    },
  );
  return root;
}

/// A build that makes the app, as flutter makes it, with nothing in it.
const _builtApp = 'mkdir -p build/macos/Build/Products/Release/Ruddr.app\n';

/// Gatekeeper's words on an app it accepts as notarized, the app its fifth
/// argument, as spctl says them.
const _acceptedSaying =
    'printf \'%s: accepted\\nsource=Notarized Developer ID\\n\' "\$5"\n';

/// The Mac's tools that release.sh runs after its build, as stand-ins:
/// codesign, which check_signed.sh asks, finding all well; xcrun, whose
/// notarytool answers that Apple accepted the app and whose stapler
/// staples it; plutil, reading that answer back; ditto, copying the app
/// or zipping it; xattr, marking a copy as downloaded; and [spctl] and
/// [shasum], each a script's body, which each scenario names.
Map<String, String> _macTools({
  required String spctl,
  required String shasum,
}) => {
  'codesign': 'exit 0\n',
  'xcrun': 'if [ "\$1 \$2" = "notarytool submit" ]; then echo Accepted; fi\n',
  'plutil': 'for answer do :; done\ncat "\$answer"\n',
  'ditto':
      'if [ "\$1" = -c ]; then\n'
      '  for zip do :; done\n'
      '  echo zip > "\$zip"\n'
      'else\n'
      '  cp -R "\$1" "\$2"\n'
      'fi\n',
  'xattr': 'exit 0\n',
  'spctl': spctl,
  'shasum': shasum,
};

/// Runs [root]'s release.sh into `<root>/out`, with the stand-ins first on
/// PATH.
Future<ProcessResult> _release(String root) => Process.run(
  '$root/ruddr_flutter/macos/release.sh',
  ['$root/out'],
  environment: {'PATH': '$root/tools:/usr/bin:/bin', 'HOME': '$root/home'},
  includeParentEnvironment: false,
);
