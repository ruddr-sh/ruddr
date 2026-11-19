import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../generated/protocol.dart';

/// What an agent's launch leaves out, as its role's file says (S121, S124,
/// SPEC §8.1, §19). On Claude: the [skills] its `skills-off:` names, each
/// turned off in Claude's `skillOverrides`; the [tools] its `tools-off:`
/// names, in its `permissions.deny`; and with `connectors: off`, the
/// claude.ai connectors ([connectors]), through
/// ENABLE_CLAUDEAI_MCP_SERVERS. On Codex: its [skills], each turned off in
/// Codex's `skills.config`; with `connectors: off`, its apps; and the
/// [features] its `features-off:` names, each turned off
/// (LaunchRecipe.forAgent). A role without them leaves out nothing, and so
/// does a chat in no role.
final class LeftOut {
  const LeftOut({
    this.skills = const [],
    this.tools = const [],
    this.connectors = false,
    this.features = const [],
  });

  /// What [role]'s agents leave out on [kind]: nothing in no role. Claude
  /// takes no features, and Codex no tools, which it has no switch for one
  /// of; a name `features-off:` gives that isn't a feature's, as
  /// `codex features list` writes them, is left out of the launch.
  factory LeftOut.of(AgentRole? role, AgentKind kind) => switch ((
    role,
    kind,
  )) {
    (final role?, AgentKind.claude) => LeftOut(
      skills: role.skillsOff ?? const [],
      tools: role.toolsOff ?? const [],
      connectors: role.connectorsOff ?? false,
    ),
    (final role?, AgentKind.codex) => LeftOut(
      skills: role.skillsOff ?? const [],
      connectors: role.connectorsOff ?? false,
      features: [
        for (final feature in role.featuresOff ?? const <String>[])
          if (featureName.hasMatch(feature)) feature,
      ],
    ),
    _ => const LeftOut(),
  };

  /// What a Codex feature's name is: lowercase letters, digits and `_`.
  /// Any other could change which key its `-c features.<name>=false` sets.
  static final featureName = RegExp(r'^[a-z][a-z0-9_]*$');

  final List<String> skills;
  final List<String> tools;
  final bool connectors;
  final List<String> features;

  /// Whether it leaves out nothing.
  bool get isEmpty =>
      skills.isEmpty && tools.isEmpty && !connectors && features.isEmpty;

  /// Whether a Claude launch's settings differ from the hooks' file, which
  /// it passes merged ([settingsWith]) in the file's place.
  bool get changesSettings => skills.isNotEmpty || tools.isNotEmpty;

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

  /// [settings], the hooks' settings every Claude launch loads, whole,
  /// with each of [skills] turned off in its `skillOverrides` and each of
  /// [tools] added to its `permissions.deny`, after what it holds of
  /// either: Claude takes one `--settings`, the last, so the hooks, the
  /// allow rules and the status line come in the same one.
  Map<String, Object?> settingsWith(Map<String, Object?> settings) {
    final permissions = {
      ...switch (settings['permissions']) {
        final Map<Object?, Object?> held => held.cast<String, Object?>(),
        _ => const <String, Object?>{},
      },
    };
    final denied = switch (permissions['deny']) {
      final List<Object?> held => held,
      _ => const <Object?>[],
    };
    return {
      ...settings,
      if (tools.isNotEmpty)
        'permissions': {
          ...permissions,
          'deny': [
            ...denied,
            for (final tool in tools)
              if (!denied.contains(tool)) tool,
          ],
        },
      if (skills.isNotEmpty)
        'skillOverrides': {
          ...switch (settings['skillOverrides']) {
            final Map<Object?, Object?> held => held.cast<String, Object?>(),
            _ => const <String, Object?>{},
          },
          for (final skill in skills) skill: 'off',
        },
    };
  }

  /// What a Claude launch adds to its environment: with [connectors], the
  /// claude.ai connectors left out.
  Map<String, String> get env =>
      connectors ? const {'ENABLE_CLAUDEAI_MCP_SERVERS': 'false'} : const {};

  /// The features a Codex launch turns off: its apps for [connectors],
  /// then [features], each once.
  List<String> get codexFeatures => {
    if (connectors) 'apps',
    ...features,
  }.toList();
}
