import 'dart:convert';
import 'dart:io';

/// What [installCodexSessionStartHook] did.
enum CodexHookInstall {
  /// It added the entry.
  installed,

  /// The entry was already there; nothing changed.
  alreadyInstalled,
}

/// Adds a `SessionStart` entry running [command] to `hooks.json` in
/// [codexHome] (SPEC §8.2), keeping every other entry: herdr, Orca and Emdash
/// use the same file. An existing file is kept beside it as
/// `hooks.json.bak-<ms>`, and the new one is swapped in whole.
///
/// Throws [FormatException] for a `hooks.json` that isn't the hooks object,
/// without writing anything.
Future<CodexHookInstall> installCodexSessionStartHook({
  required String codexHome,
  required String command,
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
  final present = groups.any(
    (group) =>
        group is Map &&
        group['hooks'] is List &&
        (group['hooks'] as List).any(
          (hook) => hook is Map && hook['command'] == command,
        ),
  );
  if (present) return CodexHookInstall.alreadyInstalled;

  final updated = {
    ...decoded,
    'hooks': {
      ...hooks,
      'SessionStart': [
        ...groups,
        {
          'hooks': [
            {'type': 'command', 'command': command},
          ],
        },
      ],
    },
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
  return CodexHookInstall.installed;
}
