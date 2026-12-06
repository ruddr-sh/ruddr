import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/unit_world.dart';

/// `ruddr agent peek` (L350; SPEC §20; design page 46, items, rule 5): a
/// member's last lines, as its terminal shows them, under a line naming
/// it, its state, its unit in hand and its shells running, for its
/// coordinator alone, so no agent reaches into hc.
void main() {
  withServerpod('A member\'s last lines', (sessionBuilder, _) {
    group(
      'Given a coordinator whose light-implementer works on S79 with 1 shell still running, '
      'and whose terminal shows lines 1 to 45, the last with spaces after it, and two blank lines under them,',
      () {
        late UnitWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await UnitWorld.start(sessionBuilder, team: quietTeam);
          coordinator = await world.coordinator();
          final implementer = await world.member(
            coordinator,
            'implementer',
            name: 'light-implementer',
          );
          await world.units.add(
            coordinator.token,
            member: 'light-implementer',
            brief: briefOf('S79', 'Its parser'),
          );
          await world.units.next(implementer.token);
          world.chats.terminals.status(
            implementer.agent.id,
            'working',
            msg: '1 shell still running',
          );
          await until(
            () =>
                world.chats.agents
                    .agentOf(implementer.chatId)
                    ?.status
                    ?.message ==
                '1 shell still running',
          );
          world.chats.terminals.screens[implementer.agent.id] = [
            for (var line = 1; line < 45; line++) 'line $line',
            'line 45   ',
            '',
            '',
          ].join('\n');
        });

        test(
          'when it peeks at its light-implementer, '
          'then it gets a line naming it, working, S79 and its shell, then lines 6 to 45 as its terminal shows them.',
          () async {
            final printed = await world.units.peek(
              coordinator.token,
              'light-implementer',
            );

            expect(printed.split('\n'), [
              'light-implementer · working · S79 · 1 shell running',
              for (var line = 6; line <= 45; line++) 'line $line',
            ]);
          },
        );

        test(
          'when another coordinator peeks at a light-implementer, '
          'then it is refused, as none of its members is so named.',
          () async {
            final other = await world.coordinator();

            final failure = await failureOf(
              () => world.units.peek(other.token, 'light-implementer'),
            );

            expect(
              failure,
              isA<AgentException>().having(
                (error) => error.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
