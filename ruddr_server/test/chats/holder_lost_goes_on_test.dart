import 'package:ruddr_server/src/transcripts/adapter.dart'
    show isResumeNote, resumeLineIn;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder, writeLines;
import '../transcripts/support/held_reads.dart' show HeldWrittenAt;
import 'support/compaction_world.dart'
    show claudeBackgroundCall, claudePrompt, claudeTaskStarted, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// A terminal whose holder hc lost while hc stayed up goes on as one a
/// restart of hc lost does (S452; startup.md, The agents after a
/// restart): its loss waits on a read of its transcript, which begins as
/// its record stores the loss, at a start, a resync or neither, so its
/// chat is launched again by itself, and told what the loss ended. The
/// sessions and commands are made up.
void main() {
  withServerpod(
    'A holder hc lost while it stays up',
    (builder, _) {
      final startedAt = DateTime.utc(2026, 12, 17, 14, 33);
      final lostAt = DateTime.utc(2026, 12, 17, 14, 35);

      group(
        'Given a Claude chat of session "holder-in-turn" in its turn on your message "Check the parser.",',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(startedAt),
            );
            world.chats.terminals.createdAt = startedAt;
            agent = await world.idleAgent('holder-in-turn');
            await world.writes(agent.path, [
              claudePrompt('u1', 'Check the parser.', startedAt),
            ]);
            await world.status(agent.agentId, 'working');
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
          });

          test(
            'when hc tells its terminal finished at 14:35 for the reason holder_lost, its holder having died while hc stays connected, '
            'then Ruddr launches its agent again on session "holder-in-turn".',
            () async {
              world.clock.moveTo(lostAt);
              world.chats.terminals.finish(
                agent.agentId,
                reason: 'holder_lost',
              );
              await until(
                () => world.runsFor(agent.chatId).length == 2,
                what: 'the chat launched again',
              );

              expect(
                world.runsFor(agent.chatId).last,
                contains('holder-in-turn'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "holder-at-rest" at rest on its background command `sleep 30`, still running,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUpAll(() async {
            world = await ResumeWorld.start(
              builder,
              clock: FakeClock(startedAt),
            );
            world.chats.terminals.createdAt = startedAt;
            agent = await world.idleAgent('holder-at-rest');
            await world.writes(agent.path, [
              claudePrompt('u1', 'Run the check.', startedAt),
              claudeBackgroundCall('b1', 'sleep 30', startedAt),
              claudeTaskStarted('b1', startedAt),
              claudeTurnEnd('e1', startedAt),
            ]);
            await world.readThrough(agent.chatId, agent.path);
            await world.chats.agents.until(
              agent.chatId,
              (record) =>
                  (record.liveTerminal?.tasks.isNotEmpty ?? false) &&
                  !(record.liveTerminal?.inTurn ?? true),
              timeout: hangAfter,
            );
          });

          group(
            'when hc tells its terminal finished at 14:35 for the reason holder_lost, its holder having died while hc stays connected, '
            'and its agent, launched again, rests,',
            () {
              late List<String> told;

              setUpAll(() async {
                world.clock.moveTo(lostAt);
                world.chats.terminals.finish(
                  agent.agentId,
                  reason: 'holder_lost',
                );
                await until(
                  () => world.runsFor(agent.chatId).length == 2,
                  what: 'the chat launched again',
                );
                final again = world.latestTerminalOf(agent.chatId);
                await world.status(again, 'idle');
                await until(
                  () => world.typedInto(again).any(isResumeNote),
                  what: 'the note Ruddr types as it goes on',
                );
                told = [
                  for (final typed in world.typedInto(again))
                    ?resumeLineIn(typed),
                ];
              });

              test(
                'then Ruddr launched it again on session "holder-at-rest".',
                () {
                  expect(
                    world.runsFor(agent.chatId).last,
                    contains('holder-at-rest'),
                  );
                },
              );

              test(
                'then Ruddr tells it hc\'s holder stopped at 14:35, ending the command it had running, by its name (S683).',
                () {
                  expect(told, [
                    "hc's holder stopped at 14:35, ending the command you "
                        "had running, `sleep 30`: look at what it had done "
                        "before you run it again, and go on from there.",
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat of session "holder-idle" at rest with nothing left running, its transcript\'s reads held from then on, '
        'and a second, of session "holder-cut", in its turn on your message "Check the parser.",',
        () {
          late HeldWrittenAt held;
          late ResumeWorld world;
          late ({int chatId, String id}) idle;
          late ({String agentId, int chatId, String path}) cut;

          setUpAll(() async {
            final path = '${(await scratchFolder()).path}/holder-idle.jsonl';
            await writeLines(path, const []);
            held = HeldWrittenAt(path);
            addTearDown(held.release);
            world = await held.run(
              () => ResumeWorld.start(builder, clock: FakeClock(startedAt)),
            );
            world.chats.terminals.createdAt = startedAt;
            final agent = await world.chats.launch();
            await world.chats.labelSession(
              agent.id,
              sessionId: 'holder-idle',
              path: path,
            );
            await world.status(agent.id, 'idle');
            idle = (chatId: agent.chatId, id: agent.id);
            await until(
              () => world.chats.list.follows(idle.chatId),
              what: 'its transcript followed',
            );
            await world.writes(path, [
              claudePrompt('u1', 'Check the dates.', startedAt),
              claudeTurnEnd('e1', startedAt),
            ]);
            await world.readThrough(idle.chatId, path);
            cut = await world.idleAgent('holder-cut');
            await world.writes(cut.path, [
              claudePrompt('u2', 'Check the parser.', startedAt),
            ]);
            await world.status(cut.agentId, 'working');
            await world.chats.agents.until(
              cut.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
            held.hold();
          });

          group(
            'when hc tells both terminals finished for the reason holder_lost while it stays connected, '
            'and the read of holder-idle\'s transcript ends once holder-cut\'s restart opened,',
            () {
              setUpAll(() async {
                world.clock.moveTo(lostAt);
                world.chats.terminals.finish(idle.id, reason: 'holder_lost');
                await untilDone(held.looked, 'holder-idle\'s read held');
                world.chats.terminals.finish(
                  cut.agentId,
                  reason: 'holder_lost',
                );
                await until(
                  () => world.interruptionOf(cut.chatId) != null,
                  what: 'holder-cut\'s restart opened',
                );
                held.release();
                await world.chats.agents.until(
                  idle.chatId,
                  (record) => record.latestTerminal?.lossUnread == false,
                  timeout: hangAfter,
                );
                await until(
                  () => world.runsFor(cut.chatId).length == 2,
                  what: 'holder-cut launched again',
                );
              });

              test(
                'then Ruddr launched holder-cut again on its session.',
                () {
                  expect(
                    world.runsFor(cut.chatId).last,
                    contains('holder-cut'),
                  );
                },
              );

              test(
                'then holder-idle, with nothing left running, stays paused.',
                () {
                  expect(
                    (
                      world.runsFor(idle.chatId).length,
                      world.chats.agents.rowOf(idle.chatId)?.pausedAt != null,
                    ),
                    (1, true),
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
