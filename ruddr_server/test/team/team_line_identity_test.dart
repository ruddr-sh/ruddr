import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

void main() {
  withServerpod(
    'The member a start actually made',
    (builder, _) {
      group(
        'Given two implementers started within five seconds in one team,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate second;
          late DateTime started;

          setUpAll(() async {
            world = await teamWorld(builder);
            coordinator = await coordinatorIn(world);
            await startIn(world, coordinator, 'implementer');
            started = DateTime.now();
            second = await startIn(world, coordinator, 'implementer');
          });

          group(
            'when the second start is read from the coordinator transcript,',
            () {
              late ChatItem line;

              setUpAll(() async {
                final path = '${(await scratchFolder()).path}/team.jsonl';
                await writeLines(path, [
                  jsonEncode({
                    'type': 'assistant',
                    'uuid': 'start-second',
                    'timestamp': started.toUtc().toIso8601String(),
                    'message': {
                      'id': 'message-second',
                      'content': [
                        {
                          'type': 'tool_use',
                          'id': 'call-second',
                          'name': 'Bash',
                          'input': {
                            'command':
                                "ruddr agent start implementer <<'MD'\nFix it\nMD",
                          },
                        },
                      ],
                    },
                  }),
                  jsonEncode({
                    'type': 'user',
                    'uuid': 'result-second',
                    'timestamp': DateTime.now().toUtc().toIso8601String(),
                    'message': {
                      'content': [
                        {
                          'type': 'tool_result',
                          'tool_use_id': 'call-second',
                          'content':
                              'started implementer-2, chat ${second.chatId}\n',
                        },
                      ],
                    },
                  }),
                ]);
                await world.labelSession(
                  coordinator.agent.id,
                  sessionId: 'coordinator-team',
                  path: path,
                );
                line = (await world.streams.page(coordinator.chatId)).items
                    .singleWhere(
                      (item) => item.kind == ChatItemKind.startedAgent,
                    );
              });

              test(
                'then the start links to the second implementer it created.',
                () {
                  expect(line.toChatId, second.chatId);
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
