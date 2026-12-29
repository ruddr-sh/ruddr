import 'dart:io';

import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/unit_world.dart';

/// A member whose Claude keeps its session in another folder than the one
/// it runs in gets its next unit once its turn ends (S778): its hook names
/// a file that isn't there, and the member waited for good, its unit with
/// it (chat 101, 2026-12-25).
void main() {
  const session = '11111111-7786-4111-8111-111111111111';

  withServerpod(
    'A member\'s next unit, its session kept in another folder',
    (sessionBuilder, _) {
      late String home;

      /// A team whose Claude member server-implementer, its units reviewed
      /// by its server-reviewer, resumed [session], which Claude keeps under
      /// a scratchpad's folder of [home], its hook naming a file of the
      /// folder it runs in, where none is.
      Future<({UnitWorld world, Teammate coordinator, Teammate member})>
      resumed() async {
        final world = await UnitWorld.start(
          sessionBuilder,
          team: quietTeam,
          outside: OutsideSessions(homes: {AgentKind.claude: home}),
        );
        final coordinator = await world.coordinator();
        final member = await world.member(
          coordinator,
          'implementer',
          name: 'server-implementer',
        );
        await world.member(coordinator, 'reviewer', name: 'server-reviewer');
        await world.resumesSession(
          member,
          session,
          kept: '$home/projects/-scratchpad/$session.jsonl',
          told: '$home/projects/-work/$session.jsonl',
        );
        return (world: world, coordinator: coordinator, member: member);
      }

      /// Has the coordinator send the member "Read S79 first", and add S80
      /// for it while it works on that.
      Future<void> unitWaits(
        UnitWorld world,
        Teammate coordinator,
        Teammate member,
      ) async {
        await world.chats.team.send(
          coordinator.token,
          'server-implementer',
          'Read S79 first',
        );
        await world.status(member, 'working');
        await world.units.add(
          coordinator.token,
          member: 'server-implementer',
          brief: briefOf('S80', 'The next'),
          review: 'server-reviewer',
        );
      }

      setUp(() async {
        home = (await scratchFolder()).path;
      });

      test(
        'Given a member at work on its coordinator\'s message, its session kept under a scratchpad\'s folder and its hook naming a file where none is, and S80 waiting for it, '
        'when its turn ends there, '
        'then it is typed S80\'s line.',
        () async {
          final (:world, :coordinator, :member) = await resumed();
          await unitWaits(world, coordinator, member);
          await world.endTurn(member);
          await world.status(member, 'idle');

          expect(await world.watchWith(member, 'unit S80'), [
            'unit S80 is yours: The next · ruddr unit next',
          ]);
        },
      );

      test(
        'Given a member at work on its coordinator\'s message, its session\'s file gone from every folder, and S80 waiting for it, '
        'when hc says it rests, '
        'then it is typed S80\'s line.',
        () async {
          final (:world, :coordinator, :member) = await resumed();
          await File('$home/projects/-scratchpad/$session.jsonl').delete();
          await unitWaits(world, coordinator, member);
          await world.status(member, 'idle');

          expect(await world.watchWith(member, 'unit S80'), [
            'unit S80 is yours: The next · ruddr unit next',
          ]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
