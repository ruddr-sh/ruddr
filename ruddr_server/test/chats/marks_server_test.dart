import 'dart:async';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;
import '../support/scratch_files.dart' show newScratch, writeFiles;

/// The server that runs keeps its marks' key in its data folder (S819): an
/// app that comes back after a restart, as an install's, hears that its chat
/// is as it holds it.
void main() {
  group(
    'Given an app gone away holding a chat whose agent waits for its first message,',
    () {
      late StartedServer server;
      late String token;
      late int chat;
      late String mark;

      setUpAll(() async {
        final root = await newScratch('marks-server');
        await writeFiles(
          root,
          {'grok': '#!/bin/sh\necho 2.0.21\n'},
          runnable: {'grok'},
        );
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        final terminals = FakeTerminals(core);
        terminals.onRun = (address) => terminals.status(address, 'idle');
        server = await StartedServer.start(
          environment: {'HC_SOCKET': core.socketPath, 'RUDDR_SHELL': '/bin/sh'},
          programs: {'grok': '$root/grok'},
        );
        addTearDown(() => server.stop());
        token = await server.appToken;
        final app = _pairedWith(server, token);
        chat = (await app.agents.launch(
          LaunchRequest(kind: AgentKind.grok, cwd: root),
        )).chatId;
        mark = (await _opens(app, chat, holds: const [])).mark;
      });

      group('when the server restarts, and it comes back with its mark,', () {
        late ChatModelEventKind answer;

        setUpAll(() async {
          server = await server.restarted();
          final app = _pairedWith(server, token);
          answer = (await _opens(
            app,
            chat,
            holds: [HeldChat(chatId: chat, mark: mark)],
          )).answer;
        });

        test('then the chat is as it holds it, with no model sent.', () {
          expect(answer, ChatModelEventKind.held, reason: server.output);
        });
      });
    },
    skip:
        'On main already: an app that connects as the server starts can wait for good on a chat. Mended in the fifth (S991).',
  );
}

/// The app paired with [server] by [token].
Client _pairedWith(StartedServer server, String token) {
  final app = Client('http://127.0.0.1:${server.port}/')
    ..authKeyProvider = PairedKey(token);
  addTearDown(app.close);
  return app;
}

/// Opens [app]'s stream of the chats' models naming [holds], and leaves it
/// once chat [chat] is in, every part of it: the first word on it, and its
/// mark as last given.
Future<({ChatModelEventKind answer, String mark})> _opens(
  Client app,
  int chat, {
  required List<HeldChat> holds,
}) async {
  ChatModelEventKind? answer;
  var mark = '';
  final whole = Completer<void>();
  final stream = app.chats.watchModels(null, cards: true, holds: holds).listen((
    event,
  ) {
    if (event.chatId != chat) return;
    answer ??= event.kind;
    mark = event.mark ?? mark;
    final follows = event.model?.follows ?? event.follows;
    if (follows != null && follows.isEmpty && !whole.isCompleted) {
      whole.complete();
    }
  });
  await untilDone(whole.future, 'the chat to be in');
  await stream.cancel();
  return (answer: answer!, mark: mark);
}
