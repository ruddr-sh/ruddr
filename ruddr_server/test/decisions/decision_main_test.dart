import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart' show gitIn;
import '../support/file_watchers.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// What the inbox's badge counts: options A, the recommendation, and B.
const badge =
    "# What does the inbox's badge count?\n"
    "## A. What's new and needs your move {rec}\n"
    '## B. Every unread notification';

/// The server follows a project's main by itself (S46; decisions.md, S46's
/// review): a settled decision is built as one of its linked commits gets
/// there, and its row goes out on `decisions.watch` with no read of it. It
/// watches the project's `refs/heads`, else, for refs it can't watch, as in
/// a reftable, or with no file watcher left on the machine (S601), reads
/// main every so often, while one of the project's settled decisions has
/// commits linked, none on main yet. That main is the project's own, whatever
/// its name (S894): what its remote names, else its `main` or `master`.
void main() {
  withServerpod(
    'Following main',
    (sessionBuilder, _) {
      /// The changes in [events], after the snapshot, each as its row's
      /// code and state.
      List<List<Object?>> changesIn(List<DecisionEvent> events) => [
        for (final event in events.skip(1))
          [event.kind, event.decision?.code, event.decision?.state],
      ];

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A and linked to a commit "Dock the window" on the branch "dock", not on main, and the app watching the decisions,',
        () {
          late String repository;
          late List<DecisionEvent> events;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(
              repository,
            );
            await world.settledOnA(coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            events = await world.watching();
          });

          test(
            'when "dock" lands on main, '
            'then the app is told its row, built, with no read of it.',
            () async {
              await landIn(repository, 'dock');
              await until(() => events.length > 1);

              expect(changesIn(events), [
                [DecisionEventKind.changed, 'p1', DecisionState.built],
              ]);
            },
          );
        },
      );

      group(
        'Given, in the git repository "app", shell/p1 "Where does the live app\'s window go?" and shell/p2 "What does the inbox\'s badge count?", each settled on A, shell/p1 linked to a commit "Dock the window" on the branch "dock" and shell/p2 to a commit "Snap it beside" on the branch "snap", made from "dock", neither on main, and the app watching the decisions,',
        () {
          late String repository;
          late List<DecisionEvent> events;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(
              repository,
            );
            await world.settledOnA(coordinator, 'shell', window);
            await world.settledOnA(coordinator, 'shell', badge);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            final snapped = await commitIn(
              repository,
              'Snap it beside',
              branch: 'snap',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            await world.decisions.link(coordinator.token, 'shell/p2', [
              snapped,
            ]);
            events = await world.watching();
          });

          group('when "dock" lands on main, and later "snap",', () {
            setUpAll(() async {
              await landIn(repository, 'dock');
              await until(() => events.length > 1);
              await landIn(repository, 'snap');
              await until(() => events.length > 2);
            });

            test(
              'then the app is told shell/p1\'s row built, and only after "snap" lands, shell/p2\'s.',
              () {
                expect(changesIn(events), [
                  [DecisionEventKind.changed, 'p1', DecisionState.built],
                  [DecisionEventKind.changed, 'p2', DecisionState.built],
                ]);
              },
            );
          });
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A and linked to a commit "Dock the window" on the branch "dock", not on main, on a server that restarted, and the app watching the decisions,',
        () {
          late String repository;
          late List<DecisionEvent> events;

          setUpAll(() async {
            final world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(
              repository,
            );
            await world.settledOnA(coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            await world.restart();
            events = await world.watching();
          });

          test(
            'when "dock" lands on main, '
            'then the app is told its row, built, with no read of it.',
            () async {
              await landIn(repository, 'dock');
              await until(() => events.length > 1);

              expect(changesIn(events), [
                [DecisionEventKind.changed, 'p1', DecisionState.built],
              ]);
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in a git repository "app" whose refs are in a reftable, which can\'t be watched, settled on A and linked to a commit "Dock the window" on the branch "dock", not on main, on a server that reads such a main every 50 ms, and the app watching the decisions,',
        () {
          late String repository;
          late List<DecisionEvent> events;

          setUpAll(() async {
            final world = await DecisionWorld.start(
              sessionBuilder,
              mainEvery: const Duration(milliseconds: 50),
            );
            repository = await gitRepository(
              name: 'app',
              refFormat: 'reftable',
            );
            final coordinator = await world.coordinatorInRepository(
              repository,
            );
            await world.settledOnA(coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            events = await world.watching();
          });

          test(
            'when "dock" lands on main, '
            'then the app is told its row, built, with no read of it.',
            () async {
              await landIn(repository, 'dock');
              await until(() => events.length > 1);

              expect(changesIn(events), [
                [DecisionEventKind.changed, 'p1', DecisionState.built],
              ]);
            },
          );
        },
      );

      group(
        'Given no file watcher left on the machine, and shell/p1 "Where does the live app\'s window go?" in the git repository "app", settled on A and linked to a commit "Dock the window" on the branch "dock", not on main, on a server that reads a main it can\'t watch every 50 ms, and the app watching the decisions,',
        () {
          late String repository;
          late List<DecisionEvent> events;

          setUpAll(() async {
            FileWatchers.allTaken();
            final world = await DecisionWorld.start(
              sessionBuilder,
              mainEvery: const Duration(milliseconds: 50),
            );
            repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(
              repository,
            );
            await world.settledOnA(coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            events = await world.watching();
          });

          test(
            'when "dock" lands on main, '
            'then the app is told its row, built, with no read of it.',
            () async {
              await landIn(repository, 'dock');
              await until(() => events.length > 1, what: 'the row built');

              expect(changesIn(events), [
                [DecisionEventKind.changed, 'p1', DecisionState.built],
              ]);
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the git repository "app", which has no remote and whose main branch is "master", settled on A and linked to a commit "Dock the window" on the branch "dock", not on it, and the app watching the decisions,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String repository;
          late String docked;
          late List<DecisionEvent> events;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            repository = await gitRepository(name: 'app');
            await gitIn(repository, ['branch', '-m', 'main', 'master']);
            coordinator = await world.coordinatorInRepository(repository);
            await world.settledOnA(coordinator, 'shell', window);
            docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            events = await world.watching();
          });

          test(
            'when "dock" lands on "master", '
            'then the app is told its row, built, with no read of it.',
            () async {
              await landIn(repository, 'dock', onto: 'master');
              await until(() => events.length > 1, what: 'the row built');

              expect(changesIn(events), [
                [DecisionEventKind.changed, 'p1', DecisionState.built],
              ]);
            },
          );

          test(
            'when its coordinator links that commit again, '
            'then it prints that none is on master yet.',
            () async {
              final line = await world.decisions.link(
                coordinator.token,
                'shell/p1',
                [docked],
              );

              expect(line, endsWith('none on master yet'));
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" settled on A in the git repository "app", a clone whose remote\'s main branch is "trunk",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String repository;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            final remote = await gitRepository(name: 'app');
            await gitIn(remote, ['branch', '-m', 'main', 'trunk']);
            repository = await gitClone(remote, name: 'app');
            coordinator = await world.coordinatorInRepository(repository);
            await world.settledOnA(coordinator, 'shell', window);
          });

          test(
            'when its coordinator links a commit on "trunk", '
            'then it prints "shell/p1 · built · 1 commit".',
            () async {
              final docked = await commitIn(
                repository,
                'Dock the window',
                branch: 'trunk',
              );
              final line = await world.decisions.link(
                coordinator.token,
                'shell/p1',
                [docked],
              );

              expect(line, 'shell/p1 · built · 1 commit');
            },
          );

          test(
            'when its coordinator links a commit on a branch "main" of its own, '
            'then it prints "shell/p1 · settled on A · 1 commit, none on trunk yet".',
            () async {
              final docked = await commitIn(
                repository,
                'Dock the window',
                branch: 'main',
              );
              final line = await world.decisions.link(
                coordinator.token,
                'shell/p1',
                [docked],
              );

              expect(
                line,
                'shell/p1 · settled on A · 1 commit, none on trunk yet',
              );
            },
          );
        },
      );

      test(
        'Given shell/p1 "Where does the live app\'s window go?" settled on A in the git repository "app", a clone made as its remote\'s main branch was "master", which both renamed "main" since, its remote still named by "master" there after a fetch, '
        'when its coordinator links a commit on "main", '
        'then it prints "shell/p1 · built · 1 commit".',
        () async {
          final world = await DecisionWorld.start(sessionBuilder);
          final remote = await gitRepository(name: 'app');
          await gitIn(remote, ['branch', '-m', 'main', 'master']);
          final repository = await gitClone(remote, name: 'app');
          await gitIn(remote, ['branch', '-m', 'master', 'main']);
          await gitIn(repository, ['branch', '-m', 'master', 'main']);
          await gitIn(repository, ['fetch', '-q']);
          final coordinator = await world.coordinatorInRepository(repository);
          await world.settledOnA(coordinator, 'shell', window);
          final docked = await commitIn(
            repository,
            'Dock the window',
            branch: 'main',
          );

          final line = await world.decisions.link(
            coordinator.token,
            'shell/p1',
            [docked],
          );

          expect(line, 'shell/p1 · built · 1 commit');
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
