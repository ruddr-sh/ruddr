import 'dart:async';

import 'package:command_server/src/generated/protocol.dart';
import 'package:command_server/src/services.dart';
import 'package:command_server/src/transcripts/claude_adapter.dart';
import 'package:command_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod('Chat pages and streams', (sessionBuilder, endpoints) {
    /// [stream]'s events as they come, cancelled after the test or group.
    List<ChatEvent> collect(Stream<ChatEvent> stream) {
      final events = <ChatEvent>[];
      final subscription = stream.listen(events.add);
      addTearDown(subscription.cancel);
      return events;
    }

    List<ChatItem> itemsIn(List<ChatEvent> events) => [
      for (final event in events)
        if (event.kind == ChatEventKind.items) ...?event.items,
    ];

    group(
      'Given a chat whose idle Claude agent has written half of the main probe transcript,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late List<String> rest;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.status(agent.id, 'idle');
          await until(
            () =>
                world.agents.agents[agent.id]?.status?.state == AgentState.idle,
          );
          path = '${(await scratchFolder()).path}/s-1.jsonl';
          final lines = fixtureLines('claude/main.jsonl');
          await writeLines(path, lines.take(lines.length ~/ 2));
          rest = lines.skip(lines.length ~/ 2).toList();
          await world.labelSession(agent.id, sessionId: 's-1', path: path);
        });

        group('when the chat is watched and the agent writes the rest,', () {
          late List<ChatEvent> events;

          setUpAll(() async {
            events = collect(world.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
            await appendLines(path, rest);
            final turns = [
              for (final line in rest) const ClaudeAdapter().parse(line),
            ].whereType<TurnFinished>().length;
            await until(
              () =>
                  events
                      .where((e) => e.kind == ChatEventKind.turnFinished)
                      .length ==
                  turns,
            );
          });

          test(
            'then the first event is a resync with the agent\'s status and nothing queued.',
            () {
              final resync = events.first;

              expect(
                (resync.kind, resync.status?.state, resync.items?.length),
                (ChatEventKind.resync, AgentState.idle, 0),
              );
            },
          );

          test(
            'then the items of what it wrote come in order, with the ids pages give them.',
            () {
              expect(
                [
                  for (final item in itemsIn(events))
                    if (!item.queued) item.id,
                ],
                [
                  for (final line in rest)
                    if (const ClaudeAdapter().parse(line) case ItemEntry(
                      :final item,
                    ))
                      item.id,
                ],
              );
            },
          );

          test(
            'then each message arrives as queued and leaves on consumption.',
            () {
              final queued = [
                for (final item in itemsIn(events))
                  if (item.queued) item.id,
              ];

              expect(queued, isNotEmpty);
              expect(
                [
                  for (final event in events) ...?event.removedIds,
                ],
                queued,
              );
            },
          );

          test('then each turn it finished comes with its duration.', () {
            expect(
              [
                for (final event in events)
                  if (event.kind == ChatEventKind.turnFinished)
                    event.duration?.inMilliseconds,
              ],
              [
                for (final line in rest)
                  if (const ClaudeAdapter().parse(line) case TurnFinished(
                    :final duration,
                  ))
                    duration?.inMilliseconds,
              ],
            );
          });
        });
      },
    );

    group('Given a watched chat whose agent is idle,', () {
      late ChatWorld world;
      late AgentView agent;
      late List<ChatEvent> events;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.status(agent.id, 'idle');
        await until(
          () => world.agents.agents[agent.id]?.status?.state == AgentState.idle,
        );
        events = collect(world.streams.watch(agent.chatId));
        await until(() => events.isNotEmpty);
      });

      test(
        'when the agent reports working, '
        'then a status event says so.',
        () async {
          world.terminals.status(agent.id, 'working');
          await until(
            () => events.any((event) => event.kind == ChatEventKind.status),
          );

          expect(
            events
                .where((event) => event.kind == ChatEventKind.status)
                .map((event) => event.status?.state),
            [AgentState.working],
          );
        },
      );
    });

    group(
      'Given a chat whose agent works on its launch task, which hc will not type into yet, and a message sent to it,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.refuseSend = 'unavailable';
          await world.agents.send(agent.id, 'Then check the docs');
        });

        group('when the chat is watched and hc takes the message,', () {
          late List<ChatEvent> events;

          setUpAll(() async {
            events = collect(world.streams.watch(agent.chatId));
            await until(() => events.isNotEmpty);
            world.terminals.refuseSend = null;
            await until(
              () =>
                  events.any((event) => event.removedIds?.isNotEmpty ?? false),
            );
          });

          test('then the resync holds the message, queued.', () {
            expect(
              [
                for (final item in events.first.items!)
                  (item.text, item.queued),
              ],
              [('Then check the docs', true)],
            );
          });

          test('then the queued message goes once hc took it.', () {
            expect(
              [for (final event in events) ...?event.removedIds],
              [events.first.items!.single.id],
            );
          });
        });
      },
    );

    group(
      'Given a watched chat with its first transcript path labelled,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late List<ChatEvent> events;
        late String folder;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          folder = (await scratchFolder()).path;
          await world.labelSession(
            agent.id,
            sessionId: 's-1',
            path: '$folder/s-1.jsonl',
          );
          events = collect(world.streams.watch(agent.chatId));
          await until(() => events.isNotEmpty);
        });

        test(
          'when /clear starts a new transcript and the agent writes it, '
          'then the stream announces the switch before the new transcript\'s items.',
          () async {
            await world.labelSession(
              agent.id,
              sessionId: 's-2',
              path: '$folder/s-2.jsonl',
              source: 'clear',
              at: 1794034800000,
            );
            await writeLines(
              '$folder/s-2.jsonl',
              fixtureLines('claude/cleared.jsonl'),
            );
            await until(() => itemsIn(events).length == 2);

            expect(
              [
                for (final event in events.skip(1))
                  if (event.kind == ChatEventKind.transcriptSwitched)
                    'switched'
                  else if (event.kind == ChatEventKind.items)
                    for (final item in event.items!) item.text,
              ],
              ['switched', 'Reply with one word: cleared.', 'cleared.'],
            );
          },
        );
      },
    );

    group('Given the chat services with one launched chat,', () {
      late ChatWorld world;
      late AgentView agent;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        CommandServices.chats = world.streams;
        addTearDown(() => CommandServices.chats = null);
      });

      test(
        'when a chat this server doesn\'t have is watched, '
        'then it is refused as not found.',
        () {
          expect(
            () => world.streams.watch(999999),
            throwsA(
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.notFound,
              ),
            ),
          );
        },
      );

      test(
        'when a page is asked for with a cursor the server didn\'t make, '
        'then it is refused as invalid.',
        () async {
          await expectLater(
            world.streams.page(agent.chatId, before: 'nonsense'),
            throwsA(
              isA<AgentException>().having(
                (e) => e.kind,
                'kind',
                AgentErrorKind.invalid,
              ),
            ),
          );
        },
      );

      test(
        'when the chat is watched through the endpoint, '
        'then its first event is a resync.',
        () async {
          final first = await endpoints.chat
              .watch(sessionBuilder, agent.chatId)
              .first
              .timeout(const Duration(seconds: 5));

          expect(first.kind, ChatEventKind.resync);
        },
      );

      test(
        'when its newest page is asked for through the endpoint before its agent wrote anything, '
        'then it is empty and at the chat\'s start.',
        () async {
          final page = await endpoints.chat.page(sessionBuilder, agent.chatId);

          expect(page.items, isEmpty);
          expect(page.before, isNull);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
