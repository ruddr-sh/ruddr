import 'dart:io';

import 'package:ruddr_server/src/machine/wsl_distro.dart';
import 'package:ruddr_server/src/starts/starts.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../hc/support/waits.dart' show until;
import '../support/noted_program.dart';
import '../support/scratch_files.dart' show newScratch;
import 'support/machine_world.dart' show powershellStandIn, wslPaths;

/// The WSL distro the server runs in, found once at its start (S141): the
/// machine's loop finds WSL's disk image by it, and Files names it for Open
/// in VS Code on Windows. `WSL_DISTRO_NAME` names it, which a service's
/// environment hasn't; else `wslpath -w /`'s root; none is guessed. And
/// what the server asks of the Windows beside it, on the drive WSL names.
void main() {
  test(
    'Given a service\'s environment with no WSL_DISTRO_NAME, and wslpath naming WSL\'s root "\\\\wsl.localhost\\Ubuntu-24.04\\", '
    'when the server finds its distro, '
    'then it is "Ubuntu-24.04".',
    () {
      final environment = {'HOME': '/home/me'};
      String? windowsRoot() => '\\\\wsl.localhost\\Ubuntu-24.04\\\n';

      final distro = WslDistro.find(environment, windowsRoot: windowsRoot);

      expect(distro, 'Ubuntu-24.04');
    },
  );

  test(
    'Given a service\'s environment with no WSL_DISTRO_NAME, and an older WSL\'s wslpath naming WSL\'s root "\\\\wsl\$\\Ubuntu\\", '
    'when the server finds its distro, '
    'then it is "Ubuntu".',
    () {
      final environment = {'HOME': '/home/me'};
      String? windowsRoot() => '\\\\wsl\$\\Ubuntu\\\n';

      final distro = WslDistro.find(environment, windowsRoot: windowsRoot);

      expect(distro, 'Ubuntu');
    },
  );

  test(
    'Given a service\'s environment with no WSL_DISTRO_NAME, and wslpath answering "C:\\", no distro\'s root, '
    'when the server finds its distro, '
    'then there is none: none is guessed.',
    () {
      final environment = {'HOME': '/home/me'};
      String? windowsRoot() => 'C:\\\n';

      final distro = WslDistro.find(environment, windowsRoot: windowsRoot);

      expect(distro, isNull);
    },
  );

  test(
    'Given a service\'s environment with no WSL_DISTRO_NAME, and no wslpath, as outside WSL, '
    'when the server finds its distro, '
    'then there is none.',
    () {
      final environment = {'HOME': '/home/me'};
      String? windowsRoot() => null;

      final distro = WslDistro.find(environment, windowsRoot: windowsRoot);

      expect(distro, isNull);
    },
  );

  test(
    'Given a shell\'s environment with WSL_DISTRO_NAME "Debian", and wslpath naming WSL\'s root "\\\\wsl.localhost\\Ubuntu\\", '
    'when the server finds its distro, '
    'then it is "Debian", the variable\'s.',
    () {
      final environment = {'WSL_DISTRO_NAME': 'Debian'};
      String? windowsRoot() => '\\\\wsl.localhost\\Ubuntu\\\n';

      final distro = WslDistro.find(environment, windowsRoot: windowsRoot);

      expect(distro, 'Debian');
    },
  );

  test(
    'Given an environment with WSL_DISTRO_NAME empty, and wslpath naming WSL\'s root "\\\\wsl.localhost\\Ubuntu-24.04\\", '
    'when the server finds its distro, '
    'then it is "Ubuntu-24.04", wslpath\'s.',
    () {
      final environment = {'WSL_DISTRO_NAME': ''};
      String? windowsRoot() => '\\\\wsl.localhost\\Ubuntu-24.04\\\n';

      final distro = WslDistro.find(environment, windowsRoot: windowsRoot);

      expect(distro, 'Ubuntu-24.04');
    },
  );

  group(
    'Given a service\'s environment with no WSL_DISTRO_NAME, and a wslpath that names WSL\'s root "\\\\wsl.localhost\\Ubuntu-24.04\\" only once more than 30 seconds have passed,',
    () {
      late File passed;
      late NotedProgram wslpath;

      setUp(() async {
        passed = File('${await newScratch('wslpath')}/passed');
        wslpath = await NotedProgram.make(
          'wslpath',
          'until [ -e "${passed.path}" ]; do sleep 0.02; done\n'
              "printf '%s\\n' '\\\\wsl.localhost\\Ubuntu-24.04\\'",
        );
      });

      test(
        'when the server finds its distro, '
        'then it is "Ubuntu-24.04" (S996).',
        () async {
          // Each limit of 30 seconds or more, whichever it has.
          final limits = TimerGate(
            const Duration(seconds: 30),
            orLonger: true,
          );
          final finding = limits.run(
            () => WslDistro.here({
              'HOME': '/home/me',
            }, wslpath: wslpath.path),
          );
          await until(
            () => wslpath.runs.isNotEmpty,
            what: 'the server to ask wslpath',
          );
          // The server's runs start in turn: once a later one ended, it knows
          // that wslpath started, and has given it whatever limit it gives.
          await Starts.here.run('true', const []);
          if (limits.pending) limits.fire();
          await passed.create();
          final distro = await finding;

          expect(distro, 'Ubuntu-24.04');
        },
      );
    },
  );

  test(
    'Given WSL\'s drive C: at a scratch folder, whose stand-in PowerShell prints "C:\\Users\\tide\\AppData\\Local", '
    'when the server asks Windows\' local app data, '
    'then it is that folder as wslpath names it in WSL, asked of that PowerShell (S547).',
    () async {
      final drive = await newScratch('drive');
      await powershellStandIn(
        drive,
        r"printf 'C:\\Users\\tide\\AppData\\Local\r\n'",
      );
      final named = await Process.run('wslpath', [
        '-u',
        r'C:\Users\tide\AppData\Local',
      ]);

      final folder = await WslDistro.localAppData(
        windowsDrive: () async => drive,
      );

      expect(folder, '${named.stdout}'.trim());
    },
    tags: 'here',
    skip: wslPaths ? false : 'no wslpath here',
  );

  test(
    'Given WSL\'s drive C: at a scratch folder, whose stand-in PowerShell prints "C:\\Users\\tide", '
    'when the server asks your folder on Windows, '
    'then it is that one, as Windows names it and as wslpath names it in WSL (L649).',
    () async {
      final drive = await newScratch('drive');
      await powershellStandIn(drive, r"printf 'C:\\Users\\tide\r\n'");
      final named = await Process.run('wslpath', ['-u', r'C:\Users\tide']);

      final folders = await WslDistro.userFolder(
        windowsDrive: () async => drive,
      );

      expect(folders, [r'C:\Users\tide', '${named.stdout}'.trim()]);
    },
    tags: 'here',
    skip: wslPaths ? false : 'no wslpath here',
  );

  test(
    'Given no Windows beside the server, '
    'when the server asks your folder on Windows, '
    'then there is none.',
    () async {
      final folders = await WslDistro.userFolder(
        windowsDrive: () async => null,
      );

      expect(folders, isEmpty);
    },
  );

  group("Given WSL's drive C: at a scratch folder with a PowerShell,", () {
    late String drive;

    setUp(() async {
      drive = await newScratch('drive');
    });

    test('when it answers "here" as the server asks for a package, '
        'then Windows has it.', () async {
      await powershellStandIn(drive, r"printf 'here\r\n'");

      final has = await WslDistro.hasPackage(
        'Tide.Ruddr_0a1b2c3d4e5f6',
        windowsDrive: () async => drive,
      );

      expect(has, isTrue);
    });

    test('when it answers "gone" as the server asks for a package, '
        "then Windows hasn't it.", () async {
      await powershellStandIn(drive, r"printf 'gone\r\n'");

      final has = await WslDistro.hasPackage(
        'Tide.Ruddr_0a1b2c3d4e5f6',
        windowsDrive: () async => drive,
      );

      expect(has, isFalse);
    });

    test('when it fails as the server asks for a package, '
        "then Windows doesn't say.", () async {
      await powershellStandIn(drive, "printf 'gone'; exit 1");

      final has = await WslDistro.hasPackage(
        'Tide.Ruddr_0a1b2c3d4e5f6',
        windowsDrive: () async => drive,
      );

      expect(has, isNull);
    });
  });
}
