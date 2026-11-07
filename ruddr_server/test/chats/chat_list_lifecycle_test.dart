import 'dart:convert';

import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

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
  }, rollbackDatabase: RollbackDatabase.disabled);
}
