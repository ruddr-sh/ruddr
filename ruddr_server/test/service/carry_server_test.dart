import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// The Mac app's build phase "Carry the server" (S308;
/// ruddr_flutter/macos/carry_server.sh), run as Xcode runs it, on a scratch
/// checkout whose Dart is a stand-in: a Release build carries the server
/// and its LaunchAgent; a build that names its server carries neither.
void main() {
  group(
    'Given a checkout,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout('carry');
      });

      group('when a Release build that names no server carries it,', () {
        late ProcessResult carried;

        setUpAll(() async {
          carried = await _carry(
            root,
            into: 'release',
            configuration: 'Release',
            defines: ['RUDDR_BUILD=b1'],
          );
        });

        test('then the build ends well.', () {
          expect(carried.exitCode, 0, reason: '${carried.stderr}');
        });

        test('then the app carries the server.', () {
          expect(
            File(
              '$root/release/Ruddr.app/Contents/Resources/server/bundle/bin/main',
            ).existsSync(),
            isTrue,
          );
        });

        test('then the app carries the server\'s LaunchAgent.', () {
          expect(
            textAt(
              '$root/release/Ruddr.app/Contents/Library/LaunchAgents/sh.ruddr.server.plist',
            ),
            textAt('$root/ruddr_flutter/macos/Runner/sh.ruddr.server.plist'),
          );
        });
      });
    },
  );

  group(
    'Given an app an earlier Release build carried the server and its LaunchAgent into,',
    () {
      late String root;

      setUp(() async {
        root = await _checkout('carry-again');
        await writeFiles('$root/app/Ruddr.app/Contents', {
          'Resources/server/bundle/bin/main': '#!/bin/sh\n',
          'Library/LaunchAgents/sh.ruddr.server.plist': '<plist/>\n',
        });
      });

      test(
        'when a Release build that names its server, http://pc.tailnet.ts.net:8740/, builds into the same app, '
        'then the build ends well, the app carrying neither the server nor its LaunchAgent.',
        () async {
          final carried = await _carry(
            root,
            into: 'app',
            configuration: 'Release',
            defines: ['RUDDR_SERVER=http://pc.tailnet.ts.net:8740/'],
          );

          expect(
            (
              carried.exitCode,
              _there('$root/app/Ruddr.app/Contents/Resources/server'),
              _there(
                '$root/app/Ruddr.app/Contents/Library/LaunchAgents/sh.ruddr.server.plist',
              ),
            ),
            (0, false, false),
          );
        },
      );

      test(
        'when a Debug build builds into the same app, '
        'then the build ends well, the app carrying neither the server nor its LaunchAgent.',
        () async {
          final carried = await _carry(
            root,
            into: 'app',
            configuration: 'Debug',
            defines: [],
          );

          expect(
            (
              carried.exitCode,
              _there('$root/app/Ruddr.app/Contents/Resources/server'),
              _there(
                '$root/app/Ruddr.app/Contents/Library/LaunchAgents/sh.ruddr.server.plist',
              ),
            ),
            (0, false, false),
          );
        },
      );
    },
  );
}

/// Whether anything is at [path].
bool _there(String path) =>
    FileSystemEntity.typeSync(path, followLinks: false) !=
    FileSystemEntityType.notFound;

/// A scratch checkout, named for [prefix], as carry_server.sh reaches it:
/// the server's build scripts and the Mac project's phase and LaunchAgent,
/// as they are here, with the server's sources each a line; a Dart that
/// builds each program as a script.
Future<String> _checkout(String prefix) async {
  final root = await newScratch(prefix);
  await writeFiles(
    '$root/ruddr_server',
    {
      'tool/build_bundle.sh': await File('tool/build_bundle.sh').readAsString(),
      'tool/install.sh': '',
      'tool/uninstall.sh': '',
      'tool/restore.sh': '',
      'config/production.yaml': '',
      'config/models.yaml': '',
      'hooks/on-stop.sh': '',
      'migrations/m1/migration.sql': '',
    },
    runnable: {'tool/build_bundle.sh'},
  );
  await Directory('$root/ruddr_client').create();
  await writeFiles(
    '$root/ruddr_flutter/macos',
    {
      'carry_server.sh': await File(
        '../ruddr_flutter/macos/carry_server.sh',
      ).readAsString(),
      'Runner/sh.ruddr.server.plist': await File(
        '../ruddr_flutter/macos/Runner/sh.ruddr.server.plist',
      ).readAsString(),
    },
    runnable: {'carry_server.sh'},
  );
  await writeFiles(
    root,
    {
      // `dart build cli … --output <folder>` makes <folder>/bundle/bin/main;
      // `dart compile exe … -o <file>` makes <file>.
      'flutter/bin/dart':
          '#!/bin/sh\n'
          'for arg do out=\$arg; done\n'
          'if [ "\$1" = build ]; then\n'
          '  mkdir -p "\$out/bundle/bin"\n'
          '  out="\$out/bundle/bin/main"\n'
          'fi\n'
          'printf \'#!/bin/sh\\n\' > "\$out"\n'
          'chmod +x "\$out"\n',
    },
    runnable: {'flutter/bin/dart'},
  );
  return root;
}

/// Runs [root]'s carry_server.sh as Xcode runs it for a build of
/// [configuration], Flutter giving it [defines], each `KEY=VALUE`, as its
/// DART_DEFINES, with the app's bundle in `<into>/Ruddr.app` and Xcode's
/// own scratch in `<into>.temp`, so each build has its own.
Future<ProcessResult> _carry(
  String root, {
  required String into,
  required String configuration,
  required List<String> defines,
}) => Process.run(
  '$root/ruddr_flutter/macos/carry_server.sh',
  const [],
  environment: {
    'PATH': '$root/tools:/usr/bin:/bin',
    'HOME': '$root/home',
    'CONFIGURATION': configuration,
    'DART_DEFINES': [
      for (final define in defines) base64.encode(utf8.encode(define)),
    ].join(','),
    'PROJECT_DIR': '$root/ruddr_flutter/macos',
    'TARGET_BUILD_DIR': '$root/$into',
    'CONTENTS_FOLDER_PATH': 'Ruddr.app/Contents',
    'TARGET_TEMP_DIR': '$root/$into.temp',
    'FLUTTER_ROOT': '$root/flutter',
  },
  includeParentEnvironment: false,
);
