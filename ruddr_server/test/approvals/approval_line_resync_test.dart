import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// A stream's resync brings the chat's Allow?s that went, its newest 200
/// lines (S31, rule 5), for the app to place into the pages it holds: one
/// that went while the app was away comes back where its card was.
void main() {
  withServerpod('Allow?s\' lines in a resync', (sessionBuilder, _) {
    group('Given a chat whose Allow? to run ls -la went with no answer,', () {
      late ApprovalWorld world;
      late AgentView agent;
      late String id;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        world.block(agent.id, turn: 1);
        id = await world.ask(agent.id);
        world.hookGivesUp(agent.id, id);
        await world.lineOnce(agent.chatId, id);
      });

      group('when an app watches the chat,', () {
        late ChatEvent resync;

        setUpAll(() async {
          final events = <ChatEvent>[];
          final watching = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
          resync = events.first;
        });

        test('then its resync brings that line.', () {
          expect(
            [
              for (final line in resync.approvalLines ?? <ChatItem>[])
                (line.id, line.approvalEnd),
            ],
            [('approval:$id', ApprovalEnd.noAnswer)],
          );
        });
      });
    });

    group('Given a chat with 201 lines of Allow?s that went,', () {
      late ApprovalWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ApprovalWorld.start(sessionBuilder);
        agent = await world.launch();
        final first = DateTime.utc(2026, 11, 10, 9);
        final session = sessionBuilder.build();
        for (var n = 1; n <= 201; n++) {
          final at = first.add(Duration(minutes: n));
          await ApprovalLine.db.insertRow(
            session,
            ApprovalLine(
              chatId: agent.chatId,
              approvalId: 'a$n',
              agentId: agent.id,
              kind: ApprovalKind.hook,
              tool: 'Bash',
              summary: 'ls -la',
              requestedAt: at,
              at: at,
              end: ApprovalEnd.allowed,
              wentAt: at.add(const Duration(seconds: 5)),
            ),
          );
        }
      });

      group('when an app watches the chat,', () {
        late ChatEvent resync;

        setUpAll(() async {
          final events = <ChatEvent>[];
          final watching = world.streams.watch(agent.chatId).listen(events.add);
          addTearDown(watching.cancel);
          await until(() => events.isNotEmpty);
          resync = events.first;
        });

        test(
          'then its resync brings the newest 200, from the second to the 201st, oldest first.',
          () {
            final ids = [
              for (final line in resync.approvalLines ?? <ChatItem>[])
                line.approval?.id,
            ];
            expect(
              ids,
              [for (var n = 2; n <= 201; n++) 'a$n'],
            );
          },
        );
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
