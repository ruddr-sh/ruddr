import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform, listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/carried_server.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart';
import 'package:ruddr_flutter/src/shell/windows_package.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';

import '../support/carried_build.dart';
import '../support/programs.dart';
import '../support/registry.dart';
import '../support/wsl.dart';

// The server the Linux and Windows apps carry and set up (S282; platform.md,
// *The app sets up its own server at its first start*): `server/` beside
// the executable, its install.sh run with its archive, on Linux in place
// and from Windows inside WSL, given it through its input (A406), and
// systemd asked whether it has the server's unit.

/// A scratch folder for the test, gone after it.
Future<String> scratch() async {
  final folder = await Directory.systemTemp.createTemp('server-setup.');
  addTearDown(() => folder.delete(recursive: true));
  return folder.path;
}

/// Writes [text] at [path], its folder made, runnable when [runnable].
Future<void> write(String path, String text, {bool runnable = false}) async {
  await File(path).parent.create(recursive: true);
  await File(path).writeAsString(text);
  if (runnable) await Process.run('chmod', ['755', path]);
}

/// Makes [path], an archive as `stage_server.sh` stages the server's: in its
/// `ruddr/`, [installSh] as its install.sh, and [payload] beside it.
Future<void> archive(
  String path, {
  required String installSh,
  List<int> payload = const [],
}) async {
  final from = '${File(path).parent.path}.from';
  await write('$from/ruddr/install.sh', installSh);
  await File('$from/ruddr/payload').writeAsBytes(payload);
  await File(path).parent.create(recursive: true);
  final made = await runProgram('tar', ['-czf', path, '-C', from, 'ruddr']);
  if (made.exitCode != 0) throw StateError('${made.stderr}');
}

void main() {
  group(
    'Given a Linux app whose server/ holds install.sh, ruddr.tar.gz and changes.json naming b7, its number 7,',
    () {
      late String app;

      setUp(() async {
        app = await scratch();
        await write('$app/server/install.sh', '#!/bin/sh\n');
        await write('$app/server/ruddr.tar.gz', 'archive');
        await write(
          '$app/server/changes.json',
          '{"build": "b7", "buildNumber": 7, "changes": []}\n',
        );
      });

      test('when its start reads the server it carries, '
          'then it carries b7, number 7, from its server/.', () async {
        expect(
          await carriedServerOf('$app/ruddr', TargetPlatform.linux),
          CarriedServer(build: 'b7', buildNumber: 7, folder: '$app/server'),
        );
      });
    },
  );

  test(
    'Given a Linux app whose server/ holds install.sh and ruddr.tar.gz, and no changes.json, as from a checkout without git, '
    'when its start reads the server it carries, '
    'then it carries one with no build and no number.',
    () async {
      final app = await scratch();
      await write('$app/server/install.sh', '#!/bin/sh\n');
      await write('$app/server/ruddr.tar.gz', 'archive');

      expect(
        await carriedServerOf('$app/ruddr', TargetPlatform.linux),
        CarriedServer(build: '', folder: '$app/server'),
      );
    },
  );

  test('Given a Linux app whose server/ holds install.sh and no archive, '
      'when its start reads the server it carries, '
      'then it carries none.', () async {
    final app = await scratch();
    await write('$app/server/install.sh', '#!/bin/sh\n');

    expect(await carriedServerOf('$app/ruddr', TargetPlatform.linux), isNull);
  });

  group(
    'Given the Linux app with a server staged in its server/: an install.sh, a ruddr.tar.gz and a changes.json naming b7, its number 7,',
    () {
      late String root;

      setUp(() async {
        root = await scratch();
        await write('$root/app/server/install.sh', '#!/bin/sh\n');
        await write('$root/app/server/ruddr.tar.gz', 'archive');
        await write(
          '$root/app/server/changes.json',
          '{"build": "b7", "buildNumber": 7, "changes": []}\n',
        );
      });

      test(
        'when a Release build installs it, '
        'then the app run from it carries b7, number 7, from the server/ beside it.',
        () async {
          await installBuild(
            app: '$root/app',
            bundle: '$root/bundle',
            config: 'Release',
          );

          expect(
            await carriedServerOf('$root/bundle/ruddr', TargetPlatform.linux),
            CarriedServer(
              build: 'b7',
              buildNumber: 7,
              folder: '$root/bundle/server',
            ),
          );
        },
      );

      test(
        'when a Profile build installs it, '
        'then the app run from it carries b7, number 7, from the server/ beside it.',
        () async {
          await installBuild(
            app: '$root/app',
            bundle: '$root/bundle',
            config: 'Profile',
          );

          expect(
            await carriedServerOf('$root/bundle/ruddr', TargetPlatform.linux),
            CarriedServer(
              build: 'b7',
              buildNumber: 7,
              folder: '$root/bundle/server',
            ),
          );
        },
      );

      test(
        'when a Release build installs it, then a Debug build into the same folder, '
        'then the app run from it carries none.',
        () async {
          await installBuild(
            app: '$root/app',
            bundle: '$root/bundle',
            config: 'Release',
          );
          await installBuild(
            app: '$root/app',
            bundle: '$root/bundle',
            config: 'Debug',
          );

          expect(
            await carriedServerOf('$root/bundle/ruddr', TargetPlatform.linux),
            isNull,
          );
        },
      );
    },
  );

  test('Given the Linux app with nothing staged in its server/, '
      'when a Release build installs it, '
      'then the app run from it carries none.', () async {
    final root = await scratch();

    await installBuild(
      app: '$root/app',
      bundle: '$root/bundle',
      config: 'Release',
    );

    expect(
      await carriedServerOf('$root/bundle/ruddr', TargetPlatform.linux),
      isNull,
    );
  });

  group(
    'Given the Linux app\'s server/, whose install.sh writes down what it\'s given and ends well,',
    () {
      late String folder;

      setUp(() async {
        folder = '${await scratch()}/server';
        await write(
          '$folder/install.sh',
          '#!/bin/sh\nprintf \'%s\\n\' "\$@" > "\$(dirname "\$0")/given"\n',
        );
        await write('$folder/ruddr.tar.gz', 'archive');
      });

      test('when the app sets the server up, '
          'then install.sh is given the archive beside it.', () async {
        await LinuxServerSetup(
          folder,
        ).install(within: const Duration(minutes: 2));

        expect(
          File('$folder/given').readAsStringSync(),
          '$folder/ruddr.tar.gz\n',
        );
      });

      test('when the app sets the server up by itself, '
          'then install.sh is told so, and given the archive.', () async {
        await LinuxServerSetup(
          folder,
        ).install(within: const Duration(minutes: 2), unasked: true);

        expect(
          File('$folder/given').readAsStringSync(),
          '--unasked\n$folder/ruddr.tar.gz\n',
        );
      });
    },
  );

  group(
    "Given a Linux app's server/, whose install.sh writes down the app it's put in by,",
    () {
      late String folder;

      setUp(() async {
        folder = '${await scratch()}/server';
        await write(
          '$folder/install.sh',
          '#!/bin/sh\nprintf \'%s\' "\${RUDDR_APP-unnamed}" > "\$(dirname "\$0")/named"\n',
        );
        await write('$folder/ruddr.tar.gz', 'archive');
      });

      test('when the app in ~/.local/share/ruddr-app sets the server up, '
          'then install.sh is told that folder (A554).', () async {
        await LinuxServerSetup(
          folder,
          app: 'linux:/home/ana/.local/share/ruddr-app',
        ).install(within: const Duration(minutes: 2));

        expect(
          File('$folder/named').readAsStringSync(),
          'linux:/home/ana/.local/share/ruddr-app',
        );
      });

      test('when an app with no name of its own sets the server up, '
          'then install.sh is told that it has none (A554).', () async {
        await LinuxServerSetup(
          folder,
        ).install(within: const Duration(minutes: 2));

        expect(File('$folder/named').readAsStringSync(), '');
      });
    },
  );

  test(
    "Given the Windows app's server/, whose archive's install.sh writes down the app it's put in by, and WSL, "
    'when the app of the package Tide.Ruddr_0a1b2c3d4e5f6 sets the server up, '
    'then install.sh is told that package (A554).',
    () async {
      final root = await scratch();
      await archive(
        '$root/server/ruddr.tar.gz',
        installSh:
            '#!/bin/sh\nprintf \'%s\' "\${RUDDR_APP-unnamed}" > "$root/named"\n',
      );
      await Directory('$root/tmp').create();

      await WslServerSetup(
        '$root/server',
        wsl: await wslHere(root, temporary: '$root/tmp'),
        app: 'windows:Tide.Ruddr_0a1b2c3d4e5f6',
      ).install(within: const Duration(minutes: 2));

      expect(
        File('$root/named').readAsStringSync(),
        'windows:Tide.Ruddr_0a1b2c3d4e5f6',
      );
    },
  );

  test('Given Ruddr on Windows in the package Tide.Ruddr_0a1b2c3d4e5f6, '
      'when it is asked its name, '
      "then it is the package's family (A554).", () async {
    final name = await appNameOf(
      r'C:\Program Files\WindowsApps\Tide.Ruddr_1.0.7.0_x64\ruddr.exe',
      TargetPlatform.windows,
      package: const WindowsPackage('Tide.Ruddr_0a1b2c3d4e5f6!Ruddr'),
    );

    expect(name, 'windows:Tide.Ruddr_0a1b2c3d4e5f6');
  });

  test('Given a build of your own on Windows, in no package, '
      'when it is asked its name, '
      'then it has none (A554).', () async {
    final name = await appNameOf(r'C:\ruddr\ruddr.exe', TargetPlatform.windows);

    expect(name, '');
  });

  group('Given Ruddr in a folder on Linux,', () {
    late String app;

    setUp(() async {
      app = await scratch();
    });

    test('when the install.sh that put it there is beside it, '
        'and it is asked its name, '
        'then it is that folder (A554).', () async {
      await write('$app/install.sh', '');

      final name = await appNameOf('$app/ruddr', TargetPlatform.linux);

      expect(name, 'linux:$app');
    });

    test('when no install.sh is beside it, as in a build of your own, '
        'and it is asked its name, '
        'then it has none (A554).', () async {
      final name = await appNameOf('$app/ruddr', TargetPlatform.linux);

      expect(name, '');
    });
  });

  test(
    'Given the Linux app\'s server/, whose install.sh says "install.sh: the check failed; the service is as it was." and ends with 1, '
    'when the app sets the server up, '
    'then it fails in those words, "install.sh: " taken off.',
    () async {
      final folder = '${await scratch()}/server';
      await write(
        '$folder/install.sh',
        '#!/bin/sh\n'
            'echo "Staging" \n'
            'echo "install.sh: the check failed; the service is as it was." >&2\n'
            'exit 1\n',
      );
      await write('$folder/ruddr.tar.gz', 'archive');

      final failed = LinuxServerSetup(
        folder,
      ).install(within: const Duration(minutes: 2));

      await expectLater(
        failed,
        throwsA(
          isA<SetupFailed>().having(
            (failure) => failure.words,
            'words',
            'the check failed; the service is as it was.',
          ),
        ),
      );
    },
  );

  test(
    'Given the Linux app\'s server/, whose install.sh puts the server in, and says that it stops when you sign out and that `sudo loginctl enable-linger mia` keeps it, '
    'when the app sets the server up, '
    'then it ends well, with that command (S953).',
    () async {
      final folder = '${await scratch()}/server';
      await write(
        '$folder/install.sh',
        '#!/bin/sh\n'
            'echo "install.sh: Ruddr stops when you sign out, and its agents with it. To keep them running, run: sudo loginctl enable-linger mia" >&2\n'
            'echo "Ruddr\'s server is installed and running."\n',
      );
      await write('$folder/ruddr.tar.gz', 'archive');

      final command = await LinuxServerSetup(
        folder,
      ).install(within: const Duration(minutes: 2));

      expect(command, 'sudo loginctl enable-linger mia');
    },
  );

  test(
    'Given the Linux app\'s server/, whose install.sh puts the server in, and says that copying the roles failed, '
    'when the app sets the server up, '
    'then it ends well, with no command (S953).',
    () async {
      final folder = '${await scratch()}/server';
      await write(
        '$folder/install.sh',
        '#!/bin/sh\n'
            'echo "install.sh: copying the roles into /home/mia/.local/share/ruddr/roles failed; the server runs without the missing ones." >&2\n',
      );
      await write('$folder/ruddr.tar.gz', 'archive');

      final command = await LinuxServerSetup(
        folder,
      ).install(within: const Duration(minutes: 2));

      expect(command, isNull);
    },
  );

  test('Given the Linux app\'s server/, whose install.sh never ends, '
      'when the app sets the server up, and its 2 minutes are up as install.sh runs, '
      'then it fails, saying the installer took too long.', () async {
    final folder = '${await scratch()}/server';
    await write(
      '$folder/install.sh',
      '#!/bin/sh\necho runs > "$folder/runs"\nexec sleep 60\n',
    );
    await write('$folder/ruddr.tar.gz', 'archive');

    final failed = timeUp(
      const Duration(minutes: 2),
      once: () => said(File('$folder/runs')),
      run: () =>
          LinuxServerSetup(folder).install(within: const Duration(minutes: 2)),
    );

    await expectLater(
      failed,
      throwsA(
        isA<SetupFailed>().having(
          (failure) => failure.words,
          'words',
          'The installer took too long. Try again.',
        ),
      ),
    );
  });

  test('Given a systemctl that has the server\'s unit, '
      'when the Linux app asks whether the server is set up, '
      'then it is.', () async {
    final systemctl = '${await scratch()}/systemctl';
    await write(
      systemctl,
      '#!/bin/sh\n[ "\$*" = "--user cat ruddr-server.service" ]\n',
      runnable: true,
    );

    final installed = await LinuxServerSetup(
      '/nowhere',
      systemctl: systemctl,
    ).installed();

    expect(installed, isTrue);
  });

  test('Given a systemctl that has no unit of the server\'s, '
      'when the Linux app asks whether the server is set up, '
      'then it isn\'t.', () async {
    final systemctl = '${await scratch()}/systemctl';
    await write(systemctl, '#!/bin/sh\nexit 1\n', runnable: true);

    final installed = await LinuxServerSetup(
      '/nowhere',
      systemctl: systemctl,
    ).installed();

    expect(installed, isFalse);
  });

  test('Given no systemctl, as with no systemd, '
      'when the Linux app asks whether the server is set up, '
      'then it isn\'t.', () async {
    final installed = await LinuxServerSetup(
      '/nowhere',
      systemctl: '${await scratch()}/no-systemctl',
    ).installed();

    expect(installed, isFalse);
  });

  group(
    'Given WSL, Ubuntu its distro, whose systemd has the server\'s unit,',
    () {
      late FakeWsl wsl;

      setUp(() {
        wsl = FakeWsl(running: {'Ubuntu'})
          ..answer = (command) => (code: 0, out: '[Unit]\n', err: '');
      });

      test('when the Windows app asks whether the server is set up in Ubuntu, '
          'then it is, as systemctl --user cat says in Ubuntu.', () async {
        final installed = await WslServerSetup(
          r'C:\Users\you\AppData\Local\Ruddr\server',
          wsl: wsl,
        ).installed(distro: 'Ubuntu');

        expect(
          [
            installed,
            for (final (:distro, :command) in wsl.execs) [distro, ...command],
          ],
          [
            true,
            ['Ubuntu', 'systemctl', '--user', 'cat', 'ruddr-server.service'],
          ],
        );
      });
    },
  );

  group(
    "Given the Windows app's server/, whose 3 MB archive's install.sh keeps a copy of the archive it's given, and WSL,",
    () {
      late String root;
      late WslServerSetup setup;

      setUpAll(() async {
        root = await scratch();
        await archive(
          '$root/server/ruddr.tar.gz',
          installSh: '#!/bin/sh\ncp "\$1" "$root/given.tar.gz"\n',
          // Bytes that don't compress, each of the 256 among them.
          payload: [
            for (var at = 0, next = 406; at < 3 << 20; at++)
              (next = (next * 1103515245 + 12345) & 0x7fffffff) >> 16 & 0xff,
          ],
        );
        await Directory('$root/tmp').create();
        setup = WslServerSetup(
          '$root/server',
          wsl: await wslHere(root, temporary: '$root/tmp'),
        );
      });

      group('when the app sets the server up,', () {
        setUpAll(() => setup.install(within: const Duration(minutes: 2)));

        test('then install.sh is given the archive whole.', () {
          final given = File('$root/given.tar.gz').readAsBytesSync();
          final carried = File('$root/server/ruddr.tar.gz').readAsBytesSync();

          expect(listEquals(given, carried), isTrue);
        });

        test("then nothing of it is left in WSL's temporary folder.", () {
          expect(Directory('$root/tmp').listSync(), isEmpty);
        });
      });
    },
  );

  test(
    "Given the Windows app's server/, whose archive's install.sh keeps what it's told, and WSL, "
    'when the app sets the server up by itself, '
    'then install.sh is told so, and given the archive.',
    () async {
      final root = await scratch();
      await archive(
        '$root/server/ruddr.tar.gz',
        installSh:
            '#!/bin/sh\nprintf "%s %s" "\$1" "\${2##*/}" > "$root/told"\n',
      );
      await Directory('$root/tmp').create();
      final setup = WslServerSetup(
        '$root/server',
        wsl: await wslHere(root, temporary: '$root/tmp'),
      );

      await setup.install(within: const Duration(minutes: 2), unasked: true);

      expect(File('$root/told').readAsStringSync(), '--unasked ruddr.tar.gz');
    },
  );

  group(
    'Given the Windows app\'s server/, whose archive\'s install.sh says "install.sh: the check failed; the service is as it was." and ends with 1, and WSL,',
    () {
      late String root;
      late WslServerSetup setup;

      setUpAll(() async {
        root = await scratch();
        await archive(
          '$root/server/ruddr.tar.gz',
          installSh:
              '#!/bin/sh\n'
              'echo "Staging"\n'
              'echo "install.sh: the check failed; the service is as it was." >&2\n'
              'exit 1\n',
        );
        await Directory('$root/tmp').create();
        setup = WslServerSetup(
          '$root/server',
          wsl: await wslHere(root, temporary: '$root/tmp'),
        );
      });

      group('when the app sets the server up,', () {
        Object? failure;

        setUpAll(() async {
          try {
            await setup.install(within: const Duration(minutes: 2));
          } on SetupFailed catch (failed) {
            failure = failed;
          }
        });

        test('then it fails in those words, "install.sh: " taken off.', () {
          expect('$failure', 'the check failed; the service is as it was.');
        });

        test("then nothing of it is left in WSL's temporary folder.", () {
          expect(Directory('$root/tmp').listSync(), isEmpty);
        });
      });
    },
  );

  group(
    "Given the Windows app's server/, whose archive's install.sh starts a program that takes 20 s, and then says it went on, and WSL,",
    () {
      late String root;
      late WslServerSetup setup;

      setUpAll(() async {
        root = await scratch();
        // Every program of the install holds `runs`, a pipe, while it runs.
        await Process.run('mkfifo', ['$root/runs']);
        await archive(
          '$root/server/ruddr.tar.gz',
          installSh:
              '#!/bin/sh\n'
              'exec 4> "$root/runs"\n'
              'sh -c \'echo "its program started" >> "$root/said"; sleep 20; '
              'echo "its program went on" >> "$root/said"\'\n'
              'echo "install.sh went on" >> "$root/said"\n',
        );
        await Directory('$root/tmp').create();
        setup = WslServerSetup(
          '$root/server',
          wsl: await wslHere(root, temporary: '$root/tmp'),
        );
      });

      group(
        'when the app sets the server up and its 2 minutes are up with that program running,',
        () {
          Object? failure;

          setUpAll(() async {
            final ended = File('$root/runs').openRead().drain<void>();
            final started = File('$root/said');
            try {
              await timeUp(
                const Duration(minutes: 2),
                once: () => said(started),
                run: () => setup.install(within: const Duration(minutes: 2)),
              );
            } on SetupFailed catch (failed) {
              failure = failed;
            }
            // One that never ran it opened no pipe to end.
            if (!said(started)) return;
            await ended.timeout(const Duration(seconds: 30));
          });

          test("then it fails, saying the installer took too long.", () {
            expect('$failure', 'The installer took too long. Try again.');
          });

          test('then neither install.sh nor its program goes on.', () {
            expect(File('$root/said').readAsLinesSync(), [
              'its program started',
            ]);
          });

          test("then nothing of it is left in WSL's temporary folder.", () {
            expect(Directory('$root/tmp').listSync(), isEmpty);
          });
        },
      );
    },
  );

  test(
    'Given the Windows app\'s server/, with a 3 MB archive, and a wsl.exe that says "WSL is being updated." and ends before it reads any of it, '
    'when the app sets the server up, '
    'then it fails in those words.',
    () async {
      final root = await scratch();
      await write('$root/server/ruddr.tar.gz', 'archive' * (3 << 17));
      await write(
        '$root/wsl.exe',
        '#!/bin/sh\necho "WSL is being updated." >&2\nexit 1\n',
        runnable: true,
      );

      final failed = WslServerSetup(
        '$root/server',
        wsl: WslExe(
          registry: registryWithWsl(),
          executable: '$root/wsl.exe',
          program: '$root/wsl.exe',
        ),
      ).install(within: const Duration(minutes: 2));

      await expectLater(
        failed,
        throwsA(
          isA<SetupFailed>().having(
            (failure) => failure.words,
            'words',
            'WSL is being updated.',
          ),
        ),
      );
    },
  );

  test('Given WSL without systemd, where install.sh says so and ends with 1, '
      'when the Windows app sets the server up, '
      'then it fails in install.sh\'s words, "install.sh: " taken off.', () async {
    final wsl = FakeWsl()
      ..answer = (command) => (
        code: 1,
        out: '',
        err:
            "install.sh: Ruddr's service runs on systemd, which this WSL runs without; nothing changed.\n",
      );

    final failed = WslServerSetup(
      r'C:\Ruddr\server',
      wsl: wsl,
    ).install(within: const Duration(minutes: 2));

    await expectLater(
      failed,
      throwsA(
        isA<SetupFailed>().having(
          (failure) => failure.words,
          'words',
          "Ruddr's service runs on systemd, which this WSL runs without; nothing changed.",
        ),
      ),
    );
  });

  test(
    'Given the install.sh the app carries, which waits for the new server, then for the one before it once it took that back, '
    'when both waits run to their end, '
    'then the app still gives it time to say so.',
    () {
      final wait = RegExp(r'^answer_within=\$\{ANSWER_WITHIN:-(\d+)\}$')
          .firstMatch(
            File('../ruddr_server/tool/install.sh')
                .readAsLinesSync()
                .firstWhere((line) => line.startsWith('answer_within=')),
          )!;

      final waits = Duration(seconds: 2 * int.parse(wait[1]!));

      expect(installWithin, greaterThan(waits));
    },
  );

  test('Given WSL whose install runs out of its 2 minutes, '
      'when the Windows app sets the server up, '
      'then it fails, saying the installer took too long.', () async {
    final wsl = FakeWsl()..answer = (command) => null;

    final failed = WslServerSetup(
      r'C:\Ruddr\server',
      wsl: wsl,
    ).install(within: const Duration(minutes: 2));

    await expectLater(
      failed,
      throwsA(
        isA<SetupFailed>().having(
          (failure) => failure.words,
          'words',
          'The installer took too long. Try again.',
        ),
      ),
    );
  });
}
