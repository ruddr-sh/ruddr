import '../generated/protocol.dart';

/// How a chat's agent starts in hc (SPEC §8): its argv, environment and
/// labels for `terminal.run`.
final class LaunchRecipe {
  const LaunchRecipe({
    required this.argv,
    required this.env,
    required this.labels,
  });

  /// The recipe for [kind] in chat [chatId], with the hook scripts in
  /// [hooksDirectory] (an absolute path). Throws [ArgumentError] for an
  /// unknown kind.
  ///
  /// A launch's first task isn't in argv: it is typed once the agent is
  /// ready (§8.3), since hc refuses every other send while a first turn
  /// from argv runs.
  factory LaunchRecipe.forAgent({
    required AgentKind kind,
    required int chatId,
    required String hooksDirectory,
    String? model,
  }) {
    final program = switch (kind) {
      AgentKind.claude => [
        'claude',
        '--settings',
        '$hooksDirectory/claude-settings.json',
        if (model != null) ...['--model', model],
      ],
      AgentKind.codex => [
        'codex',
        '--no-daemon',
        '-c',
        'check_for_update_on_startup=false',
        if (model != null) ...['-m', model],
      ],
      AgentKind.unknown => throw ArgumentError.value(kind, 'kind'),
    };
    return LaunchRecipe(
      argv: [...loginShell, ...program],
      env: {'COMMAND_AGENT': '1', 'COMMAND_HOOKS': hooksDirectory},
      labels: {
        'app': 'command',
        'command.agent': kind.name,
        'command.chat': '$chatId',
      },
    );
  }

  /// Through a login shell (D12): hc's PATH lacks `~/.local/bin`. `exec`
  /// makes the agent the terminal's program, and `"$0" "$@"` passes its
  /// arguments without quoting them again.
  static const loginShell = ['/bin/bash', '-lic', r'exec "$0" "$@"'];

  final List<String> argv;
  final Map<String, String> env;
  final Map<String, String> labels;
}
