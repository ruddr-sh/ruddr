import 'package:toml/toml.dart';

import '../agents/settings_file.dart';

/// Codex's own config at [path], `~/.codex/config.toml`: its top-level
/// keys whose values are strings ([codexTopStrings]).
SettingsFile<Map<String, String>> codexConfigFile(
  String? path, {
  void Function(String message)? log,
}) =>
    SettingsFile(path: path, parse: codexTopStrings, empty: const {}, log: log);

/// The top-level keys of [text], a TOML file such as Codex's `config.toml`,
/// whose values are strings, as TOML reads them (the toml package): a
/// table's keys, and a key inside a string, aren't top-level ones. Throws
/// [TomlException] for a text that isn't TOML, as a file still being
/// written can be, so that none of it counts.
Map<String, String> codexTopStrings(String text) => {
  for (final MapEntry(:key, :value) in TomlDocument.parse(text).toMap().entries)
    if (value is String) key: value,
};

/// Codex's own config (S98): its top-level `model` and
/// `model_reasoning_effort`, in its [file], `~/.codex/config.toml`. It
/// gives no context window: Codex's transcript tells its own.
final class CodexSettings implements AgentSettings {
  CodexSettings(this.file);

  final SettingsFile<Map<String, String>> file;

  @override
  String? get path => file.path;

  @override
  String? get model => settingText(file.current['model']);

  @override
  String? effortOf(String? model) =>
      settingText(file.current['model_reasoning_effort']);

  @override
  int? windowOf(String? model) => null;
}
