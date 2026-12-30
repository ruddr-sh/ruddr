import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';
import 'package:ruddr_flutter/src/shell/wsl_set_up.dart' show installWhy;

import '../support/registry.dart';
import '../support/windows_programs.dart';
import '../support/wsl.dart' show said, timeUp;

// What the app reads of `wsl.exe` (startup.md; A179's probe): the distros
// running and those here, the first line of a failure, in UTF-8 or UTF-16,
// and the distro this machine keeps; that it runs none of it on a PC with no
// WSL; and what it runs to put an Ubuntu in (A465).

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
  return WslExe(
    registry: registryWithWsl(),
    executable: exe.path,
    program: exe.path,
  );
}

/// WSL's entries in the registry, as `reg.exe` writes them: Debian, opened
/// long ago, and Ubuntu as [state] and [runOobe] have it, starting as [uid],
/// with [flags].
String _entries({
  required int state,
  required int runOobe,
  String uid = '0x0',
  String flags = '0xf',
}) =>
    r'''

HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Lxss
    DefaultDistribution    REG_SZ    {5b1c0c2e-4a0f-4d0b-9f0e-2f6d3c1a7e11}
    DefaultVersion    REG_DWORD    0x2

HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Lxss\{5b1c0c2e-4a0f-4d0b-9f0e-2f6d3c1a7e11}
    State    REG_DWORD    0x1
    DistributionName    REG_SZ    Debian
    Version    REG_DWORD    0x2
    DefaultUid    REG_DWORD    0x3e8
    RunOOBE    REG_DWORD    0x0

HKEY_CURRENT_USER\Software\Microsoft\Windows\CurrentVersion\Lxss\{c2f7a9d4-88b3-4f7e-8a55-0d9b6e4c3f22}
'''
    '    State    REG_DWORD    0x$state\n'
    '    DistributionName    REG_SZ    Ubuntu\n'
    '    Version    REG_DWORD    0x2\n'
    '    DefaultUid    REG_DWORD    $uid\n'
    '    RunOOBE    REG_DWORD    0x$runOobe\n'
    '    Flags    REG_DWORD    $flags\n';

final _ubuntuGoingIn = _entries(state: 3, runOobe: 1);
final _ubuntuUnopened = _entries(state: 1, runOobe: 1);
final _ubuntuWithItsPerson = _entries(state: 1, runOobe: 1, uid: '0x3e8');
final _ubuntuOfVersion1 = _entries(state: 1, runOobe: 1, flags: '0x7');

/// Why what the app [asks] of the `wsl.exe` in [folder] fails, in words, once
/// the time it has, [within], is up as it runs, and whether it still runs then;
/// no words where it doesn't fail.
Future<({String? words, bool runs})> _whyOnceUp(
  Directory folder,
  Duration within,
  Future<Object?> Function() asks,
) async {
  final pid = File('${folder.path}/pid');
  String? words;
  try {
    await timeUp(within, once: () => said(pid), run: asks);
  } on WslFailed catch (failed) {
    words = failed.words;
  }
  return (
    words: words,
    runs: Directory('/proc/${pid.readAsStringSync().trim()}').existsSync(),
  );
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

  test(
    "Given Docker Desktop's and Rancher Desktop's distros, Podman's machine and the app's own check beside Debian and Ubuntu, "
    'when those of yours are asked for, '
    'then they are Debian and Ubuntu, in their order.',
    () {
      expect(
        yoursOf([
          'docker-desktop',
          'docker-desktop-data',
          'Debian',
          'rancher-desktop',
          'rancher-desktop-data',
          'podman-machine-default',
          'ruddr-check',
          'Ubuntu',
        ]),
        ['Debian', 'Ubuntu'],
      );
    },
  );

  test(
    "Given WSL's words as Ubuntu's download fails, after its own on its way, "
    'when why it failed is read, '
    'then it is the first line past those on its way.',
    () {
      const said = (
        code: -1,
        out:
            'Downloading: Ubuntu\r\n'
            'Installing: Ubuntu\r\n'
            'There is not enough space on the disk.\r\n'
            'Error code: Wsl/InstallDistro/ERROR_DISK_FULL\r\n',
        err: '',
      );

      expect(
        installWhy(said, 'Ubuntu'),
        'There is not enough space on the disk.',
      );
    },
  );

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

    group('when WSL is started, and its 2 minutes are up as wsl.exe runs,', () {
      Object? failed;
      int? pid;

      setUpAll(() async {
        final wrote = File('${folder.path}/pid');
        try {
          await timeUp(
            const Duration(minutes: 2),
            once: () => said(wrote),
            run: () => wsl.start(null, within: const Duration(minutes: 2)),
          );
        } on WslFailed catch (error) {
          failed = error;
        }
        if (said(wrote)) pid = int.parse(wrote.readAsStringSync().trim());
      });

      tearDownAll(() {
        if (pid case final pid? when Directory('/proc/$pid').existsSync()) {
          Process.killPid(pid);
        }
      });

      test("then the start fails, saying it didn't start in 120 s.", () {
        expect((failed! as WslFailed).words, "It didn't start in 120 s.");
      });

      test('then its wsl.exe was stopped before it failed.', () {
        expect(
          pid == null ? 'it never ran' : Directory('/proc/$pid').existsSync(),
          isFalse,
        );
      });
    });
  });

  group('Given a WSL that is frozen, whose wsl.exe answers nothing,', () {
    late Directory folder;
    late WslExe wsl;

    setUp(() async {
      folder = Directory.systemTemp.createTempSync('ruddr-wsl-exe-');
      addTearDown(() => folder.deleteSync(recursive: true));
      wsl = await wslExeIn(
        folder,
        'echo \$\$ > "${folder.path}/pid"\nexec sleep 600\n',
      );
    });

    test(
      'when the app asks which distros run, and its 30 s are up, '
      "then it says WSL isn't answering, and that wsl.exe is stopped (A683).",
      () async {
        final why = await _whyOnceUp(
          folder,
          const Duration(seconds: 30),
          wsl.running,
        );

        expect(why, (words: "WSL isn't answering", runs: false));
      },
    );

    test(
      'when the app asks which distros are here, and its 30 s are up, '
      "then it says WSL isn't answering, and that wsl.exe is stopped (A683).",
      () async {
        final why = await _whyOnceUp(
          folder,
          const Duration(seconds: 30),
          wsl.distros,
        );

        expect(why, (words: "WSL isn't answering", runs: false));
      },
    );

    test(
      'when the app asks whether WSL lacks its part of Windows, and its 30 s are up, '
      "then it says WSL isn't answering, and that wsl.exe is stopped (A683).",
      () async {
        final why = await _whyOnceUp(
          folder,
          const Duration(seconds: 30),
          wsl.lacksPart,
        );

        expect(why, (words: "WSL isn't answering", runs: false));
      },
    );

    test(
      'when the app ends Ubuntu, and its 90 s are up, '
      "then it says WSL isn't answering, and that wsl.exe is stopped (A683).",
      () async {
        final why = await _whyOnceUp(
          folder,
          const Duration(seconds: 90),
          () => wsl.terminate('Ubuntu'),
        );

        expect(why, (words: "WSL isn't answering", runs: false));
      },
    );

    test(
      "when the app tries WSL's machine, and the 90 s of an end are up, "
      "then it says WSL isn't answering, and that wsl.exe is stopped (A683).",
      () async {
        final why = await _whyOnceUp(
          folder,
          const Duration(seconds: 90),
          wsl.tryMachine,
        );

        expect(why, (words: "WSL isn't answering", runs: false));
      },
    );
  });

  group(
    'Given a WSL that is frozen, on a PC whose new distros are of version 1,',
    () {
      late Directory folder;
      late WslExe wsl;

      setUp(() async {
        folder = Directory.systemTemp.createTempSync('ruddr-wsl-exe-');
        addTearDown(() => folder.deleteSync(recursive: true));
        final frozen = await wslExeIn(
          folder,
          'echo \$\$ > "${folder.path}/pid"\nexec sleep 600\n',
        );
        final reg = await WindowsPrograms.scratch();
        await reg.put(
          'reg.exe',
          'echo "    DefaultVersion    REG_DWORD    0x1"',
        );
        wsl = WslExe(
          registry: registryWithWsl(),
          executable: frozen.executable,
          program: frozen.program,
          reg: reg.pathOf('reg.exe'),
        );
      });

      test(
        "when the app puts Ubuntu in, and the 30 s WSL has to take version 2 are up, "
        "then it says WSL isn't answering, and that wsl.exe is stopped (A683).",
        () async {
          final why = await _whyOnceUp(
            folder,
            const Duration(seconds: 30),
            () => wsl.install('Ubuntu', started: (_) {}),
          );

          expect(why, (words: "WSL isn't answering", runs: false));
        },
      );
    },
  );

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
    'when WSL is started, and its 2 minutes are up once wsl.exe said so, '
    "then the start fails, saying it didn't start in 120 s.",
    () async {
      final folder = Directory.systemTemp.createTempSync('ruddr-wsl-exe-');
      addTearDown(() => folder.deleteSync(recursive: true));
      final wsl = await wslExeIn(
        folder,
        'echo "wsl: Timed out waiting for user session"\n'
        'echo > "${folder.path}/said"\nexec sleep 600\n',
      );

      final started = timeUp(
        const Duration(minutes: 2),
        once: () => said(File('${folder.path}/said')),
        run: () => wsl.start(null, within: const Duration(minutes: 2)),
      );

      await expectLater(
        started,
        throwsA(
          isA<WslFailed>().having(
            (failed) => failed.words,
            'words',
            "It didn't start in 120 s.",
          ),
        ),
      );
    },
  );

  group("Given a PC with Windows' own small wsl.exe, and no WSL,", () {
    late WindowsPrograms pc;
    late WslExe wsl;

    setUp(() async {
      pc = await WindowsPrograms.scratch();
      await pc.put('wsl.exe', 'echo "Press any key to install"');
      wsl = WslExe(
        registry: MemoryRegistry(),
        executable: pc.pathOf('wsl.exe'),
        program: pc.pathOf('Program Files/WSL/wsl.exe'),
      );
    });

    test('when the app asks which distros run, and which are here, '
        'then none is, and wsl.exe was never run.', () async {
      final asked = [await wsl.running(), await wsl.distros()];

      expect(
        [asked, pc.calls],
        [
          [isEmpty, isEmpty],
          isEmpty,
        ],
      );
    });

    test(
      'when the app starts WSL, as Start the WSL does, '
      "then it fails, saying WSL isn't installed, and wsl.exe was never run.",
      () async {
        Object? failed;

        try {
          await wsl.start(null, within: const Duration(seconds: 30));
        } on WslFailed catch (error) {
          failed = error.words;
        }

        expect([failed, pc.calls], ["WSL isn't installed", isEmpty]);
      },
    );

    test(
      "when the app asks a distro's systemd for its server, "
      "then it fails, saying WSL isn't installed, and wsl.exe was never run.",
      () async {
        Object? failed;

        try {
          await wsl.exec(null, [
            'systemctl',
            '--user',
            'cat',
            'ruddr-server.service',
          ], within: const Duration(seconds: 30));
        } on WslFailed catch (error) {
          failed = error.words;
        }

        expect([failed, pc.calls], ["WSL isn't installed", isEmpty]);
      },
    );
  });

  group(
    "Given a PC whose WSL is going in, its files there and its service still to come,",
    () {
      late WindowsPrograms pc;
      late MemoryRegistry registry;
      late WslExe wsl;

      setUp(() async {
        pc = await WindowsPrograms.scratch();
        registry = MemoryRegistry();
        // Windows' own small one, which says so until WSL is in.
        await pc.put(
          'wsl.exe',
          'echo "The Windows Subsystem for Linux is not installed."; exit 1',
        );
        wsl = WslExe(
          registry: registry,
          executable: pc.pathOf('wsl.exe'),
          program: pc.pathOf('wsl.exe'),
        );
      });

      test(
        'when the app asks whether WSL is here, and for its distros, '
        'then it is not, with none, and wsl.exe was never run (A466).',
        () async {
          final asked = [await wsl.installed(), await wsl.distros()];

          expect(
            [asked, pc.calls],
            [
              [isFalse, isEmpty],
              isEmpty,
            ],
          );
        },
      );

      test('when its service goes in, and the app asks again, '
          'then WSL is here (A466).', () async {
        registry.ofMachine.add(WslExe.service);

        final here = await wsl.installed();

        expect(here, isTrue);
      });
    },
  );

  group('Given a PC with WSL,', () {
    late WindowsPrograms pc;
    late WslExe wsl;

    setUp(() async {
      pc = await WindowsPrograms.scratch();
      wsl = WslExe(
        registry: registryWithWsl(),
        executable: pc.pathOf('wsl.exe'),
        program: pc.pathOf('wsl.exe'),
        reg: pc.pathOf('reg.exe'),
        cmd: pc.pathOf('cmd.exe'),
        folder: Directory(pc.pathOf('check')),
      );
      await pc.put('wsl.exe', ':');
    });

    test(
      "when it's asked how Ubuntu stands while WSL still puts it in, Debian beside it, "
      'then it goes in, as WSL keeps it, and nothing of WSL is run (A486).',
      () async {
        await pc.put('reg.exe', "cat <<'E'\n$_ubuntuGoingIn\nE");

        final stands = await wsl.standOf('Ubuntu');

        expect(
          [stands, pc.calls],
          [
            DistroStand.goingIn,
            [
              r'reg.exe query HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss /s',
            ],
          ],
        );
      },
    );

    test(
      "when it's asked how Ubuntu stands, in but with its first start to come, "
      'then nobody has opened it (A486).',
      () async {
        await pc.put('reg.exe', "cat <<'E'\n$_ubuntuUnopened\nE");

        final stands = await wsl.standOf('Ubuntu');

        expect(stands, DistroStand.unopened);
      },
    );

    test(
      "when it's asked how Ubuntu stands, its questions never asked and a person of its own named, "
      "then it's there to go on in (A506).",
      () async {
        await pc.put('reg.exe', "cat <<'E'\n$_ubuntuWithItsPerson\nE");

        final stands = await wsl.standOf('Ubuntu');

        expect(stands, DistroStand.opened);
      },
    );

    test(
      "when it's asked how Debian stands, its first start over, "
      'then it was opened, though Ubuntu goes in beside it (A486).',
      () async {
        await pc.put('reg.exe', "cat <<'E'\n$_ubuntuGoingIn\nE");

        final stands = await wsl.standOf('Debian');

        expect(stands, DistroStand.opened);
      },
    );

    test("when it's asked how Ubuntu stands, and Windows can't say, "
        "then it's taken as one that was opened (A486).", () async {
      await pc.put('reg.exe', 'echo "ERROR: Access is denied." >&2; exit 1');

      final stands = await wsl.standOf('Ubuntu');

      expect(stands, DistroStand.opened);
    });

    test(
      "when it's asked whether Ubuntu is of version 1, and its flags lack WSL's machine, "
      'then it is (A508).',
      () async {
        await pc.put('reg.exe', "cat <<'E'\n$_ubuntuOfVersion1\nE");

        final version1 = await wsl.isVersion1('Ubuntu');

        expect(version1, isTrue);
      },
    );

    test(
      "when it's asked whether Ubuntu is of version 1, and its flags have WSL's machine, "
      "then it isn't (A508).",
      () async {
        await pc.put('reg.exe', "cat <<'E'\n$_ubuntuUnopened\nE");

        final version1 = await wsl.isVersion1('Ubuntu');

        expect(version1, isFalse);
      },
    );

    test(
      'when Ubuntu is put in, and your default version is 1, as an older Windows leaves it, '
      'then WSL is given 2 first, which has a systemd (A508).',
      () async {
        await pc.put(
          'reg.exe',
          "echo '    DefaultVersion    REG_DWORD    0x1'",
        );
        await pc.put('wsl.exe', ':');

        await wsl.install('Ubuntu', started: (_) {});

        expect(pc.calls.where((call) => call.startsWith('wsl.exe')), [
          'wsl.exe --set-default-version 2',
          'wsl.exe --install Ubuntu --no-launch',
        ]);
      },
    );

    test('when Ubuntu is put in, and WSL names no default version, '
        'then your default is left as it is (A508).', () async {
      await pc.put('reg.exe', 'exit 1');
      await pc.put('wsl.exe', ':');

      await wsl.install('Ubuntu', started: (_) {});

      expect(pc.calls.where((call) => call.startsWith('wsl.exe')), [
        'wsl.exe --install Ubuntu --no-launch',
      ]);
    });

    test("when WSL's welcome is to be skipped, and WSL keeps no mark that it was seen, "
        'then the mark goes in, as WSL writes it itself (A466).', () async {
      await pc.put('reg.exe', r'[ "$1" != query ]');

      await wsl.skipWelcome();

      expect(pc.calls, [
        r'reg.exe query HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss /v OOBEComplete',
        r'reg.exe add HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss /v OOBEComplete /t REG_DWORD /d 1 /f',
      ]);
    });

    test(
      "when WSL's welcome is to be skipped, and WSL keeps a mark of its own on it, "
      'then nothing is written (A466).',
      () async {
        await pc.put('reg.exe', "echo '    OOBEComplete    REG_DWORD    0x0'");

        await wsl.skipWelcome();

        expect(pc.calls, [
          r'reg.exe query HKCU\Software\Microsoft\Windows\CurrentVersion\Lxss /v OOBEComplete',
        ]);
      },
    );

    test(
      'when Ubuntu is opened in a window, '
      'then Windows starts it in one of its own, with no command (A486).',
      () async {
        await pc.put('cmd.exe', ':');

        await wsl.open('Ubuntu');

        expect(pc.calls, [
          'cmd.exe /c start  ${pc.pathOf('wsl.exe')} -d Ubuntu',
        ]);
      },
    );

    test('when Ubuntu is opened in a window that stays open, '
        'then the app goes on beside it (A466).', () async {
      // As Windows' own does, `start` leaves the window what cmd.exe wrote
      // to, which is open until the window closes.
      final closed = File(pc.pathOf('closed'));
      addTearDown(() => closed.writeAsString(''));
      await pc.put(
        'cmd.exe',
        'while [ -d "${closed.parent.path}" ] && [ ! -e "${closed.path}" ]; '
            'do sleep 0.1; done &',
      );

      final wentOn = await wsl
          .open('Ubuntu')
          .then((_) => true)
          .timeout(const Duration(seconds: 10), onTimeout: () => false);

      expect(wentOn, isTrue);
    });

    test(
      "when its distros are asked for, Debian its default and Ubuntu beside it, "
      'then they are Debian and Ubuntu, asked in a way that starts none and leaves out none that is busy.',
      () async {
        await pc.put('wsl.exe', r"printf 'Debian\r\nUbuntu\r\n'");

        final distros = await wsl.distros();

        expect(
          [distros, pc.calls],
          [
            ['Debian', 'Ubuntu'],
            ['wsl.exe --list --all --quiet'],
          ],
        );
      },
    );

    test(
      'when its distros are asked for while Ubuntu, its one, is exported, which WSL lists with --all alone, '
      'then Ubuntu is among them.',
      () async {
        await pc.put('wsl.exe', r'case "$*" in *--all*) echo Ubuntu ;; esac');

        final distros = await wsl.distros();

        expect(distros, ['Ubuntu']);
      },
    );

    test("when its distros are asked for, and WSL's service doesn't answer, "
        "then it can't say.", () async {
      await pc.put('wsl.exe', 'echo "Error code: Wsl/0x80040154"; exit 255');

      final distros = await wsl.distros();

      expect(distros, isNull);
    });

    test(
      "when it's asked whether WSL lacks a part of Windows, and WSL ends each call by naming it, as on a Windows 10 yet to start again, "
      'then it does (A508).',
      () async {
        await pc.put('wsl.exe', r'''
echo 'This application requires the Windows Subsystem for Linux Optional Component.'
echo 'Error code: Wsl/WSL_E_WSL_OPTIONAL_COMPONENT_REQUIRED'
exit 255''');

        final lacks = await wsl.lacksPart();

        expect(lacks, isTrue);
      },
    );

    test(
      "when it's asked whether WSL lacks a part of Windows, and WSL's service doesn't answer, "
      "then it doesn't say so (A508).",
      () async {
        await pc.put('wsl.exe', 'echo "Error code: Wsl/0x80040154"; exit 255');

        final lacks = await wsl.lacksPart();

        expect(lacks, isFalse);
      },
    );

    test(
      "when it tries WSL's machine, "
      'then a distro of an empty etc goes in and out again, and its folder with it.',
      () async {
        await pc.put(
          'wsl.exe',
          '[ "\$1" != --import ] || tar -tf "\$4" >> "${pc.pathOf('packed')}"',
        );

        final tried = await wsl.tryMachine();

        final check = pc.pathOf('check');
        expect(
          [
            tried?.code,
            pc.calls,
            File(pc.pathOf('packed')).readAsLinesSync(),
            Directory(check).existsSync(),
          ],
          [
            0,
            [
              'wsl.exe --unregister ruddr-check',
              'wsl.exe --import ruddr-check $check/disk $check/empty.tar --version 2',
              'wsl.exe --unregister ruddr-check',
            ],
            ['etc/'],
            isFalse,
          ],
        );
      },
    );

    test("when it tries WSL's machine, and its folder can't be removed after, "
        'then what WSL said of the machine is given all the same.', () async {
      final check = pc.pathOf('check');
      addTearDown(() => Process.run('chmod', ['-R', '700', check]));
      await pc.put(
        'wsl.exe',
        '[ "\$1" != --import ] || '
            '{ mkdir -p "$check/disk/held"; chmod 500 "$check/disk"; }',
      );

      final tried = await wsl.tryMachine();

      expect(
        [tried?.code, Directory('$check/disk/held').existsSync()],
        [0, isTrue],
      );
    });

    test(
      'when Ubuntu is put in, '
      'then it is downloaded and never started, and the process that does is told.',
      () async {
        await pc.put('wsl.exe', 'echo \$\$ > "${pc.pathOf('pid')}"');
        int? told;

        final ran = await wsl.install(
          'Ubuntu',
          started: (process) => told = process,
        );

        expect(
          [ran.code, pc.calls, '$told'],
          [
            0,
            ['wsl.exe --install Ubuntu --no-launch'],
            File(pc.pathOf('pid')).readAsStringSync().trim(),
          ],
        );
      },
    );

    test('when a command is run in Ubuntu as root, '
        'then WSL is told both.', () async {
      await pc.put('wsl.exe', ':');

      await wsl.exec(
        'Ubuntu',
        ['id', '-u'],
        user: 'root',
        within: const Duration(seconds: 30),
      );

      expect(pc.calls, ['wsl.exe -d Ubuntu -u root --cd ~ --exec id -u']);
    });
  });

  test(
    "Given a PC with WSL, whose person's folder is Łukasz, a name a program of Windows may not reach, "
    "when it tries WSL's machine, "
    'then a distro of an empty etc goes in from there, with no program run but wsl.exe (A508).',
    () async {
      final pc = await WindowsPrograms.scratch();
      await pc.put(
        'wsl.exe',
        '[ "\$1" != --import ] || tar -tf "\$4" > "${pc.pathOf('packed')}"',
      );
      final wsl = WslExe(
        registry: registryWithWsl(),
        executable: pc.pathOf('wsl.exe'),
        program: pc.pathOf('wsl.exe'),
        folder: Directory(pc.pathOf('Łukasz/check')),
      );

      final tried = await wsl.tryMachine();

      expect(
        [tried?.code, File(pc.pathOf('packed')).readAsLinesSync()],
        [
          0,
          ['etc/'],
        ],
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
