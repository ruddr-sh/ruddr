import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// A member slow to start, as three were on 2026-12-23 on a PC at work: it
/// says how long it has been starting, and nobody is called (S677; SPEC
/// §8.3).
void main() {
  withServerpod('A member slow to start', (sessionBuilder, _) {
    group('Given a reviewer its coordinator started at 9:00, '
        'and no word of it from hc yet,', () {
      late DateTime now;
      late ChatWorld world;
      late Teammate coordinator;
      late Teammate reviewer;

      setUp(() async {
        now = DateTime.utc(2026, 12, 23, 9);
        world = await ChatWorld.start(
          sessionBuilder,
          roles: await teamRoles(),
          now: () => now,
        );
        coordinator = await coordinatorIn(world);
        reviewer = await startIn(world, coordinator, 'reviewer');
      });

      group('when 72 s pass,', () {
        late List<TeamMemberView> members;
        late ChatListRow row;

        setUp(() async {
          now = now.add(const Duration(seconds: 72));
          members = await world.team.list(coordinator.token);
          row = world.list.rowOf(reviewer.chatId)!;
        });

        test('then its team lists it as starting, for how long.', () {
          expect(
            [for (final it in members) (it.name, it.state, it.message)],
            [('reviewer', 'starting', 'for 1m 12s')],
          );
        });

        test('then its row says it starts since 9:00, given 5 minutes.', () {
          expect(
            (row.startingSince, row.startLimitSeconds),
            (DateTime.utc(2026, 12, 23, 9), 300),
          );
        });

        test('then its row says no stop.', () {
          expect(row.stopped, isNull);
        });
      });

      test('when 2 s pass, '
          'then its team lists it as starting alone.', () async {
        now = now.add(const Duration(seconds: 2));

        final members = await world.team.list(coordinator.token);

        expect(
          [for (final it in members) (it.name, it.state, it.message)],
          [('reviewer', 'starting', null)],
        );
      });

      test('when 72 s pass and it reports idle, '
          'then its row starts no more.', () async {
        now = now.add(const Duration(seconds: 72));
        world.terminals.status(reviewer.agent.id, 'idle');
        await until(
          () => world.list.rowOf(reviewer.chatId)?.startingSince == null,
          what: 'its start over',
        );

        final row = world.list.rowOf(reviewer.chatId)!;

        expect(
          (row.stopped, row.startLimitSeconds, row.status?.state),
          (null, null, AgentState.idle),
        );
      });
    });

    group('Given a chat whose start is given 1 s,', () {
      late ChatWorld world;
      late AgentView agent;

      setUp(() async {
        world = await ChatWorld.start(
          sessionBuilder,
          startLimit: const Duration(seconds: 1),
        );
        agent = await world.launch();
      });

      test('when it hangs, telling nothing, '
          'then its row says it stopped with no status in 1 s.', () async {
        await until(
          () => world.list.rowOf(agent.chatId)?.stopped != null,
          what: 'its start called',
        );

        final row = world.list.rowOf(agent.chatId)!;

        expect(
          (row.stopped, row.startLimitSeconds, row.startingSince),
          (AgentStop.noStatus, 1, null),
        );
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
