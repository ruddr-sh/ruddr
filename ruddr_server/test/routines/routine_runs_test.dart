import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/killed_server.dart';
import 'support/routine_world.dart';

/// A routine's runs (S682; routines.md, *A run*): each of its times gives
/// its agent the instructions whole, in a message of their own, once, when
/// it rests, however many times came meanwhile, through a restart and a
/// clock that steps back. An archived chat's stop, and count on from its
/// Reopen.
void main() {
  // Thursday, and the Sundays after it.
  final thursday = DateTime.utc(2026, 12, 24, 9);
  final sunday = DateTime.utc(2026, 12, 27, 10);
  final nextSunday = DateTime.utc(2027, 1, 3, 10);

  withServerpod(
    'A routine\'s runs',
    (builder, _) {
      group(
        'Given a chat at rest whose agent set "The week\'s posts" for Sundays at 10:00, "Write the week\'s posts.",',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-rest');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
          });

          test(
            'when Sunday comes to 10:00, '
            'then its agent is typed the instructions, the routine named, with no word of being late.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);

              expect(world.runsInto(chat.agentId), [
                (
                  name: 'The week\'s posts',
                  instructions: 'Write the week\'s posts.',
                  dueAt: null,
                ),
              ]);
            },
          );

          test(
            'when Sunday comes to 10:00 and its agent takes the run, '
            'then the run\'s line stands in the thread, before what its agent says.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);
              await world.answers(chat, 'The posts are ready to read.');
              final page = await world.chats.transcripts.page(chat.chatId);

              expect(
                [
                  for (final item in page.items)
                    if (item.kind != ChatItemKind.routine)
                      (item.kind, item.routine?.name ?? item.text),
                ],
                [
                  (ChatItemKind.routineRun, 'The week\'s posts'),
                  (ChatItemKind.assistantText, 'The posts are ready to read.'),
                ],
              );
            },
          );

          test(
            'when Sunday comes to 10:00, then the next one does, its agent done with the first, '
            'then it is typed a run at each.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);
              await world.given(chat);
              await world.answers(chat, 'The posts are ready to read.');
              await world.clockAt(nextSunday);
              await world.runsCome(chat.agentId, 2);

              expect(world.runsInto(chat.agentId), hasLength(2));
            },
          );

          test(
            'when Sunday comes to 10:00, the clock steps back 2.4 seconds and comes to 10:00 again, '
            'then the run it is typed next is its other routine\'s, "The numbers", at 11:00.',
            () async {
              await world.routines.set(
                chat.token,
                'The numbers',
                '0 11 * * 0',
                'Read the numbers.',
              );
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);
              await world.given(chat);
              await world.answers(chat, 'The posts are ready to read.');
              await world.clockAt(
                sunday.subtract(const Duration(milliseconds: 2400)),
              );
              await world.clockAt(DateTime.utc(2026, 12, 27, 11));
              await world.runsCome(chat.agentId, 2);

              expect(
                [for (final run in world.runsInto(chat.agentId)) run.name],
                ['The week\'s posts', 'The numbers'],
              );
            },
          );

          test(
            'when Sunday\'s 10:00 is told on a clock that stepped back 2.4 seconds just then, '
            'then it is typed the run, and the next is a week on.',
            () async {
              final routineId = world.times.asked.keys.single;
              await world.clockAt(
                sunday.subtract(const Duration(milliseconds: 2400)),
              );
              await world.routines.timeCame(routineId, sunday);
              await world.runsCome(chat.agentId, 1);

              expect(world.times.asked, {routineId: nextSunday});
            },
          );

          test(
            'when Sunday comes to 10:00, the server is killed right after hc typed the run, before it marked it given, and it starts again, its agent takes the run, and its other routine, "The numbers", comes at 11:00, '
            'then the run went in once, and the next it is typed is "The numbers" (S853).',
            () async {
              await world.routines.set(
                chat.token,
                'The numbers',
                '0 11 * * 0',
                'Read the numbers.',
              );
              final killed = KilledServer.atNextTyping(
                world.chats.core,
                builder.build,
                typed: true,
              );
              await world.clockAt(sunday);
              await untilDone(killed.killed, 'the server to be killed');
              await world.chats.close();
              await killed.restore();
              final again = await RoutineWorld.start(
                builder,
                now: sunday.add(const Duration(minutes: 1)),
                after: world,
              );
              await until(
                () => again.chats.agentOf(chat.chatId) != null,
                what: 'its agent in the new server\'s fleet',
              );
              await again.answers(chat, 'The posts are ready to read.');
              await again.clockAt(DateTime.utc(2026, 12, 27, 11));
              await again.runsCome(chat.agentId, 2);

              expect(
                [for (final run in again.runsInto(chat.agentId)) run.name],
                ['The week\'s posts', 'The numbers'],
              );
            },
          );

          test(
            'when it is archived, '
            'then its time is asked for no more.',
            () async {
              await world.chats.pauses.archive(chat.chatId);
              await until(
                () => world.times.asked.isEmpty,
                what: 'its time asked for no more',
              );

              expect(world.times.asked, isEmpty);
            },
          );

          test(
            'when it is archived over Sunday, reopened on Monday, and the next Sunday comes to 10:00, '
            'then the run it is typed first is that Sunday\'s, on its time.',
            () async {
              await world.chats.pauses.archive(chat.chatId);
              await world.paused(chat.chatId);
              await world.clockAt(DateTime.utc(2026, 12, 28, 9));
              await world.chats.pauses.reopen(chat.chatId);
              await until(
                () => world.times.asked.isNotEmpty,
                what: 'its next time asked for',
              );
              final back = world.chats.agentOf(chat.chatId)!;
              await world.chats.status(back.id, 'idle');
              await world.clockAt(nextSunday);
              await world.runsCome(back.id, 1);

              expect(
                [for (final run in world.runsInto(back.id)) run.dueAt],
                [null],
              );
            },
          );
        },
      );

      group(
        'Given a chat at work on your message whose agent set "The week\'s posts" for Sundays at 10:00, and Sunday come to 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-work');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.works(chat, 'Fix the header.');
            await world.clockAt(sunday);
          });

          test(
            'when the server stops before that turn ends, '
            'then no run went into it.',
            () async {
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

          test(
            'when its turn ends at 10:20, '
            'then it is typed the run, which says when it was due.',
            () async {
              await world.clockAt(DateTime.utc(2026, 12, 27, 10, 20));
              await world.rests(chat, 'The header is fixed.');
              await world.runsCome(chat.agentId, 1);

              expect(
                [for (final run in world.runsInto(chat.agentId)) run.dueAt],
                [sunday],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest whose agent set "The week\'s posts" and "The numbers", both for Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-two');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
            );
          });

          test(
            'when Sunday comes to 10:00 and it works on the first, '
            'then the second waits.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);
              await world.given(chat);
              await world.works(
                chat,
                world.chats.typedInto(chat.agentId).last,
              );

              expect(
                [for (final run in world.runsInto(chat.agentId)) run.name],
                ['The week\'s posts'],
              );
            },
          );

          test(
            'when Sunday comes to 10:00 and it ends the first, '
            'then the second opens its next turn.',
            () async {
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);
              await world.given(chat);
              await world.answers(chat, 'The posts are ready to read.');
              await world.runsCome(chat.agentId, 2);

              expect(
                [for (final run in world.runsInto(chat.agentId)) run.name],
                ['The week\'s posts', 'The numbers'],
              );
            },
          );
        },
      );

      group(
        'Given a chat at rest whose agent set "The inbox" for every day at 8:00, as the server stopped on Thursday at 9:00,',
        () {
          late RoutineWorld before;
          late RoutineChat chat;

          setUp(() async {
            before = await RoutineWorld.start(builder, now: thursday);
            chat = await before.chat('s682-down');
            await before.routines.set(
              chat.token,
              'The inbox',
              '0 8 * * *',
              'Read the inbox.',
            );
            await before.chats.close();
          });

          test(
            'when the server starts on Saturday at 9:30, two of its times gone by, '
            'then its agent is typed one run, due that morning, and the next is Sunday\'s.',
            () async {
              final after = await RoutineWorld.start(
                builder,
                now: DateTime.utc(2026, 12, 26, 9, 30),
                after: before,
              );
              await after.runsCome(chat.agentId, 1);
              await after.given(chat);
              await after.answers(chat, 'Two letters.');

              expect(
                [
                  [
                    for (final run in after.runsInto(chat.agentId)) run.dueAt,
                  ],
                  after.times.asked.values,
                ],
                [
                  [DateTime.utc(2026, 12, 26, 8)],
                  [DateTime.utc(2026, 12, 27, 8)],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat at work whose agent set "The week\'s posts" for Sundays at 10:00, Sunday come to 10:00, and the server stopped before its turn ended,',
        () {
          late RoutineWorld before;
          late RoutineChat chat;

          setUp(() async {
            before = await RoutineWorld.start(builder, now: thursday);
            chat = await before.chat('s682-between');
            await before.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await before.works(chat, 'Fix the header.');
            await before.clockAt(sunday);
            await before.chats.close();
          });

          test(
            'when the server starts a minute on and the turn ends, '
            'then its agent is typed the run once.',
            () async {
              final after = await RoutineWorld.start(
                builder,
                now: sunday.add(const Duration(minutes: 1)),
                after: before,
              );
              await after.rests(chat, 'The header is fixed.');
              await after.runsCome(chat.agentId, 1);
              await after.given(chat);
              await after.answers(chat, 'The posts are ready to read.');

              expect(after.runsInto(chat.agentId), hasLength(1));
            },
          );
        },
      );

      group(
        'Given a chat whose agent took Sunday\'s 10:00 run of "The week\'s posts" and has "The numbers" at 11:00, and the server stopped,',
        () {
          late RoutineWorld before;
          late RoutineChat chat;

          setUp(() async {
            before = await RoutineWorld.start(builder, now: thursday);
            chat = await before.chat('s682-took');
            await before.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await before.routines.set(
              chat.token,
              'The numbers',
              '0 11 * * 0',
              'Read the numbers.',
            );
            await before.clockAt(sunday);
            await before.runsCome(chat.agentId, 1);
            await before.given(chat);
            await before.answers(chat, 'The posts are ready to read.');
            await before.chats.close();
          });

          test(
            'when the server starts on a clock 2.4 seconds before 10:00, which comes to 10:00 again and to 11:00, '
            'then the run it is typed next is its other routine\'s, "The numbers", at 11:00.',
            () async {
              final after = await RoutineWorld.start(
                builder,
                now: sunday.subtract(const Duration(milliseconds: 2400)),
                after: before,
              );
              await after.clockAt(sunday);
              await after.clockAt(DateTime.utc(2026, 12, 27, 11));
              await after.runsCome(chat.agentId, 2);

              expect(
                [for (final run in after.runsInto(chat.agentId)) run.name],
                ['The week\'s posts', 'The numbers'],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
