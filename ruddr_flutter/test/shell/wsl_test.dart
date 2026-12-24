import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';

// What the app reads of `wsl.exe` (startup.md; A179's probe): the distros
// running, its default, the first line of a failure, in UTF-8 or UTF-16,
// and the distro this machine keeps.

/// [text] as UTF-16LE, as a WSL that doesn't read `WSL_UTF8` writes it,
/// with its byte order mark when [mark].
List<int> utf16Of(String text, {bool mark = false}) => [
  if (mark) ...[0xFF, 0xFE],
  for (final unit in text.codeUnits) ...[unit & 0xFF, unit >> 8],
];

/// A `wsl.exe` in [folder] that does what [script], a shell's, says.
Future<WslExe> wslExeIn(Directory folder, String script) async {
  final exe = File('${folder.path}/wsl.exe')
    ..writeAsStringSync('#!/bin/sh\n$script');
  await Process.run('chmod', ['+x', exe.path]);
  return WslExe(executable: exe.path);
}

void main() {
  test(
    'Given `--list --running --quiet` naming Ubuntu and podman-machine-default, one a line, '
    'when its distros are read, '
    'then they are Ubuntu and podman-machine-default.',
    () {
      expect(distrosIn('Ubuntu\r\npodman-machine-default\r\n'), {
        'Ubuntu',
        'podman-machine-default',
      });
    },
  );

  test('Given `--list --running` saying in words that no distro runs, '
      'when its distros are read, '
      'then none runs.', () {
    expect(distrosIn('There are no running distributions.\r\n'), isEmpty);
  });

  test("Given `--list --verbose` marking Debian with *, Ubuntu after it, "
      'when its default is read, '
      'then it is Debian.', () {
    const verbose =
        '  NAME      STATE      VERSION\r\n'
        '* Debian    Stopped    2\r\n'
        '  Ubuntu    Running    2\r\n';

    expect(defaultDistroIn(verbose), 'Debian');
  });

  test('Given `--list --verbose` marking no distro, '
      'when its default is read, '
      'then there is none.', () {
    expect(defaultDistroIn('  NAME  STATE  VERSION\r\n'), isNull);
  });

  test('Given a failure written as a blank line, its words, then its code, '
      'when its first line is read, '
      'then it is its words.', () {
    const failure =
        '\r\nThe distribution is being updated.\r\n'
        'Error code: Wsl/Service/WSL_E_DISTRO_NOT_FOUND\r\n';

    expect(firstLineOf(failure), 'The distribution is being updated.');
  });

  test('Given Ubuntu written in UTF-8, as WSL_UTF8 asks, '
      'when it is read, '
      'then it is Ubuntu.', () {
    expect(wslText(utf8.encode('Ubuntu\r\n')), 'Ubuntu\r\n');
  });

  test('Given Ubuntu written in UTF-16, with no byte order mark, '
      'when it is read, '
      'then it is Ubuntu.', () {
    expect(wslText(utf16Of('Ubuntu\r\n')), 'Ubuntu\r\n');
  });

  test('Given Ubuntu written in UTF-16, after its byte order mark, '
      'when it is read, '
      'then it is Ubuntu.', () {
    expect(wslText(utf16Of('Ubuntu\r\n', mark: true)), 'Ubuntu\r\n');
  });

  group('Given a wsl.exe that never ends,', () {
    late Directory folder;
    late WslExe wsl;

    setUpAll(() async {
      folder = Directory.systemTemp.createTempSync('ruddr-wsl-exe-');
      wsl = await wslExeIn(
        folder,
        'echo \$\$ > "${folder.path}/pid"\nexec sleep 600\n',
      );
    });

    tearDownAll(() {
      folder.deleteSync(recursive: true);
    });

    group('when WSL is started within 1 s,', () {
      Object? failed;
      late int pid;

      setUpAll(() async {
        try {
          await wsl.start(null, within: const Duration(seconds: 1));
        } on WslFailed catch (error) {
          failed = error;
        }
        pid = int.parse(File('${folder.path}/pid').readAsStringSync().trim());
      });

      tearDownAll(() {
        if (Directory('/proc/$pid').existsSync()) Process.killPid(pid);
      });

      test("then the start fails, saying it didn't start in 1 s.", () {
        expect((failed! as WslFailed).words, "didn't start in 1 s");
      });

      test('then its wsl.exe was stopped before it failed.', () {
        expect(Directory('/proc/$pid').existsSync(), isFalse);
      });
    });
  });

  group('Given a wsl.exe that runs its command,', () {
    late Directory folder;
    late WslExe wsl;

    setUpAll(() async {
      folder = Directory.systemTemp.createTempSync('ruddr-wsl-exe-');
      wsl = await wslExeIn(
        folder,
        'while [ "\$1" != --exec ]; do shift; done\n'
        'shift\n'
        'PATH="${folder.path}/bin:\$PATH" exec "\$@"\n',
      );
      // Its `sleep` says for how long, and by which process, then sleeps.
      await Process.run('mkfifo', ['${folder.path}/sleeps']);
      final sleep = File('${folder.path}/bin/sleep')
        ..createSync(recursive: true)
        ..writeAsStringSync(
          '#!/bin/sh\n'
          'echo "\$1 \$\$" > "${folder.path}/sleeps"\n'
          'exec /bin/sleep "\$1"\n',
        );
      await Process.run('chmod', ['+x', sleep.path]);
    });

    tearDownAll(() {
      folder.deleteSync(recursive: true);
    });

    group('when Ubuntu is started,', () {
      late Duration stays;
      late int pid;

      setUpAll(() async {
        await wsl.start('Ubuntu', within: const Duration(seconds: 30));
        final said = await Process.run('timeout', [
          '30',
          'head',
          '-n1',
          '${folder.path}/sleeps',
        ]);
        final [seconds, process] = '${said.stdout}'.trim().split(' ');
        stays = Duration(seconds: int.parse(seconds));
        pid = int.parse(process);
      });

      tearDownAll(() {
        Process.killPid(pid);
      });

      test(
        'then its wsl.exe stays for 10 minutes once the start is over, so that a slow Ubuntu reaches the server.',
        () {
          expect(stays, const Duration(minutes: 10));
        },
      );
    });
  });

  test(
    'Given a wsl.exe that says "The distribution is being updated." and ends with 1, '
    'when WSL is started, '
    'then the start fails in those words.',
    () async {
      final folder = Directory.systemTemp.createTempSync('ruddr-wsl-exe-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final wsl = await wslExeIn(
        folder,
        'echo "The distribution is being updated."\nexit 1\n',
      );

      final started = wsl.start(null, within: const Duration(seconds: 30));

      await expectLater(
        started,
        throwsA(
          isA<WslFailed>().having(
            (failed) => failed.words,
            'words',
            'The distribution is being updated.',
          ),
        ),
      );
    },
  );

  test(
    "Given a wsl.exe that says the user's session timed out and never runs its command, "
    'when WSL is started within 1 s, '
    "then the start fails, saying it didn't start in 1 s.",
    () async {
      final folder = Directory.systemTemp.createTempSync('ruddr-wsl-exe-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final wsl = await wslExeIn(
        folder,
        'echo "wsl: Timed out waiting for user session"\nexec sleep 600\n',
      );

      final started = wsl.start(null, within: const Duration(seconds: 1));

      await expectLater(
        started,
        throwsA(
          isA<WslFailed>().having(
            (failed) => failed.words,
            'words',
            "didn't start in 1 s",
          ),
        ),
      );
    },
  );

  group('Given a folder for the app to keep its files in,', () {
    late Directory folder;

    setUp(() {
      folder = Directory.systemTemp.createTempSync('ruddr-wsl-');
    });

    tearDown(() {
      folder.deleteSync(recursive: true);
    });

    test('when Debian is kept and read back, '
        'then it is Debian.', () async {
      final kept = WslFile(File('${folder.path}/ruddr/wsl.json'));

      await kept.write('Debian');

      expect(await kept.read(), 'Debian');
    });

    test('when it is read with nothing kept, '
        'then it names no distro.', () async {
      final kept = WslFile(File('${folder.path}/ruddr/wsl.json'));

      final read = await kept.read();

      expect(read, isNull);
    });
  });
}
