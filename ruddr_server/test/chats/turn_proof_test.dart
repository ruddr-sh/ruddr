import 'dart:async';
import 'dart:convert';

import 'package:hc_client/testing.dart' show FakeHcCore;
import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_rows.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart' show withAskAdded;
import 'support/compaction_world.dart' hide codexTurnEnd;
import 'support/fake_clock.dart';
import 'support/held_sessions.dart';
import 'support/resume_world.dart';

/// An agent rests once its turn has ended, across restarts (S207): your
/// message's ask closes once its transcript shows the agent took it and
/// that turn ended, whenever hc answers, or if it never does; one still
/// in Claude's queue stays open, and one Up pulls back out of it closes;
/// a held task is proven as yours is; a restart proves it from the
/// transcript, typing nothing again, its pulls and failures too, and a
/// line proves one ask only; an ask a server before S207 left open closes
/// on the first line after it, or once a later one is proven; its form is
/// stored before hc types it; and hc's answer lost keeps it typed. The
/// server's typed note, which draws nothing, is proven by its line too, at
/// a restart as live (S296, R1), and a restart whose transcript ended a
/// turn after an ask with no line of it carries that ask forward no more,
/// at once or at its next rest, whichever word brings it last: hc's, or
/// its queue's drain (S296, R4).
void main() {
  withServerpod(
    'An agent rests once its own turn has ended',
    (builder, _) {
      const yours = 'Fix the parser';
      final sentAt = DateTime.utc(2026, 11, 26, 17);
      final tookAt = DateTime.utc(2026, 11, 26, 17, 0, 1);
      final endedAt = DateTime.utc(2026, 11, 26, 17, 0, 5);

      /// Waits for chat [chatId]'s record to rest in [world],
      /// and returns it as it is then (mechanics only).
      Future<m.AgentRecord?> rested(ResumeWorld world, int chatId) async {
        await world.chats.agents.until(
          chatId,
          (record) => record.phase == m.AgentPhase.resting,
          timeout: hangAfter,
        );
        return world.chats.agents.recordOf(chatId);
      }

      /// What chat [chatId]'s record in [world] holds now, and what was
      /// typed into its agent [agentId], for a wait that ran out to name
      /// (S322; mechanics only).
      String heldBy(ResumeWorld world, int chatId, String agentId) {
        final record = world.chats.agents.recordOf(chatId);
        final json = record?.toJson();
        return 'phase ${record?.phase}, '
            'asks ${jsonEncode(json?['asks'])}, '
            'compactions ${jsonEncode(json?['compactions'])}, '
            'typed ${world.typedInto(agentId)}';
      }

      /// Starts [world]'s services again on the same hc and rows, as a
      /// server that stopped and starts (mechanics only).
      Future<ResumeWorld> startAgain(ResumeWorld world) => ResumeWorld.start(
        builder,
        clock: world.clock,
        core: world.chats.core,
        terminals: world.chats.terminals,
      );

      group(
        'Given a resting Claude agent your message "Fix the parser" went into at 17:00, hc answering,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s207-answered');
            await world.chats.agents.sendToChat(agent.chatId, yours);
          });

          test(
            'when its transcript shows it taken at 17:00:01 and its turn ended at 17:00:05, '
            'then it rests.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('prompt-1', yours, tookAt),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );

          test(
            'when its transcript shows it taken at 17:00:01 and its turn failing at 17:00:05 on "Prompt is too long", a failure Ruddr doesn\'t resume, '
            'then it rests: that failure ends its turn.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('prompt-1', yours, tookAt),
                claudeApiError(
                  'e1',
                  'Prompt is too long',
                  endedAt,
                  error: 'invalid_request',
                ),
              ]);
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );

          test(
            'when its transcript shows another message taken and its turn ended, '
            'then it is still at work: a turn\'s end alone proves no ask.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('prompt-1', 'Something else', tookAt),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final record = await world.chats.agents.until(
                agent.chatId,
                (record) => record.liveTerminal?.endedAt == endedAt,
              );

              expect(record?.phase, m.AgentPhase.working);
            },
          );

          group(
            'when the server stops, its transcript shows it taken and its turn ended meanwhile, and the server starts again,',
            () {
              late ResumeWorld again;
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudePrompt('prompt-1', yours, tookAt),
                  claudeTurnEnd('end-1', endedAt),
                ]);
                again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test('then it rests.', () {
                expect(record?.phase, m.AgentPhase.resting);
              });

              test('then nothing is typed into it again.', () {
                expect(again.typedInto(agent.agentId), [yours]);
              });
            },
          );

          group(
            'when the server stops, its transcript shows it taken at 17:00:01 and its turn failing at 17:00:05 on "Prompt is too long" meanwhile, and the server starts again,',
            () {
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudePrompt('prompt-1', yours, tookAt),
                  claudeApiError(
                    'e1',
                    'Prompt is too long',
                    endedAt,
                    error: 'invalid_request',
                  ),
                ]);
                final again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test('then it rests: that failure ends its turn.', () {
                expect(record?.phase, m.AgentPhase.resting);
              });
            },
          );
        },
      );

      group(
        'Given a resting Claude agent, its record\'s writes held from the moment your message "Fix the parser" is asked of it,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late HeldSessions writes;

          setUp(() async {
            writes = HeldSessions(builder);
            addTearDown(writes.release);
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(sentAt),
              agentSessions: writes.call,
            );
            agent = await world.idleAgent('s207-stored-first');
            final asked = world.chats.agents.moved.listen((event) {
              if (event.chatId == agent.chatId &&
                  event.moved.record.liveAsks.any((it) => it.isTurn)) {
                writes.hold();
              }
            });
            addTearDown(asked.cancel);
          });

          group('when it goes in,', () {
            late List<String> typedWhileHeld;

            setUp(() async {
              unawaited(
                world.chats.agents
                    .sendToChat(agent.chatId, yours)
                    .then<void>((_) {}, onError: (Object _) {}),
              );
              await writes.held;
              // hc answers in order: what went to it before this read is
              // in by its answer.
              await world.chats.agents.gateway.read(agent.agentId);
              typedWhileHeld = world.typedInto(agent.agentId);
              writes.release();
              await until(() => world.typedInto(agent.agentId).isNotEmpty);
            });

            test(
              'then hc is typed nothing until its record holds the line it proves by.',
              () {
                expect(typedWhileHeld, isEmpty);
              },
            );

            test('then it is typed once its record holds it.', () {
              expect(world.typedInto(agent.agentId), [yours]);
            });
          });

          test(
            'when it goes in and a pull of Claude\'s queue is asked while its record\'s write is held, '
            'then the pull runs only once it is typed: it waits for what went to the lane before it.',
            () async {
              unawaited(
                world.chats.agents
                    .sendToChat(agent.chatId, yours)
                    .then<void>((_) {}, onError: (Object _) {}),
              );
              await writes.held;
              late List<String> typedAtPull;
              final pulled = world.chats.agents.pulling(
                agent.agentId,
                () async => typedAtPull = world.typedInto(agent.agentId),
              );
              writes.release();
              await pulled;

              expect(typedAtPull, [yours]);
            },
          );
        },
      );

      group(
        'Given a resting Claude agent your message "Fix the parser" is going into at 17:00, hc\'s answer held,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late Completer<void> answer;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s207-held');
            answer = Completer<void>();
            addTearDown(() {
              if (!answer.isCompleted) answer.complete();
            });
            final normal = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) async {
              if (method == 'terminal.send' &&
                  params['terminal'] == agent.agentId) {
                await answer.future;
              }
              return normal(method, params);
            };
            // Its answer may come to a server stopped meanwhile.
            unawaited(
              world.chats.agents
                  .sendToChat(agent.chatId, yours)
                  .then<void>((_) {}, onError: (Object _) {}),
            );
            await until(() => world.typedInto(agent.agentId).isNotEmpty);
          });

          test(
            'when its transcript shows it taken and its turn ended, and then hc answers, '
            'then it rests.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('prompt-1', yours, tookAt),
                claudeTurnEnd('end-1', endedAt),
              ]);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.liveTerminal?.endedAt == endedAt,
              );
              final laneAnswered = world.chats.agents.lanesAnswered.firstWhere(
                (address) => address == agent.agentId,
              );
              answer.complete();
              await laneAnswered;
              await world.chats.agents.ask(
                agent.chatId,
                m.TurnsRead(agent.agentId),
              );

              expect(
                world.chats.agents.recordOf(agent.chatId)?.phase,
                m.AgentPhase.resting,
              );
            },
          );

          group(
            'when its transcript shows it taken and its turn ended, and the server stops before hc answers and starts again,',
            () {
              late ResumeWorld again;
              late m.AgentRecord? record;

              setUp(() async {
                await world.writes(agent.path, [
                  claudePrompt('prompt-1', yours, tookAt),
                  claudeTurnEnd('end-1', endedAt),
                ]);
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => record.liveTerminal?.endedAt == endedAt,
                );
                await world.close();
                answer.complete();
                again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test('then it rests.', () {
                expect(record?.phase, m.AgentPhase.resting);
              });

              test('then nothing is typed into it again.', () {
                expect(again.typedInto(agent.agentId), [yours]);
              });
            },
          );
        },
      );

      group(
        'Given a resting Claude agent your message "Fix the parser" went into at 17:00, whose answer hc never sends, as for an error that isn\'t a refusal,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s207-lost');
            final normal = world.chats.core.onCall;
            world.chats.core.onCall = (method, params) =>
                method == 'terminal.send' && params['terminal'] == agent.agentId
                ? FakeHcCore.noReply
                : normal(method, params);
            unawaited(
              world.chats.agents
                  .sendToChat(agent.chatId, yours)
                  .then<void>((_) {}, onError: (Object _) {}),
            );
            await until(() => world.typedInto(agent.agentId).isNotEmpty);
          });

          test(
            'when its transcript shows it taken and its turn ended, '
            'then it rests.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('prompt-1', yours, tookAt),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );

      test(
        'Given a resting Claude agent, '
        'when your message "Fix the parser" goes in and hc\'s connection drops before it answers, an error that isn\'t a refusal, '
        'then its record keeps its ask typed and open: the lane\'s outcome is stored, its line to prove it.',
        () async {
          final world = await ResumeWorld.start(
            builder,
            clock: FakeClock(sentAt),
          );
          final agent = await world.idleAgent('s207-dropped');
          final normal = world.chats.core.onCall;
          world.chats.core.onCall = (method, params) {
            if (method != 'terminal.send' ||
                params['terminal'] != agent.agentId) {
              return normal(method, params);
            }
            world.chats.core.onCall = normal;
            for (final client in world.chats.core.subscribers) {
              client.drop();
            }
            return FakeHcCore.noReply;
          };

          unawaited(
            world.chats.agents
                .sendToChat(agent.chatId, yours)
                .then<void>((_) {}, onError: (Object _) {}),
          );
          await world.chats.agents.until(
            agent.chatId,
            (record) =>
                record.liveAsks.any((it) => it.phase == m.AskPhase.typed),
          );
          final row = await Chat.db.findById(builder.build(), agent.chatId);
          final stored = AgentRows.storedOf(row!)!.asks.single;

          expect([stored.phase, stored.open], [m.AskPhase.typed, true]);
        },
      );

      group(
        'Given a Claude agent launched at 17:00 with its task "Fix the parser", held for its first ready and typed once it was,',
        () {
          late ResumeWorld world;
          late AgentView agent;
          late String path;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.chats.launch(task: yours);
            path = await world.chats.recordFor(
              agent,
              const [],
              session: 's207-task',
            );
            await world.status(agent.id, 'idle');
            await until(() => world.typedInto(agent.id).isNotEmpty);
          });

          test(
            'when its transcript shows it taken at 17:00:01 and its turn ended at 17:00:05, '
            'then it rests.',
            () async {
              await world.writes(path, [
                claudePrompt('prompt-1', yours, tookAt),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );

      group(
        'Given a Claude agent at work your message "Fix the parser" went into at 17:00, Claude\'s queue holding it since 17:00:01,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s207-queued');
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, yours);
            await world.writes(agent.path, [claudeEnqueue(yours, tookAt)]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((it) => it.waiting),
            );
          });

          test(
            'when the turn under way ends at 17:00:05, hc saying idle, '
            'then it is still at work: the queued message\'s ask stays open.',
            () async {
              await world.writes(agent.path, [
                claudeTurnEnd('end-1', endedAt),
              ]);
              await world.status(agent.agentId, 'idle');
              final record = await world.chats.agents.until(
                agent.chatId,
                (record) => record.liveTerminal?.endedAt == endedAt,
              );

              expect(record?.phase, m.AgentPhase.working);
            },
          );

          test(
            'when Up pulls it back out of Claude\'s queue at 17:00:02 and the turn under way ends at 17:00:05, hc saying idle, '
            'then it rests: no turn of it will come.',
            () async {
              await world.writes(agent.path, [
                claudePopAll(yours, DateTime.utc(2026, 11, 26, 17, 0, 2)),
                claudeTurnEnd('end-1', endedAt),
              ]);
              await world.status(agent.agentId, 'idle');
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );

          group(
            'when Up pulls it back out of Claude\'s queue at 17:00:02, the server stops and starts again, and the turn under way then ends at 17:00:05, hc saying idle,',
            () {
              late m.AgentRecord? record;

              setUp(() async {
                await world.writes(agent.path, [
                  claudePopAll(yours, DateTime.utc(2026, 11, 26, 17, 0, 2)),
                ]);
                await world.chats.agents.until(
                  agent.chatId,
                  (record) => !record.liveAsks.any((it) => it.isTurn),
                );
                await world.close();
                final again = await startAgain(world);
                await again.writes(agent.path, [
                  claudeTurnEnd('end-1', endedAt),
                ]);
                await again.status(agent.agentId, 'idle');
                record = await rested(again, agent.chatId);
              });

              test('then it rests: its pull was stored.', () {
                expect(record?.phase, m.AgentPhase.resting);
              });
            },
          );

          group(
            'when the server stops, Up pulls it back out of Claude\'s queue at 17:00:02 and the turn under way ends at 17:00:05 meanwhile, hc saying idle, and the server starts again,',
            () {
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudePopAll(yours, DateTime.utc(2026, 11, 26, 17, 0, 2)),
                  claudeTurnEnd('end-1', endedAt),
                ]);
                world.chats.terminals.status(agent.agentId, 'idle');
                final again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test('then it rests: its pull is read at the start.', () {
                expect(record?.phase, m.AgentPhase.resting);
              });
            },
          );

          test(
            'when the turn under way ends at 17:00:05, Claude takes it from its queue at 17:00:06 and that turn ends at 17:00:09, hc saying idle, '
            'then it rests.',
            () async {
              final dequeuedAt = DateTime.utc(2026, 11, 26, 17, 0, 6);
              await world.writes(agent.path, [
                claudeTurnEnd('end-1', endedAt),
                claudeDequeue(dequeuedAt),
                claudePrompt('prompt-2', yours, dequeuedAt),
                claudeTurnEnd('end-2', DateTime.utc(2026, 11, 26, 17, 0, 9)),
              ]);
              await world.status(agent.agentId, 'idle');
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );

      group(
        'Given a Claude agent at work your message "Fix the parser" went into at 17:00, Claude\'s queue holding it since 17:00:01, and Claude\'s own "/rate-limit-options" since 17:00:02,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s220-limit');
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, yours);
            await world.writes(agent.path, [
              claudeEnqueue(yours, tookAt),
              claudeEnqueue(
                '/rate-limit-options',
                DateTime.utc(2026, 11, 26, 17, 0, 2),
              ),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((it) => it.waiting),
            );
          });

          test('when its chat is opened, '
              'then only your message shows queued in it.', () async {
            final tail = await world.chats.transcripts.follow(agent.chatId);
            addTearDown(() async => tail?.close());

            expect([for (final item in tail!.queued) item.text], [yours]);
          });

          test(
            'when the turn under way ends at 17:00:05, Claude taking both, your message then going in at 17:00:06 and that turn ending at 17:00:09, hc saying idle, '
            'then it rests.',
            () async {
              final inAt = DateTime.utc(2026, 11, 26, 17, 0, 6);
              await world.writes(agent.path, [
                claudeDequeue(endedAt),
                claudeDequeue(endedAt),
                claudeTurnEnd('end-1', endedAt),
                claudePrompt('prompt-2', yours, inAt),
                claudeTurnEnd('end-2', DateTime.utc(2026, 11, 26, 17, 0, 9)),
              ]);
              await world.status(agent.agentId, 'idle');
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );

      group(
        'Given a Claude agent at work your message "/rate-limit-options" went into at 17:00, Claude\'s queue holding it since 17:00:01, and Claude\'s own "/rate-limit-options" since 17:00:02,',
        () {
          const command = '/rate-limit-options';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s220-same');
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, command);
            await world.writes(agent.path, [
              claudeEnqueue(command, tookAt),
              claudeEnqueue(command, DateTime.utc(2026, 11, 26, 17, 0, 2)),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((it) => it.waiting),
            );
          });

          test('when its chat is opened, '
              'then one message of yours shows queued in it.', () async {
            final tail = await world.chats.transcripts.follow(agent.chatId);
            addTearDown(() async => tail?.close());

            expect([for (final item in tail!.queued) item.text], [command]);
          });
        },
      );

      group(
        'Given a Claude agent at work, Claude\'s queue holding its own "/rate-limit-options" since 17:00:01, Ruddr typing nothing,',
        () {
          final ranAt = DateTime.utc(2026, 11, 26, 17, 0, 2);
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s220-menu');
            await world.status(agent.agentId, 'working');
            await world.writes(agent.path, [
              claudeEnqueue('/rate-limit-options', tookAt),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.queued ?? false,
            );
          });

          test(
            'when Claude takes it at 17:00:02, runs it as its own command and the turn is interrupted, with no turn end, hc saying idle, '
            'then it rests.',
            () async {
              await world.writes(agent.path, [
                claudeDequeue(ranAt),
                claudeInterrupt('interrupt-1', ranAt),
              ]);
              await world.status(agent.agentId, 'idle');
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );

          group(
            'when the server stops, Claude takes it at 17:00:02, runs it as its own command and the turn is interrupted meanwhile, with no turn end, hc saying idle, and the server starts again,',
            () {
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudeDequeue(ranAt),
                  claudeInterrupt('interrupt-1', ranAt),
                ]);
                world.chats.terminals.status(agent.agentId, 'idle');
                final again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test('then it rests: its read back proves it.', () {
                expect(record?.phase, m.AgentPhase.resting);
              });
            },
          );
        },
      );

      group(
        'Given a Claude agent at work your message "/context" went into at 17:00, Claude\'s queue holding it since 17:00:01,',
        () {
          const command = '/context';
          final noticeAt = DateTime.utc(2026, 11, 26, 17, 0, 10);
          final noticeEndedAt = DateTime.utc(2026, 11, 26, 17, 0, 15);
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s220-command');
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, command);
            await world.writes(agent.path, [claudeEnqueue(command, tookAt)]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((it) => it.waiting),
            );
          });

          test(
            'when the turn under way ends at 17:00:05, Claude running it as a command of its own with no line of yours, hc saying idle, '
            'then it is still at work: no turn has begun since it was queued.',
            () async {
              await world.writes(agent.path, [
                claudeDequeue(endedAt),
                claudeTurnEnd('end-1', endedAt),
              ]);
              await world.status(agent.agentId, 'idle');
              final record = await world.chats.agents.until(
                agent.chatId,
                (record) => record.liveTerminal?.endedAt == endedAt,
              );

              expect(record?.phase, m.AgentPhase.working);
            },
          );

          test(
            'when the turn under way ends at 17:00:05, Claude running it as a command of its own with no line of yours, and a background task\'s notice then begins a turn at 17:00:10 that ends at 17:00:15, hc saying idle, '
            'then it rests: that turn began with it gone from Claude\'s queue.',
            () async {
              await world.writes(agent.path, [
                claudeDequeue(endedAt),
                claudeTurnEnd('end-1', endedAt),
                claudeTaskNotice('notice-1', 'Tests passed', noticeAt),
                claudeTurnEnd('end-2', noticeEndedAt),
              ]);
              await world.status(agent.agentId, 'idle');
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );

          group(
            'when the server stops, the turn under way ends at 17:00:05 with no line of yours, a background task\'s notice begins a turn at 17:00:10 that ends at 17:00:15 meanwhile, hc saying idle, and the server starts again,',
            () {
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudeDequeue(endedAt),
                  claudeTurnEnd('end-1', endedAt),
                  claudeTaskNotice('notice-1', 'Tests passed', noticeAt),
                  claudeTurnEnd('end-2', noticeEndedAt),
                ]);
                world.chats.terminals.status(agent.agentId, 'idle');
                final again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test('then it rests: its read back proves it.', () {
                expect(record?.phase, m.AgentPhase.resting);
              });
            },
          );
        },
      );

      group(
        'Given a Claude agent at work your message "/context" went into at 17:00, Claude\'s queue holding it since 17:00:01, and your "/context" again at 17:00:02, Claude\'s queue holding that since 17:00:03,',
        () {
          const command = '/context';
          final againAt = DateTime.utc(2026, 11, 26, 17, 0, 2);
          final queuedAgainAt = DateTime.utc(2026, 11, 26, 17, 0, 3);
          final noticeAt = DateTime.utc(2026, 11, 26, 17, 0, 7);
          final noticeEndedAt = DateTime.utc(2026, 11, 26, 17, 0, 9);
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            final clock = FakeClock(sentAt);
            world = await ResumeWorld.start(builder, clock: clock);
            agent = await world.idleAgent('s220-again');
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(agent.chatId, command);
            await world.writes(agent.path, [claudeEnqueue(command, tookAt)]);
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveAsks.any((it) => it.waiting),
            );
            clock.moveTo(againAt);
            await world.chats.agents.sendToChat(agent.chatId, command);
            await world.writes(agent.path, [
              claudeEnqueue(command, queuedAgainAt),
            ]);
            await until(
              () => world.chats.transcripts.queuedOf(agent.chatId).length == 2,
            );
          });

          test(
            'when the turn under way ends at 17:00:05, Claude running both as commands of its own with no line of yours, and a background task\'s notice then begins a turn at 17:00:07 that ends at 17:00:09, hc saying idle, '
            'then it rests, neither ask left open.',
            () async {
              await world.writes(agent.path, [
                claudeDequeue(endedAt),
                claudeDequeue(endedAt),
                claudeTurnEnd('end-1', endedAt),
                claudeTaskNotice('notice-1', 'Tests passed', noticeAt),
                claudeTurnEnd('end-2', noticeEndedAt),
              ]);
              await world.status(agent.agentId, 'idle');
              final record = await rested(world, agent.chatId);

              expect(
                (record?.phase, record?.liveAsks.length),
                (
                  m.AgentPhase.resting,
                  0,
                ),
              );
            },
          );

          group(
            'when the server stops, the turn under way ends at 17:00:05 with Claude running both as commands of its own, a background task\'s notice begins a turn at 17:00:07 that ends at 17:00:09 meanwhile, hc saying idle, and the server starts again,',
            () {
              late m.AgentRecord? record;

              setUp(() async {
                await world.chats.agents.until(
                  agent.chatId,
                  (record) =>
                      record.liveAsks.where((it) => it.waiting).length == 2 &&
                      (record.liveTerminal?.queued ?? false),
                );
                await world.close();
                await world.writes(agent.path, [
                  claudeDequeue(endedAt),
                  claudeDequeue(endedAt),
                  claudeTurnEnd('end-1', endedAt),
                  claudeTaskNotice('notice-1', 'Tests passed', noticeAt),
                  claudeTurnEnd('end-2', noticeEndedAt),
                ]);
                world.chats.terminals.status(agent.agentId, 'idle');
                final again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test('then it rests, neither ask left open.', () {
                expect(
                  (record?.phase, record?.liveAsks.length),
                  (
                    m.AgentPhase.resting,
                    0,
                  ),
                );
              });
            },
          );
        },
      );

      group(
        'Given a resting Claude agent two messages "Continue" went into at 17:00, its transcript showing the first taken at 17:00:01, the second queued in Claude\'s queue at 17:00:02 and that turn ended at 17:00:05,',
        () {
          const continued = 'Continue';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s207-twice');
            await world.chats.agents.sendToChat(agent.chatId, continued);
            await world.chats.agents.sendToChat(agent.chatId, continued);
            await world.writes(agent.path, [
              claudePrompt('prompt-1', continued, tookAt),
              claudeEnqueue(continued, DateTime.utc(2026, 11, 26, 17, 0, 2)),
              claudeTurnEnd('end-1', endedAt),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) =>
                  record.liveTerminal?.endedAt == endedAt &&
                  record.liveAsks.any((it) => it.waiting),
            );
          });

          test(
            'when the server stops and starts again, and Claude takes the second from its queue at 17:00:06 and that turn ends at 17:00:09, '
            'then the second\'s ask was taken at 17:00:06, by its own line: the first\'s line takes no other.',
            () async {
              final second = world.chats.agents
                  .recordOf(agent.chatId)!
                  .liveAsks
                  .single
                  .id;
              await world.close();
              final started = await startAgain(world);
              final dequeuedAt = DateTime.utc(2026, 11, 26, 17, 0, 6);
              await started.writes(agent.path, [
                claudeDequeue(dequeuedAt),
                claudePrompt('prompt-2', continued, dequeuedAt),
                claudeTurnEnd('end-2', DateTime.utc(2026, 11, 26, 17, 0, 9)),
              ]);
              final record = await started.chats.agents.until(
                agent.chatId,
                (record) => record.asks.any(
                  (it) => it.id == second && it.phase == m.AskPhase.answered,
                ),
              );

              expect(
                record?.asks.singleWhere((it) => it.id == second).takenAt,
                dequeuedAt,
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent at work another agent\'s message "Continue" went into at 17:00, queued in Claude\'s queue at 17:00:01 and pulled back out of it by Up at 17:00:02, and that agent\'s "Continue" again at 17:00:03, queued at 17:00:04,',
        () {
          const continued = 'Continue';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late String wrapped;
          late int again;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            final sender = await world.idleAgent('s207-pull-sender');
            agent = await world.idleAgent('s207-pull-receiver');
            wrapped = '<hc from="${sender.agentId}">$continued</hc>';
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(
              agent.chatId,
              continued,
              caller: sender.agentId,
            );
            await world.writes(agent.path, [
              claudeEnqueue(wrapped, tookAt),
              claudePopAll(wrapped, DateTime.utc(2026, 11, 26, 17, 0, 2)),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) =>
                  record.asks.any((it) => it.phase == m.AskPhase.pulled),
            );
            world.clock.moveTo(DateTime.utc(2026, 11, 26, 17, 0, 3));
            await world.chats.agents.sendToChat(
              agent.chatId,
              continued,
              caller: sender.agentId,
            );
            await world.writes(agent.path, [
              claudeEnqueue(wrapped, DateTime.utc(2026, 11, 26, 17, 0, 4)),
            ]);
            again = world.chats.agents
                .recordOf(agent.chatId)!
                .liveAsks
                .single
                .id;
          });

          group(
            'when the server stops, Claude takes the second from its queue at 17:00:06 meanwhile, and the server starts again,',
            () {
              final dequeuedAt = DateTime.utc(2026, 11, 26, 17, 0, 6);
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudeDequeue(dequeuedAt),
                  claudePrompt('prompt-2', wrapped, dequeuedAt),
                ]);
                final started = await startAgain(world);
                record = await started.chats.agents.until(
                  agent.chatId,
                  (record) => record.asks.any(
                    (it) =>
                        it.id == again &&
                        (it.takenAt != null || it.phase == m.AskPhase.pulled),
                  ),
                );
              });

              test(
                'then the second\'s ask was taken at 17:00:06, by its own line: the first\'s pull, read again, pulls no other.',
                () {
                  expect(
                    record?.asks.singleWhere((it) => it.id == again).takenAt,
                    dequeuedAt,
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude agent at work another agent\'s message "Continue" went into at 17:00, queued in Claude\'s queue at 17:00:01 and pulled back out of it by Up at 17:00:02, and that agent\'s "Continue" again, asked while the server\'s clock still read 17:00, as one its lane held is, queued at 17:00:04,',
        () {
          const continued = 'Continue';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late String wrapped;
          late int again;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            final sender = await world.idleAgent('s207-held-sender');
            agent = await world.idleAgent('s207-held-receiver');
            wrapped = '<hc from="${sender.agentId}">$continued</hc>';
            await world.status(agent.agentId, 'working');
            await world.chats.agents.sendToChat(
              agent.chatId,
              continued,
              caller: sender.agentId,
            );
            await world.writes(agent.path, [
              claudeEnqueue(wrapped, tookAt),
              claudePopAll(wrapped, DateTime.utc(2026, 11, 26, 17, 0, 2)),
            ]);
            await world.chats.agents.until(
              agent.chatId,
              (record) =>
                  record.asks.any((it) => it.phase == m.AskPhase.pulled),
            );
            await world.chats.agents.sendToChat(
              agent.chatId,
              continued,
              caller: sender.agentId,
            );
            await world.writes(agent.path, [
              claudeEnqueue(wrapped, DateTime.utc(2026, 11, 26, 17, 0, 4)),
            ]);
            again = world.chats.agents
                .recordOf(agent.chatId)!
                .liveAsks
                .single
                .id;
          });

          group(
            'when the server stops, Claude takes the second from its queue at 17:00:06 meanwhile, and the server starts again,',
            () {
              final dequeuedAt = DateTime.utc(2026, 11, 26, 17, 0, 6);
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudeDequeue(dequeuedAt),
                  claudePrompt('prompt-2', wrapped, dequeuedAt),
                ]);
                final started = await startAgain(world);
                record = await started.chats.agents.until(
                  agent.chatId,
                  (record) => record.asks.any(
                    (it) =>
                        it.id == again &&
                        (it.takenAt != null || it.phase == m.AskPhase.pulled),
                  ),
                );
              });

              test(
                'then the second\'s ask was taken at 17:00:06, by its own line: the first\'s pull line, spent, pulls no other.',
                () {
                  expect(
                    record?.asks.singleWhere((it) => it.id == again).takenAt,
                    dequeuedAt,
                  );
                },
              );
            },
          );
        },
      );

      test(
        'Given a Claude agent whose stored record holds a message asked at 16:00 with no line known, as chats 9 and 30 held theirs, its transcript showing a message taken at 16:00:01 and its turn ended at 16:00:05, '
        'when the server starts on it, '
        'then it rests: that line took it, and its turn is over.',
        () async {
          final first = await ResumeWorld.start(
            builder,
            clock: FakeClock(sentAt),
          );
          final agent = await first.idleAgent('s207-stuck-taken');
          await first.writes(agent.path, [
            claudePrompt(
              'prompt-0',
              'Review the unit',
              DateTime.utc(2026, 11, 26, 16, 0, 1),
            ),
            claudeTurnEnd('end-0', DateTime.utc(2026, 11, 26, 16, 0, 5)),
          ]);
          await first.chats.agents.until(
            agent.chatId,
            (record) =>
                record.liveTerminal?.endedAt ==
                DateTime.utc(2026, 11, 26, 16, 0, 5),
          );
          await first.close();
          final chat = (await Chat.db.findById(builder.build(), agent.chatId))!;
          await Chat.db.updateRow(
            builder.build(),
            withAskAdded(
              chat,
              (id) => m.AskRec(
                id,
                what: m.Typing.message,
                terminal: agent.agentId,
                at: DateTime.utc(2026, 11, 26, 16),
                ended: true,
              ),
            ),
            columns: (t) => [t.agentRecord],
          );

          final world = await startAgain(first);
          final record = await rested(world, agent.chatId);

          expect(record?.phase, m.AgentPhase.resting);
        },
      );

      group(
        'Given a Codex agent whose stored record holds a message asked at 16:00 with no line known, as chat 9 held its, its transcript showing a message taken at 16:00:01 and its turn ended at 16:00:02, and the server started on it, resting once its read of that transcript proved the ask over,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            final first = await ResumeWorld.start(
              builder,
              clock: FakeClock(sentAt),
            );
            agent = await first.idleAgent(
              's207-stuck-codex',
              kind: AgentKind.codex,
            );
            await first.writes(agent.path, [
              codexPrompt(
                'prompt-0',
                'Review the unit',
                DateTime.utc(2026, 11, 26, 16, 0, 1),
              ),
              codexTurnEnd(DateTime.utc(2026, 11, 26, 16, 0, 2)),
            ]);
            await first.chats.agents.until(
              agent.chatId,
              (record) =>
                  record.liveTerminal?.endedAt ==
                  DateTime.utc(2026, 11, 26, 16, 0, 2),
            );
            await first.close();
            final chat = (await Chat.db.findById(
              builder.build(),
              agent.chatId,
            ))!;
            await Chat.db.updateRow(
              builder.build(),
              withAskAdded(
                chat,
                (id) => m.AskRec(
                  id,
                  what: m.Typing.message,
                  terminal: agent.agentId,
                  at: DateTime.utc(2026, 11, 26, 16),
                  ended: true,
                ),
              ),
              columns: (t) => [t.agentRecord],
            );
            world = await startAgain(first);
            // The start reads the transcript after its tail follows it
            // (S207): until that read proves the ask over, the agent works,
            // and what comes for it goes in ahead of a compaction owed
            // (S296, R2). One that never rests fails here, never runs on.
            await untilDone(
              world.chats.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
              ),
              'the agent to rest once its transcript proved the ask over',
            );
          });

          test(
            'when it compacts itself and your message "Fix the parser" comes for it, '
            'then /compact goes in, ahead of your message.',
            () async {
              await world.chats.agents.ask(
                agent.chatId,
                const m.CompactNow(by: m.Asker.agent),
              );
              await world.chats.agents.sendToChat(agent.chatId, yours);
              final handed = await world.chats.agents.until(
                agent.chatId,
                (record) => record.holdingCompaction?.handed ?? false,
                timeout: hangAfter,
              );

              expect(
                handed,
                isNotNull,
                reason:
                    'its /compact was never handed: '
                    '${heldBy(world, agent.chatId, agent.agentId)}',
              );
              expect(world.typedInto(agent.agentId), ['/compact']);
            },
          );
        },
      );

      group(
        'Given a Claude agent whose stored record holds a message asked at 16:00 with no line known, its turn ended before hc answered, as chats 9 and 30 held theirs, and the server started on it,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            final first = await ResumeWorld.start(
              builder,
              clock: FakeClock(sentAt),
            );
            agent = await first.idleAgent('s207-stuck');
            await first.close();
            final chat = (await Chat.db.findById(
              builder.build(),
              agent.chatId,
            ))!;
            await Chat.db.updateRow(
              builder.build(),
              withAskAdded(
                chat,
                (id) => m.AskRec(
                  id,
                  what: m.Typing.message,
                  terminal: agent.agentId,
                  at: DateTime.utc(2026, 11, 26, 16),
                  ended: true,
                ),
              ),
              columns: (t) => [t.agentRecord],
            );
            world = await startAgain(first);
          });

          test(
            'when your message "Fix the parser" goes in at 17:00, its transcript shows it taken and its turn ended, '
            'then it rests: the earlier ask is superseded.',
            () async {
              await world.chats.agents.sendToChat(agent.chatId, yours);
              await world.writes(agent.path, [
                claudePrompt('prompt-1', yours, tookAt),
                claudeTurnEnd('end-1', endedAt),
              ]);
              final record = await rested(world, agent.chatId);

              expect(record?.phase, m.AgentPhase.resting);
            },
          );
        },
      );

      group(
        'Given a resting Codex agent the server\'s note "unit S296 is yours" went into at 17:00, kept first for it, as a compaction\'s focus is,',
        () {
          const note = '<ruddr-watch>\nunit S296 is yours\n</ruddr-watch>';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s296-note', kind: AgentKind.codex);
            await world.chats.agents.keepFirstWith(
              agent.chatId,
              [note],
              (_, _) async {},
            );
            // In: its ask typed, and what held it gone.
            await world.chats.agents.until(
              agent.chatId,
              (record) =>
                  record.held == 0 &&
                  record.liveAsks.any(
                    (it) =>
                        it.what == m.Typing.held &&
                        it.phase == m.AskPhase.typed,
                  ),
            );
          });

          group(
            'when the server stops, its transcript shows the note taken at 17:00:01 and its turn ended at 17:00:05 meanwhile, and the server starts again,',
            () {
              late ResumeWorld again;
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  codexPrompt('prompt-1', note, tookAt),
                  codexTurnEnd(endedAt),
                ]);
                again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test(
                'then it rests, the note\'s ask proven by its line, which draws nothing (S296, R1).',
                () {
                  expect(
                    [
                      record?.phase,
                      [
                        for (final it in record!.asks)
                          if (it.what == m.Typing.held) it.phase,
                      ],
                    ],
                    [
                      m.AgentPhase.resting,
                      [m.AskPhase.answered],
                    ],
                  );
                },
              );

              test('then nothing is typed into it again.', () {
                expect(again.typedInto(agent.agentId), [note]);
              });
            },
          );
        },
      );

      group(
        'Given a resting Claude agent your message "Fix the parser" went into at 17:00, hc answering, and no line of it ever written,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s296-unproven');
            await world.chats.agents.sendToChat(agent.chatId, yours);
            await until(
              () => world.chats.agents.unansweredIn(agent.agentId) == 0,
            );
          });

          group(
            'when the server stops, its transcript shows a background task\'s notice taken at 17:00:01 and that turn ended at 17:00:05 meanwhile, and the server starts again,',
            () {
              late ResumeWorld again;
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudeTaskNotice('task-1', 'Sleep completed', tookAt),
                  claudeTurnEnd('end-1', endedAt),
                ]);
                again = await startAgain(world);
                record = await rested(again, agent.chatId);
              });

              test(
                'then it rests, its ask closed unproven: its transcript, at rest after it, can prove it no more (S296, R4).',
                () {
                  expect(
                    [
                      record?.phase,
                      [for (final it in record!.asks) it.phase],
                    ],
                    [
                      m.AgentPhase.resting,
                      [m.AskPhase.unproven],
                    ],
                  );
                },
              );

              test('then nothing is typed into it again.', () {
                expect(again.typedInto(agent.agentId), [yours]);
              });
            },
          );

          group(
            'when the server stops, its transcript shows a background task\'s notice taken at 17:00:01, that turn ended at 17:00:05 and another task\'s notice taken at 17:00:09 meanwhile, hc saying working, the server starts again, and that last turn then ends at 17:00:12, hc saying idle,',
            () {
              late m.AgentPhase? whileItWorks;
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudeTaskNotice('task-1', 'Sleep completed', tookAt),
                  claudeTurnEnd('end-1', endedAt),
                  claudeTaskNotice(
                    'task-2',
                    'Sleep completed',
                    DateTime.utc(2026, 11, 26, 17, 0, 9),
                  ),
                ]);
                world.chats.terminals.status(agent.agentId, 'working');
                final again = await startAgain(world);
                // Its start's read: the turn begun at 17:00:09 is its own.
                await again.chats.agents.until(
                  agent.chatId,
                  (record) =>
                      record.liveTerminal?.begunAt ==
                      DateTime.utc(2026, 11, 26, 17, 0, 9),
                  timeout: hangAfter,
                );
                whileItWorks = again.chats.agents.recordOf(agent.chatId)?.phase;
                final lastEnd = DateTime.utc(2026, 11, 26, 17, 0, 12);
                await again.writes(agent.path, [
                  claudeTurnEnd('end-2', lastEnd),
                ]);
                await again.chats.agents.until(
                  agent.chatId,
                  (record) => record.liveTerminal?.endedAt == lastEnd,
                  timeout: hangAfter,
                );
                await again.status(agent.agentId, 'idle');
                record = await rested(again, agent.chatId);
              });

              test('then it works while hc says it does.', () {
                expect(whileItWorks, m.AgentPhase.working);
              });

              test(
                'then it rests once hc says it does, its ask closed unproven: the turn that ended at 17:00:05 had no line of it (S296, R4).',
                () {
                  expect(
                    [
                      record?.phase,
                      [for (final it in record!.asks) it.phase],
                    ],
                    [
                      m.AgentPhase.resting,
                      [m.AskPhase.unproven],
                    ],
                  );
                },
              );
            },
          );

          group(
            'when the server stops, its transcript shows a background task\'s notice taken at 17:00:01, that turn ended at 17:00:05 and another task\'s notice queued at 17:00:08 meanwhile, hc saying working, the server starts again, hc then says idle, and the queue then empties as that notice\'s turn ends at 17:00:12,',
            () {
              late m.AgentRecord? record;

              setUp(() async {
                await world.close();
                await world.writes(agent.path, [
                  claudeTaskNotice('task-1', 'Sleep completed', tookAt),
                  claudeTurnEnd('end-1', endedAt),
                  claudeEnqueue(
                    '<task-notification>\n<task-id>task-2</task-id>\n'
                    '<status>completed</status>\n'
                    '<summary>Sleep completed</summary>\n'
                    '</task-notification>',
                    DateTime.utc(2026, 11, 26, 17, 0, 8),
                  ),
                ]);
                world.chats.terminals.status(agent.agentId, 'working');
                final again = await startAgain(world);
                // Its start's read, kept for its rest, with the notice
                // still in Claude's queue: hc's word comes first.
                await again.chats.agents.until(
                  agent.chatId,
                  (record) =>
                      record.liveTerminal?.endedAt == endedAt &&
                      record.liveTerminal?.readTo != null &&
                      (record.liveTerminal?.queued ?? false),
                  timeout: hangAfter,
                );
                await again.status(agent.agentId, 'idle');
                final lastEnd = DateTime.utc(2026, 11, 26, 17, 0, 12);
                await again.writes(agent.path, [
                  claudeDequeue(DateTime.utc(2026, 11, 26, 17, 0, 9)),
                  claudeTaskNotice(
                    'task-2',
                    'Sleep completed',
                    DateTime.utc(2026, 11, 26, 17, 0, 9),
                  ),
                  claudeTurnEnd('end-2', lastEnd),
                ]);
                record = await rested(again, agent.chatId);
              });

              test(
                'then it rests once its queue\'s drain is read, its ask closed unproven: hc\'s word was at rest already (S296, R4).',
                () {
                  expect(
                    [
                      record?.phase,
                      [for (final it in record!.asks) it.phase],
                    ],
                    [
                      m.AgentPhase.resting,
                      [m.AskPhase.unproven],
                    ],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
