import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import '../support/sessions.dart';

void main() {
  withServerpod('The rail\'s rows', (sessionBuilder, endpoints) {
    /// [stream]'s events as they come, cancelled after the test or group.
    List<ChatListEvent> collect(Stream<ChatListEvent> stream) {
      final events = <ChatListEvent>[];
      final subscription = stream.listen(events.add);
      addTearDown(subscription.cancel);
      return events;
    }

    /// The row of [chatId] as the events last told it.
    ChatListRow? rowIn(List<ChatListEvent> events, int chatId) {
      ChatListRow? row;
      for (final event in events) {
        for (final candidate in [...?event.rows, ?event.row]) {
          if (candidate.chatId == chatId) row = candidate;
        }
      }
      return row;
    }

    group(
      'Given an ended Claude chat whose agent wrote the main probe transcript and cleared into a second,',
      () {
        late Chat chat;
        late String folder;
        late ChatWorld world;

        setUpAll(() async {
          folder = (await scratchFolder()).path;
          await File(fixture('claude/main.jsonl')).copy('$folder/s-1.jsonl');
          await File(
            fixture('claude/cleared.jsonl'),
          ).copy('$folder/s-2.jsonl');
          final session = sessionBuilder.build();
          chat = await Chat.db.insertRow(
            session,
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: '/work/demo',
                createdAt: DateTime.utc(2026, 11, 7, 6),
              ),
              AgentColumns(
                hcAddress: 't90',
                endedAt: DateTime.utc(2026, 11, 7, 7),
              ),
            ),
          );
          for (final (id, at) in [
            ('s-1', DateTime.utc(2026, 11, 7, 6, 58)),
            ('s-2', DateTime.utc(2026, 11, 7, 6, 59)),
          ]) {
            await ChatTranscript.db.insertRow(
              session,
              ChatTranscript(
                chatId: chat.id!,
                sessionId: id,
                path: '$folder/$id.jsonl',
                source: id == 's-1' ? 'startup' : 'clear',
                at: at,
              ),
            );
          }
          world = await ChatWorld.start(sessionBuilder);
        });

        group('when the list is watched,', () {
          late List<ChatListEvent> events;

          setUpAll(() async {
            events = collect(world.list.watchList());
            await until(() => rowIn(events, chat.id!)?.name != null);
          });

          test('then its first event is a snapshot holding the chat.', () {
            expect(
              (
                events.first.kind,
                events.first.rows?.any((row) => row.chatId == chat.id),
              ),
              (ChatListEventKind.snapshot, true),
            );
          });

          test(
            'then the chat\'s row is named by the agent\'s title and shows its latest message with its time.',
            () {
              final row = rowIn(events, chat.id!)!;

              expect(
                (row.name, row.latestMessage, row.latestMessageAt, row.cwd),
                (
                  'Cleared',
                  'cleared.',
                  DateTime.utc(2026, 11, 7, 6, 59, 28, 530),
                  '/work/demo',
                ),
              );
            },
          );

          test(
            'then the row has no agent, nothing running, and its latest line\'s time.',
            () {
              final row = rowIn(events, chat.id!)!;

              expect(
                (row.agentId, row.status, row.runningCommand, row.latestLineAt),
                (
                  null,
                  null,
                  null,
                  toTheSecond(
                    File('$folder/s-2.jsonl').lastModifiedSync().toUtc(),
                  ),
                ),
              );
            },
          );
        });
      },
    );

    group('Given a watched list and a live Claude agent,', () {
      late ChatWorld world;
      late AgentView agent;
      late List<ChatListEvent> events;
      late String path;

      setUp(() async {
        world = await ChatWorld.start(sessionBuilder);
        events = collect(world.list.watchList());
        await until(() => events.isNotEmpty);
        agent = await world.launch();
        path = '${(await scratchFolder()).path}/s-1.jsonl';
        await world.labelSession(agent.id, sessionId: 's-1', path: path);
        await until(() => rowIn(events, agent.chatId)?.agentId == agent.id);
      });

      test('when its launch announcement is read, '
          'then its row was added.', () {
        expect(
          events
              .where((event) => event.kind == ChatListEventKind.added)
              .map((event) => (event.row?.chatId, event.row?.cwd)),
          [(agent.chatId, agent.cwd)],
        );
      });

      group('when it reports working,', () {
        setUp(() async {
          world.terminals.status(agent.id, 'working');
          await until(
            () =>
                rowIn(events, agent.chatId)?.status?.state ==
                AgentState.working,
          );
        });

        test('then its row shows it working.', () {
          expect(
            rowIn(events, agent.chatId)!.status?.state,
            AgentState.working,
          );
        });
      });

      group(
        'when it writes the main probe transcript up to its first tool call,',
        () {
          late ChatListRow row;

          setUp(() async {
            final lines = fixtureLines('claude/main.jsonl');
            final call = lines.indexWhere((l) => l.contains('"tool_use"'));
            await writeLines(path, lines.take(call + 1));
            await until(
              () => rowIn(events, agent.chatId)?.runningCommand != null,
            );
            row = rowIn(events, agent.chatId)!;
          });

          test('then its row shows the running command since its start.', () {
            expect(
              (row.runningCommand, row.runningSince),
              (
                'List files in command_server/hooks',
                DateTime.utc(2026, 11, 7, 6, 58, 38, 122),
              ),
            );
          });

          test('then its row shows your message, the latest one.', () {
            expect(
              row.latestMessage,
              'Run `ls command_server/hooks` with the Bash tool, then reply '
              'with how many files it lists.',
            );
          });

          test('then its row holds the transcript\'s last-write time.', () {
            expect(row.latestLineAt, isNotNull);
          });

          group('and its result arrives before the turn ends,', () {
            late ChatListRow afterResult;

            setUp(() async {
              final lines = fixtureLines('claude/main.jsonl');
              final call = lines.indexWhere((l) => l.contains('"tool_use"'));
              final result = lines.indexWhere(
                (l) => l.contains('"tool_result"'),
              );
              await appendLines(path, lines.sublist(call + 1, result + 1));
              await until(
                () => rowIn(events, agent.chatId)?.runningCommand == null,
              );
              afterResult = rowIn(events, agent.chatId)!;
            });

            test('then nothing runs once the call\'s result came.', () {
              expect(
                (afterResult.runningCommand, afterResult.runningSince),
                (null, null),
              );
            });

            group('and the remaining lines arrive,', () {
              late ChatListRow after;

              setUp(() async {
                final lines = fixtureLines('claude/main.jsonl');
                final result = lines.indexWhere(
                  (l) => l.contains('"tool_result"'),
                );
                await appendLines(path, lines.skip(result + 1));
                await until(
                  () => rowIn(events, agent.chatId)?.latestMessage == 'after',
                );
                after = rowIn(events, agent.chatId)!;
              });

              test('then its row is named by the agent\'s title.', () {
                expect(after.name, 'command_server/hooks directory listing');
              });
            });
          });
        },
      );
    });

    group('Given a watched list,', () {
      late ChatWorld world;
      late List<ChatListEvent> events;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        events = collect(world.list.watchList());
        await until(() => events.isNotEmpty);
      });

      test(
        'when a Claude agent is launched and, before it reports any status, its hook labels a transcript that already holds its first prompt, '
        'then its row shows that prompt as its latest message.',
        () async {
          final agent = await world.launch();
          final path = '${(await scratchFolder()).path}/s-1.jsonl';
          final lines = fixtureLines('claude/main.jsonl');
          final prompt = lines.indexWhere((l) => l.contains('"Run `ls'));
          await writeLines(path, lines.take(prompt + 1));
          await world.labelSession(agent.id, sessionId: 's-1', path: path);
          await until(
            () => rowIn(events, agent.chatId)?.latestMessage != null,
          );

          expect(
            rowIn(events, agent.chatId)!.latestMessage,
            'Run `ls command_server/hooks` with the Bash tool, then reply '
            'with how many files it lists.',
          );
        },
      );
    });

    group('Given two chats, the second launched later,', () {
      late ChatWorld world;
      late AgentView first;
      late AgentView second;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        RuddrServices.chatList = world.list;
        addTearDown(() => RuddrServices.chatList = null);
        first = await world.launch();
        await Future<void>.delayed(const Duration(milliseconds: 20));
        second = await world.launch();
      });

      test(
        'when the list is watched through the endpoint, '
        'then its snapshot lists the newer chat first.',
        () async {
          final snapshot = await endpoints.chats
              .watchList(asOwner(sessionBuilder))
              .first
              .timeout(hangAfter);
          final ids = [for (final row in snapshot.rows!) row.chatId];

          expect(
            (
              snapshot.kind,
              ids.indexOf(second.chatId) < ids.indexOf(first.chatId),
            ),
            (ChatListEventKind.snapshot, true),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
