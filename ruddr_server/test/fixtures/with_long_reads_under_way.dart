import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ruddr_server/server.dart' as server;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/launch_reads.dart';

import 'whole_file.dart';

/// The server's own start, then two chats of Claude's, `kestrel` and `harbor`,
/// each with a record too long to read on the server's loop ([inlineBytes]),
/// `made` written in the server's folder once they're there.
///
/// Started again, it makes none, and every long read it's asked for waits: two
/// that never end are under way before it starts (S968). How many wait is in
/// `waiting`, written whole each time it's another ([writeWhole]).
Future<void> main(List<String> args) async {
  if (File('made').existsSync()) {
    for (var read = 0; read < readsApart; read++) {
      readApart(_never).ignore();
    }
    var waiting = 0;
    Timer.periodic(const Duration(milliseconds: 50), (_) {
      if (readsWaiting == waiting) return;
      waiting = readsWaiting;
      unawaited(writeWhole('waiting', '$waiting'));
    });
    await server.run(args);
    return;
  }
  final pod = await server.run(args);
  final session = await pod.createSession(enableLogging: false);
  final at = DateTime.utc(2026, 12, 29, 9);
  try {
    for (final name in ['kestrel', 'harbor']) {
      final folder = await Directory(
        '${Directory.current.path}/$name',
      ).create();
      const id = '5e55e540-c11c-4a1a-8a1a-000000000968';
      final path = '${folder.path}/$id.jsonl';
      await File(path).writeAsString(_record(name, at));
      final chat = await Chat.db.insertRow(
        session,
        Chat(agentKind: AgentKind.claude, cwd: folder.path, createdAt: at),
      );
      await ChatTranscript.db.insertRow(
        session,
        ChatTranscript(
          chatId: chat.id!,
          sessionId: id,
          path: path,
          source: 'startup',
          at: at,
        ),
      );
    }
  } finally {
    await session.close();
  }
  await writeWhole('made', '');
}

/// A record of the chat [name], from [at] on: your message, and its agent's
/// answers to it until they come to more than [inlineBytes].
String _record(String name, DateTime at) {
  final record = StringBuffer();
  void line(String type, String uuid, Map<String, Object?> has) =>
      record.writeln(
        jsonEncode({
          'type': type,
          'uuid': '$name-$uuid',
          'timestamp': at.toIso8601String(),
          ...has,
        }),
      );
  line('user', 'asked', {
    'message': {'content': 'When is high water?'},
  });
  final long = List.filled(4000, 'At six.').join(' ');
  for (var n = 0; record.length <= inlineBytes; n++) {
    line('assistant', 'answer-$n', {
      'message': {
        'id': 'msg_$name-$n',
        'content': [
          {'type': 'text', 'text': long},
        ],
      },
    });
  }
  return '$record';
}

/// A read whose end never comes: what it waits for keeps its isolate up.
Future<Object?> _never() => ReceivePort('never').first;
