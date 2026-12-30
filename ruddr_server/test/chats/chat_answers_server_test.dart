@Timeout(Duration(minutes: 4))
library;

import 'dart:convert';
import 'dart:io';

import 'package:ruddr_client/paired_key.dart';
import 'package:ruddr_client/ruddr_client.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../server_start_test.dart' show StartedServer;

/// A chat's header names it and its menu archives it through the app's
/// client, which takes the server's answer as the bytes Serverpod sends
/// (L476): each call answers as done once what it asks for is done, as
/// its row shows, rather than with a server error.
void main() {
  late FakeHcCore core;
  late FakeTerminals terminals;
  late StartedServer server;
  late Client app;
  late List<ChatListEvent> listed;
  var sessions = 0;

  setUpAll(() async {
    core = await FakeHcCore.start();
    addTearDown(core.stop);
    terminals = FakeTerminals(core);
    terminals.onRun = (address) => terminals.status(address, 'idle');
    // No Codex: the server never runs this machine's for its models.
    final noCodex = await Directory.systemTemp.createTemp('no-codex.');
    addTearDown(() => noCodex.delete(recursive: true));
    server = await StartedServer.start(
      environment: {
        'HC_SOCKET': core.socketPath,
        'RUDDR_CODEX': '${noCodex.path}/codex',
      },
      agents: {'claude'},
    );
    addTearDown(server.stop);
    await until(() => core.connections > 0, what: 'the server on hc');
    app = Client('http://127.0.0.1:${server.port}/')
      ..authKeyProvider = PairedKey(await server.appToken);
    addTearDown(app.close);
    listed = [];
    final watch = app.chats.watchList().listen(listed.add);
    addTearDown(watch.cancel);
  });

  /// A Claude chat the app launched in [folder] of the server's home, its
  /// session labelled as Claude's start hook labels it, its transcript
  /// holding [title] as its agent's AI title; once its row shows it
  /// (mechanics only).
  Future<int> titled(String folder, {required String title}) async {
    final work = await Directory('${server.home}/$folder').create();
    final AgentView(:chatId, id: terminal) = await app.agents.launch(
      LaunchRequest(kind: AgentKind.claude, cwd: work.path),
    );
    final session =
        '1476a0e5-0c11-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';
    final transcript = '${work.path}/$session.jsonl';
    await File(transcript).writeAsString(
      '${jsonEncode({
        'type': 'user',
        'uuid': '$session-u1',
        'timestamp': '2026-12-20T08:00:01.000Z',
        'message': {'content': 'Build the parser'},
      })}\n'
      '${jsonEncode({'type': 'ai-title', 'aiTitle': title})}\n',
    );
    terminals.label(terminal, {
      'ruddr.session': session,
      'ruddr.transcript': transcript,
      'ruddr.source': 'startup',
      'ruddr.s.$session': jsonEncode({
        'path': transcript,
        'source': 'startup',
        'at': 1797750000000,
      }),
    });
    await until(
      () => _rowOf(listed, chatId)?.name == title,
      what: 'its row named "$title"',
    );
    return chatId;
  }

  group(
    'Given a chat whose agent titled it "Parser work",',
    () {
      late int chatId;

      setUpAll(() async {
        chatId = await titled('named-work', title: 'Parser work');
      });

      group('when you rename it "Lexer" from its header,', () {
        late String answer;

        setUpAll(() async {
          answer = await _answerOf(() => app.chats.rename(chatId, 'Lexer'));
          await until(
            () => _rowOf(listed, chatId)?.name == 'Lexer',
            what: 'its row named "Lexer"',
          );
        });

        test('then the call answers as done.', () {
          expect(answer, 'done');
        });

        test('then its row shows "Lexer".', () {
          expect(_rowOf(listed, chatId)?.name, 'Lexer');
        });
      });
    },
  );

  group(
    'Given a chat whose agent titled it "Parser work" and you named "Lexer",',
    () {
      late int chatId;

      setUpAll(() async {
        chatId = await titled('cleared-work', title: 'Parser work');
        await app.chats.rename(chatId, 'Lexer');
        await until(
          () => _rowOf(listed, chatId)?.name == 'Lexer',
          what: 'its row named "Lexer"',
        );
      });

      group('when you clear its name from its header,', () {
        late String answer;

        setUpAll(() async {
          answer = await _answerOf(() => app.chats.rename(chatId, null));
          await until(
            () => _rowOf(listed, chatId)?.name == 'Parser work',
            what: 'its row named "Parser work"',
          );
        });

        test('then the call answers as done.', () {
          expect(answer, 'done');
        });

        test('then its row shows its agent\'s title, "Parser work".', () {
          expect(_rowOf(listed, chatId)?.name, 'Parser work');
        });
      });
    },
  );

  group('Given a chat not archived,', () {
    late int chatId;

    setUpAll(() async {
      chatId = await titled('archived-work', title: 'Archive work');
    });

    group('when you archive it from its menu,', () {
      late String answer;

      setUpAll(() async {
        answer = await _answerOf(() => app.agents.archive(chatId));
        await until(
          () => _rowOf(listed, chatId)?.archivedAt != null,
          what: 'its row archived',
        );
      });

      test('then the call answers as done.', () {
        expect(answer, 'done');
      });

      test('then its row is archived.', () {
        expect(_rowOf(listed, chatId)?.archivedAt, isNotNull);
      });
    });
  });
}

/// "done" once [call] answers, else what it failed with, as the app's
/// client threw it.
Future<String> _answerOf(Future<void> Function() call) => call()
    .timeout(const Duration(seconds: 30))
    .then((_) => 'done', onError: (Object error) => '$error');

/// Chat [chatId]'s row as [events] last brought it, if any.
ChatListRow? _rowOf(List<ChatListEvent> events, int chatId) {
  for (final event in events.reversed) {
    if (event.row case final row? when row.chatId == chatId) return row;
    if (event.chatId == chatId && event.kind == ChatListEventKind.removed) {
      return null;
    }
    for (final row in event.rows ?? const <ChatListRow>[]) {
      if (row.chatId == chatId) return row;
    }
  }
  return null;
}
