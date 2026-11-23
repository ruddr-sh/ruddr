import 'dart:convert';
import 'dart:io';

/// The command Codex's `SessionStart` entry runs (SPEC §8.2): the hook in
/// `$RUDDR_HOOKS`, the folder the server sets at each launch, so it follows
/// the server whether it runs as the service or from a checkout. An agent
/// started before the rename to Ruddr has `$COMMAND_HOOKS` instead. In a
/// Codex the server didn't launch, it reads the hook's input and does
/// nothing.
const codexSessionStartCommand =
    r'hooks=${RUDDR_HOOKS:-${COMMAND_HOOKS:-}}; '
    r'test -n "$hooks" && exec "$hooks/on-session-start.sh"; cat >/dev/null';

/// The command the entry ran before the rename (2026-11-08), as the owner
/// trusted it: an install puts [codexSessionStartCommand] in its place.
const formerCodexSessionStartCommand =
    r'test -n "$COMMAND_HOOKS" && exec "$COMMAND_HOOKS/on-session-start.sh"; '
    'cat >/dev/null';

/// What [installCodexSessionStartHook] did.
enum CodexHookInstall {
  /// It added the entry.
  installed,

  /// It ran a command it replaces, which now runs the new one instead.
  replaced,

  /// The entry was already there; nothing changed.
  alreadyInstalled,
}

/// Adds a `SessionStart` entry running [command] to `hooks.json` in
/// [codexHome] (SPEC §8.2), keeping every other entry: herdr, Orca and Emdash
/// use the same file. A hook running one of the commands it [replaces] runs
/// [command] from then on, where it was, or goes when [command] already
/// runs. An existing file is kept beside it as `hooks.json.bak-<ms>`, and
/// the new one is swapped in whole.
///
/// Throws [FormatException] for a `hooks.json` that isn't the hooks object,
/// without writing anything.
Future<CodexHookInstall> installCodexSessionStartHook({
  required String codexHome,
  required String command,
  List<String> replaces = const [],
  DateTime Function() now = DateTime.now,
}) async {
  final file = File('$codexHome/hooks.json');
  final existing = file.existsSync() ? await file.readAsString() : null;
  final decoded = existing == null || existing.trim().isEmpty
      ? <String, Object?>{}
      : jsonDecode(existing);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('hooks.json is not a JSON object');
  }
  final hooks = decoded['hooks'] ?? <String, Object?>{};
  if (hooks is! Map<String, Object?>) {
    throw const FormatException('"hooks" in hooks.json is not an object');
  }
  final groups = hooks['SessionStart'] ?? <Object?>[];
  if (groups is! List<Object?>) {
    throw const FormatException('"SessionStart" in hooks.json is not a list');
  }
  bool replaced(Object? hook) =>
      hook is Map && replaces.contains(hook['command']);
  bool anyHook(bool Function(Object? hook) test) => groups.any(
    (group) =>
        group is Map &&
        group['hooks'] is List &&
        (group['hooks'] as List).any(test),
  );
  final present = anyHook((hook) => hook is Map && hook['command'] == command);
  final replacing = anyHook(replaced);
  if (present && !replacing) return CodexHookInstall.alreadyInstalled;

  final List<Object?> sessionStart;
  if (replacing) {
    var placed = present;
    sessionStart = [];
    for (final group in groups) {
      if (group is! Map || group['hooks'] is! List) {
        sessionStart.add(group);
        continue;
      }
      final kept = <Object?>[];
      for (final hook in group['hooks'] as List) {
        if (!replaced(hook)) {
          kept.add(hook);
        } else if (!placed) {
          kept.add({...hook as Map, 'command': command});
          placed = true;
        }
      }
      if (kept.isNotEmpty) sessionStart.add({...group, 'hooks': kept});
    }
  } else {
    sessionStart = [
      ...groups,
      {
        'hooks': [
          {'type': 'command', 'command': command},
        ],
      },
    ];
  }
  final updated = {
    ...decoded,
    'hooks': {...hooks, 'SessionStart': sessionStart},
  };
  await Directory(codexHome).create(recursive: true);
  if (existing != null) {
    await File(
      '${file.path}.bak-${now().millisecondsSinceEpoch}',
    ).writeAsString(existing);
  }
  final next = File('${file.path}.tmp-$pid');
  await next.writeAsString(
    '${const JsonEncoder.withIndent('  ').convert(updated)}\n',
  );
  await next.rename(file.path);
  return replacing ? CodexHookInstall.replaced : CodexHookInstall.installed;
}

/// The rules a Codex member needs for the team through Ruddr (S79, S107,
/// L161, S165; team/p9 A), run with no approval and outside its sandbox: a
/// member's verbs of `ruddr unit`, `next`, `show`, `done`, `ask`,
/// `findings` and `pass`, `ruddr agent send` to any of its targets,
/// `coordinator`, the member's own by their tie whatever its role or name,
/// a sibling's name or `chat:<n>`, so the rule names none, and `ruddr
/// agent compact`, whose server says whom a caller may compact. The rest
/// of `ruddr agent` still asks. Codex matches a command's own words only:
/// one fed by a here-document, a redirect or a pipe is off the rule, so
/// `done`, `ask`, `findings`, `send` and `compact` read their text from
/// `--file` too (docs/probes/s107-probe.txt).
const codexUnitRule =
    'prefix_rule(pattern=["ruddr", "unit", '
    '["next", "show", "done", "ask", "findings", "pass"]], '
    'decision="allow")\n'
    'prefix_rule(pattern=["ruddr", "agent", "send"], decision="allow")\n'
    'prefix_rule(pattern=["ruddr", "agent", "compact"], decision="allow")\n';

/// Writes [codexUnitRule] as `rules/ruddr.rules` in [codexHome], the file
/// of Ruddr's own beside the owner's, as the server starts (S107): whole,
/// so one from before is replaced, and only when it differs. Returns
/// whether it changed the file.
Future<bool> installCodexUnitRule({required String codexHome}) async {
  final file = File('$codexHome/rules/ruddr.rules');
  if (await file.exists() && await file.readAsString() == codexUnitRule) {
    return false;
  }
  await file.parent.create(recursive: true);
  final next = File('${file.path}.tmp-$pid');
  await next.writeAsString(codexUnitRule);
  await next.rename(file.path);
  return true;
}
