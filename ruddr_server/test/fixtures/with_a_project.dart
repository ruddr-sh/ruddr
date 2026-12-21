import 'dart:io';

import 'package:ruddr_server/server.dart' as server;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';

import 'whole_file.dart';

/// The server's own start, then a project named Sled of the folder
/// `PROJECT_FOLDER` names, its id written to `project` in the server's
/// folder once made: what reads a project's repository is then the server's
/// own wiring. With `CHAT_REVIEW` set, a chat of the project's started in
/// that folder too, with no agent, and the review of its work, as its
/// menu's Review its work opens it (S250), its page's id written to
/// `review` before the project's. Each is written whole ([writeWhole]), as
/// the tests read it once it exists. With `HELD_TRANSCRIPT` set, a chat
/// of the project's too, whose one transcript is at the path it names
/// (S545): a test makes that path a FIFO before the server starts again,
/// so that chat's first read since, and the list's readiness, which waits
/// for it, are held till the test writes there. Started again, its
/// `project` written already, it makes none of them again: the server's
/// start alone.
Future<void> main(List<String> args) async {
  final pod = await server.run(args);
  if (File('project').existsSync()) return;
  final folder = Platform.environment['PROJECT_FOLDER']!;
  final project = await RuddrServices.projects.make(folder, name: 'Sled');
  if (Platform.environment['CHAT_REVIEW'] != null) {
    final session = await pod.createSession(enableLogging: false);
    final Chat chat;
    try {
      chat = await Chat.db.insertRow(
        session,
        Chat(
          agentKind: AgentKind.claude,
          cwd: folder,
          createdAt: DateTime.now().toUtc(),
          projectId: project.id,
        ),
      );
    } finally {
      await session.close();
    }
    final page = await RuddrServices.reviews.openForChat(chat.id!);
    await writeWhole('review', '${page.id}');
  }
  if (Platform.environment['HELD_TRANSCRIPT'] case final transcript?) {
    final session = await pod.createSession(enableLogging: false);
    try {
      final chat = await Chat.db.insertRow(
        session,
        Chat(
          agentKind: AgentKind.claude,
          cwd: folder,
          createdAt: DateTime.now().toUtc(),
          projectId: project.id,
        ),
      );
      await ChatTranscript.db.insertRow(
        session,
        ChatTranscript(
          chatId: chat.id!,
          sessionId: '5e55e540-c11c-4a1a-8a1a-000000000546',
          path: transcript,
          source: 'startup',
          at: DateTime.now().toUtc(),
        ),
      );
    } finally {
      await session.close();
    }
  }
  await writeWhole('project', '${project.id}');
}
