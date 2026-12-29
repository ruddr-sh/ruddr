import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/state/state_service.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../chats/support/fake_clock.dart';
import '../chats/support/picks.dart';
import '../chats/support/resume_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../team/support/team_support.dart';
import 'support/state_world.dart';

/// Your question "How far is the review?" on s24, its q1, as the server
/// types it in.
const howFar =
    '<ruddr-watch>\n'
    's24 question q1 · “How far is the review?”\n'
    '</ruddr-watch>';

/// A question of yours on a chat's state wakes its agent, as your note does
/// (S893; S462; SPEC §21, Writing to a paused agent resumes it): whatever
/// ended its process, its chat resumes as you ask, and the agent that comes
/// back takes the question once it's ready, in your notes' message, in the
/// order you wrote them. One waiting is work, which Resume all brings an
/// agent at rest back for (S783).
void main() {
  withServerpod('Your questions wake their agent', (sessionBuilder, _) {
    /// The item s24 "Pause one agent" in [caller]'s state.
    Future<void> setItem(StateService state, Teammate caller) => state.set(
      caller.token,
      's24',
      title: 'Pause one agent',
      markdown: 'In review',
    );

    /// A coordinator at rest once its turn in [session] ended, the item s24
    /// in its state.
    Future<Teammate> coordinatorAtRest(
      StateWorld world, {
      required String session,
    }) async {
      final coordinator = await world.coordinatorOf('app');
      await setItem(world.state, coordinator);
      final at = DateTime.now().toUtc();
      await world.chats.recordFor(
        coordinator.agent,
        [
          claudeReply('reply-$session', 'Ready.', at, tokens: 20000),
          claudeTurnEnd('end-$session', at),
        ],
        session: session,
      );
      await world.chats.report(coordinator.agent.id, 'idle');
      return coordinator;
    }

    group(
      'Given a coordinator with the item s24 and its decision shell/p1, "Where does the window go?", waiting, and you paused it,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 28, 17),
          );
          coordinator = await world.coordinatorOf('app');
          await setItem(world.state, coordinator);
          await world.decisions.open(
            coordinator.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Docked',
          );
          await world.chats.pause(
            coordinator.chatId,
            session: '5d0c7a21-0000-4000-8000-000000000893',
          );
        });

        test(
          'when you ask "How far is the review?" on s24, and the agent that comes back for it is ready, '
          'then that agent is given the question once.',
          () async {
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            final back = await world.chats.readyBack(coordinator.chatId);
            await world.typedUpTo(coordinator, 's24', 1);

            expect(world.typedInto(back.id), [howFar]);
          },
        );

        test(
          'when you ask "Which tests?" on s24, note "Too small" on A at the same time, ask "How far is the review?" after both, '
          'and the agent that comes back for them is ready, '
          'then that agent is given the three once, in one message, in the order you wrote them.',
          () async {
            final decision = world.decisions.decisionIn(
              world.projectOf(coordinator),
              'shell/p1',
            )!;
            await world.state.ask(coordinator.chatId, 's24', 'Which tests?');
            await world.decisions.note(
              decision.id!,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            final back = await world.chats.readyBack(coordinator.chatId);
            await world.typedUpTo(coordinator, 's24', 2);

            expect(world.typedInto(back.id), [
              '<ruddr-watch>\n'
                  's24 question q1 · “Which tests?”\n'
                  'shell/p1 note n1 on A · “Too small”\n'
                  's24 question q2 · “How far is the review?”\n'
                  '</ruddr-watch>',
            ]);
          },
        );

        test(
          'when you ask "How far is the review?" on s24, the server starts again before the agent that comes back is ready, and it is, '
          'then that agent is given the question once.',
          () async {
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            await world.chats.cameBack(coordinator.chatId);
            await world.restart();
            final back = await world.chats.readyBack(coordinator.chatId);
            await world.typedUpTo(coordinator, 's24', 1);

            expect(world.typedInto(back.id), [howFar]);
          },
        );
      },
    );

    group(
      'Given a coordinator with the item s24, its turn ended with nothing running, and Pause all pulled,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 28, 17),
          );
          coordinator = await coordinatorAtRest(world, session: 's893-all');
          await world.pausesNow().pauseAll();
          await until(
            () =>
                world.chats.agents.recordOf(coordinator.chatId)?.stand
                    is m.Paused,
            what: 'its pause',
          );
        });

        test(
          'when you ask "How far is the review?" on s24, and the agent that comes back for it is ready, '
          'then that agent is given the question once.',
          () async {
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            final back = await world.chats.readyBack(coordinator.chatId);
            await world.typedUpTo(coordinator, 's24', 1);

            expect(world.typedInto(back.id), [howFar]);
          },
        );
      },
    );

    group(
      'Given a coordinator with the item s24, its turn ended with nothing running, which Pause all took and Resume all left at rest with no process,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 28, 17),
          );
          coordinator = await coordinatorAtRest(world, session: 's893-rest');
          final pauses = world.pausesNow();
          await pauses.pauseAll();
          await pauses.resumeAll();
          await until(
            () => world.chats.agents.asleep(coordinator.chatId),
            what: 'it at rest with no process',
          );
        });

        test(
          'when you ask "How far is the review?" on s24, and the agent that starts for it is ready, '
          'then that agent is given the question once.',
          () async {
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            final back = await world.chats.readyBack(coordinator.chatId);
            await world.typedUpTo(coordinator, 's24', 1);

            expect(world.typedInto(back.id), [howFar]);
          },
        );
      },
    );

    group(
      'Given a coordinator with the item s24, its turn ended with nothing running, and your question "How far is the review?" on it, which hc refused to type,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 28, 17),
          );
          coordinator = await coordinatorAtRest(world, session: 's893-owed');
          world.chats.terminals.refuseSend = 'blocked';
          await world.state.ask(
            coordinator.chatId,
            's24',
            'How far is the review?',
          );
          await until(
            () => world.typedInto(coordinator.agent.id).isNotEmpty,
            what: 'the question refused',
          );
        });

        test(
          'when you pull Pause all, then Resume all, and the agent that comes back is ready, '
          'then that agent is given the question once.',
          () async {
            final pauses = world.pausesNow();
            await pauses.pauseAll();
            await until(
              () =>
                  world.chats.agents.recordOf(coordinator.chatId)?.stand
                      is m.Paused,
              what: 'its pause',
            );
            world.chats.terminals.refuseSend = null;
            await pauses.resumeAll();
            final back = await world.chats.readyBack(coordinator.chatId);
            await world.typedUpTo(coordinator, 's24', 1);

            expect(world.typedInto(back.id), [howFar]);
          },
        );
      },
    );

    group(
      'Given a coordinator with the item s24, its agent exited once its session "s893-ended" had run,',
      () {
        late StateWorld world;
        late Teammate coordinator;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 28, 17),
          );
          coordinator = await coordinatorAtRest(world, session: 's893-ended');
          world.chats.terminals.exit(coordinator.agent.id, exitCode: 0);
          await world.chats.agents.until(
            coordinator.chatId,
            (record) => record.stand is m.Ended,
            timeout: hangAfter,
          );
        });

        test(
          'when you ask "How far is the review?" on s24, and the agent that comes back for it is ready, '
          'then that agent, on that session, is given the question once.',
          () async {
            await world.state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            final back = await world.chats.readyBack(coordinator.chatId);
            await world.typedUpTo(coordinator, 's24', 1);
            final argv =
                runOf(world.chats.core, coordinator.chatId)['argv']! as List;

            expect(
              [argv.contains('s893-ended'), ...world.typedInto(back.id)],
              [true, howFar],
            );
          },
        );
      },
    );

    group(
      'Given a Claude, a Codex, a Grok and an Antigravity chat, each with the item s24, and you paused each,',
      () {
        late StateWorld world;
        late Teammate claude;
        late Teammate codex;
        late Teammate grok;
        late Teammate antigravity;

        setUp(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 12, 28, 17),
          );
          final app = await scratchFolder('app');
          claude = await idleChatOf(world.chats, AgentKind.claude, cwd: app);
          codex = await idleChatOf(world.chats, AgentKind.codex, cwd: app);
          grok = await idleChatOf(world.chats, AgentKind.grok, cwd: app);
          antigravity = await idleChatOf(
            world.chats,
            AgentKind.antigravity,
            cwd: app,
          );
          for (final chat in [claude, codex, grok, antigravity]) {
            await setItem(world.state, chat);
            await world.chats.pause(
              chat.chatId,
              session: '5d0c7a21-0000-4000-8000-00000000${chat.chatId + 1000}',
            );
          }
        });

        test(
          'when you ask "How far is the review?" on each, and the agent that comes back for it is ready, '
          'then each agent is given the question once.',
          () async {
            final given = <AgentKind, List<String>>{};
            for (final chat in [claude, codex, grok, antigravity]) {
              await world.state.ask(
                chat.chatId,
                's24',
                'How far is the review?',
              );
              final back = await world.chats.readyBack(chat.chatId);
              await world.typedUpTo(chat, 's24', 1);
              given[chat.agent.kind] = world.typedInto(back.id);
            }

            expect(given, {
              AgentKind.claude: [howFar],
              AgentKind.codex: [howFar],
              AgentKind.grok: [howFar],
              AgentKind.antigravity: [howFar],
            });
          },
        );
      },
    );

    group(
      'Given a coordinator with the item s24, its turn ended at 17:00 on its usage limit, which resets at 19:30,',
      () {
        late ResumeWorld world;
        late StateService state;
        late Teammate coordinator;
        late String path;

        setUp(() async {
          world = await ResumeWorld.start(
            sessionBuilder,
            clock: FakeClock(DateTime.utc(2026, 12, 28, 17)),
            checks: true,
          );
          final decisions = world.decisionWorld!;
          state = StateService(
            directory: decisions.directory,
            withSession: world.chats.withSession,
            team: world.chats.team,
            agents: world.chats.agents,
            decisions: world.decisions,
            now: world.clock.now,
          );
          await state.start();
          addTearDown(state.close);
          coordinator = await decisions.coordinatorOf('limit-asked');
          await setItem(state, coordinator);
          path = await decisions.recordFor(
            coordinator,
            [],
            session: 's893-limit',
          );
          await world.status(coordinator.agent.id, 'idle');
          await world.writes(path, [
            claudeApiError(
              'limit',
              'You\'ve hit your limit · resets 7:30pm',
              DateTime.utc(2026, 12, 28, 17),
              error: 'rate_limit',
              apiError: 'usage_limit_reached',
              resetsAt: DateTime.utc(2026, 12, 28, 19, 30),
            ),
          ]);
          await world.status(coordinator.agent.id, 'error');
          await until(
            () => world.interruptionOf(coordinator.chatId) != null,
            what: 'its limit',
          );
        });

        test(
          'when you ask "How far is the review?" on s24 at 17:05, and its turn, gone on at 19:31, ends, '
          'then it goes on where it stopped first, and is given the question once after.',
          () async {
            world.clock.moveTo(DateTime.utc(2026, 12, 28, 17, 5));
            await state.ask(
              coordinator.chatId,
              's24',
              'How far is the review?',
            );
            final resumedAt = DateTime.utc(2026, 12, 28, 19, 31);
            world.clock.moveTo(resumedAt);
            await until(
              () => world.typedInto(coordinator.agent.id).isNotEmpty,
              what: 'it going on',
            );
            await world.status(coordinator.agent.id, 'working');
            await world.writes(path, [
              claudePrompt('goes-on', resumeNote, resumedAt),
              claudeReply('went-on', 'Done.', resumedAt, tokens: 21000),
              claudeTurnEnd('went-on-end', resumedAt),
            ]);
            await world.status(coordinator.agent.id, 'idle');
            await until(
              () => world.typedInto(coordinator.agent.id).length > 1,
              what: 'the question',
            );

            expect(world.typedInto(coordinator.agent.id), [
              resumeNote,
              howFar,
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
