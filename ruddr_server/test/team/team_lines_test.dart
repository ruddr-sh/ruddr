import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

/// A team in the chats (SPEC §19): the coordinator's own calls of the
/// agents' CLI are team lines naming the member's chat, and the rail's rows
/// carry each team.
void main() {
  withServerpod('A team in the chats', (sessionBuilder, _) {
    /// A Claude Bash call of [command] at [at], with the id [id].
    String bash(String id, String command, DateTime at) => jsonEncode({
      'type': 'assistant',
      'uuid': id,
      'timestamp': at.toUtc().toIso8601String(),
      'message': {
        'id': 'm-$id',
        'content': [
          {
            'type': 'tool_use',
            'id': 'toolu_$id',
            'name': 'Bash',
            'input': {'command': command},
          },
        ],
      },
    });

    /// The team lines of [chatId]'s newest page, as (id, kind, toName,
    /// toChatId, text).
    Future<List<(String, ChatItemKind, String?, int?, String?)>> linesOf(
      ChatWorld world,
      int chatId,
    ) async => [
      for (final item in (await world.streams.page(chatId)).items)
        if (item.kind == ChatItemKind.startedAgent ||
            item.kind == ChatItemKind.toAgent ||
            item.kind == ChatItemKind.freshAgent)
          (item.id, item.kind, item.toName, item.toChatId, item.text),
    ];

    group(
      'Given a coordinator with an implementer,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate implementer;
        late DateTime started;
        late DateTime sent;

        setUpAll(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          started = DateTime.now();
          implementer = await startIn(world, coordinator, 'implementer');
          sent = DateTime.now();
        });

        group('when the coordinator\'s transcript records its two calls,', () {
          late List<(String, ChatItemKind, String?, int?, String?)> lines;

          setUpAll(() async {
            final path = '${(await scratchFolder()).path}/coordinator.jsonl';
            await writeLines(path, [
              bash(
                'start',
                "ruddr agent start implementer <<'MD'\nFix the parser\nMD",
                started,
              ),
              bash(
                'send',
                "ruddr agent send implementer <<'MD'\nRun the tests\nMD",
                sent,
              ),
            ]);
            await world.labelSession(
              coordinator.agent.id,
              sessionId: 'coordinator',
              path: path,
            );
            lines = await linesOf(world, coordinator.chatId);
          });

          test('then the start names no chat, its output not read.', () {
            expect(lines.first, (
              'start',
              ChatItemKind.startedAgent,
              'implementer',
              null,
              'Fix the parser',
            ));
          });

          test(
            'then the message names no chat, its output not read.',
            () {
              expect(lines.last, (
                'send',
                ChatItemKind.toAgent,
                'implementer',
                null,
                'Run the tests',
              ));
            },
          );
        });

        group(
          'when the implementer\'s transcript records its report to coordinator,',
          () {
            late List<(String, ChatItemKind, String?, int?, String?)> lines;

            setUpAll(() async {
              final path = '${(await scratchFolder()).path}/implementer.jsonl';
              await writeLines(path, [
                bash(
                  'report',
                  "ruddr agent send coordinator <<'MD'\nDone\nMD",
                  DateTime.now(),
                ),
              ]);
              await world.labelSession(
                implementer.agent.id,
                sessionId: 'implementer',
                path: path,
              );

              lines = await linesOf(world, implementer.chatId);
            });

            test('then the line names no chat, its output not read.', () {
              expect(lines, [
                (
                  'report',
                  ChatItemKind.toAgent,
                  'coordinator',
                  null,
                  'Done',
                ),
              ]);
            });
          },
        );
      },
    );

    group(
      'Given a coordinator with an implementer,',
      () {
        late ChatWorld world;
        late Teammate coordinator;

        setUpAll(() async {
          world = await teamWorld(sessionBuilder);
          coordinator = await coordinatorIn(world);
          await startIn(world, coordinator, 'implementer');
        });

        group(
          'when its transcript records a start an hour before that implementer started,',
          () {
            late List<(String, ChatItemKind, String?, int?, String?)> lines;

            setUpAll(() async {
              final path = '${(await scratchFolder()).path}/late.jsonl';
              await writeLines(path, [
                bash(
                  'late',
                  "ruddr agent start implementer <<'MD'\nAgain\nMD",
                  DateTime.now().subtract(const Duration(hours: 1)),
                ),
              ]);
              await world.labelSession(
                coordinator.agent.id,
                sessionId: 'late',
                path: path,
              );

              lines = await linesOf(world, coordinator.chatId);
            });

            test(
              'then the line names no chat: that member is not the one it made.',
              () {
                expect(lines, [
                  (
                    'late',
                    ChatItemKind.startedAgent,
                    'implementer',
                    null,
                    'Again',
                  ),
                ]);
              },
            );
          },
        );
      },
    );

    group('Given a coordinator with an implementer,', () {
      late ChatWorld world;
      late Teammate coordinator;
      late Teammate implementer;

      setUpAll(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
        implementer = await startIn(world, coordinator, 'implementer');
      });

      group(
        'when the coordinator\'s transcript records its `ruddr agent fresh implementer`, and what the CLI printed of it,',
        () {
          late List<(String, ChatItemKind, String?, int?, String?)> lines;

          setUpAll(() async {
            final path = '${(await scratchFolder()).path}/fresh.jsonl';
            await writeLines(path, [
              bash('fresh', 'ruddr agent fresh implementer', DateTime.now()),
              jsonEncode({
                'type': 'user',
                'uuid': 'fresh-printed',
                'timestamp': DateTime.now().toUtc().toIso8601String(),
                'message': {
                  'content': [
                    {
                      'type': 'tool_result',
                      'tool_use_id': 'toolu_fresh',
                      'content':
                          'started implementer fresh, chat ${implementer.chatId}\n',
                    },
                  ],
                },
              }),
            ]);
            await world.labelSession(
              coordinator.agent.id,
              sessionId: 'fresh',
              path: path,
            );
            lines = await linesOf(world, coordinator.chatId);
          });

          test(
            'then its run shows the call as a team line, starting implementer fresh in its chat.',
            () {
              expect(lines, [
                (
                  'fresh',
                  ChatItemKind.freshAgent,
                  'implementer',
                  implementer.chatId,
                  '',
                ),
              ]);
            },
          );
        },
      );
    });

    group('Given a coordinator with an implementer and a reviewer,', () {
      late ChatWorld world;
      late Teammate coordinator;
      late Teammate implementer;
      late Teammate reviewer;

      setUpAll(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
        implementer = await startIn(world, coordinator, 'implementer');
        reviewer = await startIn(world, coordinator, 'reviewer');
        await until(
          () =>
              (world.list.rows
                          .firstWhere((row) => row.chatId == coordinator.chatId)
                          .members ??
                      [])
                  .length ==
              2,
        );
      });

      test(
        'when the rail reads the coordinator\'s row, '
        'then it lists both members, oldest first.',
        () {
          final row = world.list.rows.firstWhere(
            (row) => row.chatId == coordinator.chatId,
          );

          expect(
            [for (final member in row.members!) (member.chatId, member.name)],
            [
              (implementer.chatId, 'implementer'),
              (reviewer.chatId, 'reviewer'),
            ],
          );
        },
      );

      test(
        'when the rail reads the reviewer\'s row, '
        'then it names its coordinator and its name in the team.',
        () {
          final row = world.list.rows.firstWhere(
            (row) => row.chatId == reviewer.chatId,
          );

          expect(
            (row.coordinatorChatId, row.memberName, row.members?.length),
            (coordinator.chatId, 'reviewer', 0),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
