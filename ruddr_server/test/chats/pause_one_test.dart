import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show claudeCompaction, claudePrompt, claudeReply, claudeTurnEnd;
import 'support/pause_chats.dart' show stopsAtTheKey, typedTurn;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Pausing one agent',
    (builder, _) {
      /// Launches Claude in [world], reporting [session] (unless null) at a
      /// transcript of one turn at [tokens], ended 5 seconds ago, and hc's
      /// status [state]. Returns its agent and its transcript's path.
      Future<(AgentView, String)> chatOf(
        PauseWorld world, {
        required String? session,
        int tokens = 40000,
        String state = 'idle',
      }) async {
        final agent = await world.launch();
        final at = DateTime.now().toUtc().subtract(const Duration(seconds: 5));
        final path = '${(await scratchFolder()).path}/chat.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'Ready.', at, tokens: tokens),
          claudeTurnEnd('end', at),
        ]);
        if (session != null) {
          await world.labelSession(agent.id, sessionId: session, path: path);
          await rowRead(
            world.list,
            agent.chatId,
            (row) => row.lastTurnEndedAt == at,
          );
        }
        await world.status(agent.id, state);
        return (agent, path);
      }

      /// Holds hc's answer to `terminal.kill` until [release] completes.
      void holdKills(PauseWorld world, Future<void> release) {
        final answer = world.core.onCall;
        world.core.onCall = (method, params) => method == 'terminal.kill'
            ? release.then((_) => answer(method, params))
            : answer(method, params);
      }

      /// Holds hc's word of [agent]'s terminal's removal, its `removed`
      /// event, until its chat has logged its pause, which it does once its
      /// pause's row is written: hc answers each `terminal.rm` of it at
      /// once, and removes it only then (L495).
      void holdRemovalTillPaused(PauseWorld world, AgentView agent) {
        final answer = world.core.onCall;
        var held = false;
        world.core.onCall = (method, params) {
          if (method != 'terminal.rm' || params['terminal'] != agent.id) {
            return answer(method, params);
          }
          if (!held) {
            held = true;
            unawaited(
              until(
                () => world.logLines.any(
                  (line) => line.startsWith('chat ${agent.chatId} paused,'),
                ),
                what: 'chat ${agent.chatId} logging its pause',
              ).then((_) => world.terminals.remove(agent.id)),
            );
          }
          return {'removed': agent.id};
        };
      }

      /// Refuses [agent]'s terminal's first `terminal.rm` with [kind], as hc
      /// does while it can't remove it, and answers the rest as hc does.
      void refuseFirstRemoval(
        PauseWorld world,
        AgentView agent, {
        required String kind,
      }) {
        final answer = world.core.onCall;
        var refused = false;
        world.core.onCall = (method, params) {
          if (method == 'terminal.rm' &&
              params['terminal'] == agent.id &&
              !refused) {
            refused = true;
            throw FakeHcError(kind, 'refused: $kind');
          }
          return answer(method, params);
        };
      }

      /// [future]'s error, or null once it completes: a pause left running
      /// past its test fails nothing.
      Future<Object?> outcomeOf(Future<void> future) =>
          future.then<Object?>((_) => null, onError: (Object error) => error);

      /// Waits until the server has heard [agentId]'s terminal removed, then
      /// asks hc of it once more: hc answers in order, so whatever the
      /// server asked of it before has reached hc.
      Future<void> untilRemovalHeard(PauseWorld world, String agentId) async {
        await until(
          () => !world.agents.gateway.terminals.containsKey(agentId),
          what: 'the server hearing $agentId removed',
        );
        await outcomeOf(world.agents.gateway.get(agentId));
      }

      /// The stops hc was asked for on [agentId], in order.
      List<String> stopsOf(PauseWorld world, String agentId) => [
        for (final method in world.callsTo(agentId))
          if (method == 'terminal.kill' || method == 'terminal.rm') method,
      ];

      group('Given an idle Claude chat reporting session "s-idle",', () {
        late PauseWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, _) = await chatOf(world, session: 's-idle');
        });

        group('when you pause it,', () {
          late Chat stored;
          late List<String> stops;
          late List<ChatItem> lines;
          late List<String> typed;

          setUpAll(() async {
            holdRemovalTillPaused(world, agent);
            await world.pauses.pause(agent.chatId);
            await until(
              () => world.callsTo(agent.id).contains('terminal.rm'),
              what: 'hc hearing its terminal removed',
            );
            await untilRemovalHeard(world, agent.id);
            stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            stops = stopsOf(world, agent.id);
            lines = [
              for (final item in (await world.streams.page(agent.chatId)).items)
                if (item.kind == ChatItemKind.paused) item,
            ];
            typed = world.typedInto(agent.id);
          });

          test('then its terminal is ended, '
              'then removed.', () {
            expect(stops, ['terminal.kill', 'terminal.rm']);
          });

          test(
            'then its chat is paused on disk with its session, not ended.',
            () {
              expect(
                (
                  stored.agentState.pausedAt != null,
                  stored.sessionId,
                  stored.agentState.endedAt,
                  stored.agentState.pausing,
                ),
                (true, 's-idle', null, false),
              );
            },
          );

          test('then its thread has a line at the time it paused.', () {
            expect(
              [for (final line in lines) line.at.millisecondsSinceEpoch],
              [stored.agentState.pausedAt!.millisecondsSinceEpoch],
            );
          });

          test('then nothing is typed into it below the threshold.', () {
            expect(typed, isEmpty);
          });
        });
      });

      group(
        'Given an idle Claude chat reporting session "s-refused", whose first removal hc refuses as unavailable,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await chatOf(world, session: 's-refused');
            refuseFirstRemoval(world, agent, kind: 'unavailable');
          });

          group('when you pause it,', () {
            late List<String> stops;
            late bool held;

            setUpAll(() async {
              await world.pauses.pause(agent.chatId);
              await untilRemovalHeard(world, agent.id);
              stops = stopsOf(world, agent.id);
              held = world.terminals.records.containsKey(agent.id);
            });

            test(
              'then its terminal is ended, then removed by its pause after its end\'s removal failed (L495).',
              () {
                expect(
                  (stops: stops.join(', '), held: held),
                  (
                    stops: 'terminal.kill, terminal.rm, terminal.rm',
                    held: false,
                  ),
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat reporting session "s-busy", in the turn of "Go on", which the server typed,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await chatOf(world, session: 's-busy');
            await world.agents.send(agent.id, 'Go on');
            await world.status(agent.id, 'working');
          });

          group('when you pause it,', () {
            late List<String> stops;
            late bool marked;

            setUpAll(() async {
              unawaited(outcomeOf(world.pauses.pause(agent.chatId)));
              await pumpEventQueue();
              await world.agents.gateway.get(agent.id);
              stops = stopsOf(world, agent.id);
              marked = world.stateOf(agent.chatId).pausing;
            });

            test('then nothing is stopped or marked while its turn runs.', () {
              expect(stops, isEmpty);
              expect(marked, isFalse);
            });
          });
        },
      );

      group(
        'Given a Claude chat reporting session "s-ends", in the turn of "Go on", which the server typed, and whose pause you asked for,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;
          late Future<Object?> pausing;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, path) = await chatOf(world, session: 's-ends');
            await typedTurn(world, agent, path, 'Go on');
            pausing = outcomeOf(world.pauses.pause(agent.chatId));
          });

          group('when its turn ends,', () {
            late Object? outcome;
            late Chat stored;

            setUpAll(() async {
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudeReply('going-on', 'Going on.', at, tokens: 41000),
                claudeTurnEnd('going-on-end', at),
              ]);
              // Its pause may end the terminal at once.
              world.terminals.status(agent.id, 'idle');
              outcome = await pausing;
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then its pause completes.', () {
              expect(outcome, isNull);
            });

            test('then its chat is paused on disk with its session.', () {
              expect(
                (stored.agentState.pausedAt != null, stored.sessionId),
                (true, 's-ends'),
              );
            });
          });
        },
      );

      group('Given a Claude chat reporting session "s-now", in a turn,', () {
        late PauseWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (agent, path) = await chatOf(world, session: 's-now');
          await typedTurn(world, agent, path, 'Go on');
          // Claude stops its turn at the key.
          stopsAtTheKey(world, path);
        });

        group('when you pause it now,', () {
          late List<String> calls;
          late Chat stored;

          setUpAll(() async {
            await world.pauses.pause(agent.chatId, now: true);
            calls = world.callsTo(agent.id);
            stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
          });

          test('then its turn is interrupted before its terminal ends.', () {
            expect(
              [
                for (final method in calls)
                  if (method == 'terminal.interrupt' ||
                      method == 'terminal.kill')
                    method,
              ],
              ['terminal.interrupt', 'terminal.kill'],
            );
          });

          test('then its chat is paused on disk with its session.', () {
            expect(
              (stored.agentState.pausedAt != null, stored.sessionId),
              (true, 's-now'),
            );
          });
        });
      });

      group(
        'Given an idle Claude chat that reports no session, its terminal started over a minute ago,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              pausesNow: () => DateTime.now().add(const Duration(minutes: 2)),
            );
            (agent, _) = await chatOf(world, session: null);
          });

          group('when you pause it,', () {
            late List<String> stops;
            late Chat stored;

            setUpAll(() async {
              await world.pauses.pause(agent.chatId);
              // Its chat ends as hc reports the kill, before Stop's removal
              // goes to hc: it waits for both.
              await until(
                () =>
                    world.stateOf(agent.chatId).endedAt != null &&
                    stopsOf(world, agent.id).contains('terminal.rm'),
                what: 'its chat to end and hc to be asked its removal',
              );
              stops = stopsOf(world, agent.id);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then it is stopped as Stop does.', () {
              expect(stops, ['terminal.kill', 'terminal.rm']);
            });

            test('then its chat ends on disk, not paused.', () {
              expect(
                (
                  stored.agentState.endedAt != null,
                  stored.agentState.pausedAt,
                  stored.agentState.pausing,
                ),
                (true, null, false),
              );
            });
          });
        },
      );

      group(
        'Given an idle Claude chat that reports no session yet, its terminal just started, and whose pause you asked for,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;
          late Future<Object?> pausing;
          late List<String> stopsBefore;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, path) = await chatOf(world, session: null);
            pausing = outcomeOf(world.pauses.pause(agent.chatId));
            await pumpEventQueue();
            await world.agents.gateway.get(agent.id);
            stopsBefore = stopsOf(world, agent.id);
          });

          test('when you inspect the waiting pause, '
              'then nothing is stopped while it may still report one.', () {
            expect(stopsBefore, isEmpty);
          });

          group('when it reports session "s-late",', () {
            late Object? outcome;
            late Chat stored;

            setUpAll(() async {
              world.reportSession(agent.id, sessionId: 's-late', path: path);
              outcome = await pausing;
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then its pause completes.', () {
              expect(outcome, isNull);
            });

            test('then its chat is paused on disk with that session.', () {
              expect(
                (
                  stored.agentState.pausedAt != null,
                  stored.sessionId,
                  stored.agentState.endedAt,
                ),
                (true, 's-late', null),
              );
            });
          });
        },
      );

      group(
        'Given an idle Claude chat at 160000 tokens reporting session "s-full", whose pause you asked for,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;
          late Future<Object?> pausing;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, path) = await chatOf(
              world,
              session: 's-full',
              tokens: 160000,
            );
            pausing = outcomeOf(world.pauses.pause(agent.chatId));
            await until(() => world.typedInto(agent.id).contains('/compact'));
          });

          group('when its compaction lands,', () {
            late Object? outcome;
            late List<String> typed;
            late List<ChatItem> compactions;
            late Chat stored;

            setUpAll(() async {
              await appendLines(path, [
                claudeCompaction(
                  'compacted',
                  DateTime.now().toUtc(),
                  trigger: 'manual',
                  before: 160000,
                  after: 12000,
                ),
              ]);
              outcome = await pausing;
              typed = world.typedInto(agent.id);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
              compactions = [
                for (final item in (await world.streams.page(
                  agent.chatId,
                )).items)
                  if (item.kind == ChatItemKind.compaction) item,
              ];
            });

            test('then its pause completes.', () {
              expect(outcome, isNull);
            });

            test('then only /compact was typed into it.', () {
              expect(typed, ['/compact']);
            });

            test('then its compaction line is the pause\'s.', () {
              expect(
                [for (final line in compactions) line.compactionCause],
                [CompactionCause.pause],
              );
            });

            test('then its chat is paused on disk with its session.', () {
              expect(
                (stored.agentState.pausedAt != null, stored.sessionId),
                (true, 's-full'),
              );
            });
          });
        },
      );

      group(
        'Given an idle Claude chat that reports no session yet, whose pause waits for it, and "Not yet" typed in meanwhile,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, path) = await chatOf(world, session: null);
            unawaited(outcomeOf(world.pauses.pause(agent.chatId)));
            await pumpEventQueue();
            await world.agents.send(agent.id, 'Not yet');
          });

          group('when it reports session "s-again",', () {
            late List<String> stops;
            late bool marked;

            setUpAll(() async {
              await world.labelSession(
                agent.id,
                sessionId: 's-again',
                path: path,
              );
              await pumpEventQueue();
              await world.agents.gateway.get(agent.id);
              stops = stopsOf(world, agent.id);
              marked = world.stateOf(agent.chatId).pausing;
            });

            test(
              'then nothing is stopped or marked before that message\'s turn ends.',
              () {
                expect(stops, isEmpty);
                expect(marked, isFalse);
              },
            );
          });
        },
      );

      group(
        'Given an idle Claude chat that reports no session yet, whose pause waits for it, "Not yet" typed in meanwhile, and session "s-after" reported,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;
          late Future<Object?> pausing;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, path) = await chatOf(world, session: null);
            pausing = outcomeOf(world.pauses.pause(agent.chatId));
            await pumpEventQueue();
            await world.agents.send(agent.id, 'Not yet');
            await world.labelSession(
              agent.id,
              sessionId: 's-after',
              path: path,
            );
          });

          group('when that message\'s turn ends,', () {
            late Object? outcome;
            late Chat stored;

            setUpAll(() async {
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                claudePrompt('not-yet-prompt', 'Not yet', at),
                claudeReply('not-yet', 'Fine.', at, tokens: 41000),
                claudeTurnEnd('not-yet-end', at),
              ]);
              await world.status(agent.id, 'working');
              // Its pause may end the terminal at once.
              world.terminals.status(agent.id, 'idle');
              outcome = await pausing;
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test('then its pause completes.', () {
              expect(outcome, isNull);
            });

            test('then its chat is paused on disk with its session.', () {
              expect(
                (stored.agentState.pausedAt != null, stored.sessionId),
                (true, 's-after'),
              );
            });
          });
        },
      );

      group(
        'Given an idle Claude chat reporting session "s-mark", marked pausing, its terminal\'s end held,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Completer<void> release;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await chatOf(world, session: 's-mark');
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            holdKills(world, release.future);
            unawaited(outcomeOf(world.pauses.pause(agent.chatId)));
            await until(() => world.stateOf(agent.chatId).pausing);
          });

          group('when you send it "After the mark",', () {
            late bool waits;
            late List<String> typed;
            late List<(String, HeldState)> held;

            setUpAll(() async {
              waits = await world.agents.sendToChat(
                agent.chatId,
                'After the mark',
              );
              await world.agents.gateway.get(agent.id);
              typed = world.typedInto(agent.id);
              held = await heldOnDisk(builder, agent.chatId);
            });

            test('then it waits.', () {
              expect(waits, isTrue);
            });

            test('then nothing is typed into its agent.', () {
              expect(typed, isEmpty);
            });

            test('then it waits on disk.', () {
              expect(held, [('After the mark', HeldState.waiting)]);
            });
          });
        },
      );

      group(
        'Given an idle Claude chat reporting session "s-wakes", marked pausing, its terminal\'s end held, and "After the mark" sent to it,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late Completer<void> release;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await chatOf(world, session: 's-wakes');
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            holdKills(world, release.future);
            unawaited(outcomeOf(world.pauses.pause(agent.chatId)));
            await until(() => world.stateOf(agent.chatId).pausing);
            await world.agents.sendToChat(agent.chatId, 'After the mark');
          });

          group('when its terminal ends, and its resumed agent is ready,', () {
            late List<List<String>> runs;
            late String resumed;
            late List<String> typed;

            setUpAll(() async {
              release.complete();
              await until(() => world.resumedAgentOf(agent) != null);
              resumed = world.resumedAgentOf(agent)!.id;
              await world.status(resumed, 'idle');
              await until(() => world.typedInto(resumed).isNotEmpty);
              await world.agents.gateway.get(resumed);
              runs = world.runsOf(agent.chatId);
              typed = world.typedInto(resumed);
            });

            test('then it is resumed with its session.', () {
              expect(runs.last, containsAllInOrder(['--resume', 's-wakes']));
            });

            test('then the message is typed into its resumed agent, once.', () {
              expect(typed, ['After the mark']);
            });
          });
        },
      );

      group(
        'Given a Claude chat reporting session "s-restart", marked pausing as the server stopped, its terminal gone since,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, _) = await chatOf(before, session: 's-restart');
            // hc never answers: the server stops first.
            holdKills(before, Completer<void>().future);
            unawaited(outcomeOf(before.pauses.pause(agent.chatId)));
            await until(() => before.stateOf(agent.chatId).pausing);
            await before.close();
            before.terminals.records.remove(agent.id);
            before.core.terminals = before.terminals.records.values.toList();
          });

          group('when the server starts again,', () {
            late Chat stored;

            setUpAll(() async {
              final after = await PauseWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              );
              await until(() => after.stateOf(agent.chatId).pausedAt != null);
              stored = (await Chat.db.findById(builder.build(), agent.chatId))!;
            });

            test(
              'then it finishes the pause: paused with its session, never ended.',
              () {
                expect(
                  (
                    stored.agentState.pausedAt != null,
                    stored.sessionId,
                    stored.agentState.endedAt,
                    stored.agentState.pausing,
                  ),
                  (true, 's-restart', null, false),
                );
              },
            );
          });
        },
      );

      group(
        'Given a live Claude chat reporting session "s-wsl", as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, _) = await chatOf(before, session: 's-wsl');
            await before.close();
          });

          group(
            'when the server starts again on an hc that runs nothing, as after WSL restarts,',
            () {
              late Chat stored;

              setUpAll(() async {
                before.terminals.records.clear();
                before.core.terminals = [];
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await until(() => after.stateOf(agent.chatId).pausedAt != null);
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
              });

              test(
                'then its chat reads as paused with that session, ready to resume.',
                () {
                  expect(
                    (
                      stored.agentState.pausedAt != null,
                      stored.sessionId,
                      stored.agentState.endedAt,
                    ),
                    (true, 's-wsl', null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat reporting session "s99-restart", as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, _) = await chatOf(before, session: 's99-restart');
            await before.close();
          });

          group(
            'when the server starts again on an hc that keeps its terminal finished for the reason stopped_by_restart, as after WSL restarts,',
            () {
              late Chat stored;

              setUpAll(() async {
                before.terminals.finishedAway(
                  agent.id,
                  reason: 'stopped_by_restart',
                );
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await until(() {
                  final state = after.stateOf(agent.chatId);
                  return state.pausedAt != null || state.endedAt != null;
                });
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
              });

              test(
                'then its chat reads as paused with that session, ready to resume.',
                () {
                  expect(
                    (
                      stored.agentState.pausedAt != null,
                      stored.sessionId,
                      stored.agentState.endedAt,
                    ),
                    (true, 's99-restart', null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat reporting session "s99-shutdown", as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, _) = await chatOf(before, session: 's99-shutdown');
            await before.close();
          });

          group(
            'when the server starts again on an hc that keeps its terminal finished for the reason host_shutdown, as after Windows shuts down or logs out,',
            () {
              late Chat stored;

              setUpAll(() async {
                before.terminals.finishedAway(
                  agent.id,
                  reason: 'host_shutdown',
                );
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await until(() {
                  final state = after.stateOf(agent.chatId);
                  return state.pausedAt != null || state.endedAt != null;
                });
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
              });

              test(
                'then its chat reads as paused with that session, ready to resume.',
                () {
                  expect(
                    (
                      stored.agentState.pausedAt != null,
                      stored.sessionId,
                      stored.agentState.endedAt,
                    ),
                    (true, 's99-shutdown', null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat reporting session "s99-holder", as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, _) = await chatOf(before, session: 's99-holder');
            await before.close();
          });

          group(
            'when the server starts again on an hc that keeps its terminal finished for the reason holder_lost, its holder having died,',
            () {
              late Chat stored;

              setUpAll(() async {
                before.terminals.finishedAway(agent.id, reason: 'holder_lost');
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await until(() {
                  final state = after.stateOf(agent.chatId);
                  return state.pausedAt != null || state.endedAt != null;
                });
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
              });

              test(
                'then its chat reads as paused with that session, ready to resume.',
                () {
                  expect(
                    (
                      stored.agentState.pausedAt != null,
                      stored.sessionId,
                      stored.agentState.endedAt,
                    ),
                    (true, 's99-holder', null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat reporting session "s99-running", on a server that runs,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await chatOf(world, session: 's99-running');
          });

          group(
            'when hc tells its terminal finished for the reason holder_lost, its holder having died,',
            () {
              late Chat stored;
              late List<String> stops;

              setUpAll(() async {
                world.terminals.finish(agent.id, reason: 'holder_lost');
                await until(() {
                  final state = world.stateOf(agent.chatId);
                  return state.pausedAt != null || state.endedAt != null;
                });
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
                await untilRemovalHeard(world, agent.id);
                stops = stopsOf(world, agent.id);
              });

              test(
                'then its finished terminal is removed once, with no end of the server\'s (L495).',
                () {
                  expect(stops, ['terminal.rm']);
                },
              );

              test(
                'then its chat reads as paused with that session, ready to resume.',
                () {
                  expect(
                    (
                      stored.agentState.pausedAt != null,
                      stored.sessionId,
                      stored.agentState.endedAt,
                    ),
                    (true, 's99-running', null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat resumed on session "s147-old", whose agent has since started session "s147-new", as a /clear does,',
        () {
          late PauseWorld world;
          late AgentView back;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            final (old, _) = await world.pausedChat('s147-old');
            await world.agents.resume(old.chatId);
            back = await world.readyResumed(old);
            final path = '${(await scratchFolder()).path}/s147-new.jsonl';
            final at = DateTime.now().toUtc();
            await writeLines(path, [
              claudeReply('new-reply', 'Cleared.', at, tokens: 1000),
              claudeTurnEnd('new-end', at),
            ]);
            await world.labelSession(
              back.id,
              sessionId: 's147-new',
              path: path,
              source: 'clear',
            );
            await rowRead(
              world.list,
              back.chatId,
              (row) => row.lastTurnEndedAt == at,
            );
          });

          group(
            'when hc tells its terminal finished for the reason holder_lost, its holder having died,',
            () {
              late Chat stored;

              setUpAll(() async {
                world.terminals.finish(back.id, reason: 'holder_lost');
                await until(() {
                  final state = world.stateOf(back.chatId);
                  return state.pausedAt != null || state.endedAt != null;
                });
                stored = (await Chat.db.findById(
                  builder.build(),
                  back.chatId,
                ))!;
              });

              test(
                'then its chat reads as paused with session "s147-new", its newest, to resume.',
                () {
                  expect(
                    (
                      stored.agentState.pausedAt != null,
                      stored.sessionId,
                      stored.agentState.endedAt,
                    ),
                    (true, 's147-new', null),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat reporting session "s99-quits", on a server that runs,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (agent, _) = await chatOf(world, session: 's99-quits');
          });

          group(
            'when its agent exits, hc telling its terminal finished for the reason exited,',
            () {
              late Chat stored;

              setUpAll(() async {
                world.terminals.exit(agent.id, exitCode: 0);
                await until(() {
                  final state = world.stateOf(agent.chatId);
                  return state.pausedAt != null || state.endedAt != null;
                });
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
              });

              test('then its chat reads as ended, not paused.', () {
                expect(
                  (
                    stored.agentState.endedAt != null,
                    stored.agentState.pausedAt,
                  ),
                  (true, null),
                );
              });
            },
          );
        },
      );

      group(
        'Given a live Claude chat reporting session "s99-exited", as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await PauseWorld.start(builder);
            (agent, _) = await chatOf(before, session: 's99-exited');
            await before.close();
          });

          group(
            'when the server starts again on an hc that keeps its terminal finished for the reason exited, its program ended,',
            () {
              late Chat stored;

              setUpAll(() async {
                before.terminals.finishedAway(agent.id, reason: 'exited');
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                );
                await until(() {
                  final state = after.stateOf(agent.chatId);
                  return state.pausedAt != null || state.endedAt != null;
                });
                stored = (await Chat.db.findById(
                  builder.build(),
                  agent.chatId,
                ))!;
              });

              test('then its chat reads as ended, not paused.', () {
                expect(
                  (
                    stored.agentState.endedAt != null,
                    stored.agentState.pausedAt,
                  ),
                  (true, null),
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
