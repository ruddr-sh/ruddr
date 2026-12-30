import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/server.dart' as server;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;

import 'whole_file.dart';

/// The server's own start, then two chats of Claude's, `kestrel` and `harbor`,
/// each with a thread its agent answered, their ids and their threads' written to
/// `made` in the server's folder, as JSON ([writeWhole]).
///
/// Started again, it makes none, and no look at a file in the server's `kestrel`
/// folder, where that chat's transcript is, ever ends (S840): so nothing the start
/// recovers of that chat does either, whichever service does it. The first look
/// writes `looked`. `harbor`'s transcript is there to read.
Future<void> main(List<String> args) async {
  final here = Directory.current.path;
  if (File('made').existsSync()) {
    final outside = Zone.current;
    await IOOverrides.runZoned(
      () => server.run(args),
      createFile: (path) => path.startsWith('$here/kestrel/')
          ? _NeverRead(
              path,
              () => outside.run(() => File('looked').writeAsStringSync('')),
            )
          : outside.run(() => File(path)),
    );
    return;
  }
  final pod = await server.run(args);
  final session = await pod.createSession(enableLogging: false);
  try {
    final harbor = await _chat(session, 'harbor');
    final kestrel = await _chat(session, 'kestrel');
    await writeWhole(
      'made',
      jsonEncode({'harbor': harbor, 'kestrel': kestrel}),
    );
  } finally {
    await session.close();
  }
}

/// A chat of Claude's named [name], its transcript in the folder of that name:
/// your thread "Tides", its message and its agent's answer, then yours in the chat
/// and its answer. Its id, and its thread's.
Future<Map<String, int>> _chat(Session session, String name) async {
  final folder = await Directory('${Directory.current.path}/$name').create();
  const id = '5e55e540-c11c-4a1a-8a1a-000000000840';
  final path = '${folder.path}/$id.jsonl';
  final at = DateTime.utc(2026, 12, 29, 9);
  String line(String type, String uuid, int minute, Map<String, Object?> has) =>
      '${jsonEncode({'type': type, 'uuid': '$name-$uuid', 'timestamp': at.add(Duration(minutes: minute)).toIso8601String(), ...has})}\n';
  String yours(String uuid, int minute, String text) =>
      line('user', uuid, minute, {
        'message': {'content': text},
      });
  String its(String uuid, int minute, String text) =>
      line('assistant', uuid, minute, {
        'message': {
          'id': 'msg_$name-$uuid',
          'content': [
            {'type': 'text', 'text': text},
          ],
        },
      });
  String ends(String uuid, int minute) => line('system', uuid, minute, {
    'subtype': 'turn_duration',
    'durationMs': 1000,
  });
  final inThread =
      yours('p1', 1, '[thread t1 · Tides] When is high water?') +
      its('r1', 2, 'At six.') +
      ends('e1', 3);
  await File(path).writeAsString(
    inThread +
        yours('p2', 4, 'And low water?') +
        its('r2', 5, 'At noon.') +
        ends('e2', 6),
  );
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
  final thread = await ChatThread.db.insertRow(
    session,
    ChatThread(
      chatId: chat.id!,
      number: 1,
      topic: 'Tides',
      byAgent: false,
      openedAt: at,
      yoursIn: true,
      replies: 1,
      agentAt: at.add(const Duration(minutes: 2)),
      lastAt: at.add(const Duration(minutes: 2)),
      lastByAgent: true,
    ),
  );
  await ThreadSpan.db.insertRow(
    session,
    ThreadSpan(
      threadId: thread.id!,
      chatId: chat.id!,
      path: path,
      start: 0,
      end: utf8.encode(inThread).length,
      at: at.add(const Duration(minutes: 1)),
      kind: ThreadSpanKind.turn,
      answered: true,
    ),
  );
  return {'chat': chat.id!, 'thread': thread.id!};
}

/// A file no look at which ever ends, each told to [looked].
final class _NeverRead implements File {
  _NeverRead(this.path, this.looked);

  @override
  final String path;
  final void Function() looked;

  @override
  dynamic noSuchMethod(Invocation invocation) {
    looked();
    return Completer<Never>().future;
  }
}
