import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../generated/protocol.dart';
import 'agent_programs.dart';
import 'feature_reads.dart';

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

/// What a chat says as it starts without turning off [names], features its
/// role names that [program] doesn't have (S631).
String unknownFeaturesLine(String program, List<String> names) {
  final named = names.length == 1
      ? names.single
      : '${names.sublist(0, names.length - 1).join(', ')} and ${names.last}';
  return names.length == 1
      ? 'Its role turns off $named, a feature $program doesn\'t have, so it '
            'started without that'
      : 'Its role turns off $named, features $program doesn\'t have, so it '
            'started without those';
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
///
/// Beside its role's, the features Ruddr itself has the launch turn off
/// ([byRuddr]), which are no part of what its role says.
final class LeftOut {
  const LeftOut({
    this.skills = const [],
    this.tools = const [],
    this.connectors = false,
    this.features = const [],
    this.unknown = const [],
    this.byRuddr = const [],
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

  /// The features its role names that its agent doesn't have, which its
  /// flags leave out, as the program would refuse to start on one (S631):
  /// a name no feature could have, and each its installed program doesn't
  /// know ([FeatureReads.known]).
  final List<String> unknown;

  /// The features Ruddr itself has the launch turn off (L661;
  /// FeaturePart.byRuddr), those its agent's installed program doesn't know
  /// gone from it ([FeatureReads.known]) with nothing said: its role never
  /// named them. They count neither in [hash] nor in [isEmpty].
  final List<String> byRuddr;

  /// It, with [byRuddr] turned off by Ruddr itself.
  LeftOut withRuddrs(List<String> byRuddr) =>
      _with(unknown: unknown, byRuddr: byRuddr);

  /// It, its agent's installed program not knowing [unknown] either:
  /// [named] are the features its role has the launch turn off, as its flags
  /// name them (FeaturePart.namesIn).
  LeftOut without(List<String> unknown, {required List<String> named}) => _with(
    unknown: [
      ...this.unknown,
      for (final name in unknown)
        if (named.contains(name)) name,
    ],
    byRuddr: [
      for (final name in byRuddr)
        if (!unknown.contains(name)) name,
    ],
  );

  LeftOut _with({
    required List<String> unknown,
    required List<String> byRuddr,
  }) => LeftOut(
    skills: skills,
    tools: tools,
    connectors: connectors,
    features: features,
    unknown: unknown,
    byRuddr: byRuddr,
  );

  /// Whether its role leaves out nothing.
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
  /// Claude chat left out hashes as it did before S124. Those its program
  /// doesn't have ([unknown]) count as named, so that an update that drops
  /// or brings one is no change to the role. Null for nothing left out, as
  /// a chat launched before S121 has.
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
