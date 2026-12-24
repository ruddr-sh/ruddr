import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    '## A. Docked, with Pop out {rec}\n'
    '## B. Always its own window';

/// The commits linked to a decision (decisions.md, The agent settles), as
/// `decisions.get` carries them: each with its subject and its author's
/// date from the project's repository.
void main() {
  withServerpod('A decision\'s commits', (sessionBuilder, _) {
    /// [commit] as the test reads it: its sha, its subject and its date.
    List<Object?> shapeOf(DecisionCommit commit) => [
      commit.sha,
      commit.subject,
      commit.at,
    ];

    group(
      'Given shell/p1 in the git repository "app", settled on A, linked to "Dock the window", written on Nov 5 at 14:30 -03:00 and committed on main on Nov 6, then to "Pop out" on the branch "pop", then to "Float it", a commit the repository no longer holds, '
      'and the server started again,',
      () {
        late DecisionWorld world;
        late String docked;
        late String popped;
        late String floated;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          final coordinator = await world.coordinatorInRepository(repository);
          await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: window,
          );
          decisionId = (await world.rowsOf(coordinator)).single.id!;
          await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
          docked = await commitIn(
            repository,
            'Dock the window',
            branch: 'main',
            writtenAt: '2026-11-05T14:30:00-03:00',
            committedAt: '2026-11-06T09:00:00-03:00',
          );
          popped = await commitIn(
            repository,
            'Pop out',
            branch: 'pop',
            writtenAt: '2026-11-06T10:15:00-03:00',
          );
          floated = await commitIn(repository, 'Float it', branch: 'float');
          await world.decisions.link(coordinator.token, 'shell/p1', [docked]);
          await world.decisions.link(coordinator.token, 'shell/p1', [
            popped,
            floated,
          ]);
          await forgetIn(repository, 'float');
          // A commit is read once for the server's life (S527).
          await world.restart();
        });

        group('when the app gets it,', () {
          late DecisionVersion version;

          setUpAll(() async {
            version = (await world.viewing(decisionId)).first.version!;
          });

          test(
            'then each commit the repository holds carries its subject and its author\'s date in UTC, "Dock the window", the one on main, last.',
            () {
              expect(
                [
                  for (final commit in version.commits!)
                    if (commit.sha != floated) shapeOf(commit),
                ],
                [
                  [popped, 'Pop out', DateTime.utc(2026, 11, 6, 13, 15)],
                  [
                    docked,
                    'Dock the window',
                    DateTime.utc(2026, 11, 5, 17, 30),
                  ],
                ],
              );
            },
          );

          test(
            'then the commit the repository no longer holds carries its sha alone, before the one on main.',
            () {
              expect(shapeOf(version.commits![1]), [floated, null, null]);
            },
          );
        });
      },
    );

    group(
      'Given shell/p1 in the git repository "app", settled on A, "Dock the window" written on Nov 5 at 14:30 -03:00 on main, and the app viewing the decision,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late String docked;
        late List<DecisionViewEvent> events;

        setUpAll(() async {
          world = await DecisionWorld.start(sessionBuilder);
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: window,
          );
          await world.decisions.settle(coordinator.token, 'shell/p1', ['A']);
          docked = await commitIn(
            repository,
            'Dock the window',
            branch: 'main',
            writtenAt: '2026-11-05T14:30:00-03:00',
          );
          events = await world.viewing(
            (await world.rowsOf(coordinator)).single.id!,
          );
        });

        group('when its coordinator links that commit,', () {
          setUpAll(() async {
            await world.decisions.link(coordinator.token, 'shell/p1', [docked]);
            await until(
              () => events.any(
                (event) => event.kind == DecisionViewEventKind.commits,
              ),
            );
          });

          test(
            'then the app is told the commits now, with its subject and its author\'s date in UTC.',
            () {
              expect(
                [
                  for (final event in events)
                    if (event.kind == DecisionViewEventKind.commits)
                      [for (final commit in event.commits!) shapeOf(commit)],
                ],
                [
                  [
                    [
                      docked,
                      'Dock the window',
                      DateTime.utc(2026, 11, 5, 17, 30),
                    ],
                  ],
                ],
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
