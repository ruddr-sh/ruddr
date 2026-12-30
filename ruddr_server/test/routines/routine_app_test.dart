import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/routine_world.dart';

/// What the app shows of the routines and does to them (S682; routines.md,
/// *In its chat*, *In its project*, *When its chat goes*): a project's, live;
/// a chat's door from its first; your switch, Delete and its Undo; and a
/// line in the thread for each change, yours and the agent's.
void main() {
  // Thursday, and the Sunday after it.
  final thursday = DateTime.utc(2026, 12, 24, 9);
  final sunday = DateTime.utc(2026, 12, 27, 10);

  withServerpod(
    'The app\'s routines',
    (builder, _) {
      group(
        'Given two projects, each with a chat whose agent set "The week\'s posts" for Sundays at 10:00, and the first watched,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;
          late RoutineChat another;
          late List<RoutinesEvent> told;

          setUp(() async {
            final projects = ProjectService(
              withSession: <T>(action) => action(builder.build()),
            );
            await projects.start();
            world = await RoutineWorld.start(
              builder,
              now: thursday,
              projects: projects,
            );
            chat = await world.chat('s682-first');
            another = await world.chat('s682-second');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            await world.routines.set(
              another.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the other posts.',
            );
            told = await world.watched(
              world.chats.chatOf(chat.chatId).projectId,
            );
          });

          test(
            'when what it was told first is read, '
            'then it is the one of the first\'s chat, with its words, its next run and its instructions.',
            () {
              expect(
                [
                  for (final it in told.single.routines!)
                    (
                      it.chatId,
                      it.name,
                      it.runs,
                      it.nextAt,
                      it.active,
                      it.instructions,
                    ),
                ],
                [
                  (
                    chat.chatId,
                    'The week\'s posts',
                    'Sundays at 10:00',
                    sunday,
                    true,
                    'Write the week\'s posts.',
                  ),
                ],
              );
            },
          );

          test(
            'when what it was told first is read, '
            'then its days and its time of day come apart from its words, for the app to write the hour.',
            () {
              final first = told.single.routines!.single;

              expect((first.days, first.times!.join(' ')), ('Sundays', '600'));
            },
          );

          test(
            'when the second\'s agent turns its off, then you turn the first\'s off, '
            'then it is told that one alone, off, with no next run.',
            () async {
              final id = told.single.routines!.single.id!;
              await world.routines.turn(
                another.token,
                'The week\'s posts',
                on: false,
              );
              await world.routines.setActive(id, false);
              await until(
                () => told.last.routine?.active == false,
                what: 'the switch told',
              );

              expect(
                [
                  for (final event in told.skip(1))
                    (
                      event.kind,
                      event.routine?.id,
                      event.routine?.active,
                      event.routine?.nextAt,
                    ),
                ],
                [(RoutinesEventKind.changed, id, false, null)],
              );
            },
          );

          test(
            'when its agent sets the first\'s again to start fresh, all else as it was, '
            'then it is told it starts fresh now.',
            () async {
              await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 10 * * 0',
                'Write the week\'s posts.',
                startsFresh: true,
              );
              await until(() => told.length > 1, what: 'the change told');

              expect(
                [
                  told.first.routines!.single.startsFresh ?? false,
                  told[1].routine?.startsFresh,
                ],
                [false, true],
              );
            },
          );

          test(
            'when Sunday comes to 10:00, '
            'then it is told its next run, the Sunday after.',
            () async {
              await world.clockAt(sunday);
              await until(() => told.length > 1, what: 'the next run told');

              expect(
                told[1].routine?.nextAt,
                DateTime.utc(2027, 1, 3, 10),
              );
            },
          );

          test(
            'when you archive its chat, '
            'then it is told it went.',
            () async {
              final id = told.single.routines!.single.id!;
              await world.chats.pauses.archive(chat.chatId);
              await until(() => told.length > 1, what: 'the archive told');

              expect(
                (told[1].kind, told[1].routineId),
                (RoutinesEventKind.removed, id),
              );
            },
          );
        },
      );

      group(
        'Given a chat in no project whose agent set "The week\'s posts" for Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUp(() async {
            world = await RoutineWorld.start(builder, now: thursday);
            chat = await world.chat('s682-app');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
          });

          /// The id of its routine.
          Future<int> routineId() async => (await world.watched(
            null,
          )).single.routines!.singleWhere((it) => it.chatId == chat.chatId).id!;

          test(
            'when the routines of no project are watched, '
            'then its is among them.',
            () async {
              final told = await world.watched(null);

              expect(
                [
                  for (final it in told.single.routines!)
                    if (it.chatId == chat.chatId) it.name,
                ],
                ['The week\'s posts'],
              );
            },
          );

          test(
            'when its row is read, '
            'then it has routines.',
            () async {
              await rowRead(
                world.chats.list,
                chat.chatId,
                (row) => row.hasRoutines ?? false,
              );

              expect(
                world.chats.list.rowOf(chat.chatId)?.hasRoutines,
                isTrue,
              );
            },
          );

          test(
            'when you delete it, '
            'then its row has routines no more.',
            () async {
              await rowRead(
                world.chats.list,
                chat.chatId,
                (row) => row.hasRoutines ?? false,
              );
              await world.routines.delete(await routineId());
              await rowRead(
                world.chats.list,
                chat.chatId,
                (row) => !(row.hasRoutines ?? false),
              );

              expect(
                world.chats.list.rowOf(chat.chatId)?.hasRoutines ?? false,
                isFalse,
              );
            },
          );

          test(
            'when you turn it off and on, and its agent sets it for Mondays at 8:00 and drops it, '
            'then its thread says each in a line, whose it was and when it runs.',
            () async {
              final id = await routineId();
              await world.routines.setActive(id, false);
              await world.routines.setActive(id, true);
              await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 8 * * 1',
                'Write the week\'s posts.',
              );
              await world.routines.drop(chat.token, 'The week\'s posts');
              final lines = await world.linesOf(chat);

              expect(
                [for (final it in lines) (it.step, it.by, it.runs)],
                [
                  (RoutineStep.wasSet, GoalActor.agent, 'Sundays at 10:00'),
                  (RoutineStep.turnedOff, GoalActor.you, 'Sundays at 10:00'),
                  (RoutineStep.turnedOn, GoalActor.you, 'Sundays at 10:00'),
                  (RoutineStep.changed, GoalActor.agent, 'Mondays at 08:00'),
                  (RoutineStep.deleted, GoalActor.agent, 'Mondays at 08:00'),
                ],
              );
            },
          );

          test(
            'when its agent sets it again as it is, '
            'then its thread says nothing more.',
            () async {
              await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 10 * * 0',
                'Write the week\'s posts.',
              );
              final lines = await world.linesOf(chat);

              expect(
                [for (final it in lines) it.step],
                [RoutineStep.wasSet],
              );
            },
          );

          test(
            'when you delete it, '
            'then no time of its is asked for.',
            () async {
              await world.routines.delete(await routineId());

              expect(world.times.asked, isEmpty);
            },
          );

          test(
            'when you delete it and undo that, and Sunday comes to 10:00, '
            'then its agent is typed the run.',
            () async {
              final id = await routineId();
              await world.routines.delete(id);
              await world.routines.undelete(id);
              await world.clockAt(sunday);
              await world.runsCome(chat.agentId, 1);

              expect(
                [for (final run in world.runsInto(chat.agentId)) run.name],
                ['The week\'s posts'],
              );
            },
          );

          test(
            'when you delete it and undo that, '
            'then its thread keeps no line of the Delete.',
            () async {
              final id = await routineId();
              await world.routines.delete(id);
              await world.routines.undelete(id);
              final lines = await world.linesOf(chat);

              expect(
                [for (final it in lines) it.step],
                [RoutineStep.wasSet],
              );
            },
          );

          test(
            'when you delete it and undo that, and the server starts again, '
            'then its thread still keeps no line of the Delete.',
            () async {
              final id = await routineId();
              await world.routines.delete(id);
              await world.routines.undelete(id);
              await world.chats.close();
              final after = await RoutineWorld.start(
                builder,
                now: thursday,
                after: world,
              );
              final lines = await after.linesOf(chat);

              expect(
                [for (final it in lines) it.step],
                [RoutineStep.wasSet],
              );
            },
          );

          test(
            'when you delete it, its agent sets another "The week\'s posts", and you undo the Delete, '
            'then the Undo is refused, and the new one stands.',
            () async {
              final id = await routineId();
              await world.routines.delete(id);
              await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 8 * * 1',
                'Write the week\'s posts.',
              );
              final refused = await refusalOf(
                () => world.routines.undelete(id),
              );
              final said = await world.routines.list(chat.token);

              expect(
                (refused, said),
                (
                  'this chat has another routine named "The week\'s posts" now',
                  'The week\'s posts · Mondays at 08:00, next on 28 December',
                ),
              );
            },
          );

          test(
            'when the server starts again, '
            'then its thread and its next run are as they were.',
            () async {
              await world.chats.close();
              final after = await RoutineWorld.start(
                builder,
                now: thursday,
                after: world,
              );
              final lines = await after.linesOf(chat);

              expect(
                [
                  [for (final it in lines) (it.name, it.step)],
                  after.times.asked.values,
                ],
                [
                  [('The week\'s posts', RoutineStep.wasSet)],
                  [sunday],
                ],
              );
            },
          );
        },
      );

      group(
        'Given a PC whose clock stands three hours behind UTC, and a project watched, whose chat\'s agent set "The week\'s posts" for Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;
          late List<RoutinesEvent> told;

          setUp(() async {
            final projects = ProjectService(
              withSession: <T>(action) => action(builder.build()),
            );
            await projects.start();
            world = await RoutineWorld.start(
              builder,
              now: thursday,
              projects: projects,
              offsetAt: (_) => const Duration(hours: -3),
            );
            chat = await world.chat('l700-behind');
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
            told = await world.watched(
              world.chats.chatOf(chat.chatId).projectId,
            );
          });

          test(
            'when what it was told first is read, '
            'then the routine says how far its clock stands from UTC, 180 minutes behind (L700).',
            () {
              expect(told.single.routines!.single.clockOffset, -180);
            },
          );

          test(
            'when its agent sets it again for every two hours, '
            'then the routine names no clock, as its words name no time of day (L700).',
            () async {
              await world.routines.set(
                chat.token,
                'The week\'s posts',
                '0 */2 * * *',
                'Write the week\'s posts.',
              );
              await until(() => told.length > 1, what: 'the change told');

              final set = told[1].routine;
              expect((set?.runs, set?.clockOffset), ('Every 2 hours', null));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
