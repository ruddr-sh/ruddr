import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/handover_fixtures.dart' show moveTo, newTranscript;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show fixtureLines;
import 'support/routine_world.dart';

/// A routine whose runs each start the chat fresh, as its agent set it with
/// `--fresh` (S705; routines.md, *A run*; schedules/p2 A): the chat starts
/// fresh by Start fresh's own path, its line in the thread, then the run
/// opens the new session, after what the chat is at and a message of yours
/// that waits, once for each run it owes, through restarts and pauses. Where
/// a fresh start would end what the agent left running, its run goes on in
/// the conversation, and says why.
void main() {
  // Thursday, and the Sundays after it.
  final thursday = DateTime.utc(2026, 12, 24, 9);
  final sunday = DateTime.utc(2026, 12, 27, 10);
  final nextSunday = DateTime.utc(2027, 1, 3, 10);

  withServerpod(
    'A routine that starts its chat fresh',
    (builder, _) {
      group(
        'Given a chat at rest after a turn, its "The numbers" set to start fresh on Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s705-rest');
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            await world.works(chat, 'Fix the header.');
            await world.rests(chat, 'The header is fixed.');
          });

          test(
            'when Sunday comes to 10:00, '
            'then the run goes into a new session alone, and the one before it is typed nothing.',
            () async {
              await world.clockAt(sunday);
              final fresh = await world.fresh(chat, 's705-rest-2');
              await world.runsCome(fresh.agentId, 1);

              expect(
                [
                  world.chats.typedInto(chat.agentId),
                  [
                    for (final run in world.runsInto(fresh.agentId))
                      (run.name, run.instructions),
                  ],
                  world.chats
                      .runsOf(chat.chatId)
                      .last
                      .contains(
                        '--resume',
                      ),
                ],
                [
                  isEmpty,
                  [('The numbers', 'Read the numbers.')],
                  false,
                ],
              );
            },
          );

          test(
            'when Sunday comes to 10:00 and its agent takes the run, '
            'then the thread reads what came before, that it started fresh, and the run\'s line.',
            () async {
              await world.clockAt(sunday);
              final fresh = await world.fresh(chat, 's705-rest-3');
              await world.runsCome(fresh.agentId, 1);
              await world.answers(fresh, 'The numbers are up.');
              final page = await world.chats.transcripts.page(chat.chatId);

              expect(
                [
                  for (final item in page.items)
                    if (item.kind != ChatItemKind.routine)
                      (item.kind, item.routine?.name ?? item.text),
                ],
                [
                  (ChatItemKind.userText, 'Fix the header.'),
                  (ChatItemKind.assistantText, 'The header is fixed.'),
                  (ChatItemKind.startedFresh, null),
                  (ChatItemKind.routineRun, 'The numbers'),
                  (ChatItemKind.assistantText, 'The numbers are up.'),
                ],
              );
            },
          );

          test(
            'when Sunday comes to 10:00, and the next one does with the first\'s turn over, '
            'then each run opened a session of its own.',
            () async {
              await world.clockAt(sunday);
              final first = await world.fresh(chat, 's705-rest-4');
              await world.runsCome(first.agentId, 1);
              await world.given(first);
              await world.answers(first, 'The numbers are up.');
              await world.clockAt(nextSunday);
              final second = await world.fresh(first, 's705-rest-5');
              await world.runsCome(second.agentId, 1);

              expect(
                [
                  world.freshesOf(chat),
                  world.runsInto(first.agentId).length,
                  world.runsInto(second.agentId).length,
                ],
                [2, 1, 1],
              );
            },
          );

          test(
            'when Sunday comes to 10:00, you write "Skip the taxes." as it starts fresh, and its new session is up once your message waits for it, '
            'then your message goes in first, and the run after it, the chat started fresh once.',
            () async {
              await world.clockAt(sunday);
              await until(
                () => world.chats.runsOf(chat.chatId).length == 2,
                what: 'its fresh launch',
              );
              // Answered once the server holds it for the new session.
              await world.chats.agents.sendToChat(
                chat.chatId,
                'Skip the taxes.',
              );
              final fresh = await world.fresh(chat, 's705-rest-6');
              await until(
                () => world.chats.typedInto(fresh.agentId).isNotEmpty,
                what: 'your message typed',
              );
              await world.answers(fresh, 'Skipped.');
              await world.runsCome(fresh.agentId, 1);

              expect(
                [
                  world.chats.typedInto(fresh.agentId).first,
                  world.runsInto(fresh.agentId).length,
                  world.freshesOf(chat),
                ],
                ['Skip the taxes.', 1, 1],
              );
            },
          );

          test(
            'when you turn it off and on again, and Sunday comes to 10:00, '
            'then its run opens a new session.',
            () async {
              final id = world.times.asked.keys.single;
              await world.routines.setActive(id, false);
              await world.routines.setActive(id, true);
              await world.clockAt(sunday);
              final fresh = await world.fresh(chat, 's705-rest-7');
              await world.runsCome(fresh.agentId, 1);

              expect(world.freshesOf(chat), 1);
            },
          );

          test(
            'when its agent sets it again without it, and Sunday comes to 10:00, '
            'then its run goes on in the conversation.',
            () async {
              await world.routines.set(
                chat.token,
                'The numbers',
                '0 10 * * 0',
                'Read the numbers.',
              );
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);

              expect(
                [world.runsInto(chat.agentId).length, world.freshesOf(chat)],
                [1, 0],
              );
            },
          );

          test(
            'when you move it to Codex, and Sunday comes to 10:00, '
            'then Codex starts fresh, and its new session takes the run.',
            () async {
              final path = await newTranscript('s705-codex');
              final codex = await moveTo(
                world.chats,
                chat.chatId,
                left: world.chats.agentOf(chat.chatId)!,
                kind: AgentKind.codex,
                message: 'Look again.',
                session: 's705-codex',
                path: path,
              );
              await world.clockAt(sunday);
              final fresh = await world.fresh(
                chat.as(codex.id),
                's705-codex-2',
              );
              await world.runsCome(fresh.agentId, 1);

              expect(
                [
                  world.runsInto(codex.id).length,
                  world.chats.agentOf(chat.chatId)!.kind,
                  world.freshesOf(chat),
                ],
                [0, AgentKind.codex, 1],
              );
            },
          );

          test(
            'when Sunday comes to 10:00, hc refuses to launch it fresh, and you resume it once hc takes it, '
            'then it started fresh once, and its new session takes the run.',
            () async {
              world.chats.terminals.refuseRun = 'spawn_failed';
              await world.clockAt(sunday);
              await world.paused(chat.chatId);
              await until(
                () => world.chats.runsOf(chat.chatId).length == 3,
                what: 'its fresh launch refused, and its one more try',
              );
              await world.paused(chat.chatId);
              world.chats.terminals.refuseRun = null;
              await world.chats.agents.resume(chat.chatId);
              final fresh = await world.fresh(chat, 's705-refused');
              await world.runsCome(fresh.agentId, 1);

              expect(
                [world.freshesOf(chat), world.runsInto(fresh.agentId).length],
                [1, 1],
              );
            },
          );
        },
      );

      group(
        'Given a chat at work on your message, its "The numbers" set to start fresh on Sundays at 10:00, and Sunday come to 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s705-work');
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            await world.works(chat, 'Fix the header.');
            await world.clockAt(sunday);
          });

          test(
            'when the server stops before that turn ends, '
            'then the chat stands on its session, started fresh by nothing.',
            () async {
              // Closed once every look at what it's owed is done.
              await world.chats.decisions!.close();

              expect(
                (
                  world.chats.agentOf(chat.chatId)?.id,
                  world.chats.agents.recordOf(chat.chatId)!.choices.fresh,
                  world.runsInto(chat.agentId).length,
                ),
                (chat.agentId, false, 0),
              );
            },
          );

          test(
            'when its turn ends at 10:20, '
            'then it starts fresh, and its new session takes the run, due at 10:00.',
            () async {
              await world.clockAt(DateTime.utc(2026, 12, 27, 10, 20));
              await world.rests(chat, 'The header is fixed.');
              final fresh = await world.fresh(chat, 's705-work-2');
              await world.runsCome(fresh.agentId, 1);

              expect(
                [for (final run in world.runsInto(fresh.agentId)) run.dueAt],
                [sunday],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest whose last turn left "npm run dev" running, its "The numbers" set to start fresh on Sundays at 10:00, and Sunday come to 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s705-command');
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            await world.leavesRunning(chat, 'dev', command: 'npm run dev');
            await world.clockAt(sunday);
          });

          test(
            'when its agent is typed the run, '
            'then it goes on in the conversation, told which command a fresh start would end, and what lets the next one start fresh.',
            () async {
              await world.runsCome(chat.agentId, 1);

              expect(
                [world.chats.typedInto(chat.agentId), world.freshesOf(chat)],
                [
                  [
                    '<ruddr-routine name="The numbers" not-fresh="You set '
                        'this routine to start fresh, which would end the '
                        'command you left running, `npm run dev`, so this '
                        'run goes on in the conversation. Stop what you no '
                        'longer need, and the next run starts fresh.">\n'
                        'Read the numbers.\n'
                        '</ruddr-routine>',
                  ],
                  0,
                ],
              );
            },
          );

          test(
            'when its agent takes the run and stops the command, and the next Sunday comes to 10:00, '
            'then that Sunday\'s run opens a new session.',
            () async {
              await world.runsCome(chat.agentId, 1);
              await world.given(chat);
              await world.answers(chat, 'The numbers are up.');
              await world.commandEnds(chat, 'dev');
              await world.clockAt(nextSunday);
              final fresh = await world.fresh(chat, 's705-command-2');
              await world.runsCome(fresh.agentId, 1);

              expect(
                [world.runsInto(chat.agentId).length, world.freshesOf(chat)],
                [1, 1],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest that set a wake of its own to come, its "The numbers" set to start fresh on Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s705-wake');
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            await world.setsWake(chat, 'wake');
          });

          test(
            'when Sunday comes to 10:00, '
            'then its run goes on in the conversation, told of the wake.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);

              expect(
                [
                  world.chats
                      .typedInto(chat.agentId)
                      .single
                      .contains('which would end the wake you set, so'),
                  world.freshesOf(chat),
                ],
                [true, 0],
              );
            },
          );
        },
      );

      group(
        'Given a Codex at rest whose last turn left `sleep 30; echo finished > done.txt` running (its kit\'s cell_left_running.jsonl), its "The numbers" set to start fresh on Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s705-cell', kind: AgentKind.codex);
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            final leftRunning = fixtureLines('codex/cell_left_running.jsonl');
            await world.recordedLines(chat, [
              for (final line in [16, 18, 24, 26, 32]) leftRunning[line - 1],
            ]);
            await world.chats.agents.until(
              chat.chatId,
              (record) =>
                  record.settled && (record.liveTerminal?.holdsLaunch ?? false),
              timeout: const Duration(seconds: 30),
            );
          });

          test(
            'when Sunday comes to 10:00, '
            'then its run goes on in the conversation, told of that command.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);

              expect(
                [
                  world.chats
                      .typedInto(chat.agentId)
                      .single
                      .contains('`sleep 30; echo finished &gt; done.txt`'),
                  world.freshesOf(chat),
                ],
                [true, 0],
              );
            },
          );
        },
      );

      group(
        'Given a chat you just wrote "Fix the header." to, not yet taken, its "The numbers" set to start fresh on Sundays at 10:00, and Sunday come to 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s705-yours');
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            await world.chats.agents.sendToChat(chat.chatId, 'Fix the header.');
            await world.clockAt(sunday);
          });

          test(
            'when its agent takes your message and ends its turn, '
            'then the session you wrote to took it alone, and a new one takes the run.',
            () async {
              await world.answers(chat, 'The header is fixed.');
              final fresh = await world.fresh(chat, 's705-yours-2');
              await world.runsCome(fresh.agentId, 1);

              expect(
                [
                  world.chats.typedInto(chat.agentId),
                  world.runsInto(fresh.agentId).length,
                ],
                [
                  ['Fix the header.'],
                  1,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat you paused, its "The numbers" set to start fresh on Sundays at 10:00, and two Sundays gone by,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s705-paused');
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            await world.chats.pauses.pause(chat.chatId);
            await world.paused(chat.chatId);
            await world.clockAt(sunday);
            await world.clockAt(nextSunday);
          });

          test(
            'when you resume it on Monday at 9:00, '
            'then it starts fresh once, for one run, due the latest of the two.',
            () async {
              await world.clockAt(DateTime.utc(2027, 1, 4, 9));
              await world.chats.agents.resume(chat.chatId);
              final back = await world.back(chat);
              final fresh = await world.fresh(back, 's705-paused-2');
              await world.runsCome(fresh.agentId, 1);
              await world.given(fresh);
              await world.answers(fresh, 'The numbers are up.');

              expect(
                [
                  world.runsInto(back.agentId).length,
                  [for (final run in world.runsInto(fresh.agentId)) run.dueAt],
                  world.freshesOf(chat),
                ],
                [
                  0,
                  [nextSunday],
                  1,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest, its "The numbers" set to start fresh on Sundays at 10:00, its terminal ended by a restart of this PC,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            final before = await RoutineWorld.start(builder, now: thursday);
            chat = await before.chat('s705-restart');
            await before.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            await before.works(chat, 'Fix the header.');
            await before.rests(chat, 'The header is fixed.');
            await before.chats.close();
            before.chats.terminals.finishedAway(
              chat.agentId,
              reason: 'stopped_by_restart',
            );
            world = await RoutineWorld.start(
              builder,
              now: DateTime.utc(2026, 12, 28, 9),
              after: before,
            );
          });

          test(
            'when the server is back on Monday at 9:00, Sunday\'s 10:00 gone by, '
            'then the chat resumes and starts fresh once, for that run.',
            () async {
              await world.chats.list.readLoss(chat.chatId);
              final back = await world.back(chat);
              final fresh = await world.fresh(back, 's705-restart-2');
              await world.runsCome(fresh.agentId, 1);
              await world.given(fresh);
              await world.answers(fresh, 'The numbers are up.');

              expect(
                [
                  world.runsInto(back.agentId).length,
                  [for (final run in world.runsInto(fresh.agentId)) run.dueAt],
                  world.freshesOf(chat),
                ],
                [
                  0,
                  [sunday],
                  1,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat that started fresh for Sunday\'s 10:00 run of "The numbers", and the server stopped before the run went in,',
        () {
          late RoutineWorld before;
          late RoutineChat chat;

          setUp(() async {
            before = await RoutineWorld.start(builder, now: thursday);
            chat = await before.chat('s705-between');
            await before.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            await before.clockAt(sunday);
            await until(
              () => before.freshesOf(chat) == 1,
              what: 'its start fresh',
            );
            await before.chats.close();
          });

          test(
            'when the server starts a minute on, and the new session is ready, '
            'then it takes the run, the chat started fresh no second time.',
            () async {
              final after = await RoutineWorld.start(
                builder,
                now: sunday.add(const Duration(minutes: 1)),
                after: before,
              );
              final fresh = await after.fresh(chat, 's705-between-2');
              await after.runsCome(fresh.agentId, 1);

              expect(after.freshesOf(chat), 1);
            },
          );
        },
      );

      group(
        'Given a Codex you started fresh, which named no session since, its "The numbers" set to start fresh on Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;
          late AgentView codex;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s705-unnamed', kind: AgentKind.codex);
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );
            codex = await world.chats.agents.startFresh(chat.chatId);
            await world.chats.status(codex.id, 'idle');
            await world.chats.agents.until(
              chat.chatId,
              (record) => record.stand is m.Running && record.settled,
              timeout: const Duration(seconds: 30),
            );
          });

          test(
            'when Sunday comes to 10:00, '
            'then that session takes the run, as nothing was said in it.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(codex.id, 1);

              expect(world.freshesOf(chat), 1);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
