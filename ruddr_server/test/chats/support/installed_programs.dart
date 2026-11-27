import 'dart:convert';
import 'dart:io';

/// What `claude --version`, `codex --version` and `cursor-agent --version`
/// print as a test sets them (S147, S187), each run as hc's login shell
/// would run it: [claude], [codex] and [cursor],
/// or, for null, a program the shell can't find.
final class InstalledPrograms {
  InstalledPrograms({required this.claude, required this.codex, this.cursor});

  String? claude;
  String? codex;
  String? cursor;

  /// Each command asked, in order, as `claude --version`.
  final asked = <String>[];

  Future<ProcessResult> run(String program, List<String> arguments) async {
    asked.add([program, ...arguments].join(' '));
    final printed = switch (program) {
      'claude' => claude,
      'codex' => codex,
      'cursor-agent' => cursor,
      _ => null,
    };
    return printed == null
        ? ProcessResult(0, 127, '', 'bash: $program: command not found\n')
        : ProcessResult(0, 0, '$printed\n', '');
  }
}

/// Claude's turn's end at [at], as Claude Code [version] writes it: each of
/// its lines names its version (S147's probe).
String claudeTurnEndOn(String id, DateTime at, String version) => jsonEncode({
  'type': 'system',
  'subtype': 'turn_duration',
  'durationMs': 1000,
  'uuid': id,
  'timestamp': at.toUtc().toIso8601String(),
  'version': version,
});

/// Codex's session's first line at [at], as Codex [version] writes it as
/// its session starts: the only one that names its version (S147's
/// probe).
String codexSessionMeta(String thread, DateTime at, String version) =>
    jsonEncode({
      'timestamp': at.toUtc().toIso8601String(),
      'type': 'session_meta',
      'payload': {
        'id': thread,
        'timestamp': at.toUtc().toIso8601String(),
        'cwd': '/work',
        'originator': 'codex_cli_rs',
        'cli_version': version,
        'source': 'cli',
      },
    });
