import '../antigravity/antigravity_program.dart';
import '../claude/claude_program.dart';
import '../codex/codex_program.dart';
import '../cursor/cursor_program.dart';
import '../generated/protocol.dart';
import 'agent_program.dart';

export 'agent_program.dart';

/// The agents Ruddr runs, one row each (S180; other-agents.md, *The
/// contract*): adding an agent adds its folder, its kit and its row here.
const List<AgentProgram> agentPrograms = [
  ClaudeProgram(),
  CodexProgram(),
  CursorProgram(),
  AntigravityProgram(),
];

/// [kind]'s program, its row in [agentPrograms]; null for a kind the
/// server doesn't know, which no piece runs. The registry is the agents'
/// one registration: a kind added with its row needs nothing more here.
AgentProgram? programOf(AgentKind kind) => _programs[kind];

final Map<AgentKind, AgentProgram> _programs = {
  for (final program in agentPrograms) program.kind: program,
};

/// The program whose kind's wire name is [name], as a role's file or a
/// command names it (`claude`, `codex`); null for none.
AgentProgram? programNamed(String name) {
  for (final program in agentPrograms) {
    if (program.kind.name == name) return program;
  }
  return null;
}

/// The agents' names on the wire, as a role's file and a command name
/// them, in words: `claude or codex`.
String get agentNames {
  final names = [for (final program in agentPrograms) program.kind.name];
  return names.length < 2
      ? names.join()
      : '${names.take(names.length - 1).join(', ')} or ${names.last}';
}

/// Whether [kind]'s agent can do [what], of what an agent may lack, as its
/// program says; never for a kind the server doesn't know.
bool agentCan(AgentKind kind, AgentCan what) =>
    programOf(kind)?.can.contains(what) ?? false;

/// The agent whose subscriptions Ruddr keeps (S203; Subscriptions):
/// Claude, whose tokens the subscriptions' rows hold (ClaudeSubscription),
/// with no agent of their own. It is named, never found by the registry's
/// order, so no agent added before Claude takes its rows. The store, its
/// tokens' check, the launches that take a credential
/// (LaunchRecipe.takesCredential) and the switch onto another subscription
/// are this agent's alone. Another agent that can have subscriptions
/// ([AgentCan.subscriptions]) launches on its own login until it has a
/// store of its own.
const AgentKind subscribedAgent = AgentKind.claude;

/// The program of the agent a terminal's [labels] name, its `ruddr.agent`
/// (LaunchRecipe.forAgent); null for none, and for a name the server
/// doesn't know.
AgentProgram? programLabelled(Map<String, String> labels) =>
    programNamed(labels['ruddr.agent'] ?? '');
