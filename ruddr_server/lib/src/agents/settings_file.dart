import 'dart:convert';
import 'dart:io';

import 'package:toml/toml.dart';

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

/// Claude's own settings at [path], `~/.claude/settings.json`: its JSON
/// object.
SettingsFile<Map<Object?, Object?>> claudeSettingsFile(
  String? path, {
  void Function(String message)? log,
}) => SettingsFile(path: path, parse: _jsonObject, empty: const {}, log: log);

/// Codex's own config at [path], `~/.codex/config.toml`: its top-level
/// keys whose values are strings ([codexTopStrings]).
SettingsFile<Map<String, String>> codexConfigFile(
  String? path, {
  void Function(String message)? log,
}) =>
    SettingsFile(path: path, parse: codexTopStrings, empty: const {}, log: log);

/// The JSON object [text] holds. Throws [FormatException] for any other
/// text.
Map<Object?, Object?> _jsonObject(String text) => switch (jsonDecode(text)) {
  final Map<Object?, Object?> settings => settings,
  _ => throw const FormatException('it is not a JSON object'),
};

/// The top-level keys of [text], a TOML file such as Codex's `config.toml`,
/// whose values are strings, as TOML reads them (the toml package): a
/// table's keys, and a key inside a string, aren't top-level ones. Throws
/// [TomlException] for a text that isn't TOML, as a file still being
/// written can be, so that none of it counts.
Map<String, String> codexTopStrings(String text) => {
  for (final MapEntry(:key, :value) in TomlDocument.parse(text).toMap().entries)
    if (value is String) key: value,
};
