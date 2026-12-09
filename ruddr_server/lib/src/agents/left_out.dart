import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../generated/protocol.dart';
import 'agent_programs.dart';

/// [permissions], a settings file's `permissions` as it holds them, with
/// each of [tools] added to its `deny` after what it holds there, once
/// (S121, S386): Claude's hooks' settings and Antigravity's own take a
/// role's tools so, each its own rules' names. Anything else in it, and
/// anything that isn't a map or a list where they go, reads as none.
Map<String, Object?> denying(Object? permissions, List<String> tools) {
  final held = switch (permissions) {
    final Map<Object?, Object?> held => held.cast<String, Object?>(),
    _ => const <String, Object?>{},
  };
  final denied = switch (held['deny']) {
    final List<Object?> denied => denied,
    _ => const <Object?>[],
  };
  return {
    ...held,
    'deny': [
      ...denied,
      for (final tool in tools)
        if (!denied.contains(tool)) tool,
    ],
  };
}

/// What an agent's launch leaves out, as its role's file says (S121, S124,
/// S386, SPEC §8.1, §19). On Claude: the [skills] its `skills-off:` names,
/// each turned off in Claude's `skillOverrides`; the [tools] its
/// `tools-off:` names, in its `permissions.deny`; and with
/// `connectors: off`, the claude.ai connectors ([connectors]), through
/// ENABLE_CLAUDEAI_MCP_SERVERS. On Codex: its [skills], each turned off in
/// Codex's `skills.config`; with `connectors: off`, its apps; and the
/// [features] its `features-off:` names, each turned off
/// (LaunchRecipe.forAgent). On Grok: its [tools], removed with
/// `--disallowed-tools`, and its grok.com connectors, its managed MCPs
/// off. On Antigravity: its [tools], its own deny rules for the session.
/// A role without them leaves out nothing, and so does a chat in no role.
final class LeftOut {
  const LeftOut({
    this.skills = const [],
    this.tools = const [],
    this.connectors = false,
    this.features = const [],
  });

  /// What [role]'s agents leave out on [kind], as its program reads the
  /// role (AgentProgram.leftOutOf): nothing in no role, nor for a kind the
  /// server doesn't know. Claude takes no features, and Codex no tools,
  /// which it has no switch for one of; a name `features-off:` gives that
  /// isn't a feature's, as `codex features list` writes them, is left out
  /// of the launch. Grok takes its tools and connectors alone, and
  /// Antigravity its tools: neither has a switch for a skill per chat
  /// (S386).
  factory LeftOut.of(AgentRole? role, AgentKind kind) => switch (role) {
    final role? => programOf(kind)?.leftOutOf(role) ?? const LeftOut(),
    null => const LeftOut(),
  };

  final List<String> skills;
  final List<String> tools;
  final bool connectors;
  final List<String> features;

  /// Whether it leaves out nothing.
  bool get isEmpty =>
      skills.isEmpty && tools.isEmpty && !connectors && features.isEmpty;

  /// The role's keys it leaves out by, as an agent's descriptor names them
  /// (AgentProgram.can, S386).
  List<AgentCan> get keysTaken => [
    if (skills.isNotEmpty) AgentCan.skillsOff,
    if (tools.isNotEmpty) AgentCan.toolsOff,
    if (connectors) AgentCan.connectorsOff,
    if (features.isNotEmpty) AgentCan.featuresOff,
  ];

  /// The hash its chat keeps of it at each launch (Chat.leftOutHash), which
  /// tells a change to its role's keys from one to its body (§8.6): of its
  /// names, each list sorted, so their order in the file counts for
  /// nothing. The features count only when there are some, so what a
  /// Claude chat left out hashes as it did before S124. Null for nothing
  /// left out, as a chat launched before S121 has.
  String? get hash => isEmpty
      ? null
      : sha256
            .convert(
              utf8.encode(
                jsonEncode({
                  'skills': [...skills]..sort(),
                  'tools': [...tools]..sort(),
                  'connectors': connectors,
                  if (features.isNotEmpty) 'features': [...features]..sort(),
                }),
              ),
            )
            .toString();
}
