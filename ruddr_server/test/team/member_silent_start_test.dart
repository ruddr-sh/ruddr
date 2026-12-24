import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../calls/support/call_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// A member started fresh that stops at a question of its own before it's
/// ready, as a Codex one did at "Trust this folder?" on 2026-12-22: its
/// coordinator is told, and it no longer reads as starting (S604; SPEC
/// §8.3).
void main() {
  withServerpod(
    'A member whose start goes silent',
    (sessionBuilder, _) {
      group("Given a Codex reviewer at rest in its coordinator's team,", () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate reviewer;

        setUp(() async {
          world = await CallWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
            typesNotes: true,
            attentionAfter: const Duration(milliseconds: 500),
          );
          coordinator = await coordinatorIn(world.chats);
          await world.statusOf(coordinator.agent, 'idle');
          reviewer = await startIn(world.chats, coordinator, 'reviewer');
          await readyIn(world.chats, reviewer);
          world.chats.terminals.label(reviewer.agent.id, {
            'ruddr.session': '0b0e5d9c-aaaa-4a1a-8a1a-000000000604',
          });
          await until(
            () =>
                world.chats.agents.recordOf(reviewer.chatId)?.hasSession ??
                false,
            what: "the reviewer's session named",
          );
        });

        /// Starts the reviewer fresh, and lets it stand at Codex's own question
        /// about its folder until its coordinator is told. Returns its new
        /// agent, and what its coordinator was told.
        Future<({AgentView agent, String told})> stopsAtItsQuestion() async {
          final agent = await world.chats.agents.startFresh(reviewer.chatId);
          world.chats.terminals.record(
            agent.id,
            'startup/trust',
            'blocked',
            kind: 'permission',
          );
          return (
            agent: agent,
            told: await world.decisions.nextWatch(coordinator),
          );
        }

        group('when it starts fresh and stops at its question,', () {
          late String told;
          late ChatListRow row;
          late List<TeamMemberView> members;

          setUp(() async {
            (agent: _, :told) = await stopsAtItsQuestion();
            row = world.chats.list.rowOf(reviewer.chatId)!;
            members = await world.chats.team.list(coordinator.token);
          });

          test('then its coordinator is told that it stopped, and why.', () {
            expect(
              told,
              matches(
                r'^reviewer stopped: no status after its launch \(stop (s\d+)\) '
                r'· ruddr agent forward reviewer \1$',
              ),
            );
          });

          test(
            'then its row says that it stopped, not that it comes back.',
            () {
              expect(
                (row.stopped, row.resuming ?? false),
                (AgentStop.noStatus, false),
              );
            },
          );

          test('then its team lists it as stopped, and why.', () {
            expect(
              [for (final it in members) (it.name, it.state, it.message)],
              [('reviewer', 'stopped', 'no status after its launch')],
            );
          });
        });

        group('when it stops at its question, and is answered there,', () {
          late ChatListRow row;

          setUp(() async {
            final (:agent, told: _) = await stopsAtItsQuestion();
            world.chats.terminals.status(agent.id, 'idle');
            await until(
              () => world.chats.list.rowOf(reviewer.chatId)?.stopped == null,
              what: "the reviewer's stop to go",
            );
            row = world.chats.list.rowOf(reviewer.chatId)!;
          });

          test('then it is at rest, with nothing left to come back.', () {
            expect(
              (row.status?.state, row.resuming ?? false),
              (AgentState.idle, false),
            );
          });
        });
      });

      group("Given a Claude implementer in its coordinator's team, "
          'and its usage limit reached with a second subscription free,', () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate implementer;

        setUp(() async {
          world = await CallWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
            typesNotes: true,
            attentionAfter: const Duration(milliseconds: 500),
          );
          coordinator = await coordinatorIn(world.chats);
          await world.statusOf(coordinator.agent, 'idle');
          implementer = await startIn(world.chats, coordinator, 'implementer');
          await readyIn(world.chats, implementer);
          world.chats.terminals.label(implementer.agent.id, {
            'ruddr.session': '0b0e5d9c-aaaa-4a1a-8a1a-000000000605',
          });
          await until(
            () =>
                world.chats.agents.recordOf(implementer.chatId)?.hasSession ??
                false,
            what: "the implementer's session named",
          );
          final at = DateTime.now().toUtc();
          await world.chats.agents.turnFailed(
            implementer.chatId,
            Interruption(
              cause: InterruptionCause.usageLimit,
              since: at,
              lastAt: at,
              attempt: 0,
              switchingTo: 'Second',
            ),
          );
        });

        group('when Ruddr has it go on there, '
            'and its new process says nothing,', () {
          late AgentView agent;
          late String told;
          late ChatListRow row;
          late ({String item, DateTime? at})? needs;

          setUp(() async {
            await world.chats.agents.tryAgain(implementer.chatId);
            agent = await world.chats.agents.untilBack(implementer.chatId);
            told = await world.decisions.nextWatch(coordinator);
            row = world.chats.list.rowOf(implementer.chatId)!;
            needs = world.chats.list.stopNeedingYou(row);
          });

          test('then its coordinator is told that it stopped, and why.', () {
            expect(
              told,
              matches(
                r'^implementer stopped: no status after its launch '
                r'\(stop (s\d+)\) · ruddr agent forward implementer \1$',
              ),
            );
          });

          test('then that stop is what needs you, not its limit.', () {
            expect(needs?.item, 'noStatus:${agent.id}');
          });

          test('then its row holds that stop alone, no switch under way.', () {
            expect(
              [row.stopped, row.interruption],
              [AgentStop.noStatus, null],
            );
          });
        });

        group('when its new process says nothing there, '
            'and you resume it,', () {
          late ChatListRow row;

          setUp(() async {
            await world.chats.agents.tryAgain(implementer.chatId);
            await world.decisions.nextWatch(coordinator);
            final resume = world.chats.agents.resume(implementer.chatId);
            await until(
              () => world.chats.list.rowOf(implementer.chatId)?.stopped == null,
              what: "the implementer's stop to go",
            );
            row = world.chats.list.rowOf(implementer.chatId)!;
            // The world closing under it would break it off (L573).
            await resume;
          });

          test('then its row is back on its switch to Second.', () {
            expect(row.interruption?.switchingTo, 'Second');
          });
        });
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
