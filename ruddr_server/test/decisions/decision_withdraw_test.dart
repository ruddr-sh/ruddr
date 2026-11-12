import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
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

/// Why its agent takes shell/p1 back.
const opened = 'Opened twice: shell/p2 asks the same.';

/// A decision its agent opened by mistake, taken back (S83): `ruddr
/// decision withdraw`, with its reason piped in, takes it out of Needs you
/// and Not blocking, and it reads Withdrawn, with the reason, in its
/// thread and its row, waiting on no one; never settled, and never one you
/// answered. Its own chat's agent alone takes it back.
void main() {
  withServerpod(
    'A decision taken back',
    (sessionBuilder, _) {
      /// What an app watching [world]'s decisions gets, as it comes, its
      /// snapshot waited for. Followed until the test ends.
      Future<List<DecisionEvent>> watching(DecisionWorld world) async {
        final events = <DecisionEvent>[];
        final subscription = world.decisions.watch().listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty);
        return events;
      }

      /// Decision [decisionId]'s rows told in [events] after the snapshot,
      /// in order.
      List<Decision> toldOf(List<DecisionEvent> events, int decisionId) => [
        for (final event in events.skip(1))
          if (event.decision case final row? when row.id == decisionId) row,
      ];

      /// Decision [decisionId]'s row as an app watching [world]'s decisions
      /// gets it now, in its snapshot.
      Future<Decision> watchedRow(DecisionWorld world, int decisionId) async {
        final snapshot = await world.decisions.watch().first;
        return snapshot.decisions!.singleWhere((row) => row.id == decisionId);
      }

      /// Where [row] stands: its state, whom it waits on and since when,
      /// and when and why it was withdrawn.
      List<Object?> standingOf(Decision row) => [
        row.state,
        row.waitsOn,
        row.waitsSince,
        row.withdrawnAt,
        row.withdrawnReason,
      ];

      /// The refusal's words [call] fails with; null when it doesn't fail.
      Future<String?> refusalOf(Future<Object?> call) => call.then(
        (_) => null,
        onError: (Object error) => (error as AgentException).message,
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?", waiting, opened at 09:00 by its coordinator,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await DecisionWorld.start(sessionBuilder, now: () => clock);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          group(
            'when its agent withdraws it at 09:05, "Opened twice: shell/p2 asks the same." piped in, as the desktop and the phone watch the decisions,',
            () {
              late String line;
              late List<DecisionEvent> desktop;
              late List<DecisionEvent> phone;
              late List<DecisionEntry> thread;
              late String listed;
              late String shown;

              setUp(() async {
                desktop = await watching(world);
                phone = await watching(world);
                clock = DateTime.utc(2026, 11, 12, 9, 5);
                line = await world.decisions.withdraw(
                  coordinator.token,
                  'shell/p1',
                  '$opened\n',
                );
                await until(
                  () =>
                      toldOf(desktop, decisionId).isNotEmpty &&
                      toldOf(phone, decisionId).isNotEmpty,
                );
                thread = (await world.viewing(decisionId)).first.thread!;
                listed = await world.decisions.listOpen(coordinator.token);
                shown = await world.decisions.show(
                  coordinator.token,
                  'shell/p1',
                );
              });

              test('then it prints "shell/p1 · withdrawn".', () {
                expect(line, 'shell/p1 · withdrawn');
              });

              test(
                'then each device is told shell/p1 withdrawn at 09:05, with its reason, waiting on no one.',
                () {
                  final withdrawn = [
                    DecisionState.withdrawn,
                    null,
                    null,
                    DateTime.utc(2026, 11, 12, 9, 5),
                    opened,
                  ];

                  expect(
                    [
                      standingOf(toldOf(desktop, decisionId).last),
                      standingOf(toldOf(phone, decisionId).last),
                    ],
                    [withdrawn, withdrawn],
                  );
                },
              );

              test(
                'then its thread ends with the withdraw, with its reason.',
                () {
                  expect(
                    (thread.last.kind, thread.last.at, thread.last.text),
                    (
                      DecisionEntryKind.withdraw,
                      DateTime.utc(2026, 11, 12, 9, 5),
                      opened,
                    ),
                  );
                },
              );

              test('then it is out of its project\'s open decisions.', () {
                expect(listed, 'no open decisions');
              });

              test('then `decision show` prints it withdrawn.', () {
                expect(shown.split('\n').first, 'shell/p1 · withdrawn · v1');
              });
            },
          );

          test(
            'when its agent withdraws it with nothing piped in, '
            'then it is refused, as a withdraw needs its reason.',
            () async {
              final refusal = await refusalOf(
                world.decisions.withdraw(coordinator.token, 'shell/p1', '\n'),
              );

              expect(refusal, 'withdraw needs its reason, piped in');
            },
          );

          test(
            'when another coordinator of its project withdraws it, '
            'then it is refused, as another chat\'s decision.',
            () async {
              final other = await world.coordinatorBeside(coordinator);

              final refusal = await refusalOf(
                world.decisions.withdraw(other.token, 'shell/p1', opened),
              );

              expect(
                refusal,
                'shell/p1 is another chat\'s decision: only its own agent '
                'withdraws it',
              );
            },
          );

          test(
            'when you answer A, and its agent withdraws it, '
            'then it is refused, as you answered it.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );

              final refusal = await refusalOf(
                world.decisions.withdraw(coordinator.token, 'shell/p1', opened),
              );

              expect(
                refusal,
                'shell/p1 was answered, n1: one the owner answered is never '
                'withdrawn; settle it on their answer',
              );
            },
          );

          test(
            'when you answer A, its agent replies, and withdraws it, '
            'then it is refused, as you answered it.',
            () async {
              final answer = await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                answer.id!,
                'Docked it is. Should Pop out keep its size?',
              );

              final refusal = await refusalOf(
                world.decisions.withdraw(coordinator.token, 'shell/p1', opened),
              );

              expect(
                refusal,
                'shell/p1 was answered, n1: one the owner answered is never '
                'withdrawn; settle it on their answer',
              );
            },
          );

          test(
            'when its agent settles it on A, and withdraws it, '
            'then it is refused, as settled.',
            () async {
              await world.decisions.settle(coordinator.token, 'shell/p1', [
                'A',
              ]);

              final refusal = await refusalOf(
                world.decisions.withdraw(coordinator.token, 'shell/p1', opened),
              );

              expect(
                refusal,
                'shell/p1 is settled: it takes only notes, replies and links',
              );
            },
          );

          test(
            'when its agent withdraws it twice, '
            'then the second is refused, as withdrawn.',
            () async {
              await world.decisions.withdraw(
                coordinator.token,
                'shell/p1',
                opened,
              );

              final refusal = await refusalOf(
                world.decisions.withdraw(coordinator.token, 'shell/p1', opened),
              );

              expect(
                refusal,
                'shell/p1 is withdrawn: it takes only notes and replies',
              );
            },
          );

          test(
            'when its agent withdraws it, and you answer A, '
            'then your answer is refused, as withdrawn.',
            () async {
              await world.decisions.withdraw(
                coordinator.token,
                'shell/p1',
                opened,
              );

              final refusal = await refusalOf(
                world.decisions.answer(decisionId, version: 1, options: ['A']),
              );

              expect(
                refusal,
                'shell/p1 is withdrawn: it takes only notes and replies',
              );
            },
          );

          test(
            'when its agent withdraws it, and settles it on A, '
            'then the settle is refused, as withdrawn.',
            () async {
              await world.decisions.withdraw(
                coordinator.token,
                'shell/p1',
                opened,
              );

              final refusal = await refusalOf(
                world.decisions.settle(coordinator.token, 'shell/p1', ['A']),
              );

              expect(
                refusal,
                'shell/p1 is withdrawn: it takes only notes and replies',
              );
            },
          );
        },
      );

      group(
        'Given shell/c1 "Is the rail\'s resize smooth on Windows?", a check not blocking,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int checkId;

          setUp(() async {
            world = await DecisionWorld.start(sessionBuilder);
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.check,
              waits: false,
              markdown: "# Is the rail's resize smooth on Windows?",
            );
            checkId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when its agent withdraws it, "Asked in shell/c2 with the build." piped in, '
            'then it leaves Not blocking, withdrawn, waiting on no one.',
            () async {
              await world.decisions.withdraw(
                coordinator.token,
                'shell/c1',
                'Asked in shell/c2 with the build.',
              );

              final row = await watchedRow(world, checkId);

              expect(
                [row.state, row.goesOnWith, row.waitsOn, row.withdrawnReason],
                [
                  DecisionState.withdrawn,
                  null,
                  null,
                  'Asked in shell/c2 with the build.',
                ],
              );
            },
          );
        },
      );

      group(
        'Given shell/p1, opened at 09:00, that its agent withdrew at 09:05, "Opened twice: shell/p2 asks the same.",',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late int decisionId;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, now: () => clock);
            final coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            clock = DateTime.utc(2026, 11, 12, 9, 5);
            await world.decisions.withdraw(
              coordinator.token,
              'shell/p1',
              opened,
            );
          });

          test(
            'when the server starts again, '
            'then the app reads shell/p1 withdrawn at 09:05, with its reason, waiting on no one.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 30);
              await world.restart();

              final row = await watchedRow(world, decisionId);

              expect(standingOf(row), [
                DecisionState.withdrawn,
                null,
                null,
                DateTime.utc(2026, 11, 12, 9, 5),
                opened,
              ]);
            },
          );
        },
      );

      group(
        'Given shell/p1, waiting, opened at 09:00, and the database refusing the decisions\' writes from 09:05 on,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          var refusing = false;
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
              decisionSessions: <T>(action) async {
                if (refusing) throw StateError('the database refuses it');
                return action(sessionBuilder.build());
              },
            );
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
            clock = DateTime.utc(2026, 11, 12, 9, 5);
            refusing = true;
          });

          group(
            'when its agent withdraws it at 09:05, "Opened twice: shell/p2 asks the same.", its row\'s write refused,',
            () {
              late Object? failure;
              late Decision? stored;

              setUpAll(() async {
                failure = await world.decisions
                    .withdraw(coordinator.token, 'shell/p1', opened)
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );
                stored = await Decision.db.findById(
                  sessionBuilder.build(),
                  decisionId,
                );
              });

              test('then the withdraw fails with the database\'s refusal.', () {
                expect(
                  failure,
                  isA<StateError>().having(
                    (error) => error.message,
                    'message',
                    'the database refuses it',
                  ),
                );
              });

              test(
                'then the database still holds shell/p1 waiting, not withdrawn.',
                () {
                  expect(
                    [
                      stored?.state,
                      stored?.withdrawnAt,
                      stored?.withdrawnReason,
                    ],
                    [DecisionState.waiting, null, null],
                  );
                },
              );

              group('and the server starts again with the database writing,', () {
                late Decision row;

                setUpAll(() async {
                  refusing = false;
                  clock = DateTime.utc(2026, 11, 12, 9, 30);
                  await world.restart();
                  row = await watchedRow(world, decisionId);
                });

                test(
                  'then the app reads shell/p1 withdrawn at 09:05, with its reason, waiting on no one.',
                  () {
                    expect(standingOf(row), [
                      DecisionState.withdrawn,
                      null,
                      null,
                      DateTime.utc(2026, 11, 12, 9, 5),
                      opened,
                    ]);
                  },
                );
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
