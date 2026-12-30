import '../antigravity/antigravity_program.dart';
import '../claude/claude_program.dart';
import '../codex/codex_program.dart';
import '../generated/protocol.dart';
import '../grok/grok_program.dart';
import 'agent_program.dart';
import 'agents_here.dart';
import 'model_reads.dart';

export 'agent_program.dart';

/// The agents Ruddr runs, one row each (S180; other-agents.md, *The
/// contract*): adding an agent adds its folder, its kit and its row here.
const List<AgentProgram> agentPrograms = [
  ClaudeProgram(),
  CodexProgram(),
  AntigravityProgram(),
  GrokProgram(),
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

/// Each agent's home, as it finds it itself from [environment], the server's
/// user's [home] beside it (AgentProgram.homeIn); none for one with neither.
Map<AgentKind, String> agentHomesIn(
  Map<String, String> environment,
  String? home,
) => {
  for (final program in agentPrograms)
    program.kind: ?program.homeIn(environment, home),
};

/// Takes what Ruddr wrote of its own in each agent's home of [homes] back out
/// of it, as Ruddr is removed (L709; AgentProgram.leaveHome).
Future<void> leaveAgentHomes(
  Map<AgentKind, String> homes,
  void Function(String line) log,
) async {
  for (final program in agentPrograms) {
    if (homes[program.kind] case final home?) {
      await program.leaveHome(home, log);
    }
  }
}

/// The argument that runs the server's binary as uninstall.sh's taking of
/// Ruddr's own lines out of the agents' files (L709; [leaveAgentHomes]):
/// `--leave-agents` alone, serving nothing.
const leaveAgentsArgument = '--leave-agents';

/// The agents' names on the wire, as a role's file and a command name
/// them, in words: `claude or codex`.
String get agentNames {
  final names = [for (final program in agentPrograms) program.kind.name];
  return names.length < 2
      ? names.join()
      : '${names.take(names.length - 1).join(', ')} or ${names.last}';
}

/// Each agent's descriptor, in the registry's order, its account's models as
/// [reads] last had them (`agents.descriptors`; S534), and whether each is
/// [here] and signed in (A652).
List<AgentDescriptor> descriptorsOf(ModelReads? reads, {AgentsHere? here}) => [
  for (final program in agentPrograms)
    program.descriptorFor(
      reads?.of(program.kind),
      goalsOn: reads?.goalsOn(program),
      here: here?.has(program.kind),
      signedIn: here?.signedIn(program.kind),
    ),
];

/// Whether [kind]'s agent can do [what], of what an agent may lack, as its
/// program says; never for a kind the server doesn't know.
bool agentCan(AgentKind kind, AgentCan what) =>
    programOf(kind)?.can.contains(what) ?? false;

/// Whether [kind]'s agent runs on subscriptions (S203, S383): tokens you
/// paste, as Claude's ([AgentCan.subscriptions]), or login files its own
/// login writes, as Grok's and Codex's ([AgentCan.loginSubscriptions]).
bool takesSubscriptions(AgentKind kind) =>
    agentCan(kind, AgentCan.subscriptions) ||
    agentCan(kind, AgentCan.loginSubscriptions);

/// The agent whose subscriptions are tokens (S203): Claude's, each added
/// with the token `claude setup-token` gave (Subscriptions.add), checked as
/// it's added, read with no message while no chat runs on it (TokenReads),
/// and on a plan the server reads from its login and asks of the others
/// (S222; PlanQuestions). It is named, never found by the registry's
/// order. Every agent whose program takes a credential
/// (AgentProgram.credentialVariable) keeps subscriptions in the store, each
/// row its agent's (S319; AgentSubscription.agentKind), and the app shows
/// each one's (S383; [takesSubscriptions]): Grok's and Codex's are login
/// files its own login writes (Subscriptions.addLogin; SignIns; S572).
const AgentKind tokenAgent = AgentKind.claude;

/// The program of the agent a terminal's [labels] name, its `ruddr.agent`
/// (LaunchRecipe.forAgent); null for none, and for a name the server
/// doesn't know.
AgentProgram? programLabelled(Map<String, String> labels) =>
    programNamed(labels['ruddr.agent'] ?? '');

/// Where Ruddr keeps the transcript a SessionStart hook named at [path] on
/// a terminal whose [labels] name its agent (S572's round 1;
/// AgentProgram.keptTranscriptOf): the server's SessionStarts take each
/// one there, an agent's subscriptions' own folders under [loginsOf] its
/// kind, its Main's home in [homes]; [path] itself for an agent the
/// server doesn't know.
String keptTranscriptOn(
  Map<String, String> labels,
  String path, {
  required String Function(AgentKind kind) loginsOf,
  required Map<AgentKind, String> homes,
}) => switch (programLabelled(labels)) {
  final program? => program.keptTranscriptOf(
    path,
    logins: loginsOf(program.kind),
    home: homes[program.kind],
  ),
  null => path,
};
