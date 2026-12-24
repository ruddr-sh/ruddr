import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show routineRunIn;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudeTurnEnd;
import '../chats/support/pause_chats.dart' show holdNoChat;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/routine_world.dart';

/// A routine whose chat stands paused (S682; routines.md, *A run*): your
/// pause and a limit hold its run until the chat goes on, once, saying when
/// it was due, and one that comes as you pause waits so too (S685). Ruddr's
/// own pause, the weekly one's and a restart's, ends for it, once Pause all
/// stands no more (S696).
void main() {
  // Thursday, and the Sunday after it.
  final thursday = DateTime.utc(2026, 12, 24, 9);
  final sunday = DateTime.utc(2026, 12, 27, 10);

  withServerpod(
    'A paused chat\'s routine',
    (builder, _) {
      group(
        'Given a chat you paused, its "The week\'s posts" set for Sundays at 10:00, and two Sundays gone by,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-yours');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.chats.pauses.pause(chat.chatId);
            await world.paused(chat.chatId);
            await world.clockAt(sunday);
            await world.clockAt(DateTime.utc(2027, 1, 3, 10));
          });

          test(
            'when you resume it on Monday at 9:00, and its agent ends the run it is typed, '
            'then it was typed one, due the latest of the two.',
            () async {
              await world.clockAt(DateTime.utc(2027, 1, 4, 9));
              await world.chats.agents.resume(chat.chatId);
              final back = await world.back(chat);
              await world.runsCome(back.agentId, 1);
              await world.given(back);
              await world.answers(back, 'The posts are ready to read.');

              expect(
                [for (final run in world.runsInto(back.agentId)) run.dueAt],
                [DateTime.utc(2027, 1, 3, 10)],
              );
            },
          );
        },
      );

      group(
        'Given a chat at work whose agent set "The week\'s posts" for Sundays at 10:00, and which you pause in that turn,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s685-pausing');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.works(chat, 'Fix the header.');
            await world.chats.agents.until(
              chat.chatId,
              (record) => record.liveTerminal?.inTurn ?? false,
              timeout: hangAfter,
            );
            await world.chats.pauses.begin(chat.chatId);
          });

          test(
            'when Sunday comes to 10:00, and its turn ends, '
            'then it pauses with no run typed into it (S685).',
            () async {
              await world.clockAt(sunday);
              await appendLines(chat.path, [
                claudeTurnEnd('header', DateTime.now().toUtc()),
              ]);
              await world.paused(chat.chatId);

              expect(world.runsInto(chat.agentId), isEmpty);
            },
          );
        },
      );

      group(
        'Given a chat its limit stopped at work, its "The week\'s posts" set for Sundays at 10:00, and Sunday come to 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-limit');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.works(chat, 'Fix the header.');
            final now = DateTime.now().toUtc();
            await world.chats.agents.turnFailed(
              chat.chatId,
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: now,
                lastAt: now,
                attempt: 0,
                resetsAt: now.add(const Duration(hours: 2)),
              ),
            );
            await world.chats.status(chat.agentId, 'idle');
            await world.clockAt(sunday);
          });

          test(
            'when it goes on after its reset at 11:00, and ends that turn, '
            'then it is typed its run after the turn it went on with, due at 10:00.',
            () async {
              await world.clockAt(DateTime.utc(2026, 12, 27, 11));
              await world.chats.agents.tryAgain(chat.chatId);
              await world.answers(chat, 'The header is fixed.');
              await world.runsCome(chat.agentId, 1);

              expect(
                [
                  for (final text in world.chats.typedInto(chat.agentId))
                    routineRunIn(text)?.dueAt ?? 'goes on',
                ],
                ['goes on', sunday],
              );
            },
          );
        },
      );

      group(
        'Given a chat whose agent set "The numbers" for the 1st of each month at 9:00, and which Ruddr paused after a week without a turn,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            final before = await RoutineWorld.start(builder, now: thursday);
            chat = await before.chat('s682-week');
            await before.routines.set(
              chat.token,
              'The numbers',
              '0 9 1 * *',
              'Read the numbers.',
            );
            await before.works(chat, 'Fix the header.');
            await before.rests(chat, 'The header is fixed.');
            await before.chats.close();
            var ahead = const Duration(days: 8);
            world = await RoutineWorld.start(
              builder,
              now: thursday,
              after: before,
              pausesNow: () => DateTime.now().add(ahead),
            );
            await world.paused(chat.chatId);
            // It ran no turn for 8 days as it paused; what follows is now.
            ahead = Duration.zero;
          });

          test(
            'when the 1st comes to 9:00, '
            'then it resumes and its agent is typed the run.',
            () async {
              await world.clockAt(DateTime.utc(2027, 1, 1, 9));
              final back = await world.back(chat);
              await world.runsCome(back.agentId, 1);

              expect(
                [for (final run in world.runsInto(back.agentId)) run.name],
                ['The numbers'],
              );
            },
          );

          test(
            'when the 1st comes to 9:00 and its agent ends the run, '
            'then it is at rest again, for another week.',
            () async {
              await world.clockAt(DateTime.utc(2027, 1, 1, 9));
              final back = await world.back(chat);
              await world.runsCome(back.agentId, 1);
              await world.given(back);
              await world.answers(back, 'The numbers are up.');
              final record = await world.chats.agents.until(
                chat.chatId,
                (record) => record.settled,
                timeout: const Duration(seconds: 30),
              );

              expect(record?.stand, isA<m.Running>());
            },
          );

          test(
            'when the server stops, the 1st comes to 9:00 meanwhile, and it starts again at 9:30, '
            'then the chat resumes and its agent is typed the run, due at 9:00.',
            () async {
              await world.chats.close();
              final again = await RoutineWorld.start(
                builder,
                now: DateTime.utc(2027, 1, 1, 9, 30),
                after: world,
              );
              final back = await again.back(chat);
              await again.runsCome(back.agentId, 1);

              expect(
                [
                  for (final run in again.runsInto(back.agentId))
                    (run.name, run.dueAt),
                ],
                [('The numbers', DateTime.utc(2027, 1, 1, 9))],
              );
            },
          );

          test(
            'when the server stops with the run of the 1st at 9:00 kept as owed and its chat not woken yet, and starts again at 9:01, '
            'then the chat resumes and its agent is typed the run.',
            () async {
              await world.chats.close();
              final session = builder.build();
              final kept = await Routine.db.findFirstRow(
                session,
                where: (t) => t.chatId.equals(chat.chatId),
              );
              await Routine.db.updateRow(
                session,
                kept!.copyWith(
                  dueAt: DateTime.utc(2027, 1, 1, 9),
                  nextAt: DateTime.utc(2027, 2, 1, 9),
                ),
              );
              final again = await RoutineWorld.start(
                builder,
                now: DateTime.utc(2027, 1, 1, 9, 1),
                after: world,
              );
              final back = await again.back(chat);
              await again.runsCome(back.agentId, 1);

              expect(
                [for (final run in again.runsInto(back.agentId)) run.name],
                ['The numbers'],
              );
            },
          );
        },
      );

      group(
        'Given a chat the weekly pause paused, its "The numbers" set for the 1st of each month at 9:00, and Pause all holding another chat,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            await holdNoChat(builder);
            final before = await RoutineWorld.start(builder, now: thursday);
            chat = await before.chat('s696-weekly');
            await before.routines.set(
              chat.token,
              'The numbers',
              '0 9 1 * *',
              'Read the numbers.',
            );
            await before.works(chat, 'Fix the header.');
            await before.rests(chat, 'The header is fixed.');
            await before.chats.close();
            var ahead = const Duration(days: 8);
            world = await RoutineWorld.start(
              builder,
              now: thursday,
              after: before,
              pausesNow: () => DateTime.now().add(ahead),
            );
            await world.paused(chat.chatId);
            // It ran no turn for 8 days as it paused; what follows is now.
            ahead = Duration.zero;
            final other = await world.chat('s696-other');
            await world.chats.pauses.pauseAll();
            await world.paused(other.chatId);
          });

          test(
            'when the 1st comes to 9:00, and the server stops, '
            'then its chat was never resumed (S696).',
            () async {
              final ran = world.chats.runsOf(chat.chatId).length;
              await world.clockAt(DateTime.utc(2027, 1, 1, 9));
              await world.chats.close();

              expect(world.chats.runsOf(chat.chatId), hasLength(ran));
            },
          );

          test(
            'when the 1st comes to 9:00, and you pull Resume all at 9:30, '
            'then it resumes and its agent is typed the run, due at 9:00 (S696).',
            () async {
              await world.clockAt(DateTime.utc(2027, 1, 1, 9));
              await world.clockAt(DateTime.utc(2027, 1, 1, 9, 30));
              await world.chats.pauses.resumeAll();
              final back = await world.back(chat);
              await world.runsCome(back.agentId, 1);

              expect(
                [
                  for (final run in world.runsInto(back.agentId))
                    (run.name, run.dueAt),
                ],
                [('The numbers', DateTime.utc(2027, 1, 1, 9))],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest whose agent set "The week\'s posts" for Sundays at 10:00, its terminal ended by a restart of this PC,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            final before = await RoutineWorld.start(builder, now: thursday);
            chat = await before.chat('s682-restart');
            await before.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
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
              now: thursday,
              after: before,
            );
            await world.paused(chat.chatId);
          });

          test(
            'when Sunday comes to 10:00, '
            'then it resumes and its agent is typed the run.',
            () async {
              await world.chats.list.readLoss(chat.chatId);
              await world.clockAt(sunday);
              final back = await world.back(chat);
              await world.runsCome(back.agentId, 1);

              expect(
                [for (final run in world.runsInto(back.agentId)) run.name],
                ['The week\'s posts'],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest whose agent set "The week\'s posts" for Sundays at 10:00, its terminal ended by hc\'s restart as the server runs, and its transcript not read yet for a turn the restart cut short,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-unread');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.works(chat, 'Fix the header.');
            await world.rests(chat, 'The header is fixed.');
            await world.chats.agents.until(
              chat.chatId,
              (record) =>
                  record.settled && !(record.liveTerminal?.turnOpen ?? true),
              timeout: const Duration(seconds: 30),
            );
            world.chats.terminals.stoppedByRestart(chat.agentId);
            await world.chats.agents.until(
              chat.chatId,
              (record) =>
                  record.stand is m.Paused &&
                  (record.latestTerminal?.lossUnread ?? false),
              timeout: const Duration(seconds: 30),
            );
          });

          test(
            'when Sunday comes to 10:00, then that read ends, '
            'then it resumes and its agent is typed the run.',
            () async {
              await world.clockAt(sunday);
              await world.chats.list.readLoss(chat.chatId);
              final back = await world.back(chat);
              await world.runsCome(back.agentId, 1);

              expect(
                [for (final run in world.runsInto(back.agentId)) run.name],
                ['The week\'s posts'],
              );
            },
          );
        },
      );

      group(
        'Given a chat its limit stopped, whose tries gave up until you go on, its "The week\'s posts" set for Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-gave-up');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.works(chat, 'Fix the header.');
            final now = DateTime.now().toUtc();
            await world.chats.agents.turnFailed(
              chat.chatId,
              Interruption(
                cause: InterruptionCause.usageLimit,
                since: now,
                lastAt: now,
                attempt: 0,
              ),
            );
            await world.chats.status(chat.agentId, 'idle');
            await world.chats.agents.giveUp(chat.chatId);
            await world.chats.agents.until(
              chat.chatId,
              (record) =>
                  record.stand is m.Stopped &&
                  record.settledWith(held: 0, failed: true),
              timeout: const Duration(seconds: 30),
            );
          });

          test(
            'when Sunday comes to 10:00, and the server stops, '
            'then no run went into it.',
            () async {
              await world.clockAt(sunday);
              // Closed once every look at what it's owed is done.
              await world.chats.decisions!.close();

              expect(
                (
                  world.chats.decisions!.typingInto(chat.chatId),
                  world.runsInto(chat.agentId).length,
                ),
                (false, 0),
              );
            },
          );
        },
      );

      group(
        'Given a chat whose last turn left a command running, its "The week\'s posts" set for Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-shell');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.works(chat, 'Start the preview.');
            await world.rests(chat, 'It runs.');
            world.chats.terminals.status(
              chat.agentId,
              'working',
              msg: '1 shell still running',
            );
            await until(
              () =>
                  world.chats.agents
                      .recordOf(chat.chatId)
                      ?.liveTerminal
                      ?.shells ??
                  false,
              what: 'the command shown running',
            );
          });

          test(
            'when Sunday comes to 10:00, '
            'then its agent is typed the run beside it.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);

              expect(
                [for (final run in world.runsInto(chat.agentId)) run.name],
                ['The week\'s posts'],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
