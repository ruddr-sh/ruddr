// The owner's own settings, kept around a live run (S183; AGENTS.md, hc):
// a run's Claude shares the owner's `~/.claude`, and its `/model` and
// `/effort` write their choice into `~/.claude/settings.json` as the
// default for new sessions. Each pick the run types claims the one key its
// command names, at the value it picked (S390): `/effort low` the effort
// key at low, `/model` the model key at its model. Once the session that
// picked ends, and at the run's end, each claimed key goes back alone to
// what it was before the pick, while it still holds the run's value: what
// anyone else changes, any key, meanwhile or after, stays. Codex's
// `~/.codex/config.toml` is only compared: a change there is said, never
// undone.
import 'dart:convert';
import 'dart:io';

/// The commands whose choice Claude writes as the default for new
/// sessions, each with the key of `~/.claude/settings.json` it names.
const pickKeys = {'/model': 'model', '/effort': 'effortLevel'};

final class OwnerSettings {
  OwnerSettings._(this._home, this._codex);

  /// The settings in [home] as they are before the run.
  static OwnerSettings keep(String home) =>
      OwnerSettings._(home, _read('$home/.codex/config.toml'));

  final String _home;
  final String? _codex;

  String get _claudePath => '$_home/.claude/settings.json';

  /// [key] as the file holds it now, as JSON: null for none, or for a file
  /// that isn't there.
  String? _value(String key) => switch (_read(_claudePath)) {
    final String text => switch (jsonDecode(text)) {
      final Map json when json.containsKey(key) => jsonEncode(json[key]),
      _ => null,
    },
    null => null,
  };

  /// Each key a pick claimed: what it was before the run's first pick of
  /// it, and the value the run's last pick of it picked, as JSON; null
  /// until it's read, for a pick typed without its choice.
  final _claims = <String, ({String? before, String? picked})>{};

  /// The key [typed], a line typed into Claude, picks, with its choice:
  /// null for a line that isn't one of [pickKeys]' commands; a null choice
  /// for one typed without it, which opens its menu.
  static ({String key, String? choice})? _pickOf(String typed) {
    final words = typed.trim().split(RegExp(r'\s+'));
    final key = pickKeys[words.first];
    if (key == null) return null;
    return (key: key, choice: words.length > 1 ? words[1] : null);
  }

  /// Whether [typed], a line typed into Claude, is a pick: one of
  /// [pickKeys]' commands, with its choice or without.
  static bool picks(String typed) => _pickOf(typed) != null;

  /// [typed] is about to go into Claude: when it picks ([picks]), it
  /// claims the key its command names, at its choice. Anything else claims
  /// nothing, and neither does a pick of any key but its own (S390).
  void typing(String typed) {
    final pick = _pickOf(typed);
    if (pick == null) return;
    final claimed = _claims[pick.key];
    _claims[pick.key] = (
      before: claimed == null ? _value(pick.key) : claimed.before,
      picked: switch (pick.choice) {
        final String choice => jsonEncode(choice),
        null => null,
      },
    );
  }

  /// The session that picked rested: a pick typed without its choice,
  /// answered in its menu, picked what its key holds now.
  void picked() {
    for (final MapEntry(:key, :value) in [..._claims.entries]) {
      if (value.picked == null) {
        _claims[key] = (before: value.before, picked: _value(key));
      }
    }
  }

  /// Puts back each claimed key that still holds what the run picked; what
  /// it did, a line each.
  List<String> restore() {
    // A pick the run failed in the midst of picked what it holds too.
    picked();
    final said = <String>[];
    final text = _read(_claudePath);
    final json = text == null ? null : jsonDecode(text);
    if (_claims.isNotEmpty && text != null && json is Map) {
      final put = <String>[];
      final left = <String>[];
      for (final MapEntry(:key, :value) in _claims.entries) {
        final now = json.containsKey(key) ? jsonEncode(json[key]) : null;
        if (now == value.before) continue;
        if (now != value.picked) {
          left.add(key);
        } else if (value.before == null) {
          json.remove(key);
          put.add(key);
        } else {
          json[key] = jsonDecode(value.before!);
          put.add(key);
        }
      }
      _claims.clear();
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
