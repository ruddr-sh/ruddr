// The owner's own settings, kept around a live run (S183; AGENTS.md, hc):
// a run's Claude shares the owner's `~/.claude`, and its `/model` and
// `/effort` write their choice into `~/.claude/settings.json` as the
// default for new sessions. Each pick the run makes claims the settings its
// command writes, at the value it picked (S390, S402): `/effort low` the
// effort key at low, and the effort saved for the model its session runs on
// (S710), `/model sonnet` the model key at sonnet, and a `/model` answered
// in its menu the model key at the value its keys pick there, as the run
// names it. Once the session that picked ends, and at the run's end,
// whatever ends it (OwnerSettings.around), each claimed setting goes back
// alone to what it held just before the run's latest pick of it, while it
// still holds that pick's value: what anyone else changes, any setting,
// meanwhile, between two picks or after, stays. Codex's
// `~/.codex/config.toml` is only compared: a change there is said, never
// undone.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

/// The commands whose choice Claude writes as the default for new
/// sessions, each with the key of `~/.claude/settings.json` it names; an
/// `/effort` is saved for its session's model besides ([_Setting.effortOf]).
const pickKeys = {'/model': 'model', '/effort': 'effortLevel'};

/// A setting of `~/.claude/settings.json`, by the keys that lead to it.
extension type _Setting._(String _keys) {
  _Setting(List<String> keys) : this._(jsonEncode(keys));

  /// The effort Claude saves for [model] alone, by its id, as its `/effort`
  /// does since it saves each model's own (S710: 2.1.358 left
  /// `modelSettings.claude-sonnet-5-5.effortLevel` after a run).
  _Setting.effortOf(String model)
    : this(['modelSettings', model, 'effortLevel']);

  List<String> get keys => (jsonDecode(_keys) as List).cast();

  String get name => keys.join('.');
}

/// What a setting held: its value as JSON, null for none, and how many of
/// the maps its keys lead through the file held.
typedef _Held = ({String? value, int maps});

final class OwnerSettings {
  OwnerSettings._(this._home, this._codex);

  /// The settings in [home] as they are before the run.
  static OwnerSettings keep(String home) =>
      OwnerSettings._(home, _read('$home/.codex/config.toml'));

  final String _home;
  final String? _codex;

  String get _claudePath => '$_home/.claude/settings.json';

  /// [setting] as the file holds it now: none in a file that isn't there.
  _Held _held(_Setting setting) {
    final text = _read(_claudePath);
    return _heldIn(text == null ? null : jsonDecode(text), setting);
  }

  /// [setting] as [json], the file's, holds it.
  static _Held _heldIn(Object? json, _Setting setting) {
    final keys = setting.keys;
    var at = json;
    for (var i = 0; i < keys.length; i++) {
      if (at is! Map || !at.containsKey(keys[i])) {
        return (value: null, maps: at is Map ? i : i - 1);
      }
      at = at[keys[i]];
    }
    return (value: jsonEncode(at), maps: keys.length - 1);
  }

  /// Puts [setting] back in [json], the file's, as it [was]: with none, out
  /// of it, and with it each map on its way that the file didn't hold then
  /// and that holds nothing more.
  static void _putBack(Map json, _Setting setting, _Held was) {
    final keys = setting.keys;
    final maps = [json];
    for (final key in keys.take(keys.length - 1)) {
      maps.add(maps.last.putIfAbsent(key, () => <String, Object?>{}) as Map);
    }
    if (was.value case final value?) {
      maps.last[keys.last] = jsonDecode(value);
      return;
    }
    maps.last.remove(keys.last);
    for (var i = maps.length - 1; i > was.maps && maps[i].isEmpty; i--) {
      maps[i - 1].remove(keys[i - 1]);
    }
  }

  /// The model each terminal's Claude runs on, by its id, as far as the run
  /// said ([runs]) or typed it.
  final _models = <String, String>{};

  /// Each setting a pick claimed: what it held just before the run's latest
  /// pick of it, and the value that pick picked, as JSON, null for none.
  final _claims = <_Setting, ({_Held before, String? picked})>{};

  /// Each open menu, a pick typed without its choice, by the terminal it
  /// opened in: its command, until the keys that pick in it ([choosing]) or
  /// the next line typed there. A line typed in another terminal leaves it
  /// open (S402).
  final _menus = <String, String>{};

  /// Each setting the run opened a menu of and named no pick in: what it
  /// held as the first of them opened, and the terminals of those menus
  /// (S402).
  final _unnamed = <_Setting, ({_Held opened, Set<String> at})>{};

  /// The command [typed], a line typed into Claude, picks by, with its
  /// choice: null for a line that isn't one of [pickKeys]' commands; a null
  /// choice for one typed without it, which opens its menu.
  static ({String command, String? choice})? _pickOf(String typed) {
    final words = typed.trim().split(RegExp(r'\s+'));
    if (!pickKeys.containsKey(words.first)) return null;
    return (command: words.first, choice: words.length > 1 ? words[1] : null);
  }

  /// The settings a pick by [command] in terminal [at] writes: its key, and
  /// for an `/effort`, the one saved for the model [at] runs on.
  List<_Setting> _written(String command, String at) => [
    _Setting([pickKeys[command]!]),
    if (command == '/effort')
      if (_models[at] case final model?) _Setting.effortOf(model),
  ];

  /// Claude in terminal [at] starts on [model], by its id, which an
  /// `/effort` typed there is saved for.
  void runs(String model, {String at = ''}) => _models[at] = model;

  /// Whether [typed], a line typed into Claude, is a pick: one of
  /// [pickKeys]' commands, with its choice or without.
  static bool picks(String typed) => _pickOf(typed) != null;

  /// [typed] is about to go into Claude, in terminal [at] (a run of one
  /// terminal names none): when it picks ([picks]) with its choice, it
  /// claims the settings its command writes, at its choice ([_claim]);
  /// without, it opens that command's menu there, whose pick its keys name
  /// ([choosing]). Anything else claims nothing, and neither does a pick of
  /// any setting but its own (S390). Any line typed there closes that
  /// terminal's menu, and no other's (S402).
  void typing(String typed, {String at = ''}) {
    final pick = _pickOf(typed);
    _menus.remove(at);
    if (pick == null) return;
    if (pick.choice case final choice?) {
      _picking(pick.command, choice, at);
    } else {
      _menus[at] = pick.command;
      for (final setting in _written(pick.command, at)) {
        (_unnamed[setting] ??= (opened: _held(setting), at: {})).at.add(at);
      }
    }
  }

  /// The keys about to go into Claude, in terminal [at], pick [value] in
  /// the menu open there ([typing] a pick without its choice), as Claude
  /// writes it: a model's name, or null for the menu's default, which
  /// takes the key out. It claims the menu's settings at [value], as a pick
  /// typed with its choice does (S402). Keys that pick nothing, as a move
  /// in the menu, never come here, and claim nothing; with no menu open
  /// there, nothing is claimed.
  void choosing(String? value, {String at = ''}) {
    final command = _menus.remove(at);
    if (command == null) return;
    for (final setting in _written(command, at)) {
      if (_unnamed[setting] case final unnamed?) {
        unnamed.at.remove(at);
        if (unnamed.at.isEmpty) _unnamed.remove(setting);
      }
    }
    _picking(command, value, at);
  }

  /// [command] picks [choice] in terminal [at], null for its default: it
  /// claims the settings it writes, and a model picked is the one [at] runs
  /// on from then, which its next `/effort` is saved for.
  void _picking(String command, String? choice, String at) {
    for (final setting in _written(command, at)) {
      _claim(setting, choice == null ? null : jsonEncode(choice));
    }
    if (command != '/model') return;
    if (choice == null) {
      _models.remove(at);
    } else {
      _models[at] = choice;
    }
  }

  /// Claims [setting] at [picked], a pick's value as JSON, as the pick goes
  /// in: what it holds just before is what goes back at the end (S402), so
  /// what anyone else picked since the run's last pick of it stands. Only
  /// the run's own last pick of it, still standing, is passed over: then
  /// what it held before that pick is what goes back.
  void _claim(_Setting setting, String? picked) {
    final now = _held(setting);
    final claimed = _claims[setting];
    _claims[setting] = (
      before: claimed != null && now.value == claimed.picked
          ? claimed.before
          : now,
      picked: picked,
    );
  }

  /// Runs [run], which picks, then puts back what its picks wrote, whatever
  /// ends it (S710): its own end, a failure, or a signal that ends this
  /// program, Ctrl-C's, a stop's or its terminal's end. On a signal it
  /// puts them back at once, as what [stop] ends may hang until this program
  /// is killed; then ends what [stop] does, the agents that could write them
  /// again, puts them back once more, and ends the program, with the signal's
  /// own exit code. Each line of what it put back goes to [note].
  Future<void> around(
    Future<void> Function() run, {
    required Future<void> Function() stop,
    required void Function(String line) note,
  }) async {
    var ending = false;
    final signals = [
      for (final signal in [
        ProcessSignal.sigint,
        ProcessSignal.sigterm,
        ProcessSignal.sighup,
      ])
        signal.watch().listen((_) async {
          if (ending) return;
          ending = true;
          note('$signal: ends the run');
          restore(last: false).forEach(note);
          try {
            await stop();
          } on Object catch (error) {
            note('its agents: $error');
          } finally {
            restore().forEach(note);
            exit(128 + signal.signalNumber);
          }
        }),
    ];
    try {
      await run();
    } finally {
      for (final signal in signals) {
        await signal.cancel();
      }
      restore().forEach(note);
    }
  }

  /// Puts back each claimed setting that still holds what the run picked;
  /// what it did, a line each. Not the [last] time, as its agents run still,
  /// each stays claimed.
  List<String> restore({bool last = true}) {
    final said = <String>[];
    final text = _read(_claudePath);
    final json = text == null ? null : jsonDecode(text);
    if ((_claims.isNotEmpty || _unnamed.isNotEmpty) &&
        text != null &&
        json is Map) {
      final put = <String>[];
      final left = <String>[];
      final unnamed = <String>[];
      for (final setting in {..._claims.keys, ..._unnamed.keys}) {
        final now = _heldIn(json, setting).value;
        final claimed = _claims[setting];
        final before = claimed?.before ?? _unnamed[setting]!.opened;
        if (now == before.value) continue;
        if (claimed != null && now == claimed.picked) {
          _putBack(json, setting, before);
          put.add(setting.name);
        } else if (_unnamed.containsKey(setting)) {
          unnamed.add(setting.name);
        } else {
          left.add(setting.name);
        }
      }
      if (last) {
        _claims.clear();
        _unnamed.clear();
        _menus.clear();
      }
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
    if (last && _read('$_home/.codex/config.toml') != _codex) {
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
