import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart';
import 'support/pause_chats.dart' show holdNoChat;
import 'support/pause_world.dart';

/// A chat's row carries when a `/compact` the server typed went in,
/// whatever its cause, until its compaction line, its agent's status back
/// to idle or done after it worked, or its terminal's end; nothing for one
/// typed in the terminal (S50; s39.md, S50's answers).
void main() {
  withServerpod(
    'A compaction under way, on its chat\'s row',
    (builder, _) {
      /// Launches Claude in [world], idle, its last turn ended at [end] at
      /// [tokens]. Returns its agent and its transcript's path.
      Future<(AgentView, String)> idleIn(
        CompactionWorld world, {
        required int tokens,
        required DateTime end,
      }) async {
        final agent = await world.launch();
        final path = '${(await scratchFolder()).path}/idle.jsonl';
        await writeLines(path, [
          claudeReply(
            'reply',
            'Ready.',
            end.subtract(const Duration(seconds: 1)),
            tokens: tokens,
          ),
          claudeTurnEnd('end', end),
        ]);
        await world.labelSession(agent.id, path);
        await world.status(agent.id, 'idle');
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.lastTurnEndedAt == end,
        );
        return (agent, path);
      }

      /// Waits for the `/compact` the server types into [agentId] to go in:
      /// typed ([typed] holds it), and hc's answer heard.
      Future<void> goneIn(
        AgentService agents,
        List<String> Function() typed,
        String agentId,
      ) async {
        await until(
          () =>
              typed().contains('/compact') && agents.unansweredIn(agentId) == 0,
        );
        await pumpEventQueue();
      }

      /// Starts a world with an idle Claude chat at [tokens], whose
      /// `/compact` you asked for went in. Returns the world, its agent and
      /// its transcript's path.
      Future<(CompactionWorld, AgentView, String)> askedCompacting({
        required int tokens,
      }) async {
        final world = await CompactionWorld.start(builder);
        final (agent, path) = await idleIn(
          world,
          tokens: tokens,
          end: DateTime.now().toUtc().subtract(const Duration(seconds: 5)),
        );
        await world.compactor.compact(agent.chatId);
        await goneIn(world.agents, () => world.typedInto(agent.id), agent.id);
        await until(() => world.rowOf(agent.chatId).compactingSince != null);
        return (world, agent, path);
      }

      /// Claude's compaction line, now, of [before] tokens to [after], as
      /// the server's `/compact` reads.
      String compactionNow({required int before, required int after}) =>
          claudeCompaction(
            'compacted',
            DateTime.now().toUtc(),
            trigger: 'manual',
            before: before,
            after: after,
          );

      /// A time from [from] to [to], both included.
      Matcher between(DateTime from, DateTime to) => isA<DateTime>().having(
        (at) => !at.isBefore(from) && !at.isAfter(to),
        'from $from to $to',
        isTrue,
      );

      /// The compactingSince [chatId]'s rows in [events] told, its nulls left
      /// out.
      List<DateTime> toldSince(List<ChatListEvent> events, int chatId) => [
        for (final event in events)
          if (event.row case final row? when row.chatId == chatId)
            ?row.compactingSince,
      ];

      group('Given an idle Claude chat at 40000 tokens,', () {
        late CompactionWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          (agent, _) = await idleIn(
            world,
            tokens: 40000,
            end: DateTime.now().toUtc().subtract(const Duration(seconds: 5)),
          );
        });

        group('when you ask to compact it, and its /compact goes in,', () {
          late DateTime asked;
          late DateTime heard;
          late ChatListRow row;
          late List<ChatListEvent> events;

          setUpAll(() async {
            events = <ChatListEvent>[];
            final subscription = world.list.changes.listen(events.add);
            addTearDown(subscription.cancel);
            asked = DateTime.now().toUtc();
            await world.compactor.compact(agent.chatId);
            await goneIn(
              world.agents,
              () => world.typedInto(agent.id),
              agent.id,
            );
            heard = DateTime.now().toUtc();
            // Its handoff stored, the row tells it (S190).
            await until(
              () => world.rowOf(agent.chatId).compactingSince != null,
            );
            row = world.rowOf(agent.chatId);
          });

          test('then its row says it compacts since its /compact went in.', () {
            expect(row.compactingSince, between(asked, heard));
          });

          test('then the list told its row so.', () {
            expect(
              toldSince(events, agent.chatId),
              contains(row.compactingSince),
            );
          });
        });
      });

      group(
        'Given an idle Claude chat at 40000 tokens whose /compact you asked for went in,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            (world, agent, path) = await askedCompacting(tokens: 40000);
          });

          group('when its compaction line comes,', () {
            late ChatListRow row;

            setUpAll(() async {
              await appendLines(path, [
                compactionNow(before: 40000, after: 9000),
              ]);
              await until(
                () => world.rowOf(agent.chatId).contextTokens == 9000,
              );
              await world.agents.until(
                agent.chatId,
                (record) => record.phase != m.AgentPhase.compacting,
              );
              row = world.rowOf(agent.chatId);
            });

            test('then its row no longer says it compacts.', () {
              expect(row.compactingSince, isNull);
            });
          });
        },
      );

      group(
        'Given an idle Claude chat at 40000 tokens whose /compact you asked for went in, and hc telling it working,',
        () {
          late CompactionWorld world;
          late AgentView agent;

          setUpAll(() async {
            (world, agent, _) = await askedCompacting(tokens: 40000);
            await world.status(agent.id, 'working');
            await until(
              () =>
                  world.rowOf(agent.chatId).status?.state == AgentState.working,
            );
          });

          group('when hc tells it idle again, with no compaction line,', () {
            late ChatListRow row;

            setUpAll(() async {
              await world.status(agent.id, 'idle');
              await until(
                () =>
                    world.rowOf(agent.chatId).status?.state == AgentState.idle,
              );
              await world.agents.until(
                agent.chatId,
                (record) => record.phase != m.AgentPhase.compacting,
              );
              row = world.rowOf(agent.chatId);
            });

            test('then its row no longer says it compacts.', () {
              expect(row.compactingSince, isNull);
            });
          });
        },
      );

      group(
        'Given an idle Claude chat at 40000 tokens whose /compact you asked for went in,',
        () {
          late CompactionWorld world;
          late AgentView agent;

          setUpAll(() async {
            (world, agent, _) = await askedCompacting(tokens: 40000);
          });

          group('when its agent stops,', () {
            late ChatListRow row;

            setUpAll(() async {
              await world.agents.stop(agent.id);
              await until(() => world.rowOf(agent.chatId).agentId == null);
              // Its record takes its end after the fleet shows it (S168).
              await world.agents.until(
                agent.chatId,
                (record) => record.phase != m.AgentPhase.compacting,
              );
              row = world.rowOf(agent.chatId);
            });

            test('then its row no longer says it compacts.', () {
              expect(row.compactingSince, isNull);
            });
          });
        },
      );

      group('Given an idle Claude chat at 40000 tokens,', () {
        late CompactionWorld world;
        late AgentView agent;
        late String path;

        setUpAll(() async {
          world = await CompactionWorld.start(builder);
          (agent, path) = await idleIn(
            world,
            tokens: 40000,
            end: DateTime.now().toUtc().subtract(const Duration(seconds: 5)),
          );
        });

        group('when /compact typed in its terminal compacts it,', () {
          late List<ChatListEvent> events;

          setUpAll(() async {
            events = <ChatListEvent>[];
            final subscription = world.list.changes.listen(events.add);
            addTearDown(subscription.cancel);
            await world.status(agent.id, 'working');
            await appendLines(path, [
              compactionNow(before: 40000, after: 9000),
            ]);
            await until(() => world.rowOf(agent.chatId).contextTokens == 9000);
            await world.status(agent.id, 'idle');
            await until(
              () => world.rowOf(agent.chatId).status?.state == AgentState.idle,
            );
          });

          test('then its row never said it compacts.', () {
            expect(toldSince(events, agent.chatId), isEmpty);
          });
        });
      });

      group(
        'Given an idle Claude chat at 160000 tokens whose turn just ended, and the idle rule timed at 300 milliseconds,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late DateTime end;

          setUpAll(() async {
            world = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(milliseconds: 300),
            );
            end = DateTime.now().toUtc();
            (agent, _) = await idleIn(world, tokens: 160000, end: end);
          });

          group('when the rule\'s /compact goes in,', () {
            late DateTime heard;
            late ChatListRow row;

            setUpAll(() async {
              await goneIn(
                world.agents,
                () => world.typedInto(agent.id),
                agent.id,
              );
              heard = DateTime.now().toUtc();
              await until(
                () => world.rowOf(agent.chatId).compactingSince != null,
              );
              row = world.rowOf(agent.chatId);
            });

            test(
              'then its row says it compacts since its /compact went in.',
              () {
                expect(row.compactingSince, between(end, heard));
              },
            );
          });
        },
      );

      group(
        'Given an idle Claude chat at 160000 tokens whose idle rule\'s /compact went in,',
        () {
          late CompactionWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await CompactionWorld.start(
              builder,
              idleAfter: const Duration(milliseconds: 300),
            );
            (agent, path) = await idleIn(
              world,
              tokens: 160000,
              end: DateTime.now().toUtc(),
            );
            await goneIn(
              world.agents,
              () => world.typedInto(agent.id),
              agent.id,
            );
            await until(
              () => world.rowOf(agent.chatId).compactingSince != null,
            );
          });

          group('when its compaction line comes,', () {
            late ChatListRow row;

            setUpAll(() async {
              await appendLines(path, [
                compactionNow(before: 160000, after: 12000),
              ]);
              await until(
                () => world.rowOf(agent.chatId).contextTokens == 12000,
              );
              await world.agents.until(
                agent.chatId,
                (record) => record.phase != m.AgentPhase.compacting,
              );
              row = world.rowOf(agent.chatId);
            });

            test('then its row no longer says it compacts.', () {
              expect(row.compactingSince, isNull);
            });
          });
        },
      );

      /// Launches Claude in [world] reporting [session], at a transcript of
      /// one turn at [tokens] that ended just now with [leftRunning] left
      /// running in the background, idle. Returns its agent and its
      /// transcript's path.
      Future<(AgentView, String)> idlePausable(
        PauseWorld world, {
        required String session,
        required int tokens,
        required String leftRunning,
      }) async {
        final agent = await world.launch();
        final at = DateTime.now().toUtc();
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, [
          claudeReply('reply', 'Ready.', at, tokens: tokens),
          claudeBackgroundCall('left', leftRunning, at),
          claudeTaskStarted('left', at),
          claudeTurnEnd('end', at),
        ]);
        await world.labelSession(agent.id, sessionId: session, path: path);
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.lastTurnEndedAt == at,
        );
        await world.status(agent.id, 'idle');
        await until(
          () =>
              world.agents.recordOf(agent.chatId)?.liveTerminal?.leftRunning ??
              false,
          what: 'what it left running in its record',
        );
        return (agent, path);
      }

      group(
        'Given an idle Claude chat at 160000 tokens reporting session "s-full", `sleep 600` left running,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            await holdNoChat(builder);
            addTearDown(() => holdNoChat(builder));
            world = await PauseWorld.start(builder);
            (agent, _) = await idlePausable(
              world,
              session: 's-full',
              tokens: 160000,
              leftRunning: 'sleep 600',
            );
          });

          group(
            'when a Pause all that compacts large contexts first takes it, and its /compact goes in,',
            () {
              late ChatListRow row;

              setUpAll(() async {
                await world.pauses.pauseAll(compactFirst: true);
                await goneIn(
                  world.agents,
                  () => world.typedInto(agent.id),
                  agent.id,
                );
                await until(
                  () => world.list.rowOf(agent.chatId)?.compactingSince != null,
                  what: 'its row to say it compacts',
                );
                row = world.list.rowOf(agent.chatId)!;
              });

              test('then its row says it pauses and compacts.', () {
                expect(
                  (row.pausing, row.compactingSince != null),
                  (true, true),
                );
              });
            },
          );
        },
      );

      group(
        'Given an idle Claude chat at 160000 tokens reporting session "s-full", `sleep 600` left running, whose /compact went in by a Pause all that compacts large contexts first, and hc telling it working,',
        () {
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            await holdNoChat(builder);
            addTearDown(() => holdNoChat(builder));
            world = await PauseWorld.start(builder);
            (agent, path) = await idlePausable(
              world,
              session: 's-full',
              tokens: 160000,
              leftRunning: 'sleep 600',
            );
            await world.pauses.pauseAll(compactFirst: true);
            await goneIn(
              world.agents,
              () => world.typedInto(agent.id),
              agent.id,
            );
            await until(
              () => world.list.rowOf(agent.chatId)?.compactingSince != null,
            );
            await world.status(agent.id, 'working');
            await until(
              () =>
                  world.list.rowOf(agent.chatId)?.status?.state ==
                  AgentState.working,
            );
          });

          group('when its compaction line comes,', () {
            late ChatListRow row;

            setUpAll(() async {
              await appendLines(path, [
                compactionNow(before: 160000, after: 12000),
              ]);
              await until(
                () => world.list.rowOf(agent.chatId)?.contextTokens == 12000,
              );
              // Its line ends its record's compaction, which the row tells.
              await until(
                () => world.list.rowOf(agent.chatId)?.compactingSince == null,
              );
              row = world.list.rowOf(agent.chatId)!;
            });

            test(
              'then its row still says it pauses, and no longer that it compacts.',
              () {
                expect((row.pausing, row.compactingSince), (true, null));
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
