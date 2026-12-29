import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/pick_fixtures.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;

/// Claude's Haiku and Opus, at low and high.
const listed = '''
claude:
  models:
    Haiku: claude-haiku-5-5
    Opus: claude-opus-5-5
  efforts: [low, high]
''';

/// Who asked each move, in an agent's log (S167): a coordinator's agent
/// asking through `ruddr`, its member's launch, role and pick its own,
/// never yours.
void main() {
  withServerpod(
    'Who asked each move, in an agent\'s log',
    (builder, _) {
      /// The latest of chat [chatId]'s log rows of [move]: its move, who
      /// asked it, and why.
      Future<(String, String, String)?> latest(
        AgentService agents,
        int chatId,
        String move,
      ) async {
        await agents.keepLog();
        final rows = await AgentLog.db.find(
          builder.build(),
          where: (t) => t.chatId.equals(chatId) & t.move.equals(move),
          orderBy: (t) => t.id,
        );
        final row = rows.lastOrNull;
        return row == null ? null : (row.move, row.who, row.why);
      }

      group(
        'Given a coordinator on Claude, idle, on a server whose implementer role is on Claude,',
        () {
          late PauseWorld world;
          late AgentView coordinator;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            coordinator = await claudeIn(
              world,
              session: 's167-log-lead',
              state: 'idle',
            );
          });

          group(
            'when it starts a member as implementer with `ruddr agent start`,',
            () {
              late (String, String, String)? launched;

              setUpAll(() async {
                final named = await world.team.start(
                  tokenOf(world.core, coordinator.chatId),
                  role: 'implementer',
                  task: 'Fix the parser',
                );
                final member = world.agents.chats.values.singleWhere(
                  (chat) =>
                      chat.coordinatorChatId == coordinator.chatId &&
                      chat.memberName == named,
                );
                launched = await latest(world.agents, member.id!, 'launch');
              });

              test(
                'then its member\'s log begins with its launch, asked by an agent, as its member implementer.',
                () {
                  expect(launched, ('launch', 'agent', 'member implementer'));
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude and its member implementer, idle, on a server whose roles are implementer and reviewer,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            coordinator = await claudeIn(
              world,
              session: 's167-role-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's167-role-member',
            );
          });

          group(
            'when its coordinator gives it the reviewer role with `ruddr agent role implementer reviewer`,',
            () {
              late (String, String, String)? given;

              setUpAll(() async {
                await world.team.role(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'reviewer',
                );
                given = await latest(world.agents, member.chatId, 'takeRole');
              });

              test(
                'then its log\'s row of that role is asked by an agent.',
                () {
                  expect(given, ('takeRole', 'agent', 'role reviewer'));
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude and its member implementer, idle, on a server listing Claude\'s Haiku and Opus at low and high,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              models: await listing(listed),
              picking: picking,
            );
            coordinator = await claudeIn(
              world,
              session: 's167-pick-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's167-pick-member',
            );
          });

          group(
            'when its coordinator picks Opus at high for it with `ruddr agent pick implementer Opus high`,',
            () {
              late (String, String, String)? picked;

              setUpAll(() async {
                await world.team.pick(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'Opus',
                  effort: 'high',
                );
                picked = await latest(world.agents, member.chatId, 'pick');
              });

              test(
                'then its log\'s row of that pick is asked by an agent.',
                () {
                  expect(picked, ('pick', 'agent', 'Opus high'));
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
