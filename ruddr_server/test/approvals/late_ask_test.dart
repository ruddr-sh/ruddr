import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// A permission whose hook asks late, once its agent's own dialog has its
/// card, as on a machine that stalled or just woke (S657): the dialog's
/// place is the ask's then, in the same block, so the permission stays one
/// Allow?, with one card and one line, whatever either says it's for.
void main() {
  withServerpod(
    'A permission whose hook asks late',
    (sessionBuilder, _) {
      /// What the chat [chatId]'s stream brings in [world] from its resync on,
      /// until the test or group ends.
      Future<List<ChatEvent>> watching(ApprovalWorld world, int chatId) async {
        final events = <ChatEvent>[];
        final subscription = world.streams.watch(chatId).listen(events.add);
        addTearDown(subscription.cancel);
        await until(() => events.isNotEmpty, what: 'the resync');
        return events;
      }

      /// The cards [events] brought and took, in order: each by its approval's
      /// id, with what asks it and for what, or as gone.
      List<Object> cardsIn(List<ChatEvent> events) => [
        for (final event in events)
          if (event.approval case final approval?)
            (approval.id, approval.kind, approval.summary)
          else if (event.kind == ChatEventKind.approvalResolved)
            'gone ${event.approvalId}',
      ];

      /// The lines of chat [chatId] in [world], each by its approval's id,
      /// with what it asked and what became of it.
      Future<List<(String, String, ApprovalEnd?)>> linesIn(
        ApprovalWorld world,
        int chatId,
      ) async => [
        for (final line in await world.approvalLinesOf(chatId))
          (line.approval!.id, line.approval!.summary, line.approvalEnd),
      ];

      /// [agent]'s hook gives up on its [ask], and its dialog asks again.
      Future<void> hookGivesUpOn(
        ApprovalWorld world,
        AgentView agent,
        String ask,
      ) async {
        world.hookGivesUp(agent.id, ask);
        await until(
          () => world
              .pendingOf(agent.id)
              .any((approval) => approval.kind == ApprovalKind.dialog),
          what: 'the dialog to ask again',
        );
      }

      group(
        'Given an open chat whose agent\'s own dialog for "git push" has its card at turn 1, its hook silent,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String card;
          late List<ChatEvent> events;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            world.block(agent.id, turn: 1, what: 'git push');
            await world.dialogShows(agent.id);
            card = 'dialog:${agent.id}:1';
            events = await watching(world, agent.chatId);
          });

          group('when its hook asks for "git push origin main" after all,', () {
            setUp(() async {
              await world.ask(agent.id, what: 'git push origin main');
              await until(
                () => events.any((event) => event.approval != null),
                what: 'the open chat to hear of the ask',
              );
            });

            test(
              'then the chat\'s row has that one card still, asking what the hook asks.',
              () {
                final asking = world.list.rowOf(agent.chatId)!.pendingApprovals;

                expect(
                  [
                    for (final approval in asking)
                      (approval.id, approval.kind, approval.summary),
                  ],
                  [(card, ApprovalKind.hook, 'git push origin main')],
                );
              },
            );

            test('then the open chat hears of that card alone, none gone.', () {
              expect(cardsIn(events), [
                (card, ApprovalKind.hook, 'git push origin main'),
              ]);
            });

            test('then the chat has no line of it yet.', () async {
              expect(await linesIn(world, agent.chatId), isEmpty);
            });
          });

          group(
            'when its hook asks for "git push origin main" after all, and you allow the card,',
            () {
              late DateTime askedAt;
              late String ask;
              late ApprovalAnswer answer;
              late ChatItem line;

              setUp(() async {
                world.hookTakesReplies();
                askedAt = DateTime.now();
                ask = await world.ask(agent.id, what: 'git push origin main');
                answer = await world.approvals.answer(card, allow: true);
                line = await world.lineOnce(agent.chatId, card);
                await until(
                  () => cardsIn(events).contains('gone $card'),
                  what: 'the open chat to hear the card go',
                );
              });

              test('then the hook takes your Allow.', () {
                expect(
                  [answer.outcome, ...world.repliesWritten],
                  [
                    ApprovalOutcome.done,
                    (agent.id, 'ruddr.reply.$ask', 'allow'),
                  ],
                );
              });

              test('then the dialog takes no key.', () {
                expect(world.terminals.pressed, isEmpty);
              });

              test(
                'then the chat has one line, Allowed, saying what the hook asked.',
                () async {
                  expect(await linesIn(world, agent.chatId), [
                    (card, 'git push origin main', ApprovalEnd.allowed),
                  ]);
                },
              );

              test(
                'then the line stands where the card came, before the hook asked.',
                () {
                  expect(line.at.isBefore(askedAt), isTrue);
                },
              );

              test('then the open chat hears one card go, with its line.', () {
                final gone = [
                  for (final event in events)
                    if (event.kind == ChatEventKind.approvalResolved)
                      (event.approvalId, event.items?.single.approvalEnd),
                ];

                expect(gone, [(card, ApprovalEnd.allowed)]);
              });
            },
          );

          test(
            'when its hook asks after all, you allow the card, and a second device denies it once it went, '
            'then the second device hears that it was allowed already.',
            () async {
              world.hookTakesReplies();
              await world.ask(agent.id, what: 'git push origin main');
              await world.approvals.answer(card, allow: true);
              await world.lineOnce(agent.chatId, card);

              final second = await world.approvals.answer(card, allow: false);

              expect(
                (second.outcome, second.allow),
                (ApprovalOutcome.alreadyAnswered, true),
              );
            },
          );

          test(
            'when its hook asks after all, and you deny the card, '
            'then the chat has one line, Denied.',
            () async {
              world.hookTakesReplies();
              await world.ask(agent.id, what: 'git push origin main');

              await world.approvals.answer(card, allow: false);
              await world.lineOnce(agent.chatId, card);

              expect(await linesIn(world, agent.chatId), [
                (card, 'git push origin main', ApprovalEnd.denied),
              ]);
            },
          );

          group(
            'when its hook asks as your Allow is on its way to the dialog,',
            () {
              late String ask;
              late ApprovalAnswer answer;

              setUp(() async {
                // The answer's own label is in hc, its key not pressed yet.
                world.terminals.onLabel = (terminal, labels) {
                  if (!labels.containsKey('ruddr.dialog.1')) return;
                  world.hookTakesReplies();
                  ask = world.putAsk(terminal, what: 'git push origin main');
                };
                answer = await world.approvals.answer(card, allow: true);
                await world.lineOnce(agent.chatId, card);
              });

              test(
                'then the hook takes your Allow, and the dialog no key.',
                () {
                  expect(
                    [
                      answer.outcome,
                      ...world.repliesWritten,
                      ...world.terminals.pressed,
                    ],
                    [
                      ApprovalOutcome.done,
                      (agent.id, 'ruddr.reply.$ask', 'allow'),
                    ],
                  );
                },
              );

              test('then the chat has one line, Allowed.', () async {
                expect(await linesIn(world, agent.chatId), [
                  (card, 'git push origin main', ApprovalEnd.allowed),
                ]);
              });
            },
          );

          test(
            'when its hook asks as your Allow is on its way to the dialog, which hc\'s answer shows before its event does, '
            'then the hook takes your Allow.',
            () async {
              final shown = Completer<String>();
              world.terminals.onLabel = (terminal, labels) {
                if (!labels.containsKey('ruddr.dialog.1')) return;
                world.hookTakesReplies();
                shown.complete(
                  world.putAskUntold(terminal, what: 'git push origin main'),
                );
              };

              final answering = world.approvals.answer(card, allow: true);
              final ask = await untilDone(
                shown.future,
                'the dialog\'s label, in hc with the ask',
              );
              // hc answers in order, so its answer with the ask is in by now.
              await world.agents.gateway.get(agent.id);
              world.tellLabels(agent.id);
              final answer = await answering;

              expect(
                [answer.outcome, ...world.repliesWritten],
                [ApprovalOutcome.done, (agent.id, 'ruddr.reply.$ask', 'allow')],
              );
            },
          );

          test(
            'when its hook asks a second before your Allow presses the dialog\'s key, its ask reaches hc after that key, and the agent then moves on, '
            'then the chat has one line, Allowed.',
            () async {
              final askedAt = DateTime.now().subtract(
                const Duration(seconds: 1),
              );
              await world.approvals.answer(card, allow: true);
              await world.ask(
                agent.id,
                what: 'git push origin main',
                askedAt: askedAt,
              );

              world.terminals.status(agent.id, 'working', turn: 2);
              await world.lineOnce(agent.chatId, card);

              expect(await linesIn(world, agent.chatId), [
                (card, 'git push origin main', ApprovalEnd.allowed),
              ]);
            },
          );

          test(
            'when its hook asks after all, and then gives up, '
            'then the dialog asks again on the card that stood.',
            () async {
              final ask = await world.ask(
                agent.id,
                what: 'git push origin main',
              );

              await hookGivesUpOn(world, agent, ask);

              expect(world.pendingIds(agent.id), [card]);
            },
          );

          test(
            'when its hook asks after all and then gives up, and you allow the card, '
            'then the dialog takes the key of your Allow.',
            () async {
              final ask = await world.ask(
                agent.id,
                what: 'git push origin main',
              );
              await hookGivesUpOn(world, agent, ask);

              await world.approvals.answer(card, allow: true);

              expect(world.terminals.pressed, ['${agent.id} enter']);
            },
          );
        },
      );

      group(
        'Given a chat whose late Allow? for "git push" you allowed, its agent blocked still at turn 1,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String first;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            world.hookTakesReplies();
            agent = await world.launch();
            world.block(agent.id, turn: 1, what: 'git push');
            await world.dialogShows(agent.id);
            first = 'dialog:${agent.id}:1';
            await world.ask(agent.id, what: 'git push');
            await world.approvals.answer(first, allow: true);
            await world.lineOnce(agent.chatId, first);
          });

          test(
            'when its hook asks for "git push" again in that block, '
            'then that Allow? has a card of its own.',
            () async {
              final second = await world.ask(agent.id, what: 'git push');

              expect(world.pendingIds(agent.id), [second]);
            },
          );

          test(
            'when its hook asks for "git push" again in that block, and you deny it, '
            'then the chat has two lines, Allowed and Denied.',
            () async {
              final second = await world.ask(agent.id, what: 'git push');

              await world.approvals.answer(second, allow: false);
              await world.lineOnce(agent.chatId, second);

              expect(await linesIn(world, agent.chatId), [
                (first, 'git push', ApprovalEnd.allowed),
                (second, 'git push', ApprovalEnd.denied),
              ]);
            },
          );
        },
      );

      group(
        'Given an open chat whose agent\'s own dialog for "git push" you allowed, its key pressed, and its agent blocked still at turn 1, on "rm -rf build" now,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String first;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            world.hookTakesReplies();
            agent = await world.launch();
            world.block(agent.id, turn: 1, what: 'git push');
            await world.dialogShows(agent.id);
            first = 'dialog:${agent.id}:1';
            await world.approvals.answer(first, allow: true);
            world.block(agent.id, turn: 1, what: 'rm -rf build');
          });

          group('when its hook asks for "rm -rf build",', () {
            late String second;

            setUp(() async {
              second = await world.ask(agent.id, what: 'rm -rf build');
              await world.lineOnce(agent.chatId, first);
            });

            test('then that Allow? has a card of its own.', () {
              expect(world.pendingIds(agent.id), [second]);
            });

            test('then the line of "git push" says Allowed.', () async {
              expect(await linesIn(world, agent.chatId), [
                (first, 'git push', ApprovalEnd.allowed),
              ]);
            });
          });

          test(
            'when its hook asks for "rm -rf build", and you deny it, '
            'then the chat has two lines, Allowed and Denied.',
            () async {
              final second = await world.ask(agent.id, what: 'rm -rf build');

              await world.approvals.answer(second, allow: false);
              await world.lineOnce(agent.chatId, second);

              expect(await linesIn(world, agent.chatId), [
                (first, 'git push', ApprovalEnd.allowed),
                (second, 'rm -rf build', ApprovalEnd.denied),
              ]);
            },
          );

          test(
            'when the server restarts, and its hook then asks for "rm -rf build", '
            'then that Allow? has a card of its own.',
            () async {
              final next = await world.restart();

              final second = await next.ask(agent.id, what: 'rm -rf build');

              expect(next.pendingIds(agent.id), [second]);
            },
          );
        },
      );

      group(
        'Given a chat whose agent\'s own dialog for "git push" has its card at turn 1, and the server down,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String card;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            world.block(agent.id, turn: 1, what: 'git push');
            await world.dialogShows(agent.id);
            card = 'dialog:${agent.id}:1';
            await world.stop();
          });

          test(
            'when its hook asks after all, and the server starts again, '
            'then that card asks what the hook asks.',
            () async {
              world.putAsk(agent.id, what: 'git push origin main');

              final next = await world.restart();

              expect(
                [
                  for (final approval in next.pendingOf(agent.id))
                    (approval.id, approval.kind, approval.summary),
                ],
                [(card, ApprovalKind.hook, 'git push origin main')],
              );
            },
          );

          group(
            'when its agent moves on to turn 2, where its hook asks for "ls", and the server starts again,',
            () {
              late ApprovalWorld next;
              late String ask;

              setUp(() async {
                world.terminals.status(agent.id, 'working');
                world.block(agent.id, turn: 2, what: 'ls');
                ask = world.putAsk(agent.id, what: 'ls');
                next = await world.restart();
                await next.lineOnce(agent.chatId, card);
              });

              test('then the ask has a card of its own.', () {
                expect(next.pendingIds(agent.id), [ask]);
              });

              test('then the dialog\'s line is No answer.', () async {
                expect(await linesIn(next, agent.chatId), [
                  (card, 'git push', ApprovalEnd.noAnswer),
                ]);
              });
            },
          );
        },
      );

      group(
        'Given a chat whose late Allow? for "git push origin main" you allowed before its hook took it, and the server down,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String card;
          late String ask;

          setUp(() async {
            world = await ApprovalWorld.start(
              sessionBuilder,
              ackWait: const Duration(milliseconds: 50),
            );
            agent = await world.launch();
            world.block(agent.id, turn: 1, what: 'git push');
            await world.dialogShows(agent.id);
            card = 'dialog:${agent.id}:1';
            ask = await world.ask(agent.id, what: 'git push origin main');
            await world.approvals.answer(card, allow: true);
            await world.stop();
          });

          test(
            'when its hook takes your Allow, and the server starts again, '
            'then the chat has one line, Allowed.',
            () async {
              world.terminals.label(agent.id, {
                'ruddr.ack.$ask': 'allow',
                'ruddr.ask.$ask': '',
                'ruddr.reply.$ask': '',
              });

              final next = await world.restart();
              await next.lineOnce(agent.chatId, card);

              expect(await linesIn(next, agent.chatId), [
                (card, 'git push origin main', ApprovalEnd.allowed),
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
