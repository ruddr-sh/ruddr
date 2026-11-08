import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

String _start(String id, DateTime at, {String? name}) => jsonEncode({
  'type': 'assistant',
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'message': {
    'id': 'message-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'call-$id',
        'name': 'Bash',
        'input': {
          'command':
              "ruddr agent start implementer${name == null ? '' : ' --name $name'} <<'MD'\nFix the parser\nMD",
        },
      },
    ],
  },
});

String _result(String id, String output) => jsonEncode({
  'type': 'user',
  'uuid': 'result-$id',
  'timestamp': DateTime.now().toUtc().toIso8601String(),
  'message': {
    'content': [
      {
        'type': 'tool_result',
        'tool_use_id': 'call-$id',
        'content': '$output\n',
      },
    ],
  },
});

String _message(String id, String text) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': DateTime.now().toUtc().toIso8601String(),
  'message': {'content': text},
});

void main() {
  withServerpod('Settling a member start', (builder, _) {
    group(
      'Given an ended parser and a replacement started within five seconds,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate replacement;
        late DateTime at;

        setUpAll(() async {
          world = await teamWorld(builder);
          coordinator = await coordinatorIn(world);
          await endIn(
            world,
            await startIn(world, coordinator, 'implementer', name: 'parser'),
          );
          at = DateTime.now();
          replacement = await startIn(
            world,
            coordinator,
            'implementer',
            name: 'parser',
          );
        });

        group('when the replacement start and its printed name are read,', () {
          late ChatItem line;

          setUpAll(() async {
            final path = '${(await scratchFolder()).path}/reuse.jsonl';
            await writeLines(path, [
              _start('replacement', at, name: 'parser'),
              _result(
                'replacement',
                'started parser, chat ${replacement.chatId}',
              ),
            ]);
            await world.labelSession(
              coordinator.agent.id,
              sessionId: 'reuse',
              path: path,
            );
            line = (await world.streams.page(
              coordinator.chatId,
            )).items.singleWhere((item) => item.id == 'replacement');
          });

          test('then the start links to the replacement chat.', () {
            expect(line.toChatId, replacement.chatId);
          });
        });
      },
    );

    group(
      'Given an unresolved second implementer start after a transcript with thirty-three completed starts,',
      () {
        late ChatWorld world;
        late Teammate coordinator;
        late Teammate second;
        late String currentPath;
        late List<ChatEvent> events;

        setUpAll(() async {
          world = await teamWorld(builder);
          coordinator = await coordinatorIn(world);
          await startIn(world, coordinator, 'implementer');
          final at = DateTime.now();
          second = await startIn(world, coordinator, 'implementer');
          final folder = await scratchFolder();
          final oldPath = '${folder.path}/older.jsonl';
          currentPath = '${folder.path}/current.jsonl';
          await writeLines(oldPath, [
            for (var i = 0; i < 33; i++) ...[
              _start('old-$i', at.subtract(const Duration(days: 1))),
              _result('old-$i', 'refused: the role was unavailable'),
            ],
          ]);
          await writeLines(currentPath, [_start('pending', at)]);
          await world.labelSession(
            coordinator.agent.id,
            sessionId: 'older',
            path: oldPath,
            at: 1,
          );
          await world.labelSession(
            coordinator.agent.id,
            sessionId: 'current',
            path: currentPath,
            at: 2,
          );
          events = [];
          final watch = world.streams
              .watch(coordinator.chatId)
              .listen(events.add);
          addTearDown(watch.cancel);
          await until(
            () => events.any((event) => event.kind == ChatEventKind.resync),
          );
          await appendLines(currentPath, [
            _message('ready', 'The current transcript is followed'),
          ]);
          await until(
            () => events.any(
              (event) =>
                  event.items?.any((item) => item.id == 'ready') ?? false,
            ),
          );
          await until(
            () =>
                world.list.rows
                    .firstWhere((row) => row.chatId == coordinator.chatId)
                    .latestMessage ==
                'The current transcript is followed',
          );
        });

        group(
          'when the page reads that history before the pending result arrives,',
          () {
            late List<int?> corrected;
            late int? pageTarget;

            setUpAll(() async {
              final page = await world.streams.page(coordinator.chatId);
              pageTarget = page.items
                  .singleWhere((item) => item.id == 'pending')
                  .toChatId;
              events.clear();
              await appendLines(currentPath, [
                _result(
                  'pending',
                  'started implementer-2, chat ${second.chatId}',
                ),
              ]);
              await until(
                () => events.any(
                  (event) =>
                      event.items?.any((item) => item.id == 'result-pending') ??
                      false,
                ),
              );
              corrected = [
                for (final event in events)
                  for (final item in event.items ?? <ChatItem>[])
                    if (item.id == 'pending') item.toChatId,
              ];
            });

            test(
              'then the displayed start reaches the second implementer once its result arrives.',
              () {
                expect(
                  corrected.isEmpty ? pageTarget : corrected.last,
                  second.chatId,
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
