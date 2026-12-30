import 'package:ruddr_server/src/decisions/ask_sent.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import 'support/pause_chats.dart' show holdNoChat;
import 'support/pause_world.dart';

/// What comes for an agent that has yet to give its first word (S899; SPEC
/// §8.3): it waits, whoever wrote it and though hc would take it, and goes in
/// once its agent first rests. Typed sooner, its words stay in the box, their
/// Enter lost. Your own first messages, in their order, are
/// held_fix_order_test's, New reviewer's review_gives_beside_test's, and one
/// whose agent ends first not_sent_test's.
void main() {
  withServerpod(
    'A message for an agent that still starts',
    rollbackDatabase: RollbackDatabase.disabled,
    (builder, _) {
      setUp(() => holdNoChat(builder));

      group(
        'Given a new Claude chat whose agent has yet to give its first word, hc taking all it\'s asked to type,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              roles: await teamRoles(),
              decisions: true,
            );
            agent = await world.launch();
          });

          test(
            'when another agent sends it "Tests pass on main.", and it comes to rest, '
            'then the message goes in then, and nothing before.',
            () async {
              final other = await world.launch();
              await world.agents.sendToChat(
                agent.chatId,
                'Tests pass on main.',
                caller: other.id,
              );
              final before = world.typedInto(agent.id);
              await world.status(agent.id, 'idle');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'the message typed',
              );

              expect(before, isEmpty);
              expect(world.typedInto(agent.id), [
                '<hc from="${other.id}">Tests pass on main.</hc>',
              ]);
            },
          );

          test(
            'when you note "Too small." on its question, and it comes to rest, '
            'then the note goes in then, and nothing before.',
            () async {
              await world.decisions!.open(
                tokenOf(world.core, agent.chatId),
                topic: 'berth',
                kind: DecisionKind.one,
                waits: true,
                markdown: '# Which berth?\n## A. North {rec}\n## B. South',
              );
              final question = (await Decision.db.find(
                builder.build(),
                where: (t) => t.chatId.equals(agent.chatId),
              )).single;
              await world.decisions!.note(
                question.id!,
                version: 1,
                pin: 'A',
                text: 'Too small.',
              );
              // hc's answer to another call: what it was asked before is in.
              await world.agents.gateway.get(agent.id);
              final before = world.typedInto(agent.id);
              await world.status(agent.id, 'idle');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'the note typed',
              );

              expect(before, isEmpty);
              expect(world.typedInto(agent.id), [contains('Too small.')]);
            },
          );

          test(
            'when you send it "Fix the parser.", the server restarts, and it comes to rest, '
            'then the message goes in once, and nothing before.',
            () async {
              await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
              await world.close();
              final after = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );
              final before = after.typedInto(agent.id);
              await after.status(agent.id, 'idle');
              await until(
                () => after.typedInto(agent.id).isNotEmpty,
                what: 'the message typed',
              );

              expect(before, isEmpty);
              expect(after.typedInto(agent.id), ['Fix the parser.']);
            },
          );

          test(
            'when you ask it "Look at the moorings" of PR #11, the server restarts, and its chat is read again, '
            'then those words alone wait there (S900).',
            () async {
              final (:yours, :after) = askSent(
                'Look at the moorings',
                boxes: const {},
                rest: ['https://github.com/acme/harbor/pull/11'],
              );
              await world.agents.sendToChat(agent.chatId, yours, after: after);
              await world.close();
              final restarted = await PauseWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
              );

              expect(
                [
                  for (final item in restarted.agents.heldOf(agent.chatId))
                    item.text,
                ],
                ['Look at the moorings'],
              );
            },
          );
        },
      );

      test(
        'Given a paused Claude chat, '
        'when your "Go on." brings it back, its next agent slow to give its first word, and that one comes to rest, '
        'then the message goes in then, and nothing before.',
        () async {
          final world = await PauseWorld.start(builder);
          final (paused, _) = await world.pausedChat('s899-back');
          await world.agents.sendToChat(paused.chatId, 'Go on.');
          await until(
            () => world.resumedAgentOf(paused) != null,
            what: 'its next agent',
          );
          final back = world.resumedAgentOf(paused)!;
          await world.agents.gateway.get(back.id);
          final before = world.typedInto(back.id);
          await world.status(back.id, 'idle');
          await until(
            () => world.typedInto(back.id).isNotEmpty,
            what: 'the message typed',
          );

          expect(before, isEmpty);
          expect(world.typedInto(back.id), ['Go on.']);
        },
      );
    },
  );
}
