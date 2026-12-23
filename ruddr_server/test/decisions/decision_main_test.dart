import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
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
/// commits linked, none on main yet.
void main() {
  withServerpod(
    'Following main',
    (sessionBuilder, _) {
      /// Opens [markdown] for [caller] in [topic], waited for, and settles
      /// it on A.
      Future<void> settledIn(
        DecisionWorld world,
        Teammate caller,
        String topic,
        String markdown,
      ) async {
        final line = await world.decisions.open(
          caller.token,
          topic: topic,
          kind: DecisionKind.one,
          waits: true,
          markdown: markdown,
        );
        await world.decisions.settle(caller.token, line.split(' ').first, [
          'A',
        ]);
      }

      /// What the app watching [world]'s decisions gets, as it comes, its
      /// snapshot waited for. Followed until the test or group ends.
      Future<List<DecisionEvent>> watching(DecisionWorld world) async {
        final events = <DecisionEvent>[];
        final subscription = world.decisions.watch().listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty);
        return events;
      }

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
            await settledIn(world, coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            events = await watching(world);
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
            await settledIn(world, coordinator, 'shell', window);
            await settledIn(world, coordinator, 'shell', badge);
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
            events = await watching(world);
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
            await settledIn(world, coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            await world.restart();
            events = await watching(world);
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
            await settledIn(world, coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            events = await watching(world);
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
            await settledIn(world, coordinator, 'shell', window);
            final docked = await commitIn(
              repository,
              'Dock the window',
              branch: 'dock',
            );
            await world.decisions.link(coordinator.token, 'shell/p1', [
              docked,
            ]);
            events = await watching(world);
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
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
