import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../generated/protocol.dart';

/// What a Claude agent's launch leaves out, as its role's file says (S121,
/// SPEC §8.1, §19): the [skills] its `skills-off:` names, each turned off
/// in Claude's `skillOverrides`; the [tools] its `tools-off:` names, in its
/// `permissions.deny`; and with `connectors: off`, the claude.ai
/// connectors ([connectors]), through ENABLE_CLAUDEAI_MCP_SERVERS. A role
/// without them leaves out nothing, and so does a chat in no role.
final class LeftOut {
  const LeftOut({
    this.skills = const [],
    this.tools = const [],
    this.connectors = false,
  });

  /// What [role]'s agents leave out on [kind]: nothing in no role, and
  /// nothing on Codex, whose launch has no such settings.
  factory LeftOut.of(AgentRole? role, AgentKind kind) =>
      role == null || kind != AgentKind.claude
      ? const LeftOut()
      : LeftOut(
          skills: role.skillsOff ?? const [],
          tools: role.toolsOff ?? const [],
          connectors: role.connectorsOff ?? false,
        );

  final List<String> skills;
  final List<String> tools;
  final bool connectors;

  /// Whether it leaves out nothing.
  bool get isEmpty => skills.isEmpty && tools.isEmpty && !connectors;

  /// Whether its launch's settings differ from the hooks' file, which it
  /// passes merged ([settingsWith]) in the file's place.
  bool get changesSettings => skills.isNotEmpty || tools.isNotEmpty;

  /// The hash its chat keeps of it at each launch (Chat.skillsHash, a
  /// Claude chat's), which tells a change to its role's three keys from
  /// one to its body (§8.6): of its names, each list sorted, so their
  /// order in the file counts for nothing. Null for nothing left out, as a
  /// chat launched before S121 has.
  String? get hash => isEmpty
      ? null
      : sha256
            .convert(
              utf8.encode(
                jsonEncode({
                  'skills': [...skills]..sort(),
                  'tools': [...tools]..sort(),
                  'connectors': connectors,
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

  /// What its launch adds to its environment: with [connectors], the
  /// claude.ai connectors left out.
  Map<String, String> get env =>
      connectors ? const {'ENABLE_CLAUDEAI_MCP_SERVERS': 'false'} : const {};
}
