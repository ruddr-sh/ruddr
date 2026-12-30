@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import 'hc/support/fake_core.dart';
import 'hc/support/waits.dart';
import 'server_start_test.dart' show StartedServer;

/// At a start, the list begins once the agents are known, and nothing else stands
/// before it (S840): whatever the server recovers of a chat comes after it, and
/// only what shows that chat waits for it. Runs the compiled server, so that this
/// holds for each recovery its start sets off, a later one's too: one that a chat
/// nobody looks at never ends holds neither the list nor any other chat.
void main() {
  group(
    'Given a server with two chats, "kestrel" and "harbor", each with a thread its agent answered, '
    'and no look at the transcript of kestrel, which nobody shows, that ever ends,',
    () {
      late StartedServer server;
      late Client app;
      late ({int chat, int thread}) kestrel;
      late ({int chat, int thread}) harbor;

      setUpAll(() async {
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        final first = await StartedServer.start(
          entrypoint: 'test/fixtures/with_a_recovery_that_never_ends.dart',
          environment: {'HC_SOCKET': core.socketPath},
        );
        addTearDown(first.stop);
        final made = File('${first.folder}/made');
        await until(made.existsSync, what: 'the two chats');
        final ids = jsonDecode(made.readAsStringSync()) as Map<String, Object?>;
        ({int chat, int thread}) named(String name) => switch (ids[name]) {
          {'chat': final int chat, 'thread': final int thread} => (
            chat: chat,
            thread: thread,
          ),
          final other => throw StateError('no $name: $other'),
        };
        kestrel = named('kestrel');
        harbor = named('harbor');
        final token = await first.appToken;
        server = await first.restarted();
        addTearDown(server.stop);
        app = Client('http://127.0.0.1:${server.port}/')
          ..authKeyProvider = PairedKey(token);
        addTearDown(app.close);
      });

      group(
        'when it starts, and the app asks for its list, for harbor and for its thread,',
        () {
          late List<int> listed;
          late List<String?> inHarbor;
          late List<String?> inItsThread;

          setUpAll(() async {
            await until(
              File('${server.folder}/looked').existsSync,
              what: 'a look at kestrel\'s transcript',
            );
            final list = await untilDone(
              app.chats.watchList().first,
              'the list',
            );
            listed = [for (final row in list.rows!) row.chatId];
            inHarbor = _words(
              await untilDone(app.chat.page(harbor.chat), 'harbor'),
            );
            inItsThread = _words(
              await untilDone(
                app.threads.page(harbor.thread, null),
                'harbor\'s thread',
              ),
            );
          });

          test('then the list comes, with both chats (S840).', () {
            expect(listed, unorderedEquals([kestrel.chat, harbor.chat]));
          });

          test(
            'then harbor comes with what was said in it, and its thread with its own (S840).',
            () {
              expect(
                [inHarbor, inItsThread],
                [
                  ['And low water?', 'At noon.'],
                  ['When is high water?', 'At six.'],
                ],
              );
            },
          );
        },
      );
    },
  );
}

/// What was said on [page], by you and by its agent.
List<String?> _words(ChatPage page) => [
  for (final item in page.items)
    if (item.kind case ChatItemKind.userText || ChatItemKind.assistantText)
      item.text,
];
