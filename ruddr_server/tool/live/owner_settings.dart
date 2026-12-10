// The owner's own settings, kept around a live run (S183; AGENTS.md, hc):
// a run's Claude shares the owner's `~/.claude`, and its `/model` and
// `/effort` write their choice into `~/.claude/settings.json` as the
// default for new sessions. Each pick the run makes claims the one key its
// command names, at the value it picked (S390, S402): `/effort low` the
// effort key at low, `/model sonnet` the model key at sonnet, and a
// `/model` answered in its menu the model key at the value its keys pick
// there, as the run names it. Once the session that picked ends, and at the
// run's end, each claimed key goes back alone to what it held just before
// the run's latest pick of it, while it still holds that pick's value: what
// anyone else changes, any key, meanwhile, between two picks or after,
// stays. Codex's `~/.codex/config.toml` is only compared: a change there is
// said, never undone.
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

  /// Each key a pick claimed: what it held just before the run's latest
  /// pick of it, and the value that pick picked, as JSON, null for none.
  final _claims = <String, ({String? before, String? picked})>{};

  /// Each open menu, a pick typed without its choice, by the terminal it
  /// opened in: its key, until the keys that pick in it ([choosing]) or the
  /// next line typed there. A line typed in another terminal leaves it open
  /// (S402).
  final _menus = <String, String>{};

  /// Each key the run opened a menu of and named no pick in: what it held
  /// as the first of them opened, and the terminals of those menus (S402).
  final _unnamed = <String, ({String? opened, Set<String> at})>{};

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

  /// [typed] is about to go into Claude, in terminal [at] (a run of one
  /// terminal names none): when it picks ([picks]) with its choice, it
  /// claims the key its command names, at its choice ([_claim]); without,
  /// it opens that key's menu there, whose pick its keys name
  /// ([choosing]). Anything else claims nothing, and neither does a pick of
  /// any key but its own (S390). Any line typed there closes that
  /// terminal's menu, and no other's (S402).
  void typing(String typed, {String at = ''}) {
    final pick = _pickOf(typed);
    _menus.remove(at);
    if (pick == null) return;
    if (pick.choice case final choice?) {
      _claim(pick.key, jsonEncode(choice));
    } else {
      _menus[at] = pick.key;
      (_unnamed[pick.key] ??= (opened: _value(pick.key), at: {})).at.add(at);
    }
  }

  /// The keys about to go into Claude, in terminal [at], pick [value] in
  /// the menu open there ([typing] a pick without its choice), as Claude
  /// writes it: a model's name, or null for the menu's default, which
  /// takes the key out. It claims the menu's key at [value], as a pick
  /// typed with its choice does (S402). Keys that pick nothing, as a move
  /// in the menu, never come here, and claim nothing; with no menu open
  /// there, nothing is claimed.
  void choosing(String? value, {String at = ''}) {
    final key = _menus.remove(at);
    if (key == null) return;
    if (_unnamed[key] case final unnamed?) {
      unnamed.at.remove(at);
      if (unnamed.at.isEmpty) _unnamed.remove(key);
    }
    _claim(key, value == null ? null : jsonEncode(value));
  }

  /// Claims [key] at [picked], a pick's value as JSON, as the pick goes in:
  /// what [key] holds just before it is what goes back at the end (S402),
  /// so what anyone else picked since the run's last pick of it stands.
  /// Only the run's own last pick of it, still standing, is passed over:
  /// then the value before that pick is the one that goes back.
  void _claim(String key, String? picked) {
    final now = _value(key);
    final claimed = _claims[key];
    _claims[key] = (
      before: claimed != null && now == claimed.picked ? claimed.before : now,
      picked: picked,
    );
  }

  /// Puts back each claimed key that still holds what the run picked; what
  /// it did, a line each.
  List<String> restore() {
    final said = <String>[];
    final text = _read(_claudePath);
    final json = text == null ? null : jsonDecode(text);
    if ((_claims.isNotEmpty || _unnamed.isNotEmpty) &&
        text != null &&
        json is Map) {
      final put = <String>[];
      final left = <String>[];
      final unnamed = <String>[];
      for (final key in {..._claims.keys, ..._unnamed.keys}) {
        final now = json.containsKey(key) ? jsonEncode(json[key]) : null;
        final claimed = _claims[key];
        final before = claimed != null ? claimed.before : _unnamed[key]!.opened;
        if (now == before) continue;
        if (claimed != null && now == claimed.picked) {
          if (before == null) {
            json.remove(key);
          } else {
            json[key] = jsonDecode(before);
          }
          put.add(key);
        } else if (_unnamed.containsKey(key)) {
          unnamed.add(key);
        } else {
          left.add(key);
        }
      }
      _claims.clear();
      _unnamed.clear();
      _menus.clear();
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
      if (unnamed.isNotEmpty) {
        said.add(
          '~/.claude/settings.json: ${unnamed.join(', ')} changed since the '
          'run opened its menu, which named no pick: left as it is',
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
