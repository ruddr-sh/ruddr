import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/thread_world.dart';

DateTime at(int minute) => DateTime.utc(2026, 11, 14, 9, minute);

/// A chat's row says whether it has threads and how many wait on you, as
/// its Threads door counts them (S377; navigation.md, One door per kind):
/// the door stands on them until the chat's own stream brings its
/// threads, as Pages' stands on the row's artifacts, so a chat opened on a
/// fresh connection has its doors whole from its first frame. A thread
/// waits on you once you wrote in it and its agent's word, unread, is its
/// last. Each row is read as the list's stream tells it to the app: its
/// snapshot, and each change after it.
void main() {
  withServerpod(
    'A chat\'s row says how its threads stand',
    (builder, _) {
      group('Given a Claude chat with no thread, and the app watching the list,', () {
        late ThreadWorld world;
        late ThreadChat chat;
        late List<ChatListRow> told;
        var clock = at(0);

        /// Waits until the list has told the app its row as the server
        /// has it now (mechanics only).
        Future<void> toldAsItStands() => until(
          () =>
              told.isNotEmpty &&
              jsonEncode(told.last.toJson()) ==
                  jsonEncode(world.chats.list.rowOf(chat.chatId)!.toJson()),
          what: 'the list told its row as it stands',
        );

        /// Its row's threads, as the list last told it: whether it has
        /// any, and how many wait on you.
        (bool?, int?) threadsOnItsRow() =>
            (told.last.hasThreads, told.last.threadsWaiting);

        setUp(() async {
          clock = at(0);
          world = await ThreadWorld.start(builder, now: () => clock);
          chat = await world.claudeChat();
          told = [];
          final watching = world.chats.list.watchList().listen((event) {
            final row = switch (event.kind) {
              ChatListEventKind.snapshot =>
                event.rows
                    ?.where((row) => row.chatId == chat.chatId)
                    .firstOrNull,
              _ => event.row?.chatId == chat.chatId ? event.row : null,
            };
            if (row != null) told.add(row);
          });
          addTearDown(watching.cancel);
          await toldAsItStands();
        });

        test(
          'when the server lists it, '
          'then its row has no thread, and none waits on you.',
          () {
            expect(threadsOnItsRow(), (false, 0));
          },
        );

        test(
          'when you start "Release notes" at 09:00, '
          'then its row has a thread, and none waits on you.',
          () async {
            await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );

            await toldAsItStands();

            expect(threadsOnItsRow(), (true, 0));
          },
        );

        test(
          'when its agent opens "Parser" at 09:05, '
          'then its row has a thread, and none waits on you, as you wrote nothing in it.',
          () async {
            clock = at(5);
            await world.threads.open(chat.token, 'Parser', 'It is done.');

            await toldAsItStands();

            expect(threadsOnItsRow(), (true, 0));
          },
        );

        test(
          'when you start "Release notes" and "Parser" at 09:00, and its agent replies in both at 09:10, '
          'then its row has threads, and two wait on you.',
          () async {
            await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            await world.threads.begin(
              chat.chatId,
              'Is the parser done?',
              topic: 'Parser',
            );
            clock = at(10);
            await world.threads.reply(chat.token, 't1', 'Fixed are listed.');
            await world.threads.reply(chat.token, 't2', 'It is.');

            await toldAsItStands();

            expect(threadsOnItsRow(), (true, 2));
          },
        );

        test(
          'when you start "Release notes" at 09:00, its agent replies "Fixed are listed." at 09:10, and you read it at 09:11, '
          'then its row has a thread, and none waits on you.',
          () async {
            final thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            clock = at(10);
            await world.threads.reply(chat.token, 't1', 'Fixed are listed.');
            clock = at(11);
            await world.threads.read(thread.id!);

            await toldAsItStands();

            expect(threadsOnItsRow(), (true, 0));
          },
        );

        test(
          'when you start "Release notes" at 09:00, its agent replies "Fixed are listed." at 09:10, and you resolve it at 09:11, '
          'then its row still has the thread, and none waits on you.',
          () async {
            final thread = await world.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            clock = at(10);
            await world.threads.reply(chat.token, 't1', 'Fixed are listed.');
            clock = at(11);
            await world.threads.resolve(thread.id!);

            await toldAsItStands();

            expect(threadsOnItsRow(), (true, 0));
          },
        );
      });

      group(
        'Given a Claude chat where you started "Release notes" at 09:00, and its agent replied "Fixed are listed." at 09:10,',
        () {
          late ThreadWorld before;
          late ThreadChat chat;
          var clock = at(0);

          setUp(() async {
            clock = at(0);
            before = await ThreadWorld.start(builder, now: () => clock);
            chat = await before.claudeChat();
            await before.threads.begin(
              chat.chatId,
              'Shall the notes list the fixes?',
              topic: 'Release notes',
            );
            clock = at(10);
            await before.threads.reply(chat.token, 't1', 'Fixed are listed.');
          });

          test(
            'when the server stops and starts again over its data, and the app then watches the list, '
            "then its row in the list's snapshot has a thread, and one waits on you.",
            () async {
              final terminals = before.chats.terminals.records.values.toList();
              await before.chats.close();
              await before.close();
              final after = await ThreadWorld.start(
                builder,
                now: () => clock,
                directory: before.directory,
                hcTerminals: terminals,
              );
              final snapshot = await after.chats.list.watchList().first;

              final row = snapshot.rows!.singleWhere(
                (row) => row.chatId == chat.chatId,
              );
              expect((row.hasThreads, row.threadsWaiting), (true, 1));
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
