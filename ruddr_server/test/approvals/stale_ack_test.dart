import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

void main() {
  withServerpod('An ack from an earlier block', (sessionBuilder, endpoints) {
    group(
      'Given a Claude agent whose hook took your Allow, which then blocked on '
      'its own dialog at a new turn, all while the server was away,',
      () {
        late ApprovalWorld first;
        late AgentView agent;
        late String id;

        setUpAll(() async {
          first = await ApprovalWorld.start(sessionBuilder);
          agent = await first.launch();
          first.block(agent.id, turn: 1);
          id = await first.ask(agent.id);
          await first.stop();
          await until(() => first.core.subscribers.isEmpty);
          first.terminals.label(agent.id, {
            'command.ack.$id': 'allow',
            'command.ask.$id': '',
          });
          first.terminals.status(agent.id, 'working');
          // The new block starts well after the ask the ack answered.
          await Future<void>.delayed(const Duration(milliseconds: 1100));
          first.block(agent.id, turn: 2, what: 'rm -rf build');
        });

        group('when the server starts again,', () {
          late ApprovalWorld second;

          setUpAll(() async {
            second = await first.restart();
            await until(
              () =>
                  second.pendingIds(agent.id).contains('dialog:${agent.id}:2'),
            );
          });

          test('then the ack of the earlier block is removed from hc.', () {
            expect(second.labelsOf(agent.id, id), isEmpty);
          });

          test('then the new dialog\'s card shows.', () {
            expect(second.pendingIds(agent.id), ['dialog:${agent.id}:2']);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
