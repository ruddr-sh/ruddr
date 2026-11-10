import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// Your question "How far is the review?" on s24, its q1, as the server
/// types it in.
const howFar =
    '<ruddr-watch>\n'
    's24 question q1 · “How far is the review?”\n'
    '</ruddr-watch>';

/// The session a pause keeps of the coordinator's.
const session = '5d0c7a21-0000-4000-8000-000000000024';

/// Questions on a block (quiet.md; strip.md, Rule): you ask from the app,
/// and the question is the next entry of the block's thread, `q1`… with its
/// answers, typed into the chat's agent as a note is, once, with the block
/// it's on; owed until hc takes it, never resuming a paused agent. The
/// agent answers with `ruddr state reply`, naming a question of the block.
/// A dropped block takes no new question, but takes answers until it goes,
/// and what it was owed goes with it.
void main() {
  withServerpod('Questions on a block', (sessionBuilder, _) {
    group(
      'Given a coordinator whose s24 "S24 · Pause one agent" is at v2, written at 17:02, its agent idle, and the app watching its state,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late List<StateEvent> events;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 15, 20),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          world.clock = DateTime(2026, 11, 9, 17, 2);
          await world.state.set(
            coordinator.token,
            's24',
            markdown: 'Review round 3',
          );
          world.chats.terminals.status(coordinator.agent.id, 'idle');
          await until(
            () =>
                world
                    .chats
                    .agents
                    .agents[coordinator.agent.id]
                    ?.status
                    ?.state ==
                AgentState.idle,
          );
          events = await world.watching(coordinator.chatId);
        });

        group('when you ask "How far is the review?" on s24 at 17:30,', () {
          late StateEntry asked;

          setUpAll(() async {
            world.clock = DateTime(2026, 11, 9, 17, 30);
            asked = await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            await until(
              () => world.typedInto(coordinator.agent.id).isNotEmpty,
            );
          });

          test(
            'then it is q1, your question, with its text and when you asked it.',
            () {
              expect(
                [asked.id, asked.kind, asked.question, asked.text, asked.at],
                [
                  'q1',
                  StateEntryKind.question,
                  null,
                  'How far is the review?',
                  DateTime(2026, 11, 9, 17, 30).toUtc(),
                ],
              );
            },
          );

          test(
            'then the app is told s24 with the question in its thread, still at v2 and changed at 17:02.',
            () {
              final told = events.last;
              expect(
                [
                  told.kind,
                  told.block?.block,
                  told.block?.lines.first.version,
                  told.block?.changedAt,
                  [
                    for (final entry in told.block?.thread ?? <StateEntry>[])
                      (entry.id, entry.kind, entry.text),
                  ],
                ],
                [
                  StateEventKind.changed,
                  's24',
                  2,
                  DateTime(2026, 11, 9, 17, 2).toUtc(),
                  [('q1', StateEntryKind.question, 'How far is the review?')],
                ],
              );
            },
          );

          test(
            'then its agent is typed the question with its block, in a ruddr-watch block of its own.',
            () {
              expect(world.typedInto(coordinator.agent.id), [howFar]);
            },
          );
        });
      },
    );

    group(
      'Given a coordinator whose s24 holds your question q1 "How far is the review?", typed into its agent, and the app watching its state,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late List<StateEvent> events;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 30),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          await world.state.ask(
            coordinator.chatId,
            's24',
            'How far is the review?',
          );
          await world.typedUpTo(coordinator, 's24', 1);
          events = await world.watching(coordinator.chatId);
        });

        group(
          'when its agent answers q1 with "Round 3, with the pause tests." at 17:35,',
          () {
            late String printed;

            setUpAll(() async {
              world.clock = DateTime(2026, 11, 9, 17, 35);
              printed = await world.state.reply(
                coordinator.token,
                's24',
                'q1',
                'Round 3, with the pause tests.\n',
              );
            });

            test('then it prints "s24 · q2".', () {
              expect(printed, 's24 · q2');
            });

            test(
              'then the app is told s24\'s thread with your question, then the answer to it.',
              () {
                final told = events.last;
                expect(
                  [
                    told.kind,
                    told.block?.block,
                    [
                      for (final entry in told.block?.thread ?? <StateEntry>[])
                        (
                          entry.id,
                          entry.kind,
                          entry.question,
                          entry.text,
                          entry.at,
                        ),
                    ],
                  ],
                  [
                    StateEventKind.changed,
                    's24',
                    [
                      (
                        'q1',
                        StateEntryKind.question,
                        null,
                        'How far is the review?',
                        DateTime(2026, 11, 9, 17, 30).toUtc(),
                      ),
                      (
                        'q2',
                        StateEntryKind.answer,
                        'q1',
                        'Round 3, with the pause tests.',
                        DateTime(2026, 11, 9, 17, 35).toUtc(),
                      ),
                    ],
                  ],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose s24 holds your question q1 and its agent\'s answer q2, and whose s23 was dropped, '
      'and another coordinator with no state,',
      () {
        late StateWorld world;
        late Teammate coordinator;
        late Teammate other;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 30),
          );
          coordinator = await world.coordinatorOf('app');
          other = await world.coordinatorOf('web');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          await world.state.set(
            coordinator.token,
            's23',
            title: 'S23 and A23',
            markdown: 'Through the gate, in review',
          );
          await world.state.ask(
            coordinator.chatId,
            's24',
            'How far is the review?',
          );
          await world.state.reply(
            coordinator.token,
            's24',
            'q1',
            'Round 3, with the pause tests.',
          );
          await world.state.drop(coordinator.token, 's23', 'Landed');
        });

        test(
          'when you ask "Is it on main?" on s23, '
          'then it is refused: a dropped block takes no new question.',
          () async {
            final refusal = await failureOf(
              () =>
                  world.state.ask(coordinator.chatId, 's23', 'Is it on main?'),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                's23 was dropped: it takes no new question',
              ),
            );
          },
        );

        test(
          'when you ask "Is it on main?" on s25, which it has not, '
          'then it is refused as no such block.',
          () async {
            final refusal = await failureOf(
              () =>
                  world.state.ask(coordinator.chatId, 's25', 'Is it on main?'),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.notFound,
                "no block s25 in chat ${coordinator.chatId}'s state",
              ),
            );
          },
        );

        test(
          'when you ask a blank question on s24, '
          'then it is refused.',
          () async {
            final refusal = await failureOf(
              () => world.state.ask(coordinator.chatId, 's24', ' \n '),
            );

            expect(
              refusal,
              agentError(AgentErrorKind.invalid, 'a question needs its text'),
            );
          },
        );

        test(
          'when its agent answers q2, its own answer, '
          'then it is refused: an answer names a question of its block.',
          () async {
            final refusal = await failureOf(
              () => world.state.reply(
                coordinator.token,
                's24',
                'q2',
                'And the restart tests.',
              ),
            );

            expect(
              refusal,
              agentError(AgentErrorKind.notFound, 's24 has no question q2'),
            );
          },
        );

        test(
          'when its agent answers q1 with nothing piped in, '
          'then it is refused.',
          () async {
            final refusal = await failureOf(
              () => world.state.reply(coordinator.token, 's24', 'q1', '\n'),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                "an answer is the Markdown you pipe in: state reply s24 q1 <<'MD'",
              ),
            );
          },
        );

        test(
          'when the other coordinator\'s agent answers q1 on s24, '
          'then it is refused as no block of its chat.',
          () async {
            final refusal = await failureOf(
              () => world.state.reply(
                other.token,
                's24',
                'q1',
                'Round 3, with the pause tests.',
              ),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.notFound,
                "no block s24 in your chat's state",
              ),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose s23 "S23 and A23" holds your question q1 "Is it on main?", then was dropped,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 30),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's23',
            title: 'S23 and A23',
            markdown: 'Through the gate, in review',
          );
          await world.state.ask(coordinator.chatId, 's23', 'Is it on main?');
          await world.state.drop(coordinator.token, 's23', 'Landed');
        });

        test(
          'when its agent answers q1 with "Landed as a7e19eb.", '
          'then it prints "s23 · q2": a dropped block takes answers until it goes.',
          () async {
            final printed = await world.state.reply(
              coordinator.token,
              's23',
              'q1',
              'Landed as a7e19eb.',
            );

            expect(printed, 's23 · q2');
          },
        );
      },
    );

    group(
      'Given a coordinator whose s24 is at v1, its agent blocked on a card, and hc refusing what is typed into it,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 30),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          world.chats.terminals
            ..status(coordinator.agent.id, 'blocked')
            ..refuseSend = 'blocked';
          await until(
            () =>
                world
                    .chats
                    .agents
                    .agents[coordinator.agent.id]
                    ?.status
                    ?.state ==
                AgentState.blocked,
          );
        });

        group(
          'when you ask "How far is the review?" on s24, and its agent is ready again after hc refused it,',
          () {
            late List<String> typed;

            setUp(() async {
              await world.state.ask(
                coordinator.chatId,
                's24',
                'How far is the review?',
              );
              await until(
                () => world.typedInto(coordinator.agent.id).isNotEmpty,
              );
              world.chats.terminals
                ..refuseSend = null
                ..status(coordinator.agent.id, 'idle');
              await world.typedUpTo(coordinator, 's24', 1);
              typed = world.typedInto(coordinator.agent.id);
            });

            test('then it is typed in again.', () {
              expect(typed, [howFar, howFar]);
            });
          },
        );
      },
    );

    group(
      'Given a coordinator whose s24 "S24 · Pause one agent" and s25 "S25 · Projects and notes" are at v1, and its agent paused,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 2),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          await world.state.set(
            coordinator.token,
            's25',
            title: 'S25 · Projects and notes',
            markdown: 'Approved · lands after S24',
          );
          await world.chats.pause(coordinator.chatId, session: session);
        });

        group(
          'when you ask "Which tests?" on s25 at 17:30, followed by "How far is the review?" on s24 at 17:31, and its agent is back and ready,',
          () {
            late List<String> typed;

            setUp(() async {
              world.clock = DateTime(2026, 11, 9, 17, 30);
              await world.state.ask(coordinator.chatId, 's25', 'Which tests?');
              world.clock = DateTime(2026, 11, 9, 17, 31);
              await world.state.ask(
                coordinator.chatId,
                's24',
                'How far is the review?',
              );
              await world.chats.agents.resume(coordinator.chatId);
              final back = await world.chats.readyBack(coordinator.chatId);
              await world.typedUpTo(coordinator, 's24', 1);
              await world.typedUpTo(coordinator, 's25', 1);
              typed = world.typedInto(back.id);
            });

            test(
              'then both are typed into it in one block, the first you asked first.',
              () {
                expect(typed, [
                  '<ruddr-watch>\n'
                      's25 question q1 · “Which tests?”\n'
                      's24 question q1 · “How far is the review?”\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          },
        );

        test(
          'when you ask "How far is the review?" on s24, '
          'then its agent stays paused, with nothing typed into it.',
          () async {
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            // Taken between two writes: after the question's typing tried.
            await world.watching(coordinator.chatId);

            final chat = world.chats.agents.chat(coordinator.chatId)!;
            expect(
              [
                chat.pausedAt != null,
                chat.resuming,
                world.chats.agents.agents.values
                    .where((agent) => agent.chatId == coordinator.chatId)
                    .where((agent) => agent.live)
                    .length,
                world.typedInto(coordinator.agent.id),
              ],
              [true, false, 0, <String>[]],
            );
          },
        );

        test(
          'when you ask "How far is the review?" on s24, the server starts again, '
          'and its agent is back and ready, '
          'then the question is typed into it.',
          () async {
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            await world.restart();
            await world.chats.agents.resume(coordinator.chatId);
            final back = await world.chats.readyBack(coordinator.chatId);
            await until(() => world.typedInto(back.id).isNotEmpty);

            expect(world.typedInto(back.id), [howFar]);
          },
        );
      },
    );

    group(
      'Given a coordinator whose s24 holds your question q1 "How far is the review?", typed into its agent,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 30),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          await world.state.ask(
            coordinator.chatId,
            's24',
            'How far is the review?',
          );
          await world.typedUpTo(coordinator, 's24', 1);
        });

        test(
          'when the server starts again, and you ask "Which tests?" on s24, '
          'then only that question is typed into its agent after q1.',
          () async {
            await world.restart();
            await world.state.ask(coordinator.chatId, 's24', 'Which tests?');
            await until(
              () => world.typedInto(coordinator.agent.id).length == 2,
            );

            expect(world.typedInto(coordinator.agent.id), [
              howFar,
              '<ruddr-watch>\n'
                  's24 question q2 · “Which tests?”\n'
                  '</ruddr-watch>',
            ]);
          },
        );

        test(
          'when its agent sets s24 "Review round 3", and you ask "Which tests?" on s24, '
          'then only that question is typed into its agent after q1.',
          () async {
            await world.state.set(
              coordinator.token,
              's24',
              markdown: 'Review round 3',
            );
            await world.state.ask(coordinator.chatId, 's24', 'Which tests?');
            await until(
              () => world.typedInto(coordinator.agent.id).length == 2,
            );

            expect(world.typedInto(coordinator.agent.id), [
              howFar,
              '<ruddr-watch>\n'
                  's24 question q2 · “Which tests?”\n'
                  '</ruddr-watch>',
            ]);
          },
        );

        test(
          'when the server starts again, and the app watches its state, '
          'then s24 holds q1 in its thread.',
          () async {
            await world.restart();
            final snapshot = (await world.watching(coordinator.chatId)).first;

            expect(
              [
                for (final block in snapshot.blocks!)
                  for (final entry in block.thread)
                    (block.block, entry.id, entry.kind, entry.text),
              ],
              [
                (
                  's24',
                  'q1',
                  StateEntryKind.question,
                  'How far is the review?',
                ),
              ],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator whose s23 "S23 and A23" holds your question q1 "Is it on main?", owed as hc refused it, '
      'then was dropped at 17:40, and whose s24 is at v1,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17),
          );
          coordinator = await world.coordinatorOf('app');
          await world.state.set(
            coordinator.token,
            's23',
            title: 'S23 and A23',
            markdown: 'Through the gate, in review',
          );
          await world.state.set(
            coordinator.token,
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          world.chats.terminals
            ..status(coordinator.agent.id, 'blocked')
            ..refuseSend = 'blocked';
          await until(
            () =>
                world
                    .chats
                    .agents
                    .agents[coordinator.agent.id]
                    ?.status
                    ?.state ==
                AgentState.blocked,
          );
          world.clock = DateTime(2026, 11, 9, 17, 30);
          await world.state.ask(coordinator.chatId, 's23', 'Is it on main?');
          await until(() => world.typedInto(coordinator.agent.id).isNotEmpty);
          world.clock = DateTime(2026, 11, 9, 17, 40);
          await world.state.drop(coordinator.token, 's23', 'Landed');
        });

        group(
          'when 06:00 comes and s23 goes, its agent is ready again, and you ask "Which tests?" on s24,',
          () {
            late List<String> typed;

            setUpAll(() async {
              world.ringAt(DateTime(2026, 11, 10, 6));
              // Taken between two writes: after s23 went.
              await world.watching(coordinator.chatId);
              world.chats.terminals
                ..refuseSend = null
                ..status(coordinator.agent.id, 'idle');
              await until(
                () =>
                    world
                        .chats
                        .agents
                        .agents[coordinator.agent.id]
                        ?.status
                        ?.state ==
                    AgentState.idle,
              );
              await world.state.ask(coordinator.chatId, 's24', 'Which tests?');
              await world.typedUpTo(coordinator, 's24', 1);
              typed = world.typedInto(coordinator.agent.id);
            });

            test(
              'then only that question is typed into its agent after the one hc refused.',
              () {
                expect(typed, [
                  '<ruddr-watch>\n'
                      's23 question q1 · “Is it on main?”\n'
                      '</ruddr-watch>',
                  '<ruddr-watch>\n'
                      's24 question q1 · “Which tests?”\n'
                      '</ruddr-watch>',
                ]);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
