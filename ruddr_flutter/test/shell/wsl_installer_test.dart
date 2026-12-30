import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart' show WslFailed;
import 'package:ruddr_flutter/src/shell/wsl_set_up.dart';

import '../support/registry.dart';
import '../support/windows_programs.dart';
import '../support/wsl.dart' show ends, said, timeUp;

// What putting WSL in asks of Windows itself (A465): its permission, and how
// its installer ended, through PowerShell; whether an installer an earlier
// start ran still does; a restart; the app open again after it; and what
// this PC keeps of it meanwhile.

void main() {
  group('Given PowerShell, which the app asks Windows for WSL through,', () {
    late WindowsPrograms pc;
    late WindowsInstaller installer;

    setUp(() async {
      pc = await WindowsPrograms.scratch();
      installer = WindowsInstaller(powerShell: pc.pathOf('powershell.exe'));
    });

    test('when Windows says yes, and its installer ends with 0, '
        'then it is given, with its process and how it ended.', () async {
      await pc.put(
        'powershell.exe',
        r"printf 'given 4120\r\n'; printf 'ended 0\r\n'",
      );

      final answer = await installer.ask() as InstallGiven;
      final ended = await answer.ended;

      expect([answer.process, ended], [4120, 0]);
    });

    test(
      "when Windows says yes, and PowerShell is stopped before its installer ends, "
      'then its end is one nobody saw, -1.',
      () async {
        await pc.put('powershell.exe', r"printf 'given 4120\r\n'; exit 1");

        final answer = await installer.ask() as InstallGiven;
        final ended = await answer.ended;

        expect(ended, -1);
      },
    );

    test(
      'when it is asked for WSL, '
      "then Windows' own wsl.exe is asked to install it, with no distro.",
      () async {
        await pc.put('powershell.exe', r"printf 'refused 1223\r\n'");

        await installer.ask();

        expect(
          pc.calls.first,
          r"powershell.exe -NoProfile -NonInteractive -Command $how = '--install --no-distribution'",
        );
      },
    );

    test("when it is asked for WSL on a PC with Windows' old one, "
        "then Windows' own wsl.exe is asked to update it (A508).", () async {
      await pc.put('powershell.exe', r"printf 'refused 1223\r\n'");

      await installer.ask(updates: true);

      expect(
        pc.calls.first,
        r"powershell.exe -NoProfile -NonInteractive -Command $how = '--update'",
      );
    });

    test('when it says that it asks you, and you say Yes, '
        'then it is given, with its process.', () async {
      await pc.put(
        'powershell.exe',
        r"printf 'asks you\r\n'; printf 'given 4120\r\n'; printf 'ended 0\r\n'",
      );

      final answer = await installer.ask() as InstallGiven;

      expect(answer.process, 4120);
    });

    test(
      'when it answers nothing, and its 30 s are up, '
      "then the ask fails, saying Windows couldn't ask for your permission, and that PowerShell is stopped (A683).",
      () async {
        final pid = File(pc.pathOf('pid'));
        await pc.put(
          'powershell.exe',
          'echo \$\$ > "${pid.path}"; exec sleep 600',
        );
        String? words;

        try {
          await timeUp(
            const Duration(seconds: 30),
            once: () => said(pid),
            run: installer.ask,
          );
        } on WslFailed catch (error) {
          words = error.words;
        }
        final ended = await ends(pid);

        expect(
          (words: words, ended: ended),
          (words: "Windows couldn't ask for your permission.", ended: true),
        );
      },
    );

    test('when you say No to Windows, '
        "then it is refused, with Windows' error 1223.", () async {
      await pc.put('powershell.exe', r"printf 'refused 1223\r\n'");

      final answer = await installer.ask() as InstallRefused;

      expect(answer.error, 1223);
    });

    test(
      "when PowerShell can't run what it's given, saying running scripts is disabled, "
      'then the ask fails in those words.',
      () async {
        await pc.put(
          'powershell.exe',
          'echo "Running scripts is disabled on this system." >&2; exit 1',
        );
        Object? failed;

        try {
          await installer.ask();
        } on WslFailed catch (error) {
          failed = error.words;
        }

        expect(failed, 'Running scripts is disabled on this system.');
      },
    );
  });

  group('Given an installer an earlier start ran as process 4120,', () {
    late WindowsPrograms pc;
    late WindowsInstaller installer;

    setUp(() async {
      pc = await WindowsPrograms.scratch();
      installer = WindowsInstaller(tasklist: pc.pathOf('tasklist.exe'));
    });

    test('when Windows lists it, '
        'then it runs still.', () async {
      await pc.put(
        'tasklist.exe',
        r"""printf '"wsl.exe","4120","Console","1","9,120 K"\r\n'""",
      );

      final runs = await installer.runs(4120);

      expect(runs, isTrue);
    });

    test('when Windows says that no task matches it, '
        'then it runs no more.', () async {
      await pc.put(
        'tasklist.exe',
        'echo "INFO: No tasks are running which match the specified criteria."',
      );

      final runs = await installer.runs(4120);

      expect(runs, isFalse);
    });
  });

  group('Given Windows, which the app asks to restart as you clicked,', () {
    late WindowsPrograms pc;
    late WindowsInstaller installer;

    setUp(() async {
      pc = await WindowsPrograms.scratch();
      installer = WindowsInstaller(shutdown: pc.pathOf('shutdown.exe'));
    });

    test('when it takes it, '
        'then it restarts at once.', () async {
      await pc.put('shutdown.exe', 'exit 0');

      final restarts = await installer.restart();

      expect(
        [restarts, pc.calls],
        [
          isTrue,
          ['shutdown.exe /r /t 0'],
        ],
      );
    });

    test("when it refuses, as where you may not shut the PC down, "
        "then it says it won't restart.", () async {
      await pc.put('shutdown.exe', 'exit 5');

      final restarts = await installer.restart();

      expect(restarts, isFalse);
    });
  });

  group(
    'Given Ruddr in a package from the Microsoft Store, whose registry is private to it,',
    () {
      late MemoryRegistry registry;
      late File mark;
      late OpensAgain again;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('ruddr-package-');
        addTearDown(() => folder.delete(recursive: true));
        registry = MemoryRegistry();
        mark = File('${folder.path}/ruddr/${OpensAgain.markName}');
        again = OpensAgain(
          registry: registry,
          executable: r'C:\Program Files\WindowsApps\Ruddr\ruddr.exe',
          mark: mark,
        );
      });

      test(
        'when it asks to be opened again after a restart, '
        "then its mark is there for its startup task, and RunOnce isn't written.",
        () async {
          await again.ask();

          expect(
            [mark.existsSync(), registry.valueOf(OpensAgain.key, 'Ruddr')],
            [isTrue, isNull],
          );
        },
      );

      test('when it asks to be opened again, and you open it yourself first, '
          'then its mark is gone.', () async {
        await again.ask();

        await again.opened();

        expect(mark.existsSync(), isFalse);
      });
    },
  );

  group("Given a folder for what this PC keeps of a WSL going in,", () {
    late WslSetUpFile kept;

    setUp(() async {
      final folder = await Directory.systemTemp.createTemp('ruddr-kept-');
      addTearDown(() => folder.delete(recursive: true));
      kept = WslSetUpFile(File('${folder.path}/ruddr/wsl-set-up.json'));
    });

    test("when Ubuntu's installer is kept as process 5230, and read back, "
        'then both are as they were.', () async {
      await kept.write((
        process: 5230,
        ubuntu: UbuntuLeft.begun,
        restart: null,
      ));

      final left = await kept.read();

      expect(left, (process: 5230, ubuntu: UbuntuLeft.begun, restart: null));
    });

    test(
      'when the restart a Windows that started at 8:15 on 24 December needs is kept, and read back, '
      'then it is as it was (A508).',
      () async {
        await kept.write((
          process: null,
          ubuntu: UbuntuLeft.asked,
          restart: DateTime(2026, 12, 24, 8, 15),
        ));

        final left = await kept.read();

        expect(left, (
          process: null,
          ubuntu: UbuntuLeft.asked,
          restart: DateTime(2026, 12, 24, 8, 15),
        ));
      },
    );

    test('when nothing is left of it, '
        'then its file is gone.', () async {
      await kept.write((
        process: null,
        ubuntu: UbuntuLeft.ready,
        restart: null,
      ));

      await kept.write((process: null, ubuntu: null, restart: null));

      expect(kept.file.existsSync(), isFalse);
    });

    test('when its file was cut short, '
        'then nothing is left of it.', () async {
      await kept.file.create(recursive: true);
      await kept.file.writeAsString('{"process": 52');

      final left = await kept.read();

      expect(left, (process: null, ubuntu: null, restart: null));
    });
  });

  test('Given João Silva, a name with Windows, '
      "when it's made one for Linux, "
      'then it is joaosilva.', () {
    expect(linuxNameOf('João Silva'), 'joaosilva');
  });

  test('Given 2nd.floor, a name with Windows, '
      "when it's made one for Linux, "
      'then it is ndfloor, a letter first.', () {
    expect(linuxNameOf('2nd.floor'), 'ndfloor');
  });

  test('Given 張偉, a name with Windows with no letter Linux takes, '
      "when it's made one for Linux, "
      'then it is ruddr.', () {
    expect(linuxNameOf('張偉'), 'ruddr');
  });
}
