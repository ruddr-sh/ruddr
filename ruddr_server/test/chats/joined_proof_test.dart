import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:test/test.dart';

import '../agents/support/held_messages.dart' show untilHeld;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/compaction_world.dart';
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

/// Claude's box may join what goes in at one moment, so its transcript holds
/// two messages as one (S697): each counts as gone in by that line, so its
/// agent rests once that turn ends, nothing waits for it, and nothing is
/// typed again. So does each that Up pulls back out of Claude's queue.
void main() {
  withServerpod(
    'Two messages Claude took as one are both in',
    (builder, _) {
      /// Waits until the [count] messages kept for chat [chatId]'s agent are
      /// typed into it, as its record holds them once hc answers (mechanics
      /// only).
      Future<void> typedIn(ResumeWorld world, int chatId, int count) =>
          world.chats.agents.until(
            chatId,
            (record) =>
                record.held == 0 &&
                record.liveAsks
                        .where(
                          (it) =>
                              it.what == m.Typing.held &&
                              it.phase == m.AskPhase.typed,
                        )
                        .length ==
                    count,
            timeout: hangAfter,
          );

      final sentAt = DateTime.utc(2026, 12, 24, 17);
      final tookAt = DateTime.utc(2026, 12, 24, 17, 0, 1);
      final endedAt = DateTime.utc(2026, 12, 24, 17, 0, 5);

      group(
        'Given a resting Claude agent that another agent\'s two mails, "U1 is ready" and "U2 is ready", went into at 17:00,',
        () {
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;
          late String joined;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            final sender = await world.idleAgent('s697-sender');
            agent = await world.idleAgent('s697-two');
            joined =
                '<hc from="${sender.agentId}">U1 is ready</hc>'
                '<hc from="${sender.agentId}">U2 is ready</hc>';
            await world.chats.agents.sendToChat(
              agent.chatId,
              'U1 is ready',
              caller: sender.agentId,
            );
            await world.chats.agents.sendToChat(
              agent.chatId,
              'U2 is ready',
              caller: sender.agentId,
            );
          });

          test(
            'when its transcript shows both taken as one message at 17:00:01, and its turn ended at 17:00:05, '
            'then it rests: neither is still to be taken.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('both', joined, tookAt),
                claudeTurnEnd('end', endedAt),
              ]);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(
                world.chats.agents.recordOf(agent.chatId)?.phase,
                m.AgentPhase.resting,
              );
            },
          );

          test(
            'when Claude queues both as one message, Up pulls it back at 17:00:02, and the turn under way ends, '
            'then it rests: neither is to come.',
            () async {
              await world.writes(agent.path, [
                claudeEnqueue(joined, tookAt),
                claudePopAll(joined, DateTime.utc(2026, 12, 24, 17, 0, 2)),
                claudeTurnEnd('end', endedAt),
              ]);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(
                world.chats.agents.recordOf(agent.chatId)?.phase,
                m.AgentPhase.resting,
              );
            },
          );
        },
      );

      group(
        'Given a resting Claude agent that two notes of the server\'s, kept for it, went into at 17:00,',
        () {
          const wake = '<ruddr-watch>\nwake w1 · try 1 passed\n</ruddr-watch>';
          const step =
              '<ruddr-watch>\nunit U2 · passed, round 1\n</ruddr-watch>';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s697-notes');
            await world.chats.agents.keepFirstWith(agent.chatId, [
              wake,
              step,
            ], (_, _) async {});
            await typedIn(world, agent.chatId, 2);
          });

          test(
            'when its transcript shows both taken as one message at 17:00:01, and its turn ended at 17:00:05, '
            'then neither waits for it any more, and it rests.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('both', '$wake$step', tookAt),
                claudeTurnEnd('end', endedAt),
              ]);
              await untilHeld(builder, agent.chatId, const []);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(
                [
                  world.chats.agents.heldOf(agent.chatId).length,
                  world.chats.agents.recordOf(agent.chatId)?.phase,
                ],
                [0, m.AgentPhase.resting],
              );
            },
          );

          test(
            'when Claude queues both as one message at 17:00:01, takes it from its queue at 17:00:02, and its turn ends at 17:00:05, '
            'then neither waits for it any more, and it rests.',
            () async {
              final dequeuedAt = DateTime.utc(2026, 12, 24, 17, 0, 2);
              await world.writes(agent.path, [
                claudeEnqueue('$wake$step', tookAt),
              ]);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.liveTerminal?.queued ?? false,
                timeout: hangAfter,
              );
              await world.writes(agent.path, [
                claudeDequeue(dequeuedAt),
                claudePrompt('both', '$wake$step', dequeuedAt),
                claudeTurnEnd('end', endedAt),
              ]);
              await untilHeld(builder, agent.chatId, const []);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(
                [
                  world.chats.agents.heldOf(agent.chatId).length,
                  world.chats.agents.recordOf(agent.chatId)?.phase,
                ],
                [0, m.AgentPhase.resting],
              );
            },
          );
        },
      );

      group(
        'Given a resting Claude agent that t7\'s mail "U1 is ready", kept for it whole as its restart keeps Claude\'s queue, went into at 17:00,',
        () {
          const mail = '<hc from="t7">U1 is ready</hc>';
          late ResumeWorld world;
          late ({String agentId, int chatId, String path}) agent;

          setUp(() async {
            world = await ResumeWorld.start(builder, clock: FakeClock(sentAt));
            agent = await world.idleAgent('s697-mail');
            await world.chats.agents.keepFirstWith(agent.chatId, [
              mail,
            ], (_, _) async {});
            await typedIn(world, agent.chatId, 1);
          });

          test(
            'when its transcript shows it taken at 17:00:01, and its turn ended at 17:00:05, '
            'then it rests: the mail is in.',
            () async {
              await world.writes(agent.path, [
                claudePrompt('mail', mail, tookAt),
                claudeTurnEnd('end', endedAt),
              ]);
              await world.chats.agents.until(
                agent.chatId,
                (record) => record.phase == m.AgentPhase.resting,
                timeout: hangAfter,
              );

              expect(
                world.chats.agents.recordOf(agent.chatId)?.phase,
                m.AgentPhase.resting,
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
