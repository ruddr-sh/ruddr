import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// An Allow?'s end is written before its labels are tidied (S31, rule 3),
/// so a restart never turns an answer the agent took into No answer.
void main() {
  withServerpod(
    'What an Allow?\'s line holds in hc',
    (sessionBuilder, _) {
      group(
        'Given a chat whose hook asks to run ls -la, and its line\'s writes held,',
        () {
          late ApprovalWorld world;
          late AgentView agent;
          late String id;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            world.holdLineWrites();
            world.block(agent.id, turn: 1);
            id = await world.ask(agent.id);
            world.hookTakesReplies();
          });

          group(
            'when the hook takes your Allow, and Claude moves on,',
            () {
              late List<String> removed;

              setUp(() async {
                await world.approvals.answer(id, allow: true);
                world.terminals.status(agent.id, 'working');
                await until(() => world.stateOf(agent.id) == 'working');
                // A call after any the tidy made, which hc takes in order.
                await world.agents.gateway.get(agent.id);
                removed = world.labelsRemoved(agent.id).toList();
              });

              test('then the server removes none of its ack.', () {
                expect(removed, isNot(contains('ruddr.ack.$id')));
              });
            },
          );

          group(
            'when the hook takes your Allow, Claude moves on, and its line\'s writes land,',
            () {
              late ChatItem line;
              late List<String> removed;

              setUp(() async {
                await world.approvals.answer(id, allow: true);
                world.terminals.status(agent.id, 'working');
                await until(() => world.stateOf(agent.id) == 'working');
                world.releaseLineWrites();
                await until(
                  () => world.labelsRemoved(agent.id).contains('ruddr.ack.$id'),
                );
                line = await world.lineOnce(agent.chatId, id);
                removed = world.labelsRemoved(agent.id).toList();
              });

              test('then its line is Allowed, and its ack is removed.', () {
                expect(line.approvalEnd, ApprovalEnd.allowed);
                expect(removed, contains('ruddr.ack.$id'));
              });
            },
          );
        },
      );

      group(
        'Given a chat whose Claude dialog at turn 5 you allowed, and its line\'s writes held,',
        () {
          late ApprovalWorld world;
          late AgentView agent;

          setUp(() async {
            world = await ApprovalWorld.start(sessionBuilder);
            agent = await world.launch();
            world.holdLineWrites();
            world.block(agent.id, turn: 5);
            await until(
              () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
            );
            await world.approvals.answer('dialog:${agent.id}:5', allow: true);
          });

          group('when Claude moves on, and its turn changes,', () {
            late List<String> removed;

            setUp(() async {
              world.terminals.status(agent.id, 'working');
              world.terminals.status(agent.id, 'idle', turn: 6);
              await hcHolds(
                world.agents.gateway,
                address: agent.id,
                shows: (terminal) => terminal.turn == 6,
              );
              // A call after any the tidy made, which hc takes in order.
              await world.agents.gateway.get(agent.id);
              removed = world.labelsRemoved(agent.id).toList();
            });

            test('then the server removes none of its answer\'s label.', () {
              expect(removed, isNot(contains('ruddr.dialog.5')));
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
