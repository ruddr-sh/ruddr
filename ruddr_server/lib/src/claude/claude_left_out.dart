import '../agents/left_out.dart';

/// What a Claude launch makes of what its role leaves out (S121, S124;
/// LeftOut): the [LeftOut.skills] turned off in its `skillOverrides`, the
/// [LeftOut.tools] in its `permissions.deny`, and the claude.ai connectors
/// through ENABLE_CLAUDEAI_MCP_SERVERS.
extension ClaudeLeftOut on LeftOut {
  /// Whether a Claude launch's settings differ from the hooks' file, which
  /// it passes merged ([settingsWith]) in the file's place.
  bool get changesSettings => skills.isNotEmpty || tools.isNotEmpty;

  /// [settings], the hooks' settings every Claude launch loads, whole,
  /// with each of [LeftOut.skills] turned off in its `skillOverrides` and
  /// each of [LeftOut.tools] added to its `permissions.deny`, after what it
  /// holds of either: Claude takes one `--settings`, the last, so the
  /// hooks, the allow rules and the status line come in the same one.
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

  /// What a Claude launch adds to its environment: with
  /// [LeftOut.connectors], the claude.ai connectors left out.
  Map<String, String> get env =>
      connectors ? const {'ENABLE_CLAUDEAI_MCP_SERVERS': 'false'} : const {};
}
