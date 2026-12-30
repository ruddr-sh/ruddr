import 'package:ruddr_server/src/generated/protocol.dart';

import '../../transcripts/support/fixtures.dart';
import 'chat_world.dart';

/// A [kind] agent in [world] whose transcript holds [written], its session
/// labelled once they're written, as after a restart: its terminal made at
/// [created], before the lines of a process that wrote them (S239). Returns it
/// and its transcript's path (mechanics only).
Future<(AgentView, String)> withTranscript(
  ChatWorld world,
  AgentKind kind,
  List<String> written, {
  required DateTime created,
}) async {
  world.terminals.createdAt = created;
  final agent = await world.launch(kind: kind);
  final path = '${(await scratchFolder()).path}/running.jsonl';
  await writeLines(path, written);
  await world.labelSession(agent.id, sessionId: 'running', path: path);
  return (agent, path);
}
