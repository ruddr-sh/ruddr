import 'package:toml/toml.dart';

import '../agents/settings_file.dart';
import '../transcripts/entry.dart';
import '../transcripts/launch_reads.dart';
import 'grok_adapter.dart';

/// The choices a Grok session's transcript names it ran with (S317;
/// launchNamedIn), from its end: what its session runs on, its newest
/// `runs_on` line's model and effort (GrokMirror), a pick's too, as its
/// adapter reads it. It names no permission mode.
final class GrokChoices implements ChoicesReader {
  ({String model, String effort})? _runsOn;

  @override
  LaunchChoices? take(String line) {
    if (!line.contains('"grok":"runs_on"')) return null;
    if (const GrokAdapter().parse(line) case RunsOnEntry(
      :final model,
      :final effort,
    )) {
      _runsOn = (model: model, effort: effort);
      return named;
    }
    return null;
  }

  @override
  LaunchChoices get named => (
    model: _runsOn?.model,
    effort: _runsOn?.effort,
    permissionMode: null,
  );
}

/// Grok's own config at [path], `config.toml` in its home: its `[models]`
/// table's keys whose values are strings, as TOML reads them.
SettingsFile<Map<String, String>> grokConfigFile(
  String? path, {
  void Function(String message)? log,
}) => SettingsFile(path: path, parse: grokModels, empty: const {}, log: log);

/// The keys of the `[models]` table of [text], a TOML file such as Grok's
/// `config.toml`, whose values are strings. Throws [TomlException] for a
/// text that isn't TOML, as a file still being written can be, so that none
/// of it counts.
Map<String, String> grokModels(String text) => {
  if (TomlDocument.parse(text).toMap()['models'] case final Map models)
    for (final MapEntry(:key, :value) in models.entries)
      if (key is String && value is String) key: value,
};

/// Grok's own settings (S98, S318), its `config.toml`, which every launch
/// that names a model or an effort, each `/model` and each `/effort`
/// writes (design page 58, Your default): its `[models]` table's
/// `default`, the model with the settings Grok's picker names it with, as
/// `gpt-6-luna[fast=false]`, its model the id before them; and its
/// `default_reasoning_effort`. It gives no context window.
final class GrokSettings implements AgentSettings {
  GrokSettings(this.file);

  final SettingsFile<Map<String, String>> file;

  @override
  ({String? model, String? effort}) get named => (
    model: switch (settingText(file.current['default'])) {
      final model? => model.split('[').first.trim(),
      null => null,
    },
    effort: settingText(file.current['default_reasoning_effort']),
  );

  @override
  int? windowOf(String? model) => null;
}
