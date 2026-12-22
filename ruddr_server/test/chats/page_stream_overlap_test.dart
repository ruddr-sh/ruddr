import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod('Page and stream overlap', (sessionBuilder, endpoints) {
    group('Given a working chat with one pending mid-turn message,', () {
      late ChatWorld world;
      late AgentView agent;
      late String path;

      setUpAll(() async {
        world = await ChatWorld.start(
          sessionBuilder,
          typedByRuddr: typedThroughHcIn,
        );
        agent = await world.launch();
        world.terminals.status(agent.id, 'working');
        await until(
          () =>
              world.agents.agents[agent.id]?.status?.state ==
              AgentState.working,
        );
        path = '${(await scratchFolder()).path}/turn.jsonl';
        await writeLines(path, [
          jsonEncode({
            'type': 'user',
            'uuid': 'first',
            'message': {'content': 'Start'},
          }),
          jsonEncode({
            'type': 'queue-operation',
            'operation': 'enqueue',
            'timestamp': '2026-11-07T08:00:00Z',
            'content': 'Continue',
          }),
        ]);
        await world.labelSession(agent.id, sessionId: 'turn', path: path);
        // Held by its chat before it's watched (L508).
        await world.holdsTranscript(agent.chatId, path);
      });

      group(
        'when a subscriber joins and the message and tool result land before its page is read,',
        () {
          late List<ChatEvent> events;
          late ChatPage page;

          setUpAll(() async {
            events = [];
            final subscription = world.streams
                .watch(agent.chatId)
                .listen(events.add);
            addTearDown(subscription.cancel);
            await until(() => events.isNotEmpty);
            await appendLines(path, [
              jsonEncode({'type': 'queue-operation', 'operation': 'dequeue'}),
              jsonEncode({
                'type': 'user',
                'uuid': 'continued',
                'message': {'content': 'Continue'},
              }),
              jsonEncode({
                'type': 'user',
                'uuid': 'result',
                'message': {
                  'content': [
                    {
                      'type': 'tool_result',
                      'tool_use_id': 'call',
                      'content': '${'a' * 4093}😀 tail',
                    },
                  ],
                },
              }),
              jsonEncode({
                'type': 'system',
                'subtype': 'turn_duration',
                'durationMs': 100,
              }),
            ]);
            await until(
              () => events.any(
                (event) => event.kind == ChatEventKind.turnFinished,
              ),
            );
            page = await world.streams.page(agent.chatId);
          });

          test(
            'then resync is first and includes the working status and pending message.',
            () {
              final first = events.first;

              expect(
                (first.kind, first.status?.state),
                (ChatEventKind.resync, AgentState.working),
              );
              expect(first.items!.map((item) => (item.text, item.queued)), [
                ('Continue', true),
              ]);
            },
          );

          test(
            'then the consumed queue item leaves once and its delivered message has one stable id.',
            () {
              expect(
                [for (final event in events) ...?event.removedIds],
                [events.first.items!.single.id],
              );
              final streamed = [
                for (final event in events.skip(1)) ...?event.items,
              ];

              expect(
                streamed
                    .where((item) => item.text == 'Continue')
                    .map((item) => item.id),
                ['continued'],
              );
              expect(
                page.items
                    .where((item) => item.text == 'Continue')
                    .map((item) => item.id),
                ['continued'],
              );
            },
          );

          test(
            'then the page and stream carry identical tool text and truncation on the wire.',
            () {
              final streamed = [
                for (final event in events.skip(1)) ...?event.items,
              ].singleWhere((item) => item.id == 'result');
              final paged = page.items.singleWhere(
                (item) => item.id == 'result',
              );
              final wire =
                  jsonDecode(jsonEncode(streamed.toJsonForProtocol()))
                      as Map<String, dynamic>;
              final decoded = ChatItem.fromJson(wire);

              expect(paged.toJsonForProtocol(), streamed.toJsonForProtocol());
              expect(
                (decoded.id, decoded.text, decoded.truncated),
                ('result', 'a' * 4093, true),
              );
              expect(
                utf8.encode(decoded.text!).length,
                lessThanOrEqualTo(4096),
              );
            },
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
