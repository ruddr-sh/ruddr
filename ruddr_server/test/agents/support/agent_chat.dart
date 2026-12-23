import 'package:ruddr_server/src/generated/protocol.dart';

import '../../chats/support/chat_world.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';

/// A chat with its agent on a fake core, its transcript at [path]: what its
/// agent does with what's typed is each test's own.
typedef AgentChat = ({ChatWorld chats, AgentView agent, String path});

/// Starts the chat services, whose messages of yours hold their agent's
/// lane for [pasteHold] at most, and launches an agent of [kind], which hc
/// reports in [state], its transcript, empty, labelled [session] (mechanics
/// only).
Future<AgentChat> agentChat(
  TestSessionBuilder sessionBuilder,
  AgentKind kind, {
  required String state,
  required String session,
  Duration pasteHold = const Duration(seconds: 10),
}) async {
  final chats = await ChatWorld.start(sessionBuilder, pasteHold: pasteHold);
  final agent = await chats.launch(kind: kind);
  final path = await chats.recordFor(agent, const [], session: session);
  chats.terminals.status(agent.id, state);
  await chats.agents.until(
    agent.chatId,
    (record) => record.liveTerminal?.status.name == state,
  );
  return (chats: chats, agent: agent, path: path);
}
