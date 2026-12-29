import 'dart:convert';
import 'dart:io';

import 'package:toml/toml.dart';
import 'package:yaml_edit/yaml_edit.dart';

import '../projects/folder_moves.dart' show replaceFile;
import 'codex_hooks.dart';

/// Takes what Ruddr wrote in your Codex's [home] back out of it, as Ruddr is
/// removed (L709): its entries in `hooks.json`, with the trust of each in
/// `config.toml` ([removeCodexHooks]), and `rules/ruddr.rules`, a file of its
/// own ([installCodexUnitRule]). All else there stays as it is. Each is logged
/// to [log], one it can't take out with why, and none stops the others.
Future<void> leaveCodexHome(
  String home,
  void Function(String line) log,
) async {
  final hooks = '$home/hooks.json';
  try {
    if (await removeCodexHooks(codexHome: home, log: log)) {
      log("Ruddr's hooks are out of $hooks.");
    }
  } on FormatException {
    log("$hooks can't be read, so it stays as it is.");
  } on Exception catch (error) {
    log("Ruddr's hooks couldn't be taken out of $hooks: $error");
  }
  final rules = File('$home/rules/ruddr.rules');
  try {
    if (await rules.exists()) {
      await rules.delete();
      log('${rules.path} is removed.');
    }
  } on FileSystemException catch (error) {
    log("${rules.path} couldn't be removed: ${error.message}.");
  }
}

/// Takes Ruddr's entries out of `hooks.json` in [codexHome], each known by
/// the event it runs at and the exact command it runs, today's or one from
/// before it ([CodexHookEntry]), wherever it stands there; whether it changed
/// the file. A group and an event that held nothing else go with it, and so
/// does a file that held nothing else, but a link, which keeps an empty one.
/// The rest is kept as it's written, or, where the file is written in a way
/// this can't cut from, in its meaning.
///
/// Codex keeps its trust of a hook by the hook's place in the file, so the
/// trust of each of yours that stood after one of Ruddr's moves with it
/// ([_trustMoved]), and Codex asks about none of them again.
///
/// Throws [FormatException] for a file that isn't Codex's hooks object, which
/// it leaves as it is.
Future<bool> removeCodexHooks({
  required String codexHome,
  required void Function(String line) log,
}) async {
  final file = File('$codexHome/hooks.json');
  if (!await file.exists()) return false;
  final text = await file.readAsString();
  if (text.trim().isEmpty) return false;
  final decoded = jsonDecode(text);
  if (decoded is! Map<String, Object?>) {
    throw const FormatException('hooks.json is not a JSON object');
  }
  final hooks = decoded['hooks'];
  if (hooks == null) return false;
  if (hooks is! Map<String, Object?>) {
    throw const FormatException('"hooks" in hooks.json is not an object');
  }
  final cuts = <List<Object>>[];
  final left = <String, Object?>{...hooks};
  final moved = <String, String?>{};
  for (final (event, commands) in _ours) {
    final groups = hooks[event];
    if (groups is! List<Object?>) continue;
    final kept = <Object?>[];
    final within = <List<Object>>[];
    for (final (g, group) in groups.indexed) {
      final its = group is Map<String, Object?> ? group['hooks'] : null;
      if (its is! List<Object?>) {
        kept.add(group);
        continue;
      }
      final yours = <Object?>[];
      final out = <List<Object>>[];
      for (final (h, hook) in its.indexed) {
        final place = _placeOf(event, g, h);
        if (hook is Map && commands.contains(hook['command'])) {
          out.add(['hooks', event, g, 'hooks', h]);
          moved[place] = null;
        } else {
          final now = _placeOf(event, kept.length, yours.length);
          if (now != place) moved[place] = now;
          yours.add(hook);
        }
      }
      if (out.isEmpty) {
        kept.add(group);
      } else if (yours.isEmpty) {
        within.add(['hooks', event, g]);
      } else {
        kept.add({...group! as Map<String, Object?>, 'hooks': yours});
        within.addAll(out);
      }
    }
    if (within.isEmpty) continue;
    if (kept.isEmpty) {
      left.remove(event);
      cuts.add(['hooks', event]);
    } else {
      left[event] = kept;
      cuts.addAll(within);
    }
  }
  if (cuts.isEmpty) return false;
  final rest = {...decoded, 'hooks': left};
  if (left.isEmpty) {
    rest.remove('hooks');
    cuts
      ..clear()
      ..add(['hooks']);
  }
  if (rest.isNotEmpty) {
    await replaceFile(file, _cut(text, cuts, rest));
  } else if (await FileSystemEntity.isLink(file.path)) {
    await replaceFile(file, '{}\n');
  } else {
    await file.delete();
  }
  await _moveTrust(codexHome, moved, log);
  return true;
}

/// Ruddr's entries: each event, and the commands Ruddr runs or ran at it.
final _ours = [
  for (final entry in const [codexSessionStartEntry, codexPermissionEntry])
    (entry.event, {entry.command, ...entry.replaces}),
];

/// Where Codex says a hook stands: its event in snake case, its group, and
/// its place in it, `session_start:0:0`.
String _placeOf(String event, int group, int hook) {
  final snake = event.replaceAllMapped(
    RegExp('(?!^)[A-Z]'),
    (capital) => '_${capital[0]}',
  );
  return '${snake.toLowerCase()}:$group:$hook';
}

/// [text], a JSON file's, without what stands at each of [cuts], and all else
/// as it's written, where it then reads as [rest]; else [rest], written anew.
/// The last goes first, so that each place still names what it did.
String _cut(String text, List<List<Object>> cuts, Map<String, Object?> rest) {
  final meant = jsonEncode(rest);
  try {
    final editor = YamlEditor(text);
    cuts.reversed.forEach(editor.remove);
    final cut = editor.toString();
    if (jsonEncode(jsonDecode(cut)) == meant) return cut;
  } on Object {
    // Written in a way the editor doesn't take, as with tabs.
  }
  return '${const JsonEncoder.withIndent('  ').convert(rest)}\n';
}

/// Has Codex's `config.toml` in [codexHome] keep its trust of each hook of
/// `hooks.json` where that hook stands now, by [moved]: each place that
/// changes, and the new one, or null for a hook that's gone. A file this can't
/// tell the trust of apart from the rest stays as it is, and [log] is told:
/// Codex then asks once about the hooks that moved.
Future<void> _moveTrust(
  String codexHome,
  Map<String, String?> moved,
  void Function(String line) log,
) async {
  final config = File('$codexHome/config.toml');
  if (!await config.exists()) return;
  try {
    final text = await config.readAsString();
    final now = _trustMoved(text, '$codexHome/hooks.json', moved);
    if (now == null) {
      log("Codex's trust of Ruddr's hooks stays in ${config.path}.");
    } else if (now != text) {
      await replaceFile(config, now);
    }
  } on Exception {
    log("${config.path} can't be read, so it stays as it is.");
  }
}

/// [text], a `config.toml`, with each table `[hooks.state."<hooks>:<place>"]`
/// under the place [moved] gives it, or gone, and the rest as it's written;
/// null where that doesn't read as meant, as for a trust written another way.
String? _trustMoved(String text, String hooks, Map<String, String?> moved) {
  final before = TomlDocument.parse(text).toMap();
  final state = switch (before) {
    {'hooks': {'state': final Map<String, Object?> state}} => state,
    _ => const <String, Object?>{},
  };
  final keys = {
    for (final MapEntry(:key, :value) in moved.entries)
      if (state.containsKey('$hooks:$key'))
        '$hooks:$key': value == null ? null : '$hooks:$value',
  };
  if (keys.isEmpty) return text;
  final meant = {
    for (final MapEntry(:key, :value) in state.entries)
      if (!keys.containsKey(key)) key: value,
    for (final MapEntry(:key, :value) in keys.entries) ?value: state[key],
  };

  final lines = <String>[];
  var goes = false;
  for (final line in text.split('\n')) {
    if (_table.hasMatch(line)) {
      final key = keys.keys
          .where((key) => _stateOf(key).contains(line.trim()))
          .firstOrNull;
      final to = keys[key];
      goes = key != null && to == null;
      if (to != null) {
        lines.add(line.replaceFirst(line.trim(), _stateOf(to).first));
        continue;
      }
    }
    if (!goes) lines.add(line);
  }
  final now = lines.join('\n');
  try {
    final after = TomlDocument.parse(now).toMap();
    final its = switch (after) {
      {'hooks': {'state': final Map<String, Object?> state}} => state,
      _ => const <String, Object?>{},
    };
    return _same(its, meant) &&
            _same(_withoutState(after), _withoutState(before))
        ? now
        : null;
  } on TomlException {
    return null;
  }
}

/// A line that starts a table of TOML's, or one of an array of them.
final _table = RegExp(r'^\s*\[');

/// How the head of [key]'s table under `hooks.state` is written, by Codex
/// first.
List<String> _stateOf(String key) => [
  '[hooks.state.${jsonEncode(key)}]',
  "[hooks.state.'$key']",
];

/// [config] without its `hooks.state`, nor a `hooks` that held nothing else.
Map<String, Object?> _withoutState(Map<String, Object?> config) {
  final hooks = config['hooks'];
  if (hooks is! Map<String, Object?>) return config;
  final rest = {...hooks}..remove('state');
  return {...config}
    ..remove('hooks')
    ..addAll({
      if (rest.isNotEmpty) 'hooks': rest,
    });
}

/// Whether [a] and [b], as TOML reads them, say the same, in any order.
bool _same(Object? a, Object? b) => switch ((a, b)) {
  (final Map<Object?, Object?> a, final Map<Object?, Object?> b) =>
    a.length == b.length &&
        a.keys.every((key) => b.containsKey(key) && _same(a[key], b[key])),
  (final List<Object?> a, final List<Object?> b) =>
    a.length == b.length &&
        a.indexed.every((each) => _same(each.$2, b[each.$1])),
  _ => a == b || '$a' == '$b',
};
