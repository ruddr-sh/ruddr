import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/release_checkout.dart';
import '../support/scratch_files.dart';

/// The Mac app's release (S413; ruddr_flutter/macos/release.sh), run on a
/// scratch checkout whose flutter and xcrun are stand-ins that say when
/// they ran: a step that fails ends the release, naming it, and nothing
/// after it runs, so nothing that wasn't signed, checked and notarized
/// comes out looking finished. What comes out is a disk image (A408), with
/// the commit and the number it was built from beside it (S586), and a
/// release's says its version, once its app and its server are both of it
/// (S651).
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

        test('then there is neither Ruddr.dmg nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.dmg').existsSync(),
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

        test('then there is neither Ruddr.dmg nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.dmg').existsSync(),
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
    'Given a checkout whose project names team ABCDE12345, whose app and disk image Apple notarizes and Gatekeeper accepts, whose image hashes as 0123abcd, and whose commit is numbered 2431,',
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
          number: 2431,
        );
      });

      group('when the release runs,', () {
        late ProcessResult released;

        setUpAll(() async {
          released = await _release(root);
        });

        test('then it ends well, with Ruddr.dmg and its digest in done.', () {
          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              File('$root/out/Ruddr.dmg').existsSync(),
              textAt('$root/out/done'),
            ),
            (0, null, true, '0123abcd  Ruddr.dmg\n'),
          );
        });

        test(
          'then the image holds Ruddr beside a link to Applications, and how its window shows them.',
          () {
            expect(
              textAt('$root/out/Ruddr.dmg'),
              './.DS_Store\n'
              './.background/arrow.tiff\n'
              './Applications -> /Applications\n'
              './Ruddr.app/Contents/Info.plist\n',
            );
          },
        );

        test(
          "then the checkout's commit and its number, 2431, are beside it.",
          () async {
            final head = await _git(root, ['rev-parse', 'HEAD']);

            expect(
              (
                textAt('$root/out/ruddr.build'),
                textAt('$root/out/ruddr.number'),
              ),
              (head, '2431\n'),
            );
          },
        );

        test('then it names no release.', () {
          expect(File('$root/out/ruddr.version').existsSync(), isFalse);
        });
      });
    },
  );

  group(
    "Given a checkout where a release's build left its changes for the app, and whose app Apple notarizes and Gatekeeper accepts,",
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'release-leftover',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter:
              '$_builtApp'
              'cp -R assets build/macos/Build/Products/Release/Ruddr.app/\n',
          tools: _macTools(
            spctl: _acceptedSaying,
            shasum: 'printf \'0123abcd  %s\\n\' "\$3"\n',
          ),
        );
        await writeFiles(root, {
          'ruddr_flutter/assets/changes.json': '[{"version": "1.0.0"}]\n',
        });
      });

      test(
        'when the app is built for no release, '
        'then it ends well, and the app carries no changes.',
        () async {
          final released = await _release(root);

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              textAt('$root/out/Ruddr.app/assets/changes.json'),
            ),
            (0, null, null),
          );
        },
      );
    },
  );

  group(
    "Given a checkout whose second commit's changelog has the newest release 1.0.0, whose app Apple notarizes and Gatekeeper accepts,",
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'release-of-a-version',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter: _builtRelease(server: r'$FLUTTER_XCODE_RUDDR_RELEASE'),
          tools: _macTools(
            spctl: _acceptedSaying,
            shasum: 'printf \'0123abcd  %s\\n\' "\$3"\n',
          ),
          release: '1.0.0',
        );
      });

      group('when 1.0.0 is released,', () {
        late ProcessResult released;

        setUp(() async {
          released = await _release(root, version: '1.0.0');
        });

        test('then it ends well, and says it is 1.0.0.', () {
          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              textAt('$root/out/ruddr.version'),
            ),
            (0, null, '1.0.0\n'),
          );
        });

        test(
          'then flutter built the app as 1.0.0, numbered as that commit, and told it both and the commit.',
          () {
            expect(
              textAt('$root/flutter-ran'),
              'arm64 build macos --release --build-name=1.0.0 --build-number=2'
              ' --dart-define=RUDDR_VERSION=1.0.0'
              ' --dart-define=RUDDR_BUILD_NUMBER=2'
              ' --dart-define=RUDDR_BUILD=${headOf(root)}\n',
            );
          },
        );

        test("then the app has the release's one line, and no install's.", () {
          final app = '$root/out/Ruddr.app/Contents/$_appChanges';
          final changes = jsonDecode(textAt(app)!) as List;

          expect(
            [for (final change in changes) (change as Map)['text']],
            ["Draws atlas's maps."],
          );
        });
      });

      test(
        'when 1.1.0 is released, '
        'then it fails at its changes step, naming both versions, with nothing built.',
        () async {
          final released = await _release(root, version: '1.1.0');

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              File('$root/flutter-ran').existsSync(),
            ),
            (
              1,
              "changes: the changelog's newest release is 1.0.0, not 1.1.0\n",
              false,
            ),
          );
        },
      );
    },
  );

  group(
    "Given a checkout whose changelog's newest release is 1.0.0, and whose build puts the server of the install 0.9.2 in the app,",
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'release-older-server',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter: _builtRelease(server: '0.9.2'),
          tools: _macTools(
            spctl: _acceptedSaying,
            shasum: 'printf \'0123abcd  %s\\n\' "\$3"\n',
          ),
          release: '1.0.0',
        );
      });

      test(
        'when 1.0.0 is released, '
        "then it fails at its check step, naming the server's version, and hands out nothing.",
        () async {
          final released = await _release(root, version: '1.0.0');

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              File('$root/out/ruddr.version').existsSync(),
              File('$root/out/Ruddr.dmg').existsSync(),
            ),
            (
              1,
              'check: the server it carries is of 0.9.2, not 1.0.0\n',
              false,
              false,
            ),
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

        test('then there is neither Ruddr.dmg nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.dmg').existsSync(),
              File('$root/out/done').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
  );

  group(
    'Given a checkout whose project names team ABCDE12345, whose app Gatekeeper accepts, and whose disk image it refuses,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'release-image-refused',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter: _builtApp,
          tools: _macTools(
            spctl:
                'case "\$*" in *"--type open"*) echo rejected; exit 3 ;; esac\n'
                '$_acceptedSaying',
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
          'then it fails as it assesses the image, saying Gatekeeper doesn\'t accept it.',
          () {
            expect(
              (released.exitCode, textAt('$root/out/failed')),
              (
                1,
                "assess-image: Gatekeeper doesn't accept image/Ruddr.dmg as notarized\n",
              ),
            );
          },
        );

        test('then there is neither Ruddr.dmg nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.dmg').existsSync(),
              File('$root/out/done').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
  );

  group(
    'Given a checkout whose project names team ABCDE12345, whose app and disk image Apple notarizes and Gatekeeper accepts, and whose image can\'t be hashed,',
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

        test(
          'then it fails as it hands it out, saying the hashing failed.',
          () {
            expect(
              (released.exitCode, textAt('$root/out/failed')),
              (1, 'hand-out: hashing the dmg failed\n'),
            );
          },
        );

        test('then there is neither Ruddr.dmg nor done.', () {
          expect(
            (
              File('$root/out/Ruddr.dmg').existsSync(),
              File('$root/out/done').existsSync(),
            ),
            (false, false),
          );
        });
      });
    },
  );

  group(
    "Given a checkout that pins Flutter 9.9.9, which fvm hasn't, and 3.0.0 on PATH,",
    () {
      late String root;

      setUp(() async {
        root = await _checkout(
          'release-other-flutter',
          project: '\t\t\t\tDEVELOPMENT_TEAM = ABCDE12345;\n',
          flutter: _builtApp,
        );
        await writeFiles(
          root,
          {
            '.fvmrc': '{\n  "flutter": "9.9.9"\n}\n',
            'tools/flutter': flutterOf('3.0.0', root: root),
          },
          runnable: {'tools/flutter'},
        );
      });

      test(
        'when the release runs, '
        'then it fails at its name step, naming both versions, with nothing built.',
        () async {
          final released = await _release(root);

          expect(
            (
              released.exitCode,
              textAt('$root/out/failed'),
              File('$root/flutter-ran').existsSync(),
            ),
            (
              1,
              "name: it builds with Flutter 9.9.9 alone, which fvm hasn't, "
                  "and PATH's is 3.0.0: run fvm install 9.9.9\n",
              false,
            ),
          );
        },
      );
    },
  );
}

/// A scratch checkout, named for [prefix], as release.sh reaches it: the
/// Mac project's scripts and its disk image's layout as they are here, and
/// its project.pbxproj holding [project] alone; a flutter that says how it
/// ran, in `flutter-ran`, then runs [flutter], a script, in the app's
/// folder; an xcrun that says it ran, in `xcrun-ran`; and a dart that
/// numbers its one commit [number], or, with [release], a changelog of two
/// commits whose newest release that is, and the dart that reads it
/// ([cutRelease]).
Future<String> _checkout(
  String prefix, {
  required String project,
  required String flutter,
  Map<String, String> tools = const {},
  int number = 1,
  String? release,
}) async {
  final root = await newScratch(prefix);
  await writeFiles(
    '$root/ruddr_flutter',
    {
      for (final path in [
        'macos/release.sh',
        'macos/check_signed.sh',
        'macos/disk_image/make.sh',
        'tool/release_steps.sh',
      ])
        path: await File('../ruddr_flutter/$path').readAsString(),
      'macos/Runner.xcodeproj/project.pbxproj': project,
      'assets/.keep': '',
    },
    runnable: {
      'macos/release.sh',
      'macos/check_signed.sh',
      'macos/disk_image/make.sh',
    },
  );
  for (final file in ['DS_Store', 'arrow.tiff']) {
    await File(
      '../ruddr_flutter/macos/disk_image/$file',
    ).copy('$root/ruddr_flutter/macos/disk_image/$file');
  }
  await writeFiles(
    root,
    {
      'tools/flutter':
          '#!/bin/sh\n'
          'echo "\$FLUTTER_XCODE_ARCHS \$*" > "$root/flutter-ran"\n'
          '$flutter',
      'tools/xcrun': '#!/bin/sh\ntouch "$root/xcrun-ran"\nexit 1\n',
      if (release == null) 'tools/dart': '#!/bin/sh\necho $number\n',
      for (final MapEntry(:key, :value) in tools.entries)
        'tools/$key': '#!/bin/sh\n$value',
    },
    runnable: {
      'tools/flutter',
      'tools/xcrun',
      if (release == null) 'tools/dart',
      for (final name in tools.keys) 'tools/$name',
    },
  );
  if (release != null) {
    await cutRelease(root, version: release, tools: '$root/tools');
    return root;
  }
  await _git(root, ['init', '--quiet']);
  await _git(root, ['add', 'ruddr_flutter']);
  await _git(root, ['commit', '--quiet', '--message', 'Land']);
  return root;
}

/// Runs git in [root], with no settings of the machine's, and returns what
/// it printed.
Future<String> _git(String root, List<String> arguments) async {
  final result = await Process.run(
    'git',
    arguments,
    workingDirectory: root,
    environment: {
      'GIT_CONFIG_GLOBAL': '/dev/null',
      'GIT_CONFIG_NOSYSTEM': '1',
      'GIT_AUTHOR_NAME': 'Test',
      'GIT_AUTHOR_EMAIL': 'test@example.com',
      'GIT_COMMITTER_NAME': 'Test',
      'GIT_COMMITTER_EMAIL': 'test@example.com',
    },
  );
  if (result.exitCode != 0) {
    throw StateError('git $arguments: ${result.stderr}');
  }
  return result.stdout as String;
}

/// A build that makes the app, as flutter makes it, with its Info.plist
/// alone.
const _builtApp =
    'contents=build/macos/Build/Products/Release/Ruddr.app/Contents\n'
    'mkdir -p "\$contents"\n'
    'touch "\$contents/Info.plist"\n';

/// Where a Mac's app holds its own changes, in its Contents, and its server
/// its.
const _appChanges =
    'Frameworks/App.framework/Resources/flutter_assets/assets/changes.json';
const _serverChanges = 'Resources/server/config/changes.json';

/// A build that makes the app with the changes the checkout holds, as
/// flutter puts them, and a server whose newest change is of [server].
String _builtRelease({required String server}) =>
    'app=build/macos/Build/Products/Release/Ruddr.app/Contents\n'
    'mkdir -p "\$app/\$(dirname $_appChanges)" "\$app/\$(dirname $_serverChanges)"\n'
    'touch "\$app/Info.plist"\n'
    'cp assets/changes.json "\$app/$_appChanges"\n'
    'cat > "\$app/$_serverChanges" << CHANGES\n'
    '{"build": "0123", "buildNumber": 2, "changes": [\n'
    '  {\n'
    '    "version": "$server"\n'
    '  }\n'
    ']}\n'
    'CHANGES\n';

/// Gatekeeper's words on what it accepts as notarized, its last argument,
/// as spctl says them.
const _acceptedSaying =
    'for each do :; done\n'
    'printf \'%s: accepted\\nsource=Notarized Developer ID\\n\' "\$each"\n';

/// The Mac's tools that release.sh runs after its build, as stand-ins:
/// codesign, finding all well, and naming the app's signer; xcrun, whose
/// notarytool answers that Apple accepted what it's sent and whose stapler
/// staples it; plutil, reading that answer back; ditto, copying the app
/// or zipping it; xattr, marking a copy as downloaded; hdiutil, whose image
/// lists what it holds; and [spctl] and [shasum], each a script's body,
/// which each scenario names.
Map<String, String> _macTools({
  required String spctl,
  required String shasum,
}) => {
  'codesign':
      'if [ "\$1" = --display ]; then\n'
      '  echo "Authority=Developer ID Application: Test (ABCDE12345)" >&2\n'
      'fi\n',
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
  // Its folder follows -srcfolder, and the image comes last.
  'hdiutil':
      'while [ \$# -gt 1 ]; do\n'
      '  if [ "\$1" = -srcfolder ]; then holds=\$2; fi\n'
      '  shift\n'
      'done\n'
      'cd "\$holds"\n'
      'for each in \$(find . -type f -o -type l | LC_ALL=C sort); do\n'
      '  if [ -L "\$each" ]; then\n'
      '    echo "\$each -> \$(readlink "\$each")"\n'
      '  else\n'
      '    echo "\$each"\n'
      '  fi\n'
      'done > "\$1"\n',
  'spctl': spctl,
  'shasum': shasum,
};

/// Runs [root]'s release.sh into `<root>/out`, with the stand-ins first on
/// PATH, for the release [version], or for none.
Future<ProcessResult> _release(String root, {String? version}) => Process.run(
  '$root/ruddr_flutter/macos/release.sh',
  ['$root/out'],
  environment: {
    'PATH': '$root/tools:/usr/bin:/bin',
    'HOME': '$root/home',
    'RUDDR_RELEASE': ?version,
  },
  includeParentEnvironment: false,
);
