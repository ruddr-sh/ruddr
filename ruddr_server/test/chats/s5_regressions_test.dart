import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:command_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod('S5 stream and send boundaries', (sessionBuilder, endpoints) {
    List<ChatEvent> collect(Stream<ChatEvent> stream) {
      final events = <ChatEvent>[];
      final subscription = stream.listen(events.add);
      addTearDown(subscription.cancel);
      return events;
    }

    group(
      'Given a watched chat and another transcript with a pending message,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late List<ChatEvent> events;
        late String nextPath;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          final folder = await scratchFolder();
          final firstPath = '${folder.path}/first.jsonl';
          nextPath = '${folder.path}/next.jsonl';
          await writeLines(firstPath, [prompt('old', 'Earlier')]);
          await world.labelSession(agent.id, sessionId: 'old', path: firstPath);
          events = collect(world.streams.watch(agent.chatId));
          await until(() => events.isNotEmpty);
          await writeLines(nextPath, [
            jsonEncode({
              'type': 'queue-operation',
              'operation': 'enqueue',
              'timestamp': '2026-11-07T08:00:00Z',
              'content': 'Still waiting',
            }),
          ]);
        });

        group(
          'when the hook switches to that transcript and another line arrives,',
          () {
            late ChatPage page;

            setUpAll(() async {
              await world.labelSession(
                agent.id,
                sessionId: 'next',
                path: nextPath,
                source: 'resume',
                at: 1794034800000,
              );
              await until(
                () => events.any(
                  (event) => event.kind == ChatEventKind.transcriptSwitched,
                ),
              );
              // The new page finishes after label reconciliation. A subsequent
              // tail read proves the switch has completed before the assertion.
              page = await world.streams.page(agent.chatId);
              await Future<void>.delayed(const Duration(milliseconds: 30));
              await appendLines(nextPath, [
                prompt('after', 'Arrived after switch'),
              ]);
              await until(
                () => events.any(
                  (event) =>
                      event.items?.any((item) => item.id == 'after') ?? false,
                ),
              );
            });

            test(
              'then the pending message is available to the subscriber exactly once.',
              () {
                final queued = [
                  for (final event in events)
                    for (final item in event.items ?? <ChatItem>[])
                      if (item.queued) item.text,
                ];

                expect(page.items.where((item) => item.queued), isEmpty);
                expect(queued, ['Still waiting']);
              },
            );
          },
        );
      },
    );

    group(
      'Given an agent whose first send is refused while its launch settles,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late List<String> accepted;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          accepted = [];
          final normal = world.core.onCall;
          var first = true;
          world.core.onCall = (method, params) {
            if (method != 'terminal.send') return normal(method, params);
            if (first) {
              first = false;
              throw FakeHcError(
                'unavailable',
                'still starting; nothing was typed',
              );
            }
            accepted.add(params['text'] as String);
            return normal(method, params);
          };
        });

        group(
          'when two messages are sent before the first refusal returns,',
          () {
            setUpAll(() async {
              final first = world.agents.send(agent.id, 'First');
              final second = world.agents.send(agent.id, 'Second');
              await Future.wait([first, second]);
              await until(() => world.agents.held(agent.id).isEmpty);
            });

            test('then hc takes both messages in their original order.', () {
              expect(accepted, ['First', 'Second']);
            });
          },
        );
      },
    );

    group('Given a held message whose next successful hc reply will be lost,', () {
      late ChatWorld world;
      late AgentView agent;
      late List<String> accepted;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        agent = await world.launch();
        world.terminals.refuseSend = 'unavailable';
        await world.agents.send(agent.id, 'Run once');
        world.terminals.refuseSend = null;
        accepted = [];
        final normal = world.core.onCall;
        world.core.onCall = (method, params) {
          if (method != 'terminal.send') return normal(method, params);
          accepted.add(params['text'] as String);
          if (accepted.length == 1) {
            world.core.subscribers.single.drop();
            return FakeHcCore.noReply;
          }
          return normal(method, params);
        };
      });

      group(
        'when hc types the message and the connection returns after losing its reply,',
        () {
          setUpAll(() async {
            await until(() => accepted.isNotEmpty);
            await until(
              () =>
                  world.core.connections >= 2 && world.agents.gateway.connected,
            );
            // Five configured retry intervals expose a retry after an ambiguous
            // transport loss; hc already performed the first send.
            await Future<void>.delayed(const Duration(milliseconds: 250));
          });

          test('then hc is not told to type the same message again.', () {
            expect(accepted, ['Run once']);
          });
        },
      );
    });

    group(
      'Given a watched chat and a second known chat,',
      () {
        late ChatWorld world;
        late AgentView first;
        late AgentView second;
        late String path;
        late List<ChatEvent> events;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          first = await world.launch();
          second = await world.launch();
          path = '${(await scratchFolder()).path}/shared.jsonl';
          await writeLines(path, [prompt('before', 'First chat')]);
          await world.labelSession(first.id, sessionId: 'session', path: path);
          events = collect(world.streams.watch(first.chatId));
          await until(() => events.isNotEmpty);
        });

        group(
          'when the reassigned terminal writes to the same transcript path,',
          () {
            late ChatPage secondPage;

            setUpAll(() async {
              final record = world.terminals.records[first.id]!;
              final labels = (record['labels'] as Map).cast<String, String>();
              labels['command.chat'] = '${second.chatId}';
              record['labels'] = labels;
              world.terminals.push(first.id, 'labels', {'labels': labels});
              await until(
                () => world.agents.agents[first.id]?.chatId == second.chatId,
              );
              await appendLines(path, [
                prompt('second-only', 'Second chat only'),
              ]);
              secondPage = await world.streams.page(second.chatId);
              await Future<void>.delayed(const Duration(milliseconds: 150));
            });

            test(
              'then the old chat receives none of the new chat\'s items.',
              () {
                expect(
                  secondPage.items.map((item) => item.id),
                  contains('second-only'),
                );
                expect([
                  for (final event in events)
                    for (final item in event.items ?? <ChatItem>[]) item.id,
                ], isNot(contains('second-only')));
              },
            );
          },
        );
      },
    );

    group(
      'Given a named live chat that switched transcripts while hc was disconnected,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String nextPath;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          final folder = await scratchFolder();
          final firstPath = '${folder.path}/first.jsonl';
          nextPath = '${folder.path}/next.jsonl';
          await world.labelSession(agent.id, sessionId: 'old', path: firstPath);
          await writeLines(firstPath, [
            jsonEncode({'type': 'ai-title', 'aiTitle': 'Old title'}),
            prompt('old', 'Old message'),
          ]);
          await until(
            () => world.list.rows.any(
              (row) => row.chatId == agent.chatId && row.name == 'Old title',
            ),
          );
          await world.core.down();
          await until(() => !world.agents.gateway.connected);
          await writeLines(nextPath, [
            jsonEncode({'type': 'ai-title', 'aiTitle': 'New title'}),
            prompt('new', 'New message', at: '2026-11-07T09:00:00Z'),
          ]);
          final record = world.terminals.records[agent.id]!;
          record['labels'] = {
            ...(record['labels'] as Map).cast<String, String>(),
            'command.session': 'next',
            'command.transcript': nextPath,
            'command.source': 'clear',
            'command.s.next': jsonEncode({
              'path': nextPath,
              'source': 'clear',
              'at': 1794034800000,
            }),
          };
        });

        group(
          'when hc reconnects and the list reads the new transcript\'s end,',
          () {
            late ChatListRow row;

            setUpAll(() async {
              await world.core.restart(
                seq: 0,
                terminals: world.terminals.records.values.toList(),
              );
              await until(
                () => world.list.rows.any(
                  (row) =>
                      row.chatId == agent.chatId &&
                      row.latestMessage == 'New message',
                ),
              );
              row = world.list.rows.singleWhere(
                (row) => row.chatId == agent.chatId,
              );
            });

            test('then the row uses the new transcript\'s latest title.', () {
              expect(
                (row.name, row.latestMessage),
                ('New title', 'New message'),
              );
            });
          },
        );
      },
    );
    group(
      'Given a working chat with an unannounced transcript last written eleven minutes ago,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String path;
        late DateTime writtenAt;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          world.terminals.status(agent.id, 'working');
          await until(
            () => world.list.rows.any(
              (row) =>
                  row.chatId == agent.chatId &&
                  row.status?.state == AgentState.working,
            ),
          );
          path = '${(await scratchFolder()).path}/quiet.jsonl';
          await writeLines(path, [prompt('old', 'An old message')]);
          final file = File(path);
          await file.setLastModified(
            DateTime.now().subtract(const Duration(minutes: 11)),
          );
          writtenAt = (await file.lastModified()).toUtc();
        });

        group(
          'when the hook announces the existing file and its first lines are read,',
          () {
            late ChatListRow row;

            setUpAll(() async {
              await world.labelSession(
                agent.id,
                sessionId: 'quiet',
                path: path,
              );
              await until(
                () => world.list.rows.any(
                  (row) =>
                      row.chatId == agent.chatId &&
                      row.latestMessage == 'An old message' &&
                      row.latestLineAt != null,
                ),
              );
              row = world.list.rows.singleWhere(
                (row) => row.chatId == agent.chatId,
              );
            });

            test(
              'then reading old lines does not make the last write recent.',
              () {
                expect(row.latestLineAt, writtenAt);
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

String prompt(String id, String text, {String at = '2026-11-07T08:00:00Z'}) =>
    jsonEncode({
      'type': 'user',
      'uuid': id,
      'timestamp': at,
      'message': {'content': text},
    });
