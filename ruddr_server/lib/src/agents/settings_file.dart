import 'dart:io';

import 'agent_machine.dart' show CompactWindows;

/// An agent's own settings file, read only: what [parse] reads in its text,
/// read again whenever its size or modification time changes, and never
/// copied. A missing file reads as [empty], and so does one that can't be
/// read or that [parse] refuses, logged by the error's kind alone, since
/// its text can quote the file.
final class SettingsFile<T> {
  SettingsFile({
    required this.path,
    required this._parse,
    required this.empty,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// The file; null when the server has no home, and it reads as [empty].
  final String? path;

  /// What a missing or refused file reads as.
  final T empty;
  final T Function(String text) _parse;
  final void Function(String message) _log;

  /// The file's size and modification time when it was read.
  String? _mark;
  late T _value = empty;
  var _refused = false;

  /// Whether its text, as it stands now, couldn't be read or [parse]
  /// refused it (S596): it reads as [empty] then, which a reader that acts
  /// on what the file saves takes for nothing known, as a file read while
  /// it's being written may be half there. A missing file is no refusal.
  bool get refused {
    current;
    return _refused;
  }

  /// What the file holds now.
  T get current {
    final path = this.path;
    if (path == null) return empty;
    final stat = FileStat.statSync(path);
    final mark = stat.type == FileSystemEntityType.notFound
        ? '-'
        : '${stat.size} ${stat.modified.microsecondsSinceEpoch}';
    if (mark == _mark) return _value;
    _mark = mark;
    _refused = false;
    if (mark == '-') return _value = empty;
    try {
      return _value = _parse(File(path).readAsStringSync());
    } on Object catch (error) {
      _log(
        'could not read $path (${error.runtimeType}): '
        'nothing in it counts until it changes',
      );
      _refused = true;
      return _value = empty;
    }
  }
}

/// An agent's own settings, read only (S98, §22, S180): what they name
/// of its own default, and the context window they give a model, as its
/// program reads its file (AgentProgram.settingsIn).
abstract interface class AgentSettings {
  /// The file they're read from, which a follow watches as it's written
  /// (SettingsFollow); null for none.
  String? get path;

  /// The model its settings name, by its id as the agent names it; null
  /// when they name none.
  String? get model;

  /// The effort its settings give [model], by its id, as Claude's save one
  /// for each (S716), and Codex's one for every model; null when they give
  /// none.
  String? effortOf(String? model);

  /// The context window its settings give [model], in tokens; null when
  /// they give none.
  int? windowOf(String? model);
}

/// An agent's own settings that save the auto-compact windows its sessions
/// compact at, which a running session takes only by its own command
/// (S596; AgentProgram.windowCommand): Claude's.
abstract interface class WindowSettings implements AgentSettings {
  /// The windows they save now, in tokens: each model's own by its id, its
  /// agent's own default as the tokens it stands for, and the one for every
  /// model, null for that default or none; null while their file can't be
  /// read, as one half written may be, which tells none.
  CompactWindows? get windows;

  /// The window they save for [model] itself, as its command takes it:
  /// Claude's `600000`, or `auto`; null where they save none of its own.
  /// Only that one is typed into a running session: typed, a window for
  /// every model comes back as that model's own, which no later change of
  /// the one for every model reaches (S596, round 1, 1 A).
  String? ownSettingOf(String? model);

  /// What its agent's own default stands for on [model], in tokens, as
  /// Claude's `auto`.
  int autoOf(String? model);
}

/// [value], a setting's, as text, trimmed; null for one that isn't text, or
/// is blank.
String? settingText(Object? value) => switch (value) {
  final String text when text.trim().isNotEmpty => text.trim(),
  _ => null,
};
