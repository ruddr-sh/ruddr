import 'dart:convert';
import 'dart:io';

import '../machine/provider_accounts.dart' show AccountTalk;
import '../server_clock.dart';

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

/// The command Codex's `PermissionRequest` entry runs (S189): the hook in
/// `$RUDDR_HOOKS`, as [codexSessionStartCommand] runs its own, told it's
/// Codex's, so it asks only where Codex's reviewer is you. In a Codex the
/// server didn't launch, it reads the request and says nothing, so Codex
/// asks as without it.
const codexPermissionCommand =
    r'hooks=${RUDDR_HOOKS:-${COMMAND_HOOKS:-}}; '
    r'test -n "$hooks" && exec "$hooks/on-permission.sh" codex; '
    'cat >/dev/null';

/// Whether [codexHome]'s `hooks.json` holds Ruddr's `PermissionRequest`
/// entry, its command [codexPermissionCommand], as the installer writes it
/// (S189); false for no such file, or one it can't read or decode. Read
/// again only once the file changed, as each launch and each look at a
/// running Codex asks it.
bool codexPermissionHookIn(String codexHome) {
  final file = File('$codexHome/hooks.json');
  final FileStat stat;
  try {
    stat = file.statSync();
  } on FileSystemException {
    return false;
  }
  if (stat.type == FileSystemEntityType.notFound) {
    _permissionHooks.remove(codexHome);
    return false;
  }
  final seen = (modified: stat.modified, size: stat.size);
  if (_permissionHooks[codexHome] case (
    :final at,
    :final holds,
  ) when at == seen) {
    return holds;
  }
  var holds = false;
  try {
    if (jsonDecode(file.readAsStringSync()) case {
      'hooks': {'PermissionRequest': final List groups},
    }) {
      for (final group in groups) {
        if (group case {'hooks': final List hooks}) {
          for (final hook in hooks) {
            if (hook case {
              'command': final String command,
            } when command == codexPermissionCommand) {
              holds = true;
            }
          }
        }
      }
    }
  } on Object {
    holds = false;
  }
  _permissionHooks[codexHome] = (at: seen, holds: holds);
  return holds;
}

/// What [codexPermissionHookIn] read of each home's `hooks.json`, by when
/// it was changed and its size then.
final _permissionHooks =
    <String, ({({DateTime modified, int size}) at, bool holds})>{};

/// One of Ruddr's entries in Codex's `hooks.json`: the [event] it runs at,
/// the [command] it runs, the tools it's for ([matcher], any when null), how
/// many seconds Codex lets it run ([timeout], Codex's own 600 when null),
/// and the commands from before it that it [replaces].
typedef CodexHookEntry = ({
  String event,
  String command,
  String? matcher,
  int? timeout,
  List<String> replaces,
});

/// The `SessionStart` entry (SPEC §8.2).
const CodexHookEntry codexSessionStartEntry = (
  event: 'SessionStart',
  command: codexSessionStartCommand,
  matcher: null,
  timeout: null,
  replaces: [formerCodexSessionStartCommand],
);

/// The `PermissionRequest` entry (S189): Allow? for the commands of its
/// shell, `Bash` as Codex names that tool, the one a probe read; the rest
/// keep Codex's own screen. Codex lets a hook run for its `timeout` with no
/// limit of its own but the 3 s of `SessionEnd` and `Interrupt`
/// (`normalize_command_hook`, 0.169): an hour, as Claude's, while the hook
/// gives up at 3500 s and Codex shows its screen.
const CodexHookEntry codexPermissionEntry = (
  event: 'PermissionRequest',
  command: codexPermissionCommand,
  matcher: 'Bash',
  timeout: 3600,
  replaces: [],
);

/// What [installCodexHooks] did with an entry.
enum CodexHookInstall {
  /// It added the entry.
  installed,

  /// It ran a command it replaces, which now runs the new one instead.
  replaced,

  /// The entry was already there; nothing changed.
  alreadyInstalled,
}

/// Adds the `SessionStart` entry running [command] to `hooks.json` in
/// [codexHome] ([installCodexHooks]), in the place of each of the commands
/// it [replaces].
Future<CodexHookInstall> installCodexSessionStartHook({
  required String codexHome,
  required String command,
  List<String> replaces = const [],
  DateTime Function() now = serverNow,
}) async => (await installCodexHooks(
  codexHome: codexHome,
  entries: [
    (
      event: 'SessionStart',
      command: command,
      matcher: null,
      timeout: null,
      replaces: replaces,
    ),
  ],
  now: now,
)).single;

/// Adds each of [entries] to `hooks.json` in [codexHome] (SPEC §8.2;
/// S189), keeping every other entry: herdr, Orca and Emdash use the same
/// file. A hook running one of the commands an entry replaces runs its
/// command from then on, where it was, or goes when its command already
/// runs. An existing file is kept beside it as `hooks.json.bak-<ms>`, and
/// the new one is swapped in whole, once for all of them. Returns what it
/// did with each, in their order.
///
/// Throws [FormatException] for a `hooks.json` that isn't the hooks object,
/// without writing anything.
Future<List<CodexHookInstall>> installCodexHooks({
  required String codexHome,
  required List<CodexHookEntry> entries,
  DateTime Function() now = serverNow,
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
  final events = {...hooks};
  final done = <CodexHookInstall>[];
  for (final entry in entries) {
    final groups = events[entry.event] ?? <Object?>[];
    if (groups is! List<Object?>) {
      throw FormatException('"${entry.event}" in hooks.json is not a list');
    }
    final (result, placed) = _placed(groups, entry);
    events[entry.event] = placed;
    done.add(result);
  }
  if (done.every((each) => each == CodexHookInstall.alreadyInstalled)) {
    return done;
  }
  final updated = {...decoded, 'hooks': events};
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
  return done;
}

/// [groups], one event's in `hooks.json`, with [entry] in them, and what
/// that did.
(CodexHookInstall, List<Object?>) _placed(
  List<Object?> groups,
  CodexHookEntry entry,
) {
  bool replaced(Object? hook) =>
      hook is Map && entry.replaces.contains(hook['command']);
  bool anyHook(bool Function(Object? hook) test) => groups.any(
    (group) =>
        group is Map &&
        group['hooks'] is List &&
        (group['hooks'] as List).any(test),
  );
  final present = anyHook(
    (hook) => hook is Map && hook['command'] == entry.command,
  );
  final replacing = anyHook(replaced);
  if (present && !replacing) return (CodexHookInstall.alreadyInstalled, groups);
  if (!replacing) {
    return (
      CodexHookInstall.installed,
      [
        ...groups,
        {
          'matcher': ?entry.matcher,
          'hooks': [
            {
              'type': 'command',
              'command': entry.command,
              'timeout': ?entry.timeout,
            },
          ],
        },
      ],
    );
  }
  var placed = present;
  final kept = <Object?>[];
  for (final group in groups) {
    if (group is! Map || group['hooks'] is! List) {
      kept.add(group);
      continue;
    }
    final hooks = <Object?>[];
    for (final hook in group['hooks'] as List) {
      if (!replaced(hook)) {
        hooks.add(hook);
      } else if (!placed) {
        hooks.add({...hook as Map, 'command': entry.command});
        placed = true;
      }
    }
    if (hooks.isNotEmpty) kept.add({...group, 'hooks': hooks});
  }
  return (CodexHookInstall.replaced, kept);
}

/// What [trustCodexHook] did.
enum CodexHookTrust {
  /// Codex trusts the entry now.
  trusted,

  /// Codex trusted the entry already; nothing was written.
  alreadyTrusted,

  /// Codex lists no such entry.
  notListed,
}

/// Trusts Ruddr's [entry] in your Codex's `hooks.json`, its home's,
/// through Codex's own app server on [talk], introduced already (S189):
/// as its "Trust all and continue" does for each hook, for that one alone,
/// so no Codex start asks to review it. Codex lists its hooks for [cwd],
/// each with the key and the hash it trusts it by (`hooks/list`), and the
/// entry's hash is written as its trusted one under `hooks.state` in its
/// `config.toml` (`config/batchWrite`): Codex hashes it as it does, never
/// Ruddr. A listing in a shape it doesn't know, or an entry with no key or
/// hash, lists none of it ([CodexHookTrust.notListed]).
///
/// Throws AccountException when a call fails.
Future<CodexHookTrust> trustCodexHook(
  AccountTalk talk, {
  required CodexHookEntry entry,
  required String cwd,
}) async {
  final listed = await talk.call('hooks/list', {
    'cwds': [cwd],
  });
  // Codex names its events in camel case: permissionRequest.
  final event = '${entry.event[0].toLowerCase()}${entry.event.substring(1)}';
  final ours = [
    if (listed['data'] case final List data)
      for (final cwdHooks in data)
        if (cwdHooks case {'hooks': final List hooks})
          for (final hook in hooks)
            if (hook case {
              'eventName': final String name,
              'handlerType': 'command',
              'command': final String command,
              // Yours, from `$CODEX_HOME`, as the installer wrote it.
              'source': 'user',
              'key': final String key,
              'currentHash': final String hash,
            } when name == event && command == entry.command)
              (key: key, hash: hash, trusted: hook['trustStatus'] == 'trusted'),
  ];
  if (ours.isEmpty) return CodexHookTrust.notListed;
  final untrusted = [
    for (final hook in ours)
      if (!hook.trusted) hook,
  ];
  if (untrusted.isEmpty) return CodexHookTrust.alreadyTrusted;
  await talk.call('config/batchWrite', {
    'edits': [
      {
        'keyPath': 'hooks.state',
        'value': {
          for (final hook in untrusted) hook.key: {'trusted_hash': hook.hash},
        },
        'mergeStrategy': 'upsert',
      },
    ],
    'reloadUserConfig': false,
  });
  return CodexHookTrust.trusted;
}

/// The rules a Codex member needs for the team through Ruddr (S79, S107,
/// L161; team/p9 A), run with no approval and outside its sandbox: a
/// member's verbs of `ruddr unit`, `next`, `show`, `done`, `ask`,
/// `findings`, `pass` and `try` (S679), and `ruddr agent send` to any of
/// its targets,
/// `coordinator`, the member's own by their tie whatever its role or name,
/// a sibling's name or `chat:<n>`, so the rule names none; and the
/// navigator's `ruddr rows`, `add`, `mark` and `ls` (S372), so no Allow?
/// asks for each row it marks after a land. The rest of `ruddr agent`
/// still asks, `ruddr agent compact` too since S175, as no member compacts
/// (rollback/p1 A). Codex matches a command's own words only: one fed by
/// a here-document, a redirect or a pipe is off the rule, so `done`,
/// `ask`, `findings`, `send`, `rows add` and `rows mark` read their text
/// from `--file` too (docs/probes/s107-probe.txt).
const codexUnitRule =
    'prefix_rule(pattern=["ruddr", "unit", '
    '["next", "show", "done", "ask", "findings", "pass", "try"]], '
    'decision="allow")\n'
    'prefix_rule(pattern=["ruddr", "agent", "send"], decision="allow")\n'
    'prefix_rule(pattern=["ruddr", "rows", ["add", "mark", "ls"]], '
    'decision="allow")\n';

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
