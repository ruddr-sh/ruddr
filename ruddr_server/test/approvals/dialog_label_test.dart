import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

void main() {
  withServerpod('The dialog\'s answer label', (sessionBuilder, endpoints) {
    group(
      'Given a Claude agent hc reports blocked on its own dialog at turn 5,',
      () {
        late ApprovalWorld world;
        late AgentView agent;
        late List<String> labelsWhenPressed;

        setUpAll(() async {
          world = await ApprovalWorld.start(sessionBuilder);
          agent = await world.launch();
          world.block(agent.id, turn: 5);
          await until(
            () => world.pendingIds(agent.id).contains('dialog:${agent.id}:5'),
          );
          final normal = world.core.onCall;
          world.core.onCall = (method, params) {
            if (method == 'terminal.keys') {
              labelsWhenPressed = [
                for (final MapEntry(:key, :value)
                    in (world.terminals.records[agent.id]!['labels'] as Map)
                        .cast<String, String>()
                        .entries)
                  if (key.startsWith('command.dialog.')) '$key=$value',
              ];
            }
            return normal(method, params);
          };
        });

        group('when you deny it,', () {
          setUpAll(() async {
            await world.approvals.answer('dialog:${agent.id}:5', allow: false);
          });

          test(
            'then hc held its answer as a label before Esc was pressed.',
            () {
              expect(labelsWhenPressed, ['command.dialog.5=deny']);
            },
          );

          group('and then Claude moves on and its turn changes,', () {
            setUpAll(() async {
              world.terminals.status(agent.id, 'working');
              world.terminals.status(agent.id, 'done', turn: 6);
              await until(
                () => !(world.terminals.records[agent.id]!['labels'] as Map)
                    .containsKey('command.dialog.5'),
              );
            });

            test('then the server removed the answer\'s label.', () {
              expect(
                (world.terminals.records[agent.id]!['labels'] as Map).keys
                    .where((key) => '$key'.startsWith('command.dialog.')),
                isEmpty,
              );
            });
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
