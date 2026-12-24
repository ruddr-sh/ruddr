import '../agents/agent_service.dart';
import '../decisions/owed_lines.dart';

/// A member's Start fresh, told to its coordinator (S101; agents.md, Start
/// fresh: "a member keeps its team, and its coordinator is told"): one line
/// each, `review started fresh: it has its role's instructions alone`,
/// owed as your notes are ([OwedLines]), from the chats' records of their
/// Start freshes ([AgentService.freshOwedTo]).
final class FreshLines implements OwedLines {
  FreshLines(this.agents);

  final AgentService agents;

  @override
  Stream<int> get owed => agents.freshOwed;

  @override
  bool owes(int chatId) => agents.freshOwedTo(chatId).isNotEmpty;

  @override
  List<OwedLine> owedTo(int chatId) => agents.freshOwedTo(chatId);

  @override
  Future<void> given(Iterable<int> ids) => agents.freshGiven(ids);
}

/// A member's move to another agent, told to its coordinator (S650;
/// other-agents.md, *A chat moves to another agent*: "a coordinator keeps
/// its team"): one line each, `reviewer moved to Codex · sol, high`, or why
/// it couldn't, owed as a Start fresh's is ([AgentService.handoverOwedTo]).
final class HandoverLines implements OwedLines {
  HandoverLines(this.agents);

  final AgentService agents;

  @override
  Stream<int> get owed => agents.handoverOwed;

  @override
  bool owes(int chatId) => agents.handoverOwedTo(chatId).isNotEmpty;

  @override
  List<OwedLine> owedTo(int chatId) => agents.handoverOwedTo(chatId);

  @override
  Future<void> given(Iterable<int> ids) => agents.handoverGiven(ids);
}
