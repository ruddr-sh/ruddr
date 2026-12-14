import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// What `claude --version`, `codex --version`, `agy --version` and
/// `grok --version` print as a test sets them (S147, S259), each run as
/// hc's login shell would run it: [claude], [codex], [antigravity] and
/// [grok], or, for null, a program the shell can't find. Any other command
/// of a program is its update (S436): what [updates] sets for it, else one
/// that ends 0 and changes nothing. A program's next check, while [held]
/// names it, reads its version as it's asked and answers once the test
/// completes its hold, as a slow check does.
final class InstalledPrograms {
  InstalledPrograms({
    required this.claude,
    required this.codex,
    this.antigravity,
    this.grok,
  });

  String? claude;
  String? codex;
  String? antigravity;
  String? grok;

  /// Each command asked, in order, as `claude --version`.
  final asked = <String>[];

  /// What each program's update does, by its command's name, as `codex`.
  final updates = <String, ProgramUpdate>{};

  /// The next check of each program named here, by its command's name,
  /// waits for its hold to complete before it answers, once.
  final held = <String, Completer<void>>{};

  Future<ProcessResult> run(String program, List<String> arguments) async {
    asked.add([program, ...arguments].join(' '));
    if (arguments case [final first, ...] when first != '--version') {
      return _update(program);
    }
    final printed = switch (program) {
      'claude' => claude,
      'codex' => codex,
      'agy' => antigravity,
      'grok' => grok,
      _ => null,
    };
    await held.remove(program)?.future;
    return printed == null
        ? ProcessResult(0, 127, '', 'bash: $program: command not found\n')
        : ProcessResult(0, 0, '$printed\n', '');
  }

  ProcessResult _update(String program) {
    final update = updates[program];
    if (update == null) return ProcessResult(0, 0, '', '');
    if (update.exitCode == 0 && update.installs != null) {
      switch (program) {
        case 'claude':
          claude = update.installs;
        case 'codex':
          codex = update.installs;
        case 'agy':
          antigravity = update.installs;
        case 'grok':
          grok = update.installs;
      }
    }
    return ProcessResult(0, update.exitCode, update.stdout, update.stderr);
  }
}

/// A program's update as a test sets it (S436): its exit, what it prints,
/// and, for one that ends 0, what its `--version` prints after it; none
/// for one that leaves the version as it was.
typedef ProgramUpdate = ({
  int exitCode,
  String stdout,
  String stderr,
  String? installs,
});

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
