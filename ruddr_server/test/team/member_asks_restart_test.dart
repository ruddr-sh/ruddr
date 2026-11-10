import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/member_asks.dart';
import 'package:test/test.dart';

import '../calls/support/call_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// A member's ask goes to its coordinator once (S55's rule, 1): what was
/// given is kept, so a restart sends only a line not yet given.
void main() {
  withServerpod(
    'A member\'s asks across a restart',
    (sessionBuilder, _) {
      /// The lines a restarted server's asks owe [coordinator] once they see
      /// [item] of its member's again.
      Future<List<String>> owedAfterRestart(
        CallWorld world,
        Teammate coordinator,
        MemberItem item,
      ) async {
        final restarted = MemberAsks(
          withSession: <T>(action) => action(sessionBuilder.build()),
          agents: world.chats.agents,
        );
        addTearDown(restarted.close);
        await restarted.start();
        final member = memberNamed(
          world.chats,
          coordinator.chatId,
          'implementer',
        );
        await restarted.see(member.id!, coordinator.chatId, [item]);
        return [
          for (final owed in restarted.owedTo(coordinator.chatId)) owed.line,
        ];
      }

      group(
        'Given a member\'s Allow? whose line its coordinator\'s watch gave,',
        () {
          late CallWorld world;
          late Teammate coordinator;
          late MemberItem item;

          setUpAll(() async {
            world = await CallWorld.start(
              sessionBuilder,
              roles: await teamRoles(),
              hold: Duration.zero,
            );
            coordinator = await coordinatorIn(world.chats);
            final member = await startIn(
              world.chats,
              coordinator,
              'implementer',
              name: 'implementer',
            );
            await readyIn(world.chats, member);
            await world.statusOf(member.agent, 'working');
            final id = await world.ask(member.agent, 'git push origin main');
            await world.made();
            item = (
              type: CallType.approval,
              item: id,
              approvalId: id,
              what: 'Bash: git push origin main',
            );
            await world.decisions.decisions.nextNotes(coordinator.token);
          });

          test(
            'when a restarted server reads the asks and sees the Allow? again, '
            'then it owes the coordinator nothing.',
            () async {
              expect(await owedAfterRestart(world, coordinator, item), isEmpty);
            },
          );
        },
      );

      group(
        'Given a member\'s Allow? whose line its coordinator wasn\'t given,',
        () {
          late CallWorld world;
          late Teammate coordinator;
          late MemberItem item;

          setUpAll(() async {
            world = await CallWorld.start(
              sessionBuilder,
              roles: await teamRoles(),
              hold: Duration.zero,
            );
            coordinator = await coordinatorIn(world.chats);
            final member = await startIn(
              world.chats,
              coordinator,
              'implementer',
              name: 'implementer',
            );
            await readyIn(world.chats, member);
            await world.statusOf(member.agent, 'working');
            final id = await world.ask(member.agent, 'git push origin main');
            await world.made();
            item = (
              type: CallType.approval,
              item: id,
              approvalId: id,
              what: 'Bash: git push origin main',
            );
          });

          test(
            'when a restarted server reads the asks and sees the Allow? again, '
            'then it owes the coordinator its line.',
            () async {
              expect(await owedAfterRestart(world, coordinator, item), [
                'implementer asks to use Bash: git push origin main '
                    '(approval ${item.item}) · '
                    'ruddr agent deny implementer ${item.item} · '
                    'ruddr agent forward implementer ${item.item}',
              ]);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
