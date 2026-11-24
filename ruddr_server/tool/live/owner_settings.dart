// The owner's own settings, kept around a live run (S183; AGENTS.md, hc):
// a run's Claude shares the owner's `~/.claude`, and its `/model` and
// `/effort` write their choice into `~/.claude/settings.json` as the
// default for new sessions. The run notes what each of its picks wrote, from
// just before it went in to just after; once the session that picked ends,
// and at the run's end, each key a pick wrote goes back to what it was
// before, while it still holds what the pick wrote: what anyone else
// changes, meanwhile or after, stays. Codex's `~/.codex/config.toml` is
// only compared: a change there is said, never undone.
import 'dart:convert';
import 'dart:io';

/// The keys of `~/.claude/settings.json` a run's `/model` and `/effort`
/// write.
const runKeys = ['model', 'modelSettings', 'effortLevel'];

final class OwnerSettings {
  OwnerSettings._(this._home, this._codex);

  /// The settings in [home] as they are before the run.
  static OwnerSettings keep(String home) =>
      OwnerSettings._(home, _read('$home/.codex/config.toml'));

  final String _home;
  final String? _codex;

  String get _claudePath => '$_home/.claude/settings.json';

  /// [runKeys] as the file holds them now, each as JSON, null for none.
  Map<String, String?>? _keys() => switch (_read(_claudePath)) {
    final String text => switch (jsonDecode(text)) {
      final Map json => {
        for (final key in runKeys)
          key: json.containsKey(key) ? jsonEncode(json[key]) : null,
      },
      _ => null,
    },
    null => null,
  };

  /// What the keys were before a pick, while it goes in.
  Map<String, String?>? _picking;

  /// Each key a pick wrote: what it was before the run's first pick of it,
  /// and what the pick wrote.
  final _wrote = <String, ({String? before, String? wrote})>{};

  /// A pick is about to go in: what it changes until [picked] is the run's.
  void picking() => _picking = _keys();

  /// The pick went in: each key it changed is the run's, with what it
  /// wrote.
  void picked() {
    final (before, now) = (_picking, _keys());
    _picking = null;
    if (before == null || now == null) return;
    for (final key in runKeys) {
      if (before[key] == now[key]) continue;
      _wrote[key] = (
        before: _wrote.containsKey(key) ? _wrote[key]!.before : before[key],
        wrote: now[key],
      );
    }
  }

  /// Puts back each key a pick wrote that still holds what it wrote; what
  /// it did, a line each.
  List<String> restore() {
    // A pick the run failed in the midst of wrote what it wrote too.
    if (_picking != null) picked();
    final said = <String>[];
    final text = _read(_claudePath);
    final json = text == null ? null : jsonDecode(text);
    if (_wrote.isNotEmpty && text != null && json is Map) {
      final put = <String>[];
      final left = <String>[];
      for (final MapEntry(:key, :value) in _wrote.entries) {
        final now = json.containsKey(key) ? jsonEncode(json[key]) : null;
        if (now != value.wrote) {
          left.add(key);
        } else if (value.before == null) {
          json.remove(key);
          put.add(key);
        } else {
          json[key] = jsonDecode(value.before!);
          put.add(key);
        }
      }
      _wrote.clear();
      if (put.isNotEmpty) {
        File(_claudePath).writeAsStringSync(_like(text, json.cast()));
        said.add('~/.claude/settings.json: put back ${put.join(', ')}');
      }
      if (left.isNotEmpty) {
        said.add(
          '~/.claude/settings.json: ${left.join(', ')} changed since the '
          'run\'s pick, not by it: left as it is',
        );
      }
    }
    if (_read('$_home/.codex/config.toml') != _codex) {
      said.add('~/.codex/config.toml changed during the run: left as it is');
    }
    return said;
  }

  static String? _read(String path) {
    final file = File(path);
    return file.existsSync() ? file.readAsStringSync() : null;
  }

  /// [json] written as [original] was: its indent, and its last line's end.
  static String _like(String original, Map<String, Object?> json) {
    final indent = RegExp(r'^( +|\t)"', multiLine: true).firstMatch(original);
    final text = JsonEncoder.withIndent(indent?.group(1) ?? '  ').convert(json);
    return original.endsWith('\n') ? '$text\n' : text;
  }
}
