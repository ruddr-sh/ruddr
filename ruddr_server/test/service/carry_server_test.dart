import 'dart:convert';
import 'dart:io';

import 'package:test/test.dart';

import '../support/scratch_files.dart';

/// The Mac app's build phase "Carry the server" (S308;
/// ruddr_flutter/macos/carry_server.sh), run as Xcode runs it, on a scratch
/// checkout whose Dart and npm are stand-ins that say when they ran: a
/// Release build carries the server and its LaunchAgent, never installing
/// the SDK Grok's reader runs on, which comes from Linux; a build that
/// names its server carries neither.
void main() {
  group(
    'Given a checkout whose SDK of Grok\'s reader was never copied from Linux,',
    () {
      late String root;
      late ProcessResult carried;

      setUpAll(() async {
        root = await _checkout('carry-no-sdk');
      });

      group('when a Release build that names no server carries it,', () {
        setUpAll(() async {
          carried = await _carry(
            root,
            into: 'release',
            configuration: 'Release',
            defines: [],
          );
        });

        test('then npm never runs.', () {
          expect(File('$root/npm-ran').existsSync(), isFalse);
        });

        test(
          'then the build stops, saying where the SDK comes from.',
          () {
            expect(
              (carried.exitCode, carried.stderr),
              (
                1,
                "grok_sdk.sh: Cursor's SDK isn't in grok/node_modules as grok/package-lock.json locks it: run tool/grok_sdk.sh where npm is, as on Linux, and copy grok/node_modules here, its .ruddr-lock with it\n"
                    "build_bundle.sh: Grok's reader's SDK isn't there as its lock says; no bundle was made.\n",
              ),
            );
          },
        );

        test('then the app carries no server.', () {
          expect(
            Directory('$root/release/Ruddr.app').existsSync(),
            isFalse,
          );
        });
      });
    },
  );

  group(
    'Given a checkout with the SDK of Grok\'s reader copied from Linux, its stamp its lock\'s SHA-256,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout('carry-sdk');
        await writeFiles('$root/ruddr_server/grok/node_modules', {
          '.ruddr-lock': '${hashOf(_lock)}\n',
          '@cursor/sdk/index.js': '// the SDK\n',
        });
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

        test('then npm never runs.', () {
          expect(File('$root/npm-ran').existsSync(), isFalse);
        });

        test(
          'then the app carries the server, with the SDK of Grok\'s reader.',
          () {
            expect(
              [
                File(
                  '$root/release/Ruddr.app/Contents/Resources/server/bundle/bin/main',
                ).existsSync(),
                textAt(
                  '$root/release/Ruddr.app/Contents/Resources/server/grok/node_modules/@cursor/sdk/index.js',
                ),
              ],
              [true, '// the SDK\n'],
            );
          },
        );

        test(
          'then the app carries iroh\'s library beside the server (S479).',
          () {
            expect(
              textAt(
                '$root/release/Ruddr.app/Contents/Resources/server/bundle/bin/$_irohFile',
              ),
              'iroh\'s library\n',
            );
          },
        );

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

  group(
    'Given a checkout with the SDK of Grok\'s reader copied from Linux, whose server\'s programs and library read as Mach-O, and whose codesign keeps what it\'s asked,',
    () {
      late String root;

      setUpAll(() async {
        root = await _checkout(
          'carry-signs',
          tools: {
            'file':
                'case \$2 in\n'
                '  */bin/main | */server/ruddr) echo "Mach-O 64-bit executable arm64" ;;\n'
                '  *.dylib) echo "Mach-O 64-bit dynamically linked shared library arm64" ;;\n'
                '  *) echo "ASCII text" ;;\n'
                'esac\n',
            // Beside its tools folder, in the checkout.
            'codesign':
                'printf \'%s\\n\' "\$*" >> "\$(dirname "\$0")/../codesign-asked"\n',
          },
        );
        await writeFiles('$root/ruddr_server/grok/node_modules', {
          '.ruddr-lock': '${hashOf(_lock)}\n',
          '@cursor/sdk/index.js': '// the SDK\n',
        });
      });

      group(
        'when a Release build signed by "Developer ID Application: Example (ABCDE12345)", with the hardened runtime and --timestamp, carries it,',
        () {
          late ProcessResult carried;

          setUpAll(() async {
            carried = await _carry(
              root,
              into: 'release',
              configuration: 'Release',
              defines: ['RUDDR_BUILD=b1'],
              signing: {
                'EXPANDED_CODE_SIGN_IDENTITY':
                    'Developer ID Application: Example (ABCDE12345)',
                'ENABLE_HARDENED_RUNTIME': 'YES',
                'OTHER_CODE_SIGN_FLAGS': '--timestamp',
              },
            );
          });

          test('then the build ends well.', () {
            expect(carried.exitCode, 0, reason: '${carried.stderr}');
          });

          test(
            'then the server\'s two programs are signed by that Developer ID, with the hardened runtime, a secure timestamp and Server.entitlements.',
            () {
              final server =
                  '$root/release/Ruddr.app/Contents/Resources/server';
              expect(
                textAt('$root/codesign-asked')!
                    .split('\n')
                    .where(
                      (line) => line.isNotEmpty && !line.endsWith('.dylib'),
                    )
                    .toSet(),
                {
                  '--force --sign Developer ID Application: Example (ABCDE12345) --options runtime --timestamp --entitlements $root/ruddr_flutter/macos/Runner/Server.entitlements $server/bundle/bin/main',
                  '--force --sign Developer ID Application: Example (ABCDE12345) --options runtime --timestamp --entitlements $root/ruddr_flutter/macos/Runner/Server.entitlements $server/ruddr',
                },
              );
            },
          );

          test(
            'then its library is signed by that Developer ID, with the hardened runtime and a secure timestamp, and no entitlements.',
            () {
              final server =
                  '$root/release/Ruddr.app/Contents/Resources/server';
              expect(
                textAt('$root/codesign-asked')!
                    .split('\n')
                    .where((line) => line.endsWith('.dylib'))
                    .toList(),
                [
                  '--force --sign Developer ID Application: Example (ABCDE12345) --options runtime --timestamp $server/bundle/lib/libsqlite3.dylib',
                ],
              );
            },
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

/// iroh's library's file, as build_bundle.sh names it on the machine it
/// runs on.
final _irohFile = Platform.isMacOS
    ? 'libirohdart_ffi.dylib'
    : 'libirohdart_ffi.so';

/// The checkout's lock of the SDK Grok's reader runs on.
const _lock = '{"lockfileVersion": 3}\n';

/// A scratch checkout, named for [prefix], as carry_server.sh reaches it:
/// the server's build scripts and the Mac project's phase and LaunchAgent,
/// as they are here, with the server's sources each a line; a Dart that
/// builds each program as a script, and a library beside the server's;
/// iroh's library, a stand-in, which [_carry] names as this machine's; an
/// npm that says it ran, in `npm-ran`; and [tools], each a script's body by
/// its name, first on PATH. The SDK of Grok's reader isn't there.
Future<String> _checkout(
  String prefix, {
  Map<String, String> tools = const {},
}) async {
  final root = await newScratch(prefix);
  await writeFiles(
    '$root/ruddr_server',
    {
      'tool/build_bundle.sh': await File('tool/build_bundle.sh').readAsString(),
      'tool/grok_sdk.sh': await File('tool/grok_sdk.sh').readAsString(),
      'tool/install.sh': '',
      'tool/uninstall.sh': '',
      'tool/restore.sh': '',
      'config/production.yaml': '',
      'config/models.yaml': '',
      'grok/package-lock.json': _lock,
      'hooks/on-stop.sh': '',
      'migrations/m1/migration.sql': '',
    },
    runnable: {'tool/build_bundle.sh', 'tool/grok_sdk.sh'},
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
      'Runner/Server.entitlements': await File(
        '../ruddr_flutter/macos/Runner/Server.entitlements',
      ).readAsString(),
    },
    runnable: {'carry_server.sh'},
  );
  await writeFiles(
    root,
    {
      'tools/npm': '#!/bin/sh\ntouch "$root/npm-ran"\nmkdir -p node_modules\n',
      'iroh/libirohdart_ffi': 'iroh\'s library\n',
      // `dart build cli … --output <folder>` makes <folder>/bundle/bin/main
      // and a library in <folder>/bundle/lib;
      // `dart compile exe … -o <file>` makes <file>.
      'flutter/bin/dart':
          '#!/bin/sh\n'
          'for arg do out=\$arg; done\n'
          'if [ "\$1" = build ]; then\n'
          '  mkdir -p "\$out/bundle/bin" "\$out/bundle/lib"\n'
          '  printf \'a library\\n\' > "\$out/bundle/lib/libsqlite3.dylib"\n'
          '  out="\$out/bundle/bin/main"\n'
          'fi\n'
          'printf \'#!/bin/sh\\n\' > "\$out"\n'
          'chmod +x "\$out"\n',
    },
    runnable: {'tools/npm', 'flutter/bin/dart'},
  );
  await writeFiles(
    '$root/tools',
    {
      for (final MapEntry(:key, :value) in tools.entries)
        key: '#!/bin/sh\n$value',
    },
    runnable: tools.keys.toSet(),
  );
  return root;
}

/// Runs [root]'s carry_server.sh as Xcode runs it for a build of
/// [configuration], Flutter giving it [defines], each `KEY=VALUE`, as its
/// DART_DEFINES, with the app's bundle in `<into>/Ruddr.app` and Xcode's
/// own scratch in `<into>.temp`, so each build has its own, and Xcode's
/// [signing] settings, such as EXPANDED_CODE_SIGN_IDENTITY.
Future<ProcessResult> _carry(
  String root, {
  required String into,
  required String configuration,
  required List<String> defines,
  Map<String, String> signing = const {},
}) => Process.run(
  '$root/ruddr_flutter/macos/carry_server.sh',
  const [],
  environment: {
    'PATH': '$root/tools:/usr/bin:/bin',
    'HOME': '$root/home',
    // iroh's library, a stand-in, as this machine built it (S479).
    'RUDDR_IROH_LIBRARY': '$root/iroh/libirohdart_ffi',
    'CONFIGURATION': configuration,
    'DART_DEFINES': [
      for (final define in defines) base64.encode(utf8.encode(define)),
    ].join(','),
    'PROJECT_DIR': '$root/ruddr_flutter/macos',
    'TARGET_BUILD_DIR': '$root/$into',
    'CONTENTS_FOLDER_PATH': 'Ruddr.app/Contents',
    'TARGET_TEMP_DIR': '$root/$into.temp',
    'FLUTTER_ROOT': '$root/flutter',
    ...signing,
  },
  includeParentEnvironment: false,
);
