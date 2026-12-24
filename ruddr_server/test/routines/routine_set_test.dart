import 'package:ruddr_server/src/generated/protocol.dart' show RoutineStep;
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/routine_world.dart';

/// `ruddr routine` (S682; routines.md, *Setting one*): an agent sets, lists,
/// switches and drops its own chat's routines, each call answered in one
/// line, what Ruddr understood.
void main() {
  // Thursday.
  final thursday = DateTime.utc(2026, 12, 24, 9);

  withServerpod(
    'ruddr routine',
    (builder, _) {
      late RoutineWorld world;

      setUp(() async {
        world = await RoutineWorld.start(builder, now: thursday);
      });

      group('Given a chat with no routine, on Thursday 24 December,', () {
        late RoutineChat chat;

        setUp(() async {
          chat = await world.chat('s682-none');
        });

        test(
          'when its agent sets "The week\'s posts" with the cron "0 10 * * 0", '
          'then it reads back Sundays at 10:00, next on the 27th.',
          () async {
            final said = await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );

            expect(
              said,
              'The week\'s posts · Sundays at 10:00, next on 27 December',
            );
          },
        );

        test(
          'when its agent sets "The numbers" to start fresh on Sundays at 10:00, '
          'then it reads back that it starts fresh.',
          () async {
            final said = await world.routines.set(
              chat.token,
              'The numbers',
              '0 10 * * 0',
              'Read the numbers.',
              startsFresh: true,
            );

            expect(
              said,
              'The numbers · Sundays at 10:00, next on 27 December · starts fresh',
            );
          },
        );

        test(
          'when its agent sets "The accounts" with a cron no words fit, "0 9 1 1 *", '
          'then it reads back its next run alone.',
          () async {
            final said = await world.routines.set(
              chat.token,
              'The accounts',
              '0 9 1 1 *',
              'Close the year.',
            );

            expect(said, 'The accounts · next on 1 January at 09:00');
          },
        );

        test(
          'when its agent sets one with the cron "Sundays at 10", '
          'then it is refused, told what a cron reads as.',
          () async {
            final refused = await refusalOf(
              () => world.routines.set(
                chat.token,
                'The week\'s posts',
                'Sundays at 10',
                'Write the week\'s posts.',
              ),
            );

            expect(
              refused,
              'no cron "Sundays at 10": five fields, the minute, the hour, '
              'the day of the month, the month and the day of the week from '
              '0, Sunday, as "0 10 * * 0" for Sundays at 10:00',
            );
          },
        );

        test(
          'when its agent sets one for every half hour, "*/30 * * * *", '
          'then it is refused: that is a loop\'s work.',
          () async {
            final refused = await refusalOf(
              () => world.routines.set(
                chat.token,
                'The queue',
                '*/30 * * * *',
                'Read the queue.',
              ),
            );

            expect(
              refused,
              '"*/30 * * * *" runs again within the hour: a routine\'s runs '
              'are an hour apart or more, and a loop is for minutes',
            );
          },
        );

        test(
          'when its agent sets one for the 31st of February, '
          'then it is refused: it never comes.',
          () async {
            final refused = await refusalOf(
              () => world.routines.set(
                chat.token,
                'Never',
                '0 9 31 2 *',
                'Read nothing.',
              ),
            );

            expect(refused, '"0 9 31 2 *" never comes');
          },
        );

        test(
          'when its agent sets one with blank instructions, '
          'then it is refused, told to give them.',
          () async {
            final refused = await refusalOf(
              () => world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 10 * * 0',
                ' \n',
              ),
            );

            expect(
              refused,
              "give its instructions: routine set \"The week's posts\" --cron \"0 10 * * 0\" <<'MD'",
            );
          },
        );

        test(
          'when its agent lists its routines, '
          'then it is told it has none.',
          () async {
            final said = await world.routines.list(chat.token);

            expect(said, 'no routines set');
          },
        );
      });

      group(
        'Given a chat whose agent set "The week\'s posts" for Sundays at 10:00,',
        () {
          late RoutineChat chat;

          setUp(() async {
            chat = await world.chat('s682-one');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
          });

          test(
            'when its agent sets "the week\'s posts" for Mondays at 8:00, and lists its routines, '
            'then the one it had runs on Mondays, by the name it had.',
            () async {
              await world.routines.set(
                chat.token,
                'the week\'s posts',
                '0 8 * * 1',
                'Write the week\'s posts.',
              );
              final said = await world.routines.list(chat.token);

              expect(
                said,
                'The week\'s posts · Mondays at 08:00, next on 28 December',
              );
            },
          );

          test(
            'when Sunday comes to 10:00, its agent sets it for Mondays at 8:00 before that time is told, and the server stops, '
            'then no run went into it.',
            () async {
              world.clockTo(DateTime.utc(2026, 12, 27, 10));
              await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 8 * * 1',
                'Write the week\'s posts.',
              );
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
            'when its agent sets "The week\'s posts" again with other instructions, and Sunday comes to 10:00, '
            'then it is typed the new ones.',
            () async {
              await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 10 * * 0',
                'Write three posts.',
              );
              await world.clockAt(DateTime.utc(2026, 12, 27, 10));
              await world.runsCome(chat.agentId, 1);

              expect(
                world.runsInto(chat.agentId).single.instructions,
                'Write three posts.',
              );
            },
          );

          test(
            'when its agent turns it off, '
            'then it reads back off.',
            () async {
              final said = await world.routines.turn(
                chat.token,
                'The week\'s posts',
                on: false,
              );

              expect(said, 'The week\'s posts · Sundays at 10:00, off');
            },
          );

          test(
            'when its agent sets "The numbers" to start fresh, turns it off, and lists its routines, '
            'then that one alone says it starts fresh.',
            () async {
              await world.routines.set(
                chat.token,
                'The numbers',
                '0 11 * * 0',
                'Read the numbers.',
                startsFresh: true,
              );
              await world.routines.turn(chat.token, 'The numbers', on: false);
              final said = await world.routines.list(chat.token);

              expect(
                said,
                'The week\'s posts · Sundays at 10:00, next on 27 December\n'
                'The numbers · Sundays at 11:00, off · starts fresh',
              );
            },
          );

          test(
            'when its agent sets it again to start fresh, all else as it was, '
            'then it reads back that it starts fresh, and the thread says it changed.',
            () async {
              final said = await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 10 * * 0',
                'Write the week\'s posts.',
                startsFresh: true,
              );
              final lines = await world.linesOf(chat);

              expect(
                (said, [for (final line in lines) line.step].join(', ')),
                (
                  'The week\'s posts · Sundays at 10:00, next on 27 December '
                      '· starts fresh',
                  '${RoutineStep.wasSet}, ${RoutineStep.changed}',
                ),
              );
            },
          );

          test(
            'when its agent turns it off over Sunday and on again on Monday, '
            'then it runs next on the Sunday after.',
            () async {
              await world.routines.turn(
                chat.token,
                'The week\'s posts',
                on: false,
              );
              await world.clockAt(DateTime.utc(2026, 12, 28, 9));
              final said = await world.routines.turn(
                chat.token,
                'The week\'s posts',
                on: true,
              );

              expect(
                said,
                'The week\'s posts · Sundays at 10:00, next on 3 January',
              );
            },
          );

          test(
            'when its agent turns it off and sets it for Mondays at 8:00, '
            'then it stays off.',
            () async {
              await world.routines.turn(
                chat.token,
                'The week\'s posts',
                on: false,
              );
              final said = await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 8 * * 1',
                'Write the week\'s posts.',
              );

              expect(said, 'The week\'s posts · Mondays at 08:00, off');
            },
          );

          test(
            'when its agent drops it and lists its routines, '
            'then it has none.',
            () async {
              final dropped = await world.routines.drop(
                chat.token,
                'The week\'s posts',
              );
              final said = await world.routines.list(chat.token);

              expect(
                (dropped, said),
                ('The week\'s posts · dropped', 'no routines set'),
              );
            },
          );

          test(
            'when its agent turns "The numbers" off, '
            'then it is refused: it has none of that name.',
            () async {
              final refused = await refusalOf(
                () => world.routines.turn(chat.token, 'The numbers', on: false),
              );

              expect(refused, 'you have no routine "The numbers"');
            },
          );
        },
      );

      group(
        'Given another chat whose agent set "The week\'s posts",',
        () {
          late RoutineChat another;
          late RoutineChat chat;

          setUp(() async {
            another = await world.chat('s682-another');
            await world.routines.set(
              another.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            chat = await world.chat('s682-mine');
          });

          test(
            'when this chat\'s agent drops it by its name, '
            'then it is refused, and the other keeps it.',
            () async {
              final refused = await refusalOf(
                () => world.routines.drop(chat.token, 'The week\'s posts'),
              );
              final theirs = await world.routines.list(another.token);

              expect(
                (refused, theirs),
                (
                  'you have no routine "The week\'s posts"',
                  'The week\'s posts · Sundays at 10:00, next on 27 December',
                ),
              );
            },
          );

          test(
            'when this chat\'s agent sets one of the same name for Mondays, '
            'then each has its own.',
            () async {
              await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 8 * * 1',
                'Write my posts.',
              );
              final theirs = await world.routines.list(another.token);
              final mine = await world.routines.list(chat.token);

              expect(
                (theirs, mine),
                (
                  'The week\'s posts · Sundays at 10:00, next on 27 December',
                  'The week\'s posts · Mondays at 08:00, next on 28 December',
                ),
              );
            },
          );
        },
      );

      test(
        'Given a member of a coordinator\'s team, '
        'when its agent sets one, '
        'then it is refused, told to ask its coordinator.',
        () async {
          final team = await RoutineWorld.start(
            builder,
            now: thursday,
            roles: await teamRoles(),
          );
          final coordinator = await team.chat('s682-lead');
          final token = await team.memberOf(coordinator, name: 'sam');

          final refused = await refusalOf(
            () => team.routines.set(
              token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            ),
          );

          expect(
            refused,
            'a member sets no routine: ask your coordinator, which sets it '
            'in its own chat',
          );
        },
      );

      test(
        'Given a clock an hour ahead of UTC, '
        'when an agent sets one for Sundays at 10:00, '
        'then its next run is that Sunday at 10:00 there.',
        () async {
          final ahead = await RoutineWorld.start(
            builder,
            now: thursday,
            offsetAt: (_) => const Duration(hours: 1),
          );
          final chat = await ahead.chat('s682-zone');

          await ahead.routines.set(
            chat.token,
            'The week\'s posts',
            '0 10 * * 0',
            'Write the week\'s posts.',
          );

          expect(ahead.times.asked.values, [DateTime.utc(2026, 12, 27, 9)]);
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
