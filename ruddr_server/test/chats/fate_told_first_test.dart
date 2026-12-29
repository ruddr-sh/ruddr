import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart' show TailLoopStop;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart' show FakeHcError;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../threads/support/thread_world.dart';
import '../transcripts/support/goal_lines.dart' show claudeCronCarry;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show
        claudeCronDeleteCall,
        claudeCronDeleted,
        claudeOwnCommand,
        claudePrompt;
import 'support/held_sessions.dart';
import 'support/sends.dart' show writeLines;

/// What the server says next never lags behind the fate it just told of a
/// message of yours (S781): its record is written a moment before the
/// server's memory has it, and a fate asked in between is the record's. Each
/// test holds that moment: the write is in the database, and its answer yet
/// to reach the server.
void main() {
  withServerpod(
    'A fate told before the server\'s memory has it',
    (builder, _) {
      /// Launches Claude in [world], idle, its transcript named [session]
      /// holding [lines]; returns it and its transcript's path (mechanics
      /// only).
      Future<(AgentView, String)> idleWith(
        ChatWorld world,
        String session,
        List<String> lines,
      ) async {
        final agent = await world.launch();
        final path = await world.recordFor(agent, lines, session: session);
        world.terminals.status(agent.id, 'idle');
        await until(
          () =>
              world.agents.recordOf(agent.chatId)?.liveTerminal?.status ==
              AgentState.idle,
          what: 'its terminal idle',
        );
        return (agent, path);
      }

      /// Holds in [sessions] the answer of the write that leaves the send
      /// [sendId] typed (mechanics only).
      void holdTyped(HeldSessions sessions, String sendId) =>
          sessions.holdOnceWritten((session) async {
            final row = await SentMessage.db.findFirstRow(
              session,
              where: (t) => t.sendId.equals(sendId),
            );
            return row?.typedItem != null;
          });

      group(
        'Given an idle Claude chat, your "Fix the parser" sent to it with the id app-1, its line written as "line-1", and the write that keeps it typed done, its answer yet to reach the server,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            final sessions = HeldSessions(builder);
            world = await ChatWorld.start(
              builder,
              agentSessions: sessions.call,
            );
            addTearDown(sessions.release);
            final (chat, path) = await idleWith(world, 'told-first-1', []);
            agent = chat;
            await world.agents.sendToChat(
              agent.chatId,
              'Fix the parser',
              sendId: 'app-1',
            );
            holdTyped(sessions, 'app-1');
            await writeLines(path, [
              claudePrompt('line-1', 'Fix the parser', DateTime.now()),
            ]);
            await untilDone(sessions.held, 'its send written typed');
          });

          group('when the app asks its fate, and reads the newest page,', () {
            late SendFate fate;
            late List<ChatItem> items;

            setUpAll(() async {
              fate = await world.agents.sendOnce.fateOf('app-1');
              items = (await world.streams.page(agent.chatId)).items;
            });

            test('then its fate is typed, as "line-1".', () {
              expect(
                (fate.kind, fate.chatItemId),
                (SendFateKind.typed, 'line-1'),
              );
            });

            test('then that line carries app-1.', () {
              expect(
                items.singleWhere((item) => item.id == 'line-1').sendId,
                'app-1',
              );
            });
          });
        },
      );

      group(
        'Given an idle Claude chat, your "/context" sent to it with the id app-2, which it ran itself on a line that draws nothing (S752), and the write that keeps it typed done, its answer yet to reach the server,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            final sessions = HeldSessions(builder);
            world = await ChatWorld.start(
              builder,
              agentSessions: sessions.call,
              recordedLines: (chatId) => world.agents.sentLinesOf(chatId),
            );
            addTearDown(sessions.release);
            final (chat, path) = await idleWith(world, 'told-first-6', []);
            agent = chat;
            await world.agents.sendToChat(
              agent.chatId,
              '/context',
              sendId: 'app-2',
            );
            holdTyped(sessions, 'app-2');
            await writeLines(path, [
              claudeOwnCommand('ran-1', 'context', DateTime.now()),
            ]);
            await untilDone(sessions.held, 'its send written typed');
          });

          group('when the app asks its fate, and reads the newest page,', () {
            late SendFate fate;
            late List<ChatItem> items;

            setUpAll(() async {
              fate = await world.agents.sendOnce.fateOf('app-2');
              items = (await world.streams.page(agent.chatId)).items;
            });

            test('then its fate is typed.', () {
              expect(fate.kind, SendFateKind.typed);
            });

            test('then that page holds "/context" once, as your app-2.', () {
              expect(
                [
                  for (final item in items)
                    if (item.kind == ChatItemKind.userText)
                      (item.id, item.text, item.sendId),
                ],
                [(fate.chatItemId, '/context', 'app-2')],
              );
            });
          });
        },
      );

      group(
        'Given an idle Claude chat running a loop, your Stop of it sent with the id stop-1, its line and Claude\'s CronDelete after it read, and the write that keeps your Stop typed done, its answer yet to reach the server,',
        () {
          late ChatWorld world;
          late AgentView agent;

          setUpAll(() async {
            const stop = 'Stop the loop "Check the nightly build".';
            final sessions = HeldSessions(builder);
            world = await ChatWorld.start(
              builder,
              agentSessions: sessions.call,
            );
            addTearDown(sessions.release);
            final (chat, path) = await idleWith(world, 'told-first-2', [
              claudeCronCarry(
                'carry-1',
                DateTime.now().toUtc().subtract(const Duration(minutes: 1)),
                taskId: '4f2a9c10',
                cron: '*/5 * * * *',
                prompt: 'Check the nightly build',
              ),
            ]);
            agent = chat;
            await world.agents.sendToChat(
              agent.chatId,
              stop,
              sendId: 'stop-1',
              stopsLoop: true,
            );
            holdTyped(sessions, 'stop-1');
            final loopStop = world.list.tailEvents.firstWhere(
              (told) => told.event is TailLoopStop,
            );
            final at = DateTime.now().toUtc();
            await writeLines(path, [
              claudePrompt('line-stop-1', stop, at),
              claudeCronDeleteCall('d1', '4f2a9c10', at),
              claudeCronDeleted('d1', '4f2a9c10', at),
            ]);
            await untilDone(sessions.held, 'its send written typed');
            await untilDone(loopStop, 'the loop\'s stop read');
          });

          group('when the app asks its fate, and reads the newest page,', () {
            late List<ChatItem> items;

            setUpAll(() async {
              await world.agents.sendOnce.fateOf('stop-1');
              items = (await world.streams.page(agent.chatId)).items;
            });

            test('then your Stop draws no message of yours.', () {
              expect(
                items.where((item) => item.id == 'line-stop-1'),
                isEmpty,
              );
            });

            test('then the loop\'s stop is by you, with your Stop\'s id.', () {
              final stopped = items.singleWhere(
                (item) => item.goalLine?.step == GoalStep.stopped,
              );

              expect(
                (stopped.goalLine?.by, stopped.sendId),
                (GoalActor.you, 'stop-1'),
              );
            });
          });
        },
      );

      group(
        'Given an idle Claude chat with your thread "Release notes", your reply "Add the fixes" in it sent with the id reply-1 and kept typed, its line "line-reply-1", and the thread\'s own write of that line held,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late ChatThread thread;

          setUpAll(() async {
            final threads = HeldSessions(builder);
            world = await ThreadWorld.start(
              builder,
              threadSessions: threads.call,
            );
            addTearDown(threads.release);
            chat = await world.claudeChat(session: 'told-first-4');
            thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await world.threads.write(
              thread.id!,
              'Add the fixes',
              sendId: 'reply-1',
            );
            threads.hold();
            await writeLines(chat.path, [
              claudePrompt(
                'line-reply-1',
                '[thread t1 · Release notes] Add the fixes',
                DateTime.now(),
              ),
            ]);
            await untilDone(threads.held, 'the thread\'s write of the line');
            await until(() async {
              final row = await SentMessage.db.findFirstRow(
                builder.build(),
                where: (t) => t.sendId.equals('reply-1'),
              );
              return row?.typedItem != null;
            }, what: 'your reply kept typed');
          });

          group(
            'when the app asks its fate, and reads the thread\'s newest page and the chat\'s,',
            () {
              late SendFate fate;
              late List<ChatItem> inThread;
              late List<ChatItem> inChat;

              setUpAll(() async {
                fate = await world.chats.agents.sendOnce.fateOf('reply-1');
                inThread = await world.threadItems(thread.id!);
                inChat = await world.chatItems(chat);
              });

              test('then its fate is typed, as "line-reply-1".', () {
                expect(
                  (fate.kind, fate.chatItemId),
                  (SendFateKind.typed, 'line-reply-1'),
                );
              });

              test('then the thread holds that line, with reply-1.', () {
                expect(
                  inThread.map((item) => (item.id, item.sendId)),
                  [('line-reply-1', 'reply-1')],
                );
              });

              test('then the chat leaves that line to its thread.', () {
                expect(
                  inChat.where((item) => item.id == 'line-reply-1'),
                  isEmpty,
                );
              });
            },
          );
        },
      );

      group(
        'Given an idle Claude chat, the app\'s start of its thread "Release notes" with the id start-1 refused by hc, and the write that takes the thread back done, its answer yet to reach the server,',
        () {
          late ThreadWorld world;
          late ThreadChat chat;
          late HeldSessions agents;
          late HeldSessions threads;

          setUp(() async {
            agents = HeldSessions(builder);
            threads = HeldSessions(builder);
            world = await ThreadWorld.start(
              builder,
              agentSessions: agents.call,
              threadSessions: threads.call,
            );
            addTearDown(threads.release);
            addTearDown(agents.release);
            chat = await world.claudeChat(session: 'told-first-3');
            world.chats.terminals.answeringSend = (_, _) {
              threads.hold(answers: true);
              throw FakeHcError('finished', 't1 has finished');
            };
            final start = world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
              sendId: 'start-1',
            );
            addTearDown(() async {
              threads.release();
              await expectLater(start, throwsA(isA<AgentException>()));
            });
            start.ignore();
            await untilDone(threads.held, 'the thread taken back');
          });

          test(
            'when the app asks the start\'s fate, and that answer comes, '
            'then the chat lists no thread by the time its fate is told, refused.',
            () async {
              agents.hold(answers: true);
              final told = world.chats.agents.sendOnce
                  .fateOf('start-1')
                  .then(
                    (fate) => (
                      fate.kind,
                      world.threads.threadsOf(chat.chatId).length,
                    ),
                  );
              // Its record is read as the write left it.
              await untilDone(agents.held, 'its record read');
              agents.release();
              await pumpEventQueue();
              threads.release();

              expect(await told, (SendFateKind.refused, 0));
            },
          );
        },
      );

      group(
        'Given an idle Claude chat, the app\'s start of its thread "Release notes" with the id start-2 refused by hc, its fate asked before that was over, and its second start with that id refused too, the write that takes the thread back done, its answer yet to reach the server,',
        () {
          late HeldSessions readAgain;
          late HeldSessions secondBack;
          late Future<(SendFateKind, int)> told;

          setUp(() async {
            final firstBack = HeldSessions(builder);
            secondBack = HeldSessions(builder);
            final firstRead = HeldSessions(builder)..hold(answers: true);
            readAgain = HeldSessions(builder)..hold();
            var starts = 0;
            var reads = 0;
            const fate = #fate;
            final world = await ThreadWorld.start(
              builder,
              agentSessions: <T>(action) => switch (Zone.current[fate]) {
                true => (reads++ == 0 ? firstRead : readAgain).call(action),
                _ => action(builder.build()),
              },
              threadSessions: <T>(action) =>
                  (starts < 2 ? firstBack : secondBack).call(action),
            );
            for (final held in [firstRead, readAgain, firstBack, secondBack]) {
              addTearDown(held.release);
            }
            final chat = await world.claudeChat(session: 'told-first-5');
            world.chats.terminals.answeringSend = (_, _) {
              (++starts < 2 ? firstBack : secondBack).hold(answers: true);
              throw FakeHcError('finished', 't1 has finished');
            };
            Future<void> start() => expectLater(
              world.threads.begin(
                chat.chatId,
                'Shall the notes list the fixes?',
                topic: 'Release notes',
                sendId: 'start-2',
              ),
              throwsA(isA<AgentException>()),
            );

            final first = start();
            await untilDone(firstBack.held, 'the first thread taken back');
            told =
                runZoned(
                  () => world.chats.agents.sendOnce.fateOf('start-2'),
                  zoneValues: {fate: true},
                ).then(
                  (fate) => (
                    fate.kind,
                    world.threads.threadsOf(chat.chatId).length,
                  ),
                );
            await untilDone(firstRead.held, 'its record read');
            firstRead.release();
            await pumpEventQueue();
            final second = start();
            addTearDown(() async {
              secondBack.release();
              await second;
            });
            firstBack.release();
            await first;
            await untilDone(readAgain.held, 'its record to read again');
            await untilDone(secondBack.held, 'the second thread taken back');
          });

          test(
            'when its record is read again, and that answer comes, '
            'then the chat lists no thread by the time its fate is told, refused.',
            () async {
              readAgain.release();
              await until(() => readAgain.running == 0, what: 'it read');
              await pumpEventQueue();
              secondBack.release();

              expect(await told, (SendFateKind.refused, 0));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
