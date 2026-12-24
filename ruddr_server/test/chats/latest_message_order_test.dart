import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod(
    'Which message the rail\'s row shows as its latest',
    (sessionBuilder, _) {
      group(
        'Given a live chat whose row shows its transcript\'s message written at 14:00:03,',
        () {
          late ChatWorld world;
          late AgentView agent;
          late String path;

          ChatListRow row() => world.list.rowOf(agent.chatId)!;

          setUpAll(() async {
            world = await ChatWorld.start(sessionBuilder);
            agent = await world.launch();
            path = '${(await scratchFolder()).path}/live.jsonl';
            await writeLines(path, [
              _user('latest', 'Written at 14:00:03', '14:00:03'),
            ]);
            await world.labelSession(agent.id, sessionId: 'live', path: path);
            await until(() => row().latestMessage == 'Written at 14:00:03');
          });

          group(
            'when its tail tells a line after it dated 14:00:02, the clock stepped back, and after that one dated 14:00:04,',
            () {
              late List<String?> shown;

              setUpAll(() async {
                final changes = [row().latestMessage];
                final watching = world.list.changes.listen((event) {
                  if (event.row case final changed?
                      when changed.chatId == agent.chatId) {
                    changes.add(changed.latestMessage);
                  }
                });
                addTearDown(watching.cancel);
                final told = world.list.tailEvents
                    .where(
                      (told) =>
                          told.chatId == agent.chatId &&
                          told.event is TailItems &&
                          (told.event as TailItems).items.any(
                            (item) => item.id == 'earlier',
                          ),
                    )
                    .first;
                await appendLines(path, [
                  _user('earlier', 'Written at 14:00:02', '14:00:02'),
                ]);
                await told.timeout(hangAfter);
                await appendLines(path, [
                  _user('newest', 'Written at 14:00:04', '14:00:04'),
                ]);
                await until(() => row().latestMessage == 'Written at 14:00:04');
                shown = [
                  for (final (nth, words) in changes.indexed)
                    if (nth == 0 || changes[nth - 1] != words) words,
                ];
              });

              test(
                'then the row shows each as its latest as it comes, in their order (S674).',
                () {
                  expect(shown, [
                    'Written at 14:00:03',
                    'Written at 14:00:02',
                    'Written at 14:00:04',
                  ]);
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A user line [id] with [text], written at 2026-11-07 [time] UTC.
String _user(String id, String text, String time) => jsonEncode({
  'type': 'user',
  'uuid': id,
  'timestamp': '2026-11-07T${time}Z',
  'message': {'content': text},
});
