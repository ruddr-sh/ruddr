import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/linux_install.dart';

// The command that puts Ruddr on Linux (S585; platform.md, *How people get
// it*; release/p3 A; design page 104, *On Linux*): `curl -fsSL
// https://ruddr.sh/install.sh | sh`, run in a scratch home on releases the
// tests pack and sign. No test opens a window: the program each release
// holds is a script.

void main() {
  late LinuxHome linux;

  setUp(() async {
    linux = await LinuxHome.make();
  });

  group('Given a home without Ruddr, and b7 the newest release,', () {
    setUp(() => linux.release('b7', number: 7));

    group('when the command runs,', () {
      late ProcessResult ran;

      setUp(() async {
        ran = await linux.install();
      });

      test('then it says what page 104 has it say, and no more.', () {
        expect(
          (ran.exitCode, ran.stdout, ran.stderr),
          (0, 'Downloading Ruddr…\nRuddr is in your apps.\n', ''),
        );
      });

      test('then b7 is in the home folder, whole, with nothing left over.', () {
        expect([linux.builds, linux.left], [whole('b7'), isEmpty]);
      });

      test('then its entry opens it, by its name and its icon, '
          "and is its window's.", () {
        expect(
          linux.entry.readAsLinesSync(),
          containsAll([
            'Name=Ruddr',
            'Exec="${linux.app}/ruddr"',
            'Icon=${linux.app}/ruddr.png',
            'StartupWMClass=sh.ruddr.app',
          ]),
        );
      });

      test('then nothing opens, as there is no desktop.', () {
        expect(textIn('${linux.home}/opened'), isNull);
      });
    });

    test('when the command runs on a desktop, '
        'then Ruddr opens.', () async {
      await linux.install(desktop: true);

      expect(textIn('${linux.home}/opened'), 'opened');
    });

    test('when the command runs with its download changed since we signed it, '
        'then it stops, saying so, with nothing of it in the home.', () async {
      File(
        '${linux.releases}/$releaseArchive',
      ).writeAsBytesSync([0], mode: FileMode.append);

      final ran = await linux.install();

      expect(
        (
          ran.exitCode,
          ran.stderr,
          Directory(linux.app).existsSync(),
          linux.entry.existsSync(),
        ),
        (
          1,
          "The download isn't signed with Ruddr's key, so none of it was opened. Nothing changed.\n",
          false,
          false,
        ),
      );
    });
  });

  test('Given a release signed by another key than ours, '
      'when the command runs, '
      'then it stops, with nothing of it in the home.', () async {
    await linux.release('b7', number: 7, signedBy: 'theirs');

    final ran = await linux.install();

    expect((ran.exitCode, linux.builds['ruddr.build']), (1, null));
  });

  test('Given a Linux with apt and no openssl, '
      'when the command runs, '
      'then it names openssl and the command that adds it, '
      'and downloads nothing.', () async {
    await linux.release('b7', number: 7);
    await linux.onlyWith([
      ...['uname', 'grep', 'sed', 'curl', 'tar', 'gzip', 'flock', 'setsid'],
    ]);
    await linux.stand('apt-get', 'exit 1');

    final ran = await linux.install();

    expect(
      (ran.stdout, ran.stderr),
      (
        '',
        'Ruddr needs openssl, which this Linux lacks. '
            'Add it with sudo apt-get install openssl, then run this again.\n',
      ),
    );
  });

  test('Given a Linux with pacman and no GTK 3 or libsecret, '
      'when the command runs, '
      'then it names both, with one command that adds them, '
      'and puts nothing in the home.', () async {
    await linux.release('b7', number: 7);
    await linux.onlyWith([
      ...['uname', 'grep', 'curl', 'openssl', 'tar', 'gzip', 'flock'],
      ...['setsid', 'mkdir', 'rm', 'ls', 'mktemp', 'cat', 'tail', 'sed'],
      ...['awk', 'sort'],
    ]);
    await linux.stand('pacman', 'exit 1');
    await linux.stand(
      'ldd',
      r'printf "\tlibgtk-3.so.0 => not found\n'
          r'\tlibc.so.6 => /usr/lib/libc.so.6 (0x1)\n'
          r'\tlibgdk-3.so.0 => not found\n'
          r'\tlibsecret-1.so.0 => not found\n"',
    );

    final ran = await linux.install();

    expect(
      (ran.stderr, linux.builds['ruddr.build']),
      (
        'Ruddr needs gtk3, libsecret, which this Linux lacks. '
            'Add it with sudo pacman -S gtk3 libsecret, then run this again.\n',
        null,
      ),
    );
  });

  test('Given a Linux with apt and no GBM, which only the WebKit asks for, '
      'when the command runs, '
      'then it names it, with the command that adds it.', () async {
    await linux.release('b7', number: 7, webKit: 'webkit-1');
    await linux.stand('apt-get', 'exit 1');
    await linux.stand('ldd', r'''
case "$*" in
  *webkit*) printf '\tlibgbm.so.1 => not found\n' ;;
esac''');

    final ran = await linux.install();

    expect(
      ran.stderr,
      'Ruddr needs libgbm1, which this Linux lacks. '
      'Add it with sudo apt-get install libgbm1, then run this again.\n',
    );
  });

  test("Given a Linux whose C library is older than the build's, "
      'when the command runs, '
      'then it says which Linux it takes, '
      'and puts nothing in the home.', () async {
    await linux.release('b7', number: 7);
    await linux.stand(
      'ldd',
      r'''echo "ruddr: /lib/libc.so.6: version \`GLIBC_2.34' not found (required by ruddr)"''',
    );

    final ran = await linux.install();

    expect(
      (ran.stderr, linux.builds['ruddr.build']),
      (
        "Ruddr runs on Ubuntu 22.04, Debian 12 and any Linux as new, and this one's C library is older. Nothing changed.\n",
        null,
      ),
    );
  });

  test('Given a Linux on an ARM processor, '
      'when the command runs, '
      'then it says which one Ruddr runs on, '
      'and downloads nothing.', () async {
    await linux.release('b7', number: 7);
    await linux.stand(
      'uname',
      r'if [ "$1" = -m ]; then echo aarch64; else echo Linux; fi',
    );

    final ran = await linux.install();

    expect(
      (ran.stdout, ran.stderr),
      ('', 'Ruddr runs on 64-bit PCs, x86_64, and this one is aarch64.\n'),
    );
  });

  test('Given a Linux without systemd, '
      'when the command runs, '
      'then it says so, and downloads nothing.', () async {
    await linux.release('b7', number: 7);
    Directory('${linux.root}/system/run').deleteSync(recursive: true);

    final ran = await linux.install();

    expect(
      (ran.stdout, ran.stderr),
      ('', "Ruddr's server runs on systemd, which this Linux runs without.\n"),
    );
  });

  group('Given b7 installed, and b8 the newest release,', () {
    setUp(() async {
      await linux.release('b7', number: 7);
      await linux.install();
      await linux.release('b8', number: 8);
    });

    test('when the command runs again, '
        'then b8 is in its place, whole.', () async {
      await linux.install();

      expect(linux.builds, whole('b8'));
    });

    test('when the command runs again and its swap fails half way, '
        'then b7 is back, whole, and it says that nothing changed.', () async {
      // The new server's own way in, once the old one is set aside.
      await linux.stand('mv', r'''
case $1 in */.new.*/server) exit 1 ;; esac
exec /bin/mv "$@"''');

      final ran = await linux.install();

      expect(
        [ran.stderr, linux.builds, linux.left],
        [
          'Putting the new Ruddr in place failed. Nothing changed.\n',
          whole('b7'),
          isEmpty,
        ],
      );
    });

    test('when the app runs its own install.sh, '
        'then b8 is in its place, whole, and nothing is said.', () async {
      final ran = await linux.update();

      expect([ran.stdout, ran.stderr, linux.builds], ['', '', whole('b8')]);
    });

    test('when the app runs its own install.sh with its entry taken out, '
        'then the entry stays out.', () async {
      linux.entry.deleteSync();

      await linux.update();

      expect([linux.builds, linux.entry.existsSync()], [whole('b8'), false]);
    });
  });

  group(
    'Given b7 installed, and a swap to b8 the machine went down in, with only its libraries in,',
    () {
      setUp(() async {
        await linux.release('b7', number: 7);
        await linux.install();
        Directory('${linux.app}/.going/lib').createSync(recursive: true);
        File('${linux.app}/.going/lib/libapp.so').writeAsStringSync('b7');
        File('${linux.app}/.going/ruddr.build').writeAsStringSync('b7\n');
        File('${linux.app}/lib/libapp.so').writeAsStringSync('b8');
      });

      test('when the command runs again and nothing comes down, '
          'then b7 is back, whole.', () async {
        File('${linux.releases}/$releaseArchive').deleteSync();

        await linux.install();

        expect([linux.builds, linux.left], [whole('b7'), isEmpty]);
      });
    },
  );

  group('Given b8 installed, and b7, older, the newest release there,', () {
    setUp(() async {
      await linux.release('b8', number: 8);
      await linux.install();
      await linux.release('b7', number: 7);
    });

    test('when the command runs again, '
        'then b8 stays, and it says why.', () async {
      final ran = await linux.install();

      expect(
        [ran.stderr, linux.builds],
        [
          'The Ruddr in your apps is newer than the one that came down. Nothing changed.\n',
          whole('b8'),
        ],
      );
    });

    test('when the app runs its own install.sh, '
        'then b8 stays.', () async {
      await linux.update();

      expect(linux.builds, whole('b8'));
    });
  });

  group('Given b7 installed and running, and b8 the newest release,', () {
    late Process running;

    setUp(() async {
      await linux.release('b7', number: 7);
      await linux.install();
      running = await linux.runs();
      await linux.release('b8', number: 8);
    });

    group('when the command runs again on a desktop,', () {
      setUp(() => linux.install(desktop: true));

      test('then b8 is in its place, whole.', () {
        expect(linux.builds, whole('b8'));
      });

      test("then no second window opens, as the one there says it's in.", () {
        expect(textIn('${linux.home}/opened'), isNull);
      });

      test('then the one running keeps the files it runs from.', () {
        final from = File(
          '/proc/${running.pid}/exe',
        ).resolveSymbolicLinksSync();

        expect(textIn('${File(from).parent.path}/lib/libapp.so'), 'b7');
      });
    });

    test('and b8 in its place, '
        'when the one running ends and the command runs once more, '
        'then what it ran from, set aside until then, is gone.', () async {
      await linux.install();
      final aside = linux.left;
      running.kill();
      await running.exitCode.timeout(const Duration(seconds: 10));

      await linux.install();

      expect(
        [aside, linux.left],
        [
          ['.old'],
          isEmpty,
        ],
      );
    });
  });

  group('Given b7 installed with the WebKit webkit-1, '
      'and running,', () {
    late Process running;

    setUp(() async {
      await linux.release('b7', number: 7, webKit: 'webkit-1');
      await linux.install();
      running = await linux.runs();
    });

    test('when b8 comes in with the same WebKit, '
        "then b7's stays where it was, for both to draw with.", () async {
      await linux.release('b8', number: 8, webKit: 'webkit-1');

      await linux.install();

      expect(
        [linux.builds, linux.webKits],
        [
          whole('b8'),
          {'webkit-1': 'b7'},
        ],
      );
    });

    group('when b8 comes in with webkit-2,', () {
      setUp(() async {
        await linux.release('b8', number: 8, webKit: 'webkit-2');
        await linux.install();
      });

      test('then b7 keeps the one it draws with, beside it.', () {
        expect(linux.webKits, {'webkit-1': 'b7', 'webkit-2': 'b8'});
      });

      test('then the app draws with webkit-2 from its next start.', () {
        expect(Link('${linux.app}/webkit').targetSync(), 'webkit-2');
      });
    });

    test('and b8 in its place with webkit-2, '
        'when b7 ends and the command runs once more, '
        'then webkit-1 is gone.', () async {
      await linux.release('b8', number: 8, webKit: 'webkit-2');
      await linux.install();
      running.kill();
      await running.exitCode.timeout(const Duration(seconds: 10));

      await linux.install();

      expect(linux.webKits, {'webkit-2': 'b8'});
    });
  });

  test("Given b7 installed with webkit-1, and b8's swap to webkit-2 cut short, "
      'when the app runs its own install.sh with nothing coming down, '
      'then b7 draws with webkit-1 again.', () async {
    await linux.release('b7', number: 7, webKit: 'webkit-1');
    await linux.install();
    await linux.release('b8', number: 8, webKit: 'webkit-2');
    // The machine goes down as webkit-2 goes in, its link in already.
    await linux.stand('mv', r'''
case $1 in */.new.*/webkit-2) kill -9 $PPID ;; esac
exec /bin/mv "$@"''');
    await linux.install();
    await File('${linux.root}/bin/mv').delete();

    await linux.update(from: 'file:///nowhere');

    expect(
      [linux.builds, Link('${linux.app}/webkit').targetSync(), linux.webKits],
      [
        whole('b7'),
        'webkit-1',
        {'webkit-1': 'b7'},
      ],
    );
  });

  group("Given b7 installed, with its server's data beside it,", () {
    late String server;

    setUp(() async {
      await linux.release('b7', number: 7);
      await linux.install();
      server = '${linux.home}/.local/share/ruddr';
      Directory(server).createSync();
      File('$server/uninstall.sh').writeAsStringSync('');
      File('$server/ruddr.db').writeAsStringSync('chats');
    });

    test('when the command runs with --remove, '
        'then the app and its entry are gone, the server stays, '
        'and it says how to take that out.', () async {
      final ran = await linux.install(arguments: ['--remove']);

      expect(
        (
          ran.stdout,
          Directory(linux.app).existsSync(),
          linux.entry.existsSync(),
          textIn('$server/ruddr.db'),
        ),
        (
          'Ruddr is out of your apps.\n'
              'Its server stays. To take it out too, and keep your data: '
              "sh '$server/uninstall.sh'\n",
          false,
          false,
          'chats',
        ),
      );
    });
  });

  group("Given b7 installed, and the server it put in, its data in ana's 100%,", () {
    late String data;
    late File unit;

    setUp(() async {
      data = "${linux.home}/ana's 100%";
      await linux.release('b7', number: 7);
      await linux.install(dataHome: data);
      await Directory('$data/ruddr').create();
      await File('$data/ruddr/uninstall.sh').writeAsString('');
      unit = File('${linux.home}/.config/systemd/user/ruddr-server.service');
      await unit.create(recursive: true);
      await unit.writeAsString(
        '[Service]\n'
        'Environment="RUDDR_APP=linux:${data.replaceAll('%', '%%')}/ruddr-app"\n',
      );
    });

    test(
      'when the command runs with --remove while that server runs, '
      'then it says that the server stops by itself, and your data stays (A554).',
      () async {
        await linux.stand('systemctl', 'exit 0');

        final ran = await linux.install(
          arguments: ['--remove'],
          dataHome: data,
        );

        expect(
          ran.stdout,
          'Ruddr is out of your apps.\n'
          'Its server stops in about a minute, and its agents with it. '
          'Your data stays in $data/ruddr.\n',
        );
      },
    );

    test(
      'when the command runs with --remove while that server runs, hc there too, '
      'then it says that hc stays, beside your data (S953).',
      () async {
        await linux.stand('systemctl', 'exit 0');
        await linux.stand('hc', 'exit 0');

        final ran = await linux.install(
          arguments: ['--remove'],
          dataHome: data,
        );

        expect(
          ran.stdout,
          endsWith(
            'Your data stays in $data/ruddr, and hc, which ran its agents, '
            'stays too.\n',
          ),
        );
      },
    );

    test(
      "when the command runs with --remove once you deleted the app's folder yourself, while that server runs, "
      'then it says that the server stops by itself, and your data stays (A554).',
      () async {
        await linux.stand('systemctl', 'exit 0');
        await Directory('$data/ruddr-app').delete(recursive: true);

        final ran = await linux.install(
          arguments: ['--remove'],
          dataHome: data,
        );

        expect(
          ran.stdout,
          endsWith(
            '\nIts server stops in about a minute, and its agents with it. '
            'Your data stays in $data/ruddr.\n',
          ),
        );
      },
    );

    test(
      'when the command runs with --remove, and then puts the app in again, '
      "then nothing among the server's files says any more that it's out (A554).",
      () async {
        final word = File('$data/ruddr/app.removed');
        await linux.stand('systemctl', 'exit 0');
        await linux.install(arguments: ['--remove'], dataHome: data);
        final said = await word.exists();

        await linux.install(dataHome: data);

        expect((said, await word.exists()), (true, false));
      },
    );

    test("when the command runs with --remove while that server doesn't run, "
        'then it says how to take the server out (A554).', () async {
      await linux.stand('systemctl', 'exit 3');

      final ran = await linux.install(arguments: ['--remove'], dataHome: data);

      expect(
        ran.stdout,
        startsWith('Ruddr is out of your apps.\nIts server stays. '),
      );
    });

    test(
      'when the command runs with --remove while a server put in by hand runs, '
      'then it says how to take the server out (A554).',
      () async {
        await linux.stand('systemctl', 'exit 0');
        await unit.writeAsString('[Service]\n');

        final ran = await linux.install(
          arguments: ['--remove'],
          dataHome: data,
        );

        expect(
          ran.stdout,
          startsWith('Ruddr is out of your apps.\nIts server stays. '),
        );
      },
    );
  });

  group('Given b7 installed, and the profile that allow-pages.sh wrote,', () {
    late File profile;

    setUp(() async {
      await linux.release('b7', number: 7);
      await linux.install();
      profile = File('${linux.root}/system/etc/apparmor.d/ruddr-pages');
      await profile.create(recursive: true);
    });

    test('when the command runs with --remove where it may take it out, '
        'then the profile is gone, with no more said.', () async {
      final ran = await linux.install(arguments: ['--remove']);

      expect(
        (ran.stdout, profile.existsSync()),
        ('Ruddr is out of your apps.\n', false),
      );
    });

    test('when the command runs with --remove where only root may take it out, '
        "then it says that it's there, and what takes it out.", () async {
      await Process.run('chmod', ['555', profile.parent.path]);
      addTearDown(() => Process.run('chmod', ['755', profile.parent.path]));

      final ran = await linux.install(arguments: ['--remove']);

      expect(
        ran.stdout,
        'Ruddr is out of your apps.\n'
        'One system file is left. To remove it: '
        'sudo rm /etc/apparmor.d/ruddr-pages\n',
      );
    });
  });

  test("Given b7 installed in a folder named ana's data, its server beside it, "
      'when the command runs with --remove and what it says to run is run, '
      "then the server's own uninstall.sh ran.", () async {
    final data = "${linux.home}/ana's data";
    await linux.release('b7', number: 7);
    await linux.install(dataHome: data);
    await Directory('$data/ruddr').create();
    await File(
      '$data/ruddr/uninstall.sh',
    ).writeAsString('echo The server is out.\n');

    final removed = await linux.install(
      arguments: ['--remove'],
      dataHome: data,
    );
    final said = (removed.stdout as String).trim().split('keep your data: ');
    final ran = await Process.run('/bin/sh', ['-c', said.last]);

    expect([ran.stdout, ran.stderr], ['The server is out.\n', '']);
  });
}
