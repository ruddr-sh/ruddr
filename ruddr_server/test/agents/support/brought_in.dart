import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';

import '../../chats/support/chat_world.dart';
import '../../hc/support/waits.dart';
import 'outside_homes.dart';

/// Brings [request]'s Codex session in from a process that has it open, which
/// is closed once its chat waits for that (SPEC §8.5), so its agent loads it
/// here at once: one open nowhere comes in at rest (S944). Returns its agent,
/// once hc runs it.
Future<AgentView> codexComesIn(
  AgentService agents,
  OutsideHomes homes,
  LaunchRequest request,
) async {
  final desktop = await homes.codexOpens(request.session!);
  final chatId = (await agents.beginBringIn(request)).chatId;
  await desktop.close();
  await until(
    () => agents.agentOf(chatId)?.live ?? false,
    what: 'its agent to run here',
  );
  return agents.agentOf(chatId)!;
}

/// The sessions [homes] hold, of each agent.
OutsideSessions sessionsOf(OutsideHomes homes) => OutsideSessions(
  homes: {
    AgentKind.claude: homes.claude,
    AgentKind.codex: homes.codex,
    AgentKind.grok: homes.grok,
    AgentKind.antigravity: homes.antigravity,
  },
);

/// What you said in chat [chatId], as its page shows it.
Future<List<String?>> saidIn(ChatWorld world, int chatId) async => [
  for (final item in (await world.transcripts.page(chatId)).items)
    if (item.kind == ChatItemKind.userText) item.text,
];
