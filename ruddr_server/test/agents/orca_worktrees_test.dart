import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:test/test.dart';

import 'support/fake_orca.dart';

/// Orca's worktrees, as its CLI lists them (S100), its linked ones alone,
/// by the CLI the server found at its start (S123, S137; ThisMachine, whose
/// tests find it). The CLI is a stand-in: the owner's Orca is never asked.
void main() {
  group(
    'Given Orca\'s CLI found at its path, listing the linked worktree radar in Windows\' way into WSL and the main one weather_app,',
    () {
      late OrcaWorktrees orca;
      final logged = <String>[];

      setUpAll(() async {
        final cli = await fakeOrca(
          [(path: r'\\wsl.localhost\Ubuntu\home\me\radar', name: 'radar')],
          mains: [(path: '/home/me/weather_app', name: 'weather_app')],
        );
        orca = OrcaWorktrees(orca: cli, log: logged.add);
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

  group('Given no Orca\'s CLI found on this machine,', () {
    late OrcaWorktrees orca;
    final logged = <String>[];

    setUpAll(() {
      orca = OrcaWorktrees(log: logged.add);
    });

    group('when its worktrees are listed twice,', () {
      late List<Map<String, String>?> lists;

      setUpAll(() async {
        lists = [await orca.list(), await orca.list()];
      });

      test('then none are read either time.', () {
        expect(lists, [isEmpty, isEmpty]);
      });

      test(
        'then nothing is logged, as the server\'s start named it missing.',
        () {
          expect(logged, isEmpty);
        },
      );
    });
  });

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
