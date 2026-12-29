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

/// What the inbox's badge counts: options A, the recommendation, and B.
const badge =
    "# What does the inbox's badge count?\n"
    'Of your 25 unread notifications, one is new and needs your move.\n'
    "## A. What's new and needs your move {rec}\n"
    '## B. Every unread notification';

/// A check: something for you to do.
const closeRuddr =
    '# Close Ruddr on Windows\n'
    'The new build goes in the moment it closes.';

/// Where Try it opens: options A and B.
const tryIt =
    '# Where does Try it open?\n'
    '## A. An overlay with its own instance {rec}\n'
    '## B. In the App tab';

/// Whom a decision waits on (design page 2's round 2, decisions/p1 to p3,
/// A; the owner, 2026-11-11: "Decisions need to differentiate: answered by
/// me, waiting on the agent; answered by the agent, waiting on me;
/// acknowledged and resolved by the agent"): you as it opens, its agent
/// once you answer it or write a note, you again once its agent replies,
/// and no one once it settles; a patch leaves it as it was. Answered, it
/// takes no other answer until that reply (decisions/n3: "I can send more
/// messages, but not pick another radio option"). Each row the app gets
/// says whom, with your answer, and every device is told as it moves.
void main() {
  withServerpod(
    'Whom a decision waits on',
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

      /// Whom [row] waits on, then your answer's options, each as its id
      /// and title, or null for none.
      List<Object?> turnOf(Decision row) => [
        row.waitsOn,
        switch (row.answered) {
          final options? => [
            for (final option in options) [option.id, option.title],
          ],
          null => null,
        },
      ];

      group(
        'Given shell/p1 "Where does the live app\'s window go?" in the project "app", waiting, with options A "Docked, with Pop out" and B "Always its own window",',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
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
          });

          test(
            'when the app watches the decisions, '
            'then shell/p1 waits on you, with no answer.',
            () async {
              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [DecisionWaitsOn.you, null]);
            },
          );

          group('when you answer A as the desktop and the phone watch,', () {
            late List<DecisionEvent> desktop;
            late List<DecisionEvent> phone;

            setUp(() async {
              desktop = await watching(world);
              phone = await watching(world);
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              await until(
                () =>
                    toldOf(desktop, decisionId).isNotEmpty &&
                    toldOf(phone, decisionId).isNotEmpty,
              );
            });

            test(
              'then each is told shell/p1 waits on its agent, answered A "Docked, with Pop out".',
              () {
                expect(
                  [
                    turnOf(toldOf(desktop, decisionId).last),
                    turnOf(toldOf(phone, decisionId).last),
                  ],
                  [
                    [
                      DecisionWaitsOn.agent,
                      [
                        ['A', 'Docked, with Pop out'],
                      ],
                    ],
                    [
                      DecisionWaitsOn.agent,
                      [
                        ['A', 'Docked, with Pop out'],
                      ],
                    ],
                  ],
                );
              },
            );
          });

          group(
            'when you write a note on the question as the desktop and the phone watch,',
            () {
              late List<DecisionEvent> desktop;
              late List<DecisionEvent> phone;

              setUp(() async {
                desktop = await watching(world);
                phone = await watching(world);
                await world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'q',
                  text: 'Does Pop out remember its size?',
                );
                await until(
                  () =>
                      toldOf(desktop, decisionId).isNotEmpty &&
                      toldOf(phone, decisionId).isNotEmpty,
                );
              });

              test(
                'then each is told shell/p1 waits on its agent, with no answer.',
                () {
                  expect(
                    [
                      turnOf(toldOf(desktop, decisionId).last),
                      turnOf(toldOf(phone, decisionId).last),
                    ],
                    [
                      [DecisionWaitsOn.agent, null],
                      [DecisionWaitsOn.agent, null],
                    ],
                  );
                },
              );
            },
          );

          group(
            'when you answer A, and its agent replies to your answer as the desktop and the phone watch,',
            () {
              late List<DecisionEvent> desktop;
              late List<DecisionEvent> phone;

              setUp(() async {
                final answer = await world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: ['A'],
                );
                desktop = await watching(world);
                phone = await watching(world);
                await world.decisions.reply(
                  coordinator.token,
                  'shell/p1',
                  answer.id!,
                  'Docked it is. Should Pop out keep its size?',
                );
                await until(
                  () =>
                      toldOf(desktop, decisionId).isNotEmpty &&
                      toldOf(phone, decisionId).isNotEmpty,
                );
              });

              test(
                'then each is told shell/p1 waits on you again, with no answer.',
                () {
                  expect(
                    [
                      turnOf(toldOf(desktop, decisionId).last),
                      turnOf(toldOf(phone, decisionId).last),
                    ],
                    [
                      [DecisionWaitsOn.you, null],
                      [DecisionWaitsOn.you, null],
                    ],
                  );
                },
              );
            },
          );

          group(
            'when you write a note, its agent replies, you answer A, and its agent replies again, before you saw the first reply, as the desktop and the phone watch,',
            () {
              late List<DecisionEvent> desktop;
              late List<DecisionEvent> phone;

              setUp(() async {
                final note = await world.decisions.note(
                  decisionId,
                  version: 1,
                  pin: 'A',
                  text: 'Does Pop out remember its size?',
                );
                await world.decisions.reply(
                  coordinator.token,
                  'shell/p1',
                  note.id!,
                  'It does, per project.',
                );
                final answer = await world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: ['A'],
                );
                desktop = await watching(world);
                phone = await watching(world);
                await world.decisions.reply(
                  coordinator.token,
                  'shell/p1',
                  answer.id!,
                  'Docked it is. Should Pop out keep its size?',
                );
                await until(
                  () =>
                      toldOf(desktop, decisionId).isNotEmpty &&
                      toldOf(phone, decisionId).isNotEmpty,
                );
              });

              test(
                'then each is told shell/p1 waits on you again, with no answer.',
                () {
                  expect(
                    [
                      turnOf(toldOf(desktop, decisionId).last),
                      turnOf(toldOf(phone, decisionId).last),
                    ],
                    [
                      [DecisionWaitsOn.you, null],
                      [DecisionWaitsOn.you, null],
                    ],
                  );
                },
              );
            },
          );

          group(
            'when you answer A, and its agent settles on A as the desktop and the phone watch,',
            () {
              late List<DecisionEvent> desktop;
              late List<DecisionEvent> phone;

              setUp(() async {
                await world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: ['A'],
                );
                desktop = await watching(world);
                phone = await watching(world);
                await world.decisions.settle(coordinator.token, 'shell/p1', [
                  'A',
                ]);
                await until(
                  () =>
                      toldOf(desktop, decisionId).isNotEmpty &&
                      toldOf(phone, decisionId).isNotEmpty,
                );
              });

              test(
                'then each is told shell/p1 is settled, waiting on no one, with no answer.',
                () {
                  final desktopRow = toldOf(desktop, decisionId).last;
                  final phoneRow = toldOf(phone, decisionId).last;
                  expect(
                    [
                      [desktopRow.state, ...turnOf(desktopRow)],
                      [phoneRow.state, ...turnOf(phoneRow)],
                    ],
                    [
                      [DecisionState.settled, null, null],
                      [DecisionState.settled, null, null],
                    ],
                  );
                },
              );
            },
          );

          test(
            'when you answer A, and B after it, '
            'then B is refused as invalid: shell/p1 takes another answer once its agent replies.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );

              final refusal = await failureOf(
                () => world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: ['B'],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 is answered: it takes another answer once its '
                  'agent replies',
                  says:
                      "It's already answered. It takes another answer once its "
                      'agent replies.',
                ),
              );
            },
          );

          test(
            'when you answer A, its agent replies to your answer, and you answer B, '
            'then B is taken: shell/p1 waits on its agent, answered B "Always its own window".',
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
                'Docked loses the real size. Still A?',
              );
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['B'],
              );

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [
                DecisionWaitsOn.agent,
                [
                  ['B', 'Always its own window'],
                ],
              ]);
            },
          );

          test(
            'when you answer A, and write a note on B after it, '
            'then shell/p1 still waits on its agent, answered A "Docked, with Pop out".',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'B',
                text: 'B for the phone, later.',
              );

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [
                DecisionWaitsOn.agent,
                [
                  ['A', 'Docked, with Pop out'],
                ],
              ]);
            },
          );

          test(
            'when you write a note on A, and answer B after it, '
            'then B is taken: shell/p1 waits on its agent, answered B "Always its own window".',
            () async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Does Pop out remember its size?',
              );
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['B'],
              );

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [
                DecisionWaitsOn.agent,
                [
                  ['B', 'Always its own window'],
                ],
              ]);
            },
          );

          test(
            'when you answer A with a note, and its agent folds your words into A with a patch, '
            'then shell/p1 still waits on its agent, answered A as v2 titles it, "Docked, with Pop out at 100%".',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
                note: 'And Pop out at 100%.',
              );
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'A',
                '## A. Docked, with Pop out at 100%\n'
                    'In the side panel, scaled to fit; Pop out at 100%.',
              );

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [
                DecisionWaitsOn.agent,
                [
                  ['A', 'Docked, with Pop out at 100%'],
                ],
              ]);
            },
          );

          test(
            'when you answer A, its agent patches A, and you answer B, '
            'then B is refused as invalid: shell/p1 takes another answer once its agent replies.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'A',
                '## A. Docked, with Pop out at 100%',
              );

              final refusal = await failureOf(
                () => world.decisions.answer(
                  decisionId,
                  version: 2,
                  options: ['B'],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'shell/p1 is answered: it takes another answer once its '
                  'agent replies',
                ),
              );
            },
          );

          test(
            'when you answer A, and the server restarts, '
            'then shell/p1 still waits on its agent, answered A "Docked, with Pop out".',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              await world.restart();

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [
                DecisionWaitsOn.agent,
                [
                  ['A', 'Docked, with Pop out'],
                ],
              ]);
            },
          );

          test(
            'when its agent shows shell/p1, '
            'then it prints it waiting on the owner, then v1\'s Markdown.',
            () async {
              final shown = await world.decisions.show(
                coordinator.token,
                'shell/p1',
              );

              expect(shown, 'shell/p1 · waiting · on the owner · v1\n$window');
            },
          );

          test(
            'when you answer A, and its agent shows shell/p1, '
            'then it prints it waiting on the agent, on you, then v1\'s Markdown.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );

              final shown = await world.decisions.show(
                coordinator.token,
                'shell/p1',
              );

              expect(shown, 'shell/p1 · waiting · on you · v1\n$window');
            },
          );
        },
      );

      group(
        'Given shell/p1 "Where does the live app\'s window go?" opened by a coordinator in the project "app", waiting, and a second coordinator in that project,',
        () {
          late DecisionWorld world;
          late Teammate opener;
          late Teammate second;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            opener = await world.coordinatorOf('app');
            second = await world.coordinatorBeside(opener);
            await world.decisions.open(
              opener.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(opener)).single.id!;
          });

          test(
            'when the second coordinator shows shell/p1, '
            'then it prints it waiting on the owner.',
            () async {
              final shown = await world.decisions.show(
                second.token,
                'shell/p1',
              );

              expect(shown, 'shell/p1 · waiting · on the owner · v1\n$window');
            },
          );

          test(
            'when you answer A, and the second coordinator shows shell/p1, '
            'then it prints it waiting on the opener\'s chat, not on the second.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );

              final shown = await world.decisions.show(
                second.token,
                'shell/p1',
              );

              expect(
                shown,
                'shell/p1 · waiting · on chat:${opener.chatId} · v1\n$window',
              );
            },
          );
        },
      );

      group(
        'Given shell/p1 "What does the inbox\'s badge count?" in the project "app", going on with A meanwhile,',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            final coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: false,
              goesOnWith: 'A',
              markdown: badge,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you answer B, '
            'then shell/p1, still not blocking, waits on its agent, answered B "Every unread notification".',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['B'],
              );

              final row = await watchedRow(world, decisionId);

              expect(
                [row.state, ...turnOf(row)],
                [
                  DecisionState.notBlocking,
                  DecisionWaitsOn.agent,
                  [
                    ['B', 'Every unread notification'],
                  ],
                ],
              );
            },
          );
        },
      );

      group(
        'Given the check round2/c1 "Close Ruddr on Windows" in the project "app", waiting,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            coordinator = await world.coordinatorOf('app');
            await world.decisions.open(
              coordinator.token,
              topic: 'round2',
              kind: DecisionKind.check,
              waits: true,
              markdown: closeRuddr,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you answer Done, '
            'then round2/c1 waits on its agent, answered with no option.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: [],
              );

              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [DecisionWaitsOn.agent, <List<String>>[]]);
            },
          );

          test(
            'when you answer Done, and Done again, '
            'then the second is refused as invalid: round2/c1 takes another answer once its agent replies.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: [],
              );

              final refusal = await failureOf(
                () => world.decisions.answer(
                  decisionId,
                  version: 1,
                  options: [],
                ),
              );

              expect(
                refusal,
                agentError(
                  AgentErrorKind.invalid,
                  'round2/c1 is answered: it takes another answer once its '
                  'agent replies',
                ),
              );
            },
          );

          test(
            'when you answer Done, and its agent settles it, '
            'then round2/c1 is settled, waiting on no one, with no answer.',
            () async {
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: [],
              );
              await world.decisions.settle(coordinator.token, 'round2/c1', []);

              final row = await watchedRow(world, decisionId);

              expect(
                [row.state, ...turnOf(row)],
                [
                  DecisionState.settled,
                  null,
                  null,
                ],
              );
            },
          );
        },
      );

      group(
        'Given the page on "design", its notes at once, with your note n1 "Can\'t this be too hard for real projects?", given to its agent, and its question design/p1 "Where does Try it open?" opened from n1, waiting,',
        () {
          late DecisionWorld world;
          late int decisionId;

          setUp(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
              typesNotes: true,
            );
            final repository = await gitRepository(name: 'app');
            final coordinator = await world.coordinatorInRepository(
              repository,
            );
            await writeIn(
              repository,
              'design/index.html',
              '<section id="d" data-states="card"><p>Drawn</p></section>',
            );
            await world.pages.open(
              coordinator.token,
              file: '$repository/design/index.html',
              topic: 'design',
            );
            final pageId = (await world.pageRowsOf(coordinator)).single.id!;
            await world.pages.setNotes(pageId, PageNotes.atOnce);
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules > li:nth-of-type(7)',
              element: 'Rule 7',
              text: 'Can\'t this be too hard for real projects?',
            );
            await world.nextWatch(coordinator);
            await world.decisions.open(
              coordinator.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: tryIt,
              pageAt: '#d-card',
              pageOn: '#rules > li:nth-of-type(7)',
              fromNote: 'n1',
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when the app watches the decisions, '
            'then design/p1 waits on you, with no answer: the note it started from came before it.',
            () async {
              final row = await watchedRow(world, decisionId);

              expect(turnOf(row), [DecisionWaitsOn.you, null]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
