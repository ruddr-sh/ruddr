import 'dart:convert';
import 'dart:io';

/// The events whose hooks in Ruddr's plugin Cursor runs only when your own
/// `~/.cursor/hooks.json` names the same event (S187's probe;
/// other-agents/p11 A), each with the entry that names it there: a command
/// that reads its input and answers as no hook would, so Cursor goes on as
/// it does on its own. Ruddr's work stays in its plugin
/// (`hooks/cursor/on-event.sh`), for its own agents' sessions alone. Its
/// plugin has no reply's hook (`afterAgentResponse`): a reply's figures
/// are its stop's (S187's probe, 2026-11-27), so it names none here.
const cursorEventEntries = {
  'beforeSubmitPrompt': "cat >/dev/null; echo '{\"continue\":true}'",
  'stop': "cat >/dev/null; echo '{}'",
};

/// What [installCursorEventHooks] did.
enum CursorHooksInstall {
  /// It added the entries the file lacked.
  installed,

  /// Each entry was there already; nothing changed.
  alreadyInstalled,
}

/// Adds the entries of [cursorEventEntries] that `hooks.json` in
/// [cursorHome] lacks, each after the event's others, keeping every other
/// entry: Orca's and your status line's use the same file. An existing
/// file is kept beside it as `hooks.json.bak-<ms>`, and the new one is
/// swapped in whole; a file of none starts at Cursor's version 1.
///
/// Throws [FormatException] for a `hooks.json` that isn't Cursor's hooks
/// object, without writing anything.
Future<CursorHooksInstall> installCursorEventHooks({
  required String cursorHome,
  DateTime Function() now = DateTime.now,
}) async {
  final file = File('$cursorHome/hooks.json');
  final existing = file.existsSync() ? await file.readAsString() : null;
  final decoded = existing == null || existing.trim().isEmpty
      ? <String, Object?>{'version': 1}
      : jsonDecode(existing);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('hooks.json is not a JSON object');
  }
  final hooks = decoded['hooks'] ?? <String, Object?>{};
  if (hooks is! Map<String, Object?>) {
    throw const FormatException('"hooks" in hooks.json is not an object');
  }
  final updated = <String, Object?>{...hooks};
  var added = false;
  for (final MapEntry(key: event, value: command)
      in cursorEventEntries.entries) {
    final entries = hooks[event] ?? <Object?>[];
    if (entries is! List<Object?>) {
      throw FormatException('"$event" in hooks.json is not a list');
    }
    if (entries.any((entry) => entry is Map && entry['command'] == command)) {
      continue;
    }
    updated[event] = [
      ...entries,
      {'command': command},
    ];
    added = true;
  }
  if (!added) return CursorHooksInstall.alreadyInstalled;
  await Directory(cursorHome).create(recursive: true);
  if (existing != null) {
    await File(
      '${file.path}.bak-${now().millisecondsSinceEpoch}',
    ).writeAsString(existing);
  }
  final next = File('${file.path}.tmp-$pid');
  await next.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert({...decoded, 'hooks': updated})}\n',
  );
  await next.rename(file.path);
  return CursorHooksInstall.installed;
}
