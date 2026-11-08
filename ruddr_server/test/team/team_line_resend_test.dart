import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/team_support.dart';

/// A Claude Bash call of [command], with the id [id].
String _bash(String id, String command) => jsonEncode({
  'type': 'assistant',
  'uuid': id,
  'timestamp': DateTime.now().toUtc().toIso8601String(),
  'message': {
    'id': 'message-$id',
    'content': [
      {
        'type': 'tool_use',
        'id': 'call-$id',
        'name': 'Bash',
        'input': {'command': command},
      },
    ],
  },
});

/// What call [id] printed, [output], as Claude records it.
String _printed(String id, String output) => jsonEncode({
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

/// A message of the person's, [text], with the id [id].
String _message(String id, String text) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': DateTime.now().toUtc().toIso8601String(),
  'message': {'content': text},
});

/// The chats the sends' lines [events] brought name, in order.
List<int?> _sendsIn(List<ChatEvent> events) => [
  for (final event in events)
    for (final item in event.items ?? const <ChatItem>[])
      if (item.kind == ChatItemKind.toAgent) item.toChatId,
];

/// A watched chat's team line goes out again once its output comes, and
/// only then (SPEC §20).
void main() {
  withServerpod('A team line sent again', (builder, _) {
    group('Given a coordinator with an implementer and its chat watched,', () {
      late Teammate implementer;
      late String path;
      late List<ChatEvent> events;

      setUpAll(() async {
        final world = await teamWorld(builder);
        final coordinator = await coordinatorIn(world);
        implementer = await startIn(world, coordinator, 'implementer');
        path = '${(await scratchFolder()).path}/watched.jsonl';
        await writeLines(path, []);
        await world.labelSession(
          coordinator.agent.id,
          sessionId: 'watched',
          path: path,
        );
        events = [];
        final watch = world.streams
            .watch(coordinator.chatId)
            .listen(events.add);
        addTearDown(watch.cancel);
        await until(() => events.isNotEmpty);
      });

      group('when its transcript records a send and its output at once,', () {
        late List<int?> sends;

        setUpAll(() async {
          await appendLines(path, [
            _bash('once', "ruddr agent send implementer <<'MD'\nRun it\nMD"),
            _printed('once', 'sent to implementer, chat ${implementer.chatId}'),
            _message('after', 'And then'),
          ]);
          await until(
            () => events.any(
              (event) =>
                  event.items?.any((item) => item.id == 'after') ?? false,
            ),
          );
          sends = _sendsIn(events);
        });

        test('then the stream sends the line once, with its chat.', () {
          expect(sends, [implementer.chatId]);
        });
      });
    });

    group(
      'Given a coordinator with an implementer and a watched send whose output arrived,',
      () {
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          final Teammate implementer;
          final world = await teamWorld(builder);
          final coordinator = await coordinatorIn(world);
          implementer = await startIn(world, coordinator, 'implementer');
          path = '${(await scratchFolder()).path}/watched.jsonl';
          await writeLines(path, []);
          await world.labelSession(
            coordinator.agent.id,
            sessionId: 'watched',
            path: path,
          );
          events = [];
          final watch = world.streams
              .watch(coordinator.chatId)
              .listen(events.add);
          addTearDown(watch.cancel);
          await until(() => events.isNotEmpty);
          await appendLines(path, [
            _bash('sent', "ruddr agent send implementer <<'MD'\nRun it\nMD"),
          ]);
          await until(() => _sendsIn(events).isNotEmpty);
          await appendLines(path, [
            _printed('sent', 'sent to implementer, chat ${implementer.chatId}'),
          ]);
          await until(() => _sendsIn(events).length == 2);
        });

        group('when its transcript records another message,', () {
          late int sends;

          setUpAll(() async {
            await appendLines(path, [_message('later', 'Anything new?')]);
            await until(
              () => events.any(
                (event) =>
                    event.items?.any((item) => item.id == 'later') ?? false,
              ),
            );
            sends = _sendsIn(events).length;
          });

          test('then the stream sends the line no more.', () {
            expect(sends, 2);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
