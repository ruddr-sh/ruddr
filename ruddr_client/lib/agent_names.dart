import 'ruddr_client.dart';

/// The agents by the names the command line gives them (S180): each kind's
/// wire name, as `claude` or `codex`, the unknown one aside.
List<String> get agentNames => [
  for (final kind in AgentKind.values)
    if (kind != AgentKind.unknown) kind.name,
];

/// The agent [name] names, by its kind's wire name; null for none.
AgentKind? agentKindNamed(String name) => [
  for (final kind in AgentKind.values)
    if (kind != AgentKind.unknown && kind.name == name) kind,
].firstOrNull;

/// Why [name] is refused when it names no agent: the agents there are.
String noAgentNamed(String name) =>
    'no agent is named $name: ${agentNames.join(' or ')}';
