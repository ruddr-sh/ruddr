import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles;
import 'support/routine_world.dart';

/// The routines that go with a chat as it's deleted, as Delete's question
/// names them (S745; routines.md, *When its chat goes*: "Deleting it deletes
/// them"): its own, though an archived chat's stopped with it, and, a
/// coordinator's, its members'.
void main() {
  // Thursday.
  final thursday = DateTime.utc(2026, 12, 24, 9);

  withServerpod(
    'The routines that go with a chat',
    (builder, _) {
      late RoutineWorld world;

      setUp(() async {
        world = await RoutineWorld.start(
          builder,
          now: thursday,
          roles: await teamRoles(),
        );
      });

      /// The agent of [chat] sets [name], for Sundays at 10:00.
      Future<void> sets(RoutineChat chat, String name) =>
          world.routines.set(chat.token, name, '0 10 * * 0', 'Do it.');

      /// The names of the routines told first to go with chat [chatId].
      Future<List<String>> goingWith(int chatId) async => [
        for (final it in (await world.watchedWith(chatId)).first.routines!)
          it.name,
      ];

      test(
        'Given an archived chat whose agent had set "The week\'s posts", and a chat beside it with "The slow tests", '
        'when what goes with the archived one is read, '
        'then "The week\'s posts" alone does.',
        () async {
          final chat = await world.chat('s745-archived');
          final beside = await world.chat('s745-beside');
          await sets(chat, 'The week\'s posts');
          await sets(beside, 'The slow tests');
          await world.chats.pauses.archive(chat.chatId);

          final names = await goingWith(chat.chatId);

          expect(names, ['The week\'s posts']);
        },
      );

      test(
        'Given an archived chat whose agent had set "The week\'s posts" and "The slow tests", the second off, '
        'when what goes with it is read, '
        'then both do, in the order they were set.',
        () async {
          final chat = await world.chat('s745-two');
          await sets(chat, 'The week\'s posts');
          await sets(chat, 'The slow tests');
          await world.routines.turn(chat.token, 'The slow tests', on: false);
          await world.chats.pauses.archive(chat.chatId);

          final names = await goingWith(chat.chatId);

          expect(names, ['The week\'s posts', 'The slow tests']);
        },
      );

      test(
        'Given an archived chat whose agent had dropped its one routine, '
        'when what goes with it is read, '
        'then nothing does.',
        () async {
          final chat = await world.chat('s745-dropped');
          await sets(chat, 'The week\'s posts');
          await world.routines.drop(chat.token, 'The week\'s posts');
          await world.chats.pauses.archive(chat.chatId);

          final names = await goingWith(chat.chatId);

          expect(names, isEmpty);
        },
      );

      group(
        'Given a coordinator with "The week\'s posts", and its member sam with "The slow tests",',
        () {
          late RoutineChat coordinator;
          late int sam;

          setUp(() async {
            coordinator = await world.chat('s745-lead');
            await sets(coordinator, 'The week\'s posts');
            await world.memberOf(coordinator, name: 'sam');
            sam = world.chats.agents.membersOf(coordinator.chatId).single.id!;
            // A member's agent sets none, so its own is one it had before.
            await Routine.db.insertRow(
              builder.build(),
              Routine(
                chatId: sam,
                name: 'The slow tests',
                instructions: 'Do it.',
                active: true,
                cron: '0 2 * * *',
              ),
            );
            await world.chats.close();
            world = await RoutineWorld.start(
              builder,
              now: thursday,
              after: world,
              roles: await teamRoles(),
            );
          });

          test(
            'when what goes with the coordinator is read, '
            'then both do.',
            () async {
              final names = await goingWith(coordinator.chatId);

              expect(names, ['The week\'s posts', 'The slow tests']);
            },
          );

          test(
            'when what goes with the member is read, '
            'then its own alone does.',
            () async {
              final names = await goingWith(sam);

              expect(names, ['The slow tests']);
            },
          );

          test(
            'when the coordinator is archived, its member with it, and what goes with it is read, '
            'then both do.',
            () async {
              await world.chats.pauses.archive(coordinator.chatId);

              final names = await goingWith(coordinator.chatId);

              expect(names, ['The week\'s posts', 'The slow tests']);
            },
          );

          test(
            'when what goes with the coordinator is followed, and it is deleted, '
            'then each it was told goes.',
            () async {
              final told = await world.watchedWith(coordinator.chatId);
              await ChatDeletes(
                agents: world.chats.agents,
                list: world.chats.list,
                decisions: world.chats.decisions!,
                routines: world.routines,
              ).delete(coordinator.chatId);
              await until(() => told.length > 2, what: 'both told gone');

              expect(
                [
                  for (final event in told.skip(1))
                    (event.kind, event.routineId),
                ],
                [
                  for (final it in told.first.routines!)
                    (RoutinesEventKind.removed, it.id),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a chat with no routine, and another beside it, what goes with the first followed,',
        () {
          late RoutineChat chat;
          late RoutineChat beside;
          late List<RoutinesEvent> told;

          setUp(() async {
            chat = await world.chat('s745-followed');
            beside = await world.chat('s745-other');
            told = await world.watchedWith(chat.chatId);
          });

          test(
            'when the other\'s agent sets "The slow tests", then its own sets "The week\'s posts", '
            'then its own alone is told.',
            () async {
              await sets(beside, 'The slow tests');
              await sets(chat, 'The week\'s posts');
              await until(
                () => told.last.routine?.nextAt != null,
                what: 'its routine told with its next run',
              );

              expect(
                {
                  for (final event in told.skip(1))
                    (event.kind, event.routine?.name),
                },
                {(RoutinesEventKind.changed, 'The week\'s posts')},
              );
            },
          );

          test(
            'when its agent sets "The week\'s posts" and the chat is archived, '
            'then it is told of none that went.',
            () async {
              await sets(chat, 'The week\'s posts');
              await world.chats.pauses.archive(chat.chatId);
              await until(
                () => told.length > 1 && told.last.routine?.nextAt == null,
                what: 'its routine told stopped',
              );

              expect(
                [for (final event in told) event.kind],
                isNot(contains(RoutinesEventKind.removed)),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
