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
/// the tests read it once it exists.
Future<void> main(List<String> args) async {
  final pod = await server.run(args);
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
  await writeWhole('project', '${project.id}');
}
