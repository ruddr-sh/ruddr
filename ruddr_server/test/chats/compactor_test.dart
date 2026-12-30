import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';
import '../support/sessions.dart';

void main() {
  withServerpod('Compacting an agent', (sessionBuilder, endpoints) {
    /// Launches Claude in [world] and labels its transcript, a scratch file
    /// of [lines]; returns the agent and the file's path.
    Future<(AgentView, String)> claudeIn(
      CompactionWorld world,
      List<String> lines,
    ) async {
      final agent = await world.launch();
      final path = '${(await scratchFolder()).path}/transcript.jsonl';
      await writeLines(path, lines);
      await world.labelSession(agent.id, path);
      return (agent, path);
    }

    /// A turn of yours that read [tokens] and ended [ago].
    List<String> turnEnded(
      Duration ago, {
      required int tokens,
      String id = '1',
    }) {
      final end = DateTime.now().toUtc().subtract(ago);
      return [
        claudePrompt(
          'p$id',
          'Write it.',
          end.subtract(const Duration(seconds: 2)),
        ),
        claudeReply(
          'r$id',
          'Written.',
          end.subtract(const Duration(seconds: 1)),
          tokens: tokens,
        ),
        claudeTurnEnd('e$id', end),
      ];
    }

    /// Waits until [chatId]'s row tells a turn's end.
    Future<void> untilTurnEnded(CompactionWorld world, int chatId) => rowRead(
      world.list,
      chatId,
      (row) => row.lastTurnEndedAt != null,
    );

    /// The server's records of `/compact`s sent to chat [chatId].
    Future<List<CompactionCause>> recordsOf(int chatId) async => [
      for (final row in await Compaction.db.find(
        sessionBuilder.build(),
        where: (t) => t.chatId.equals(chatId),
      ))
        row.cause,
    ];

    /// Long enough for what would go in to have gone in.
    Future<void> settle() => Future<void>.delayed(
      const Duration(milliseconds: 300),
    );

    group('Given an idle Claude chat whose last turn ended,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CompactionWorld.start(sessionBuilder);
        (agent, _) = await claudeIn(
          world,
          turnEnded(const Duration(seconds: 1), tokens: 40000),
        );
        await world.status(agent.id, 'idle');
        await untilTurnEnded(world, agent.chatId);
      });

      group('when you compact it,', () {
        late List<CompactionCause> recordedFirst;

        setUp(() async {
          final answer = world.core.onCall;
          world.core.onCall = (method, params) async {
            if (method == 'terminal.send' && params['text'] == '/compact') {
              recordedFirst = await recordsOf(agent.chatId);
            }
            return answer(method, params);
          };
          await world.compactor.compact(agent.chatId);
          await until(() => world.typedInto(agent.id).isNotEmpty);
          await settle();
        });

        test('then /compact goes in at once, and once.', () {
          expect(world.typedInto(agent.id), ['/compact']);
        });

        test(
          'then the server recorded it as yours before it went in.',
          () {
            expect(recordedFirst, [CompactionCause.you]);
          },
        );
      });
    });

    group('Given a working Claude chat,', () {
      late CompactionWorld world;
      late AgentView agent;
      late String path;

      setUp(() async {
        world = await CompactionWorld.start(sessionBuilder);
        final at = DateTime.now().toUtc();
        (agent, path) = await claudeIn(world, [
          claudePrompt('p1', 'Write it.', at),
        ]);
        await world.status(agent.id, 'working');
      });

      test(
        'when you compact it, '
        'then nothing goes in while it works.',
        () async {
          await world.compactor.compact(agent.chatId);
          await settle();

          expect(world.typedInto(agent.id), isEmpty);
        },
      );

      group('when you compact it and its turn then ends,', () {
        late List<String> typed;

        setUp(() async {
          await world.compactor.compact(agent.chatId);
          final at = DateTime.now().toUtc();
          await appendLines(path, [
            claudeReply('r1', 'Written.', at, tokens: 40000),
            claudeTurnEnd('e1', at.add(const Duration(milliseconds: 1))),
          ]);
          await untilTurnEnded(world, agent.chatId);
          await world.status(agent.id, 'idle');
          await until(() => world.typedInto(agent.id).isNotEmpty);
          await settle();
          typed = world.typedInto(agent.id);
        });

        test('then /compact goes in once.', () {
          expect(typed, ['/compact']);
        });
      });

      group('when you compact it and its agent ends before its turn does,', () {
        setUp(() async {
          await world.compactor.compact(agent.chatId);
          await world.agents.stop(agent.id);
          await until(
            () => !(world.agents.agentOf(agent.chatId)?.live ?? false),
          );
          // Its record took the end hc told, which it logs as it moves
          // (S422).
          await world.agents.recordHeard(agent.chatId);
        });

        test('then nothing goes in.', () {
          expect(world.typedInto(agent.id), isEmpty);
        });

        test('then the server says it ended first.', () {
          expect(world.logLines, [
            'chat ${agent.chatId}\'s agent ended before its /compact went in',
          ]);
        });
      });
    });

    group(
      'Given an idle Claude chat whose last turn ended after a send hc hasn\'t answered yet,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late Completer<void> answer;
        late Future<void> sent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          String path;
          (agent, path) = await claudeIn(
            world,
            turnEnded(const Duration(seconds: 5), tokens: 40000),
          );
          await world.status(agent.id, 'idle');
          await untilTurnEnded(world, agent.chatId);
          answer = Completer<void>();
          addTearDown(() {
            if (!answer.isCompleted) answer.complete();
          });
          world.holdSends(answer.future);
          sent = world.agents.sendToChat(agent.chatId, 'Go on.');
          await until(() => world.typedInto(agent.id).isNotEmpty);
          // Its turn ends before hc's answer comes.
          final end = DateTime.now().toUtc().add(const Duration(seconds: 1));
          await appendLines(path, [
            claudePrompt(
              'p2',
              'Go on.',
              end.subtract(const Duration(milliseconds: 500)),
            ),
            claudeReply('r2', 'Gone on.', end, tokens: 41000),
            claudeTurnEnd('e2', end),
          ]);
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == end,
          );
        });

        test(
          'when you compact it, '
          'then /compact goes in after the send, its turn proved over by its transcript before hc answers (S207).',
          () async {
            await world.compactor.compact(agent.chatId);
            await until(() => world.typedInto(agent.id).length > 1);
            await settle();

            expect(world.typedInto(agent.id), ['Go on.', '/compact']);
          },
        );

        group('when you compact it and hc then answers the send,', () {
          late List<String> typed;

          setUp(() async {
            await world.compactor.compact(agent.chatId);
            answer.complete();
            await sent;
            await until(() => world.typedInto(agent.id).length > 1);
            await settle();
            typed = world.typedInto(agent.id);
          });

          test('then /compact goes in after it, once.', () {
            expect(typed, ['Go on.', '/compact']);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended, and a send hc answered, which its transcript doesn\'t show yet,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, path) = await claudeIn(
            world,
            turnEnded(const Duration(seconds: 5), tokens: 40000),
          );
          await world.status(agent.id, 'idle');
          await untilTurnEnded(world, agent.chatId);
          await world.agents.sendToChat(agent.chatId, 'Go on.');
        });

        test(
          'when you compact it, '
          'then nothing goes in after the send.',
          () async {
            await world.compactor.compact(agent.chatId);
            await settle();

            expect(world.typedInto(agent.id), ['Go on.']);
          },
        );

        group('when you compact it and the send\'s turn then ends,', () {
          late List<String> typed;

          setUp(() async {
            await world.compactor.compact(agent.chatId);
            final end = DateTime.now().toUtc();
            await appendLines(path, [
              claudePrompt('p2', 'Go on.', end),
              claudeReply('r2', 'Gone on.', end, tokens: 41000),
              claudeTurnEnd('e2', end),
            ]);
            await until(() => world.typedInto(agent.id).length > 1);
            await settle();
            typed = world.typedInto(agent.id);
          });

          test('then /compact goes in after it, once.', () {
            expect(typed, ['Go on.', '/compact']);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat you compacted, its compaction done as its agent worked on it and rested,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await claudeIn(
            world,
            turnEnded(const Duration(seconds: 1), tokens: 40000),
          );
          await world.status(agent.id, 'idle');
          await untilTurnEnded(world, agent.chatId);
          await world.compactor.compact(agent.chatId);
          await until(() => world.typedInto(agent.id).isNotEmpty);
          await until(() => world.agents.unansweredIn(agent.id) == 0);
          await world.status(agent.id, 'working');
          await world.status(agent.id, 'idle');
          await world.agents.until(
            agent.chatId,
            (record) => !record.compactions.any((it) => it.open),
          );
        });

        test(
          'when you compact it again, '
          'then /compact goes in again.',
          () async {
            await world.compactor.compact(agent.chatId);
            await until(() => world.typedInto(agent.id).length > 1);

            expect(world.typedInto(agent.id), ['/compact', '/compact']);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat you compacted, its /compact taken by hc and its compaction under way,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          (agent, _) = await claudeIn(
            world,
            turnEnded(const Duration(seconds: 1), tokens: 40000),
          );
          await world.status(agent.id, 'idle');
          await untilTurnEnded(world, agent.chatId);
          await world.compactor.compact(agent.chatId);
          await until(() => world.typedInto(agent.id).isNotEmpty);
          await until(() => world.agents.unansweredIn(agent.id) == 0);
        });

        test(
          'when you compact it again, and its agent then works on the first and rests, '
          'then the first answers you: no second /compact goes in.',
          () async {
            await world.compactor.compact(agent.chatId);
            await world.status(agent.id, 'working');
            await world.status(agent.id, 'idle');
            // Yours is done with the first.
            await world.agents.until(
              agent.chatId,
              (record) => !record.compactions.any((it) => it.open),
            );

            expect(world.typedInto(agent.id), ['/compact']);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat whose last turn ended with a message of yours in Claude\'s own queue,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          final lines = turnEnded(const Duration(seconds: 5), tokens: 40000);
          (agent, path) = await claudeIn(world, [
            ...lines,
            claudeEnqueue('Next one.', DateTime.now().toUtc()),
          ]);
          await world.status(agent.id, 'idle');
          await untilTurnEnded(world, agent.chatId);
        });

        test(
          'when you compact it, '
          'then nothing goes in while it is queued.',
          () async {
            await world.compactor.compact(agent.chatId);
            await settle();

            expect(world.typedInto(agent.id), isEmpty);
          },
        );

        group(
          'when you compact it, and Claude takes the message and the turn it starts ends,',
          () {
            late List<String> typed;

            setUp(() async {
              await world.compactor.compact(agent.chatId);
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudeDequeue(at),
                claudePrompt('p2', 'Next one.', at),
                claudeReply(
                  'r2',
                  'Done.',
                  at.add(const Duration(milliseconds: 1)),
                  tokens: 41000,
                ),
                claudeTurnEnd('e2', at.add(const Duration(milliseconds: 2))),
              ]);
              await until(() => world.typedInto(agent.id).isNotEmpty);
              await settle();
              typed = world.typedInto(agent.id);
            });

            test('then /compact goes in once.', () {
              expect(typed, ['/compact']);
            });
          },
        );
      },
    );

    group('Given a server with no chat 999,', () {
      late CompactionWorld world;

      setUp(() async {
        world = await CompactionWorld.start(sessionBuilder);
      });

      test('when you compact chat 999, '
          'then it fails as not found.', () async {
        await expectLater(
          world.compactor.compact(999),
          throwsA(
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.notFound,
            ),
          ),
        );
      });
    });

    group('Given a Claude chat whose agent ended,', () {
      late CompactionWorld world;
      late AgentView agent;

      setUp(() async {
        world = await CompactionWorld.start(sessionBuilder);
        agent = await world.launch();
        await world.agents.stop(agent.id);
        await until(() => !(world.agents.agentOf(agent.chatId)?.live ?? false));
      });

      test('when you compact it, '
          'then it fails as stopped.', () async {
        await expectLater(
          world.compactor.compact(agent.chatId),
          throwsA(
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.stopped,
            ),
          ),
        );
      });
    });

    group(
      'Given an idle Claude chat at 160000 tokens whose turn just ended, and the idle rule timed at 300 milliseconds,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(
            sessionBuilder,
            idleAfter: const Duration(milliseconds: 300),
          );
          (agent, _) = await claudeIn(
            world,
            turnEnded(Duration.zero, tokens: 160000),
          );
          await world.status(agent.id, 'idle');
        });

        group('when the idle time passes, and as much again three times,', () {
          late List<CompactionCause> records;

          setUp(() async {
            await until(() => world.typedInto(agent.id).isNotEmpty);
            await Future<void>.delayed(const Duration(milliseconds: 900));
            records = await recordsOf(agent.chatId);
          });

          test('then /compact goes in once in its idle stretch.', () {
            expect(world.typedInto(agent.id), ['/compact']);
          });

          test('then the server recorded it as the idle rule\'s.', () {
            expect(records, [CompactionCause.idle]);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat at 140000 tokens whose turn just ended, and the idle rule timed at 300 milliseconds,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(
            sessionBuilder,
            idleAfter: const Duration(milliseconds: 300),
          );
          (agent, _) = await claudeIn(
            world,
            turnEnded(Duration.zero, tokens: 140000),
          );
          await world.status(agent.id, 'idle');
          await untilTurnEnded(world, agent.chatId);
        });

        test(
          'when the idle time passes three times, '
          'then nothing goes in.',
          () async {
            await Future<void>.delayed(const Duration(milliseconds: 900));

            expect(world.typedInto(agent.id), isEmpty);
          },
        );
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn just ended, with its idle rule off, and the idle rule timed at 300 milliseconds,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(
            sessionBuilder,
            idleAfter: const Duration(milliseconds: 300),
          );
          agent = await world.launch();
          await world.agents.setAutoCompact(agent.chatId, false);
          final path = '${(await scratchFolder()).path}/transcript.jsonl';
          await writeLines(path, turnEnded(Duration.zero, tokens: 160000));
          await world.labelSession(agent.id, path);
          await world.status(agent.id, 'idle');
          await untilTurnEnded(world, agent.chatId);
        });

        test(
          'when the idle time passes three times, '
          'then nothing goes in.',
          () async {
            await Future<void>.delayed(const Duration(milliseconds: 900));

            expect(world.typedInto(agent.id), isEmpty);
          },
        );
      },
    );

    group(
      'Given a Claude chat at 160000 tokens whose transcript ended its turn, though hc still tells it working, and the idle rule timed at 300 milliseconds,',
      () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await CompactionWorld.start(
            sessionBuilder,
            idleAfter: const Duration(milliseconds: 300),
          );
          agent = await world.launch();
          await world.status(agent.id, 'working');
          path = '${(await scratchFolder()).path}/transcript.jsonl';
          await writeLines(path, turnEnded(Duration.zero, tokens: 160000));
          await world.labelSession(agent.id, path);
          await untilTurnEnded(world, agent.chatId);
        });

        /// Waits until chat [chatId]'s record holds the idle rule's ask,
        /// and returns its phase.
        Future<m.CompactionPhase?> untilIdleAsked(int chatId) async =>
            (await world.agents.until(
                  chatId,
                  (record) => record.compactions.any(
                    (it) => it.asked(m.CompactionFor.idle),
                  ),
                ))?.compactions
                .lastWhere((it) => it.asked(m.CompactionFor.idle))
                .phase;

        // The idle rule waits within its stretch, and never drops
        // (compaction.md, Each compactor).
        test(
          'when the idle time passes, '
          'then its ask waits for its rest, owed, and nothing goes in while it works.',
          () async {
            final phase = await untilIdleAsked(agent.chatId);

            expect(
              [phase, world.typedInto(agent.id)],
              [m.CompactionPhase.owed, isEmpty],
            );
          },
        );

        test(
          'when the idle time passes, and hc then tells it idle, '
          'then its /compact goes in in that idle stretch.',
          () async {
            await untilIdleAsked(agent.chatId);
            await world.status(agent.id, 'idle');
            await until(() => world.typedInto(agent.id).isNotEmpty);

            expect(world.typedInto(agent.id), ['/compact']);
          },
        );

        group('when the idle time passes, and its next turn ends idle,', () {
          late List<String> typed;

          setUp(() async {
            await untilIdleAsked(agent.chatId);
            await world.status(agent.id, 'idle');
            await appendLines(
              path,
              turnEnded(Duration.zero, tokens: 165000, id: '2'),
            );
            await until(() => world.typedInto(agent.id).isNotEmpty);
            await settle();
            typed = world.typedInto(agent.id);
          });

          test('then /compact goes in for that idle stretch.', () {
            expect(typed, ['/compact']);
          });
        });
      },
    );

    group(
      'Given an idle Claude chat at 160000 tokens whose turn ended 51 minutes ago, its server stopped before its idle rule\'s time,',
      () {
        late CompactionWorld before;
        late AgentView agent;

        setUp(() async {
          before = await CompactionWorld.start(
            sessionBuilder,
            idleAfter: const Duration(hours: 1),
          );
          (agent, _) = await claudeIn(
            before,
            turnEnded(const Duration(minutes: 51), tokens: 160000),
          );
          await before.status(agent.id, 'idle');
          await untilTurnEnded(before, agent.chatId);
          await before.close();
        });

        group('when the server starts again with the 50-minute rule,', () {
          late List<CompactionCause> records;

          setUp(() async {
            final after = await CompactionWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(() => after.typedInto(agent.id).isNotEmpty);
            await settle();
            records = await recordsOf(agent.chatId);
          });

          test('then /compact goes in at once, and once.', () {
            expect(before.typedInto(agent.id), ['/compact']);
          });

          test('then the server recorded it as the idle rule\'s.', () {
            expect(records, [CompactionCause.idle]);
          });
        });
      },
    );

    group(
      'Given a server serving its endpoints, with an idle Claude chat whose last turn ended,',
      () {
        late CompactionWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CompactionWorld.start(sessionBuilder);
          RuddrServices.agents = world.agents;
          RuddrServices.compactor = world.compactor;
          addTearDown(() {
            RuddrServices.agents = null;
            RuddrServices.compactor = null;
          });
          (agent, _) = await claudeIn(
            world,
            turnEnded(const Duration(seconds: 1), tokens: 40000),
          );
          await world.status(agent.id, 'idle');
          await untilTurnEnded(world, agent.chatId);
        });

        test(
          'when the app compacts it through chats.compact, '
          'then /compact goes in.',
          () async {
            await endpoints.chats.compact(
              asOwner(sessionBuilder),
              agent.chatId,
            );
            await until(() => world.typedInto(agent.id).isNotEmpty);

            expect(world.typedInto(agent.id), ['/compact']);
          },
        );

        test(
          'when the app turns its idle rule off through chats.setAutoCompact, '
          'then its row tells it off.',
          () async {
            await endpoints.chats.setAutoCompact(
              asOwner(sessionBuilder),
              agent.chatId,
              false,
            );
            await until(() => world.rowOf(agent.chatId).autoCompact == false);

            expect(world.rowOf(agent.chatId).autoCompact, isFalse);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
