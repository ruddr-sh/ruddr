// The hooks a live run's agent runs (S183): a copy of the repository's,
// each named one behind a wrapper that keeps its input and when it ran and
// ended, then runs the real one with that input, its answer and its exit
// as the real one's.
import 'dart:io';

/// The hooks whose input a live run keeps.
const recordedHooks = ['on-session-start', 'on-permission', 'on-ask'];

/// A copy of [repoHooks] in [into], its [recordedHooks] each keeping, in
/// [out], its input as `<ns>-<name>.json` and its end as `<ns>-<name>.end`,
/// `<ns>` the time it ran, in nanoseconds since the epoch; with [lines],
/// Claude's status line keeping each line it draws there, for the run to
/// read as the server does (RunStatusLines, S566); [into].
Future<String> recordingHooks(
  String repoHooks,
  String into,
  String out, {
  String? lines,
}) async {
  await Directory(out).create(recursive: true);
  final copied = await Process.run('cp', ['-r', repoHooks, into]);
  if (copied.exitCode != 0) throw StateError('cp: ${copied.stderr}');
  for (final name in recordedHooks) {
    final hook = File('$into/$name.sh');
    if (!hook.existsSync()) continue;
    await hook.rename('$into/$name.real.sh');
    await File('$into/$name.sh').writeAsString(
      '#!/bin/sh\n'
      'at=\$(date +%s%N)\n'
      'j=\$(cat)\n'
      'printf \'%s\' "\$j" > "$out/\$at-$name.json"\n'
      'printf \'%s\' "\$j" | "$into/$name.real.sh"\n'
      'code=\$?\n'
      'date +%s%N > "$out/\$at-$name.end"\n'
      'exit \$code\n',
    );
    final made = await Process.run('chmod', ['+x', '$into/$name.sh']);
    if (made.exitCode != 0) throw StateError('chmod: ${made.stderr}');
  }
  // Antigravity's status line (S259), its newest input alone, which names
  // the account the run hides (contract_live.dart's hidesOf), and no
  // recording of the kit's.
  final statusLine = File('$into/$antigravityStatusLine');
  if (statusLine.existsSync()) {
    final real = '$into/antigravity/statusline.real.sh';
    await statusLine.rename(real);
    await File('$into/$antigravityStatusLine').writeAsString(
      '#!/bin/sh\n'
      'j=\$(cat)\n'
      'printf \'%s\' "\$j" > "$out/$statusLineInput"\n'
      'printf \'%s\' "\$j" | "$real" "\$@"\n',
    );
    final made = await Process.run('chmod', [
      '+x',
      '$into/$antigravityStatusLine',
    ]);
    if (made.exitCode != 0) throw StateError('chmod: ${made.stderr}');
  }
  // Claude's status line (S566), each line it draws kept whole in [lines]
  // as `<ns>.line`, the terminal it drew in on its first line, then the
  // line's input, written beside it and moved in, so a reader never finds
  // half of one; then the real one, with the same input.
  final claudeLine = File('$into/$claudeStatusLine');
  if (lines != null && claudeLine.existsSync()) {
    await Directory(lines).create(recursive: true);
    final real = '$into/statusline.real.sh';
    await claudeLine.rename(real);
    await File('$into/$claudeStatusLine').writeAsString(
      '#!/bin/sh\n'
      'at=\$(date +%s%N)\n'
      'j=\$(cat; printf .)\n'
      'j=\${j%.}\n'
      'printf \'%s\\n%s\' "\${HC_TERMINAL_ID:-}" "\$j" > "$lines/.\$at.part"\n'
      'mv "$lines/.\$at.part" "$lines/\$at$statusLineEnding"\n'
      'printf \'%s\' "\$j" | "$real" "\$@"\n',
    );
    final made = await Process.run('chmod', ['+x', '$into/$claudeStatusLine']);
    if (made.exitCode != 0) throw StateError('chmod: ${made.stderr}');
  }
  return into;
}

/// Claude's status line, in the hooks' folder.
const claudeStatusLine = 'statusline.sh';

/// How the name of each line Claude's status line kept ends.
const statusLineEnding = '.line';

/// Antigravity's status line, in the hooks' folder.
const antigravityStatusLine = 'antigravity/statusline.sh';

/// The file a live run keeps the newest input of Antigravity's status
/// line in, in its hooks' recordings.
const statusLineInput = 'antigravity-statusline.json';

/// One hook a live run kept: its name, its input, and when it ran and
/// ended, in nanoseconds since the epoch.
typedef KeptHook = ({String name, String input, int at, int? end});

/// The hooks kept in [out], in the order they ran.
List<KeptHook> keptHooks(String out) {
  final folder = Directory(out);
  if (!folder.existsSync()) return const [];
  final kept = <KeptHook>[];
  for (final file in folder.listSync().whereType<File>()) {
    final name = file.uri.pathSegments.last;
    final match = RegExp(r'^(\d+)-(.+)\.json$').firstMatch(name);
    if (match == null) continue;
    final ended = File('$out/${match[1]}-${match[2]}.end');
    kept.add((
      name: match[2]!,
      input: file.readAsStringSync(),
      at: int.parse(match[1]!),
      end: ended.existsSync()
          ? int.parse(ended.readAsStringSync().trim())
          : null,
    ));
  }
  return kept..sort((a, b) => a.at.compareTo(b.at));
}

/// The event a hook script is the agent's hook for.
const hookEvents = {
  'on-session-start': 'SessionStart',
  'on-permission': 'PermissionRequest',
  'on-ask': 'PreToolUse',
};
