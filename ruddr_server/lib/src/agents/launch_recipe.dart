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
  /// [hooksDirectory] (an absolute path), its [model] and [effort], and
  /// the [session] it resumes (§8.5): a Claude session id or a Codex thread
  /// id, the [instructions] it gets as its own (§19), a role's body:
  /// Claude's appended system prompt, Codex's developer instructions, and
  /// the [token] its calls of the agents' CLI carry, in RUDDR_TOKEN (§20).
  /// Throws [ArgumentError] for an unknown kind.
  ///
  /// A launch's first task isn't in argv: it is typed once the agent is
  /// ready (§8.3), since hc refuses every other send while a first turn
  /// from argv runs.
  factory LaunchRecipe.forAgent({
    required AgentKind kind,
    required int chatId,
    required String hooksDirectory,
    String? model,
    String? effort,
    String? session,
    String? instructions,
    String? token,
  }) {
    final program = switch (kind) {
      AgentKind.claude => [
        'claude',
        '--settings',
        '$hooksDirectory/claude-settings.json',
        if (model != null) ...['--model', model],
        if (effort != null) ...['--effort', effort],
        if (instructions != null) ...['--append-system-prompt', instructions],
        if (session != null) ...['--resume', session],
      ],
      AgentKind.codex => [
        'codex',
        '--no-daemon',
        '-c',
        'check_for_update_on_startup=false',
        if (model != null) ...['-m', model],
        if (effort != null) ...['-c', 'model_reasoning_effort=$effort'],
        if (instructions != null) ...[
          '-c',
          'developer_instructions=${tomlString(instructions)}',
        ],
        if (session != null) ...['resume', session],
      ],
      AgentKind.unknown => throw ArgumentError.value(kind, 'kind'),
    };
    return LaunchRecipe(
      argv: [...loginShell, ...program],
      env: {
        'RUDDR_AGENT': '1',
        'RUDDR_HOOKS': hooksDirectory,
        'RUDDR_TOKEN': ?token,
      },
      labels: {
        'app': 'ruddr',
        'ruddr.agent': kind.name,
        'ruddr.chat': '$chatId',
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

/// [text] as a TOML basic string, for a Codex `-c` value: Codex reads a
/// value as TOML, and only one that isn't TOML as the raw text, so a text
/// that looks like a number, a list or a quoted string would change.
String tomlString(String text) {
  final out = StringBuffer('"');
  for (final rune in text.runes) {
    switch (rune) {
      case 0x22:
        out.write(r'\"');
      case 0x5c:
        out.write(r'\\');
      case 0x09:
        out.write(r'\t');
      case 0x0a:
        out.write(r'\n');
      case 0x0d:
        out.write(r'\r');
      case < 0x20 || 0x7f:
        out.write('\\u${rune.toRadixString(16).padLeft(4, '0')}');
      default:
        out.writeCharCode(rune);
    }
  }
  out.write('"');
  return out.toString();
}
