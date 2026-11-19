import 'dart:io';

import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:test/test.dart';

import 'support/fake_orca.dart';

/// Orca's worktrees, as its CLI lists them (S100), its linked ones alone,
/// with the CLI found as your login shell would find it (S123): the server
/// runs as a service, whose PATH lacks `~/.local/bin`. A login shell that
/// doesn't answer in time fails the read, as the CLI's own wait does. Each
/// home is a scratch one, the server's PATH is `/usr/bin:/bin`, where no
/// `orca` is, and the CLI is a stand-in: the owner's Orca is never asked.
void main() {
  group(
    'Given Orca\'s CLI in a scratch home\'s .local/bin, listing the linked worktree radar in Windows\' way into WSL and the main one weather_app, with no .profile and the server\'s PATH without it,',
    () {
      late OrcaWorktrees orca;
      final logged = <String>[];

      setUpAll(() async {
        final home = await _scratchHome();
        await fakeOrca(
          [(path: r'\\wsl.localhost\Ubuntu\home\me\radar', name: 'radar')],
          mains: [(path: '/home/me/weather_app', name: 'weather_app')],
          folder: '$home/.local/bin',
        );
        orca = OrcaWorktrees(
          environment: {'HOME': home, 'PATH': '/usr/bin:/bin'},
          log: logged.add,
        );
      });

      group('when its worktrees are listed,', () {
        late Map<String, String>? worktrees;

        setUpAll(() async {
          worktrees = await orca.list();
        });

        test(
          'then the linked worktree radar alone is read, by its folder here.',
          () {
            expect(worktrees, {'/home/me/radar': 'radar'});
          },
        );

        test('then nothing is logged.', () {
          expect(logged, isEmpty);
        });
      });
    },
  );

  group(
    'Given Orca\'s CLI in a folder that a scratch home\'s .profile puts on the login shell\'s PATH, after printing a greeting, and the server\'s PATH without it,',
    () {
      late OrcaWorktrees orca;

      setUpAll(() async {
        final home = await _scratchHome();
        await File('$home/.profile').writeAsString(
          'echo "Welcome back"\nPATH="\$HOME/tools/orca/bin:\$PATH"\n',
        );
        await fakeOrca([
          (path: '/home/me/radar', name: 'radar'),
        ], folder: '$home/tools/orca/bin');
        orca = OrcaWorktrees(
          environment: {'HOME': home, 'PATH': '/usr/bin:/bin'},
        );
      });

      test(
        'when its worktrees are listed, '
        'then the linked worktree radar is read.',
        () async {
          final worktrees = await orca.list();

          expect(worktrees, {'/home/me/radar': 'radar'});
        },
      );
    },
  );

  group(
    'Given Orca\'s CLI on the server\'s PATH, and a scratch home with neither a .profile nor a .local/bin,',
    () {
      late OrcaWorktrees orca;

      setUpAll(() async {
        final home = await _scratchHome();
        final cli = await fakeOrca([(path: '/home/me/radar', name: 'radar')]);
        orca = OrcaWorktrees(
          environment: {
            'HOME': home,
            'PATH': '${File(cli).parent.path}:/usr/bin:/bin',
          },
        );
      });

      test(
        'when its worktrees are listed, '
        'then the linked worktree radar is read.',
        () async {
          final worktrees = await orca.list();

          expect(worktrees, {'/home/me/radar': 'radar'});
        },
      );
    },
  );

  group(
    'Given no Orca\'s CLI on the server\'s PATH, nor the login shell\'s, nor in a scratch home\'s .local/bin,',
    () {
      late OrcaWorktrees orca;
      final logged = <String>[];

      setUpAll(() async {
        final home = await _scratchHome();
        orca = OrcaWorktrees(
          environment: {'HOME': home, 'PATH': '/usr/bin:/bin'},
          log: logged.add,
        );
      });

      group('when its worktrees are listed twice,', () {
        late List<Map<String, String>?> lists;

        setUpAll(() async {
          lists = [await orca.list(), await orca.list()];
        });

        test('then none are read either time.', () {
          expect(lists, [isEmpty, isEmpty]);
        });

        test('then the server logs once that Orca\'s CLI isn\'t there.', () {
          expect(logged, [
            'no orca on the server\'s PATH or the login shell\'s, nor in '
                '~/.local/bin: Orca\'s worktrees go unread',
          ]);
        });
      });
    },
  );

  group(
    'Given a scratch home\'s .profile that never answers, no Orca\'s CLI in its .local/bin, and a second to answer in,',
    () {
      late OrcaWorktrees orca;
      final logged = <String>[];

      setUpAll(() async {
        final home = await _scratchHome();
        await File('$home/.profile').writeAsString('exec sleep 600\n');
        orca = OrcaWorktrees(
          environment: {'HOME': home, 'PATH': '/usr/bin:/bin'},
          timeout: const Duration(seconds: 1),
          log: logged.add,
        );
      });

      group('when its worktrees are listed twice,', () {
        late List<Map<String, String>?> lists;

        setUpAll(() async {
          lists = [await orca.list(), await orca.list()];
        });

        test(
          'then it answers no list either time, so what was read before stands.',
          () {
            expect(lists, [isNull, isNull]);
          },
        );

        test('then the server logs the login shell\'s wait each time.', () {
          expect(logged, [
            'the login shell didn\'t answer within 1 s, looking for orca',
            'the login shell didn\'t answer within 1 s, looking for orca',
          ]);
        });
      });
    },
  );

  group(
    'Given a scratch home\'s .profile that never answers, Orca\'s CLI in its .local/bin, listing the linked worktree radar, and a second to answer in,',
    () {
      late OrcaWorktrees orca;

      setUpAll(() async {
        final home = await _scratchHome();
        await File('$home/.profile').writeAsString('exec sleep 600\n');
        await fakeOrca([
          (path: '/home/me/radar', name: 'radar'),
        ], folder: '$home/.local/bin');
        orca = OrcaWorktrees(
          environment: {'HOME': home, 'PATH': '/usr/bin:/bin'},
          timeout: const Duration(seconds: 1),
        );
      });

      test(
        'when its worktrees are listed, '
        'then the linked worktree radar is read.',
        () async {
          final worktrees = await orca.list();

          expect(worktrees, {'/home/me/radar': 'radar'});
        },
      );
    },
  );

  group(
    'Given a scratch home\'s .profile that puts Orca\'s CLI on the login shell\'s PATH and leaves a child running that holds the shell\'s output, and a second to answer in,',
    () {
      late OrcaWorktrees orca;
      final logged = <String>[];

      setUpAll(() async {
        final home = await _scratchHome();
        await File('$home/.profile').writeAsString(
          'sleep 600 &\necho \$! > "\$HOME/child.pid"\n'
          'PATH="\$HOME/tools/orca/bin:\$PATH"\n',
        );
        addTearDown(() async {
          final child = File('$home/child.pid');
          if (!await child.exists()) return;
          final pid = int.parse((await child.readAsString()).trim());
          Process.killPid(pid, ProcessSignal.sigkill);
        });
        await fakeOrca([
          (path: '/home/me/radar', name: 'radar'),
        ], folder: '$home/tools/orca/bin');
        orca = OrcaWorktrees(
          environment: {'HOME': home, 'PATH': '/usr/bin:/bin'},
          timeout: const Duration(seconds: 1),
          log: logged.add,
        );
      });

      group('when its worktrees are listed,', () {
        late Map<String, String>? worktrees;

        setUpAll(() async {
          worktrees = await orca.list();
        });

        test('then it answers no list, once its second is up.', () {
          expect(worktrees, isNull);
        });

        test('then the server logs the login shell\'s wait.', () {
          expect(logged, [
            'the login shell didn\'t answer within 1 s, looking for orca',
          ]);
        });
      });
    },
  );

  group(
    'Given Orca\'s CLI that exits 3, saying "Orca isn\'t running" on stderr,',
    () {
      late String cli;
      late OrcaWorktrees orca;
      final logged = <String>[];

      setUpAll(() async {
        cli = await failingOrca(code: 3, reason: 'Orca isn\'t running');
        orca = OrcaWorktrees(orca: cli, log: logged.add);
      });

      group('when its worktrees are listed twice,', () {
        late List<Map<String, String>?> lists;

        setUpAll(() async {
          lists = [await orca.list(), await orca.list()];
        });

        test('then it answers no list either time.', () {
          expect(lists, [isNull, isNull]);
        });

        test('then the server logs its exit and its reason once.', () {
          expect(logged, [
            '$cli worktree list exited 3: Orca isn\'t running',
          ]);
        });
      });
    },
  );

  group(
    'Given Orca\'s CLI that never answers, and a second to answer in,',
    () {
      late OrcaWorktrees orca;
      final logged = <String>[];

      setUpAll(() async {
        orca = OrcaWorktrees(
          orca: await silentOrca(),
          timeout: const Duration(seconds: 1),
          log: logged.add,
        );
      });

      group('when its worktrees are listed twice at once,', () {
        late List<Map<String, String>?> lists;

        setUpAll(() async {
          lists = await Future.wait([orca.list(), orca.list()]);
        });

        test('then it answers no list either time.', () {
          expect(lists, [isNull, isNull]);
        });

        test('then the server logs the time it waited each time.', () {
          expect(logged, [
            'orca worktree list didn\'t answer within 1 s',
            'orca worktree list didn\'t answer within 1 s',
          ]);
        });
      });
    },
  );
}

/// A scratch home, removed after the group that made it.
Future<String> _scratchHome() async {
  final home = await Directory.systemTemp.createTemp('home.');
  addTearDown(() => home.delete(recursive: true));
  return home.path;
}
