import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart' show claudePrompt;
import 'support/link_lines.dart' show claudeToolUse;

void main() {
  withServerpod('Running commands in the rail', (sessionBuilder, endpoints) {
    group(
      'Given a live chat whose rail row shows a running Claude command,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;

        setUp(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          path = '${(await scratchFolder()).path}/current.jsonl';
          await world.labelSession(agent.id, sessionId: 'current', path: path);
          await writeLines(path, [
            jsonEncode({
              'type': 'assistant',
              'uuid': 'call-entry',
              'timestamp': '2026-11-07T08:00:00Z',
              'message': {
                'content': [
                  {
                    'type': 'tool_use',
                    'id': 'call',
                    'name': 'Bash',
                    'input': {'command': 'sleep 10'},
                  },
                ],
              },
            }),
          ]);
          await until(
            () => world.list.rows.any(
              (row) => row.chatId == agent.chatId && row.runningCommand != null,
            ),
          );
        });

        test('when the transcript marks the turn finished, '
            'then the command and its start are cleared.', () async {
          await appendLines(path, [
            jsonEncode({
              'type': 'system',
              'subtype': 'turn_duration',
              'durationMs': 100,
            }),
          ]);
          await until(
            () =>
                world.list.rows
                    .singleWhere((row) => row.chatId == agent.chatId)
                    .runningCommand ==
                null,
          );
          final row = world.list.rows.singleWhere(
            (row) => row.chatId == agent.chatId,
          );

          expect((row.runningCommand, row.runningSince), (null, null));
        });

        test(
          'when the hook switches to another transcript, '
          'then the previous transcript\'s command and start are cleared.',
          () async {
            await world.labelSession(
              agent.id,
              sessionId: 'next',
              path: '$path.next',
              source: 'clear',
              at: 1794034800000,
            );
            await until(
              () =>
                  world.list.rows
                      .singleWhere((row) => row.chatId == agent.chatId)
                      .runningCommand ==
                  null,
            );
            final row = world.list.rows.singleWhere(
              (row) => row.chatId == agent.chatId,
            );

            expect((row.runningCommand, row.runningSince), (null, null));
          },
        );
      },
    );

    group(
      'Given a live Claude chat at work on your message "Wait ten seconds.", whose server stopped, and whose agent called `sleep 10` meanwhile,',
      () {
        late ChatWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await ChatWorld.start(sessionBuilder);
          agent = await before.launch();
          before.terminals.status(agent.id, 'working');
          final path = await before.recordFor(agent, [
            claudePrompt(
              'p1',
              'Wait ten seconds.',
              DateTime.utc(2026, 12, 2, 9),
            ),
          ], session: 'stopped');
          await until(
            () =>
                before.list.rowOf(agent.chatId)?.latestMessage ==
                'Wait ten seconds.',
          );
          await before.close();
          await appendLines(path, [
            claudeToolUse('c1', 'Bash', {
              'command': 'sleep 10',
            }, DateTime.utc(2026, 12, 2, 9, 1)),
          ]);
        });

        group('when the server starts again, and is caught up with it,', () {
          late ChatListRow? row;

          setUpAll(() async {
            final after = await ChatWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            await until(() => after.list.caughtUp(agent.chatId));
            row = after.list.rowOf(agent.chatId);
          });

          test(
            'then its row runs `sleep 10`, since its call, as its tail found it.',
            () {
              expect(
                (row?.runningCommand, row?.runningSince),
                (
                  'sleep 10',
                  DateTime.utc(2026, 12, 2, 9, 1),
                ),
              );
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
