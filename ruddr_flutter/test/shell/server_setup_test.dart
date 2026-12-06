import 'dart:io';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/carried_server.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart';

import '../support/carried_build.dart';
import '../support/wsl.dart';

// The server the Linux and Windows apps carry and set up (S282; platform.md,
// *The app sets up its own server at its first start*): `server/` beside
// the executable, its install.sh run with its archive, on Linux in place
// and from Windows inside WSL, and systemd asked whether it has the
// server's unit.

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
    },
  );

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

  test('Given the Linux app\'s server/, whose install.sh never ends, '
      'when the app sets the server up with no time to give it, '
      'then it fails, saying install.sh didn\'t end in that time.', () async {
    final folder = '${await scratch()}/server';
    await write('$folder/install.sh', '#!/bin/sh\nexec sleep 60\n');
    await write('$folder/ruddr.tar.gz', 'archive');

    final failed = LinuxServerSetup(folder).install(within: Duration.zero);

    await expectLater(
      failed,
      throwsA(
        isA<SetupFailed>().having(
          (failure) => failure.words,
          'words',
          "install.sh didn't end in 0 s",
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
    'Given the Windows app\'s server/ at C:\\Users\\you\\AppData\\Local\\Ruddr\\server, and WSL whose install ends well,',
    () {
      late FakeWsl wsl;

      setUp(() => wsl = FakeWsl());

      test(
        'when the app sets the server up in WSL\'s default, '
        'then install.sh runs there with the archive, each as WSL names it.',
        () async {
          await WslServerSetup(
            r'C:\Users\you\AppData\Local\Ruddr\server',
            wsl: wsl,
          ).install(within: const Duration(minutes: 2));

          expect(
            [
              for (final (:distro, :command) in wsl.execs) [distro, ...command],
            ],
            [
              [
                null,
                'sh',
                '-c',
                r'exec sh "$(wslpath -u "$1")" "$(wslpath -u "$2")"',
                'sh',
                r'C:\Users\you\AppData\Local\Ruddr\server\install.sh',
                r'C:\Users\you\AppData\Local\Ruddr\server\ruddr.tar.gz',
              ],
            ],
          );
        },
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

  test('Given WSL whose install runs out of its 2 minutes, '
      'when the Windows app sets the server up, '
      'then it fails, saying install.sh didn\'t end in 120 s.', () async {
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
          "install.sh didn't end in 120 s",
        ),
      ),
    );
  });
}
