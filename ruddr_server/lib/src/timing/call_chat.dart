import '../decisions/decision_service.dart' show PageHolder;
import '../generated/protocol.dart' show AgentException;
import '../server_clock.dart';
import '../services.dart';

/// The chat a call with [params] is for (S749; refuseOnDisk), by what of it
/// the call names: the chat itself, or its agent, thread, decision, page,
/// issue, or the file it last wrote; null for a call that names none of
/// them, or one of no chat's. It reads what the server holds, so it's the
/// same while your PC's disk takes no writes.
Future<int?> chatOfCall(Map<String, dynamic> params) async {
  try {
    return switch (params) {
      {'chatId': final int chat} => chat,
      {'agentId': final String agent} => RuddrServices.agents.chatAt(
        agent,
        serverNow(),
      ),
      {'threadId': final int thread} => RuddrServices.threads.chatOf(thread),
      {'decisionId': final int decision} =>
        RuddrServices.decisions.rowOf(decision)?.chatId,
      {'pageId': final int page} => RuddrServices.pages.rowOf(page)?.holder,
      {'projectId': final int project, 'number': final int issue} =>
        RuddrServices.reviews.chatOfIssue(project, issue),
      {
        'projectId': final int project,
        'worktree': final String worktree,
        'path': final String path,
      } =>
        await RuddrServices.files.writer(project, worktree, path),
      _ => null,
    };
  } on AgentException {
    // A project, a worktree or a file that's gone.
    return null;
  }
}
