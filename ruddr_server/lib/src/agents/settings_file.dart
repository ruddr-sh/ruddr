import 'dart:io';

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
    if (mark == '-') return _value = empty;
    try {
      return _value = _parse(File(path).readAsStringSync());
    } on Object catch (error) {
      _log(
        'could not read $path (${error.runtimeType}): '
        'nothing in it counts until it changes',
      );
      return _value = empty;
    }
  }
}

/// An agent's own settings, read only (S98, §22, S180): what they name
/// of its own default, and the context window they give a model, as its
/// program reads its file (AgentProgram.settingsIn).
abstract interface class AgentSettings {
  /// The model its settings name, by its id as the agent names it, and its
  /// effort; each null when they name none.
  ({String? model, String? effort}) get named;

  /// The context window its settings give [model], in tokens; null when
  /// they give none.
  int? windowOf(String? model);
}

/// [value], a setting's, as text, trimmed; null for one that isn't text, or
/// is blank.
String? settingText(Object? value) => switch (value) {
  final String text when text.trim().isNotEmpty => text.trim(),
  _ => null,
};
