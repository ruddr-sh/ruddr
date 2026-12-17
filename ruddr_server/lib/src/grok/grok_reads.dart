import 'package:toml/toml.dart';

import '../agents/settings_file.dart';
import '../transcripts/adapter.dart' show entryTime, jsonObject, stringOf;
import '../transcripts/chat_tokens.dart';
import '../transcripts/chat_work.dart';
import '../transcripts/entry.dart';
import '../transcripts/launch_reads.dart';
import 'grok_adapter.dart';
import 'grok_models.dart';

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
/// `gpt-6-luna[fast=false]`, its model the id its list names it by, its
/// context with it where it names one, `grok-4.7[context=500k]` for
/// `grok-4.7[context=500k,fast=false]` (GrokModels.listedIdOf; S499); and
/// its `default_reasoning_effort`. It gives no context window.
final class GrokSettings implements AgentSettings {
  GrokSettings(this.file);

  final SettingsFile<Map<String, String>> file;

  @override
  ({String? model, String? effort}) get named => (
    model: switch (settingText(file.current['default'])) {
      final model? => GrokModels.listedIdOf(model),
      null => null,
    },
    effort: settingText(file.current['default_reasoning_effort']),
  );

  @override
  int? windowOf(String? model) => null;
}

/// The calls of Grok's that write a file, by their tool as its reader's
/// line names it (S387's probe on Grok 2.0.9): `editToolCall`, which wrote
/// a new file and edited it, and `deleteToolCall`, which removed it, each
/// by its `path`.
const grokWrites = {'editToolCall', 'deleteToolCall'};

/// What Grok's [line], its reader's (GrokMirror), tells of its work (S130,
/// S387; workOf): the file each of its calls that writes one names
/// ([grokWrites]) by its full `path`, and the folder its shell's call ran
/// in, its `workingDirectory`, else its session's own, its chat's
/// (LineWork.ownFolder), as Grok 4.7's calls on 2.0.21 name none (S505's
/// recording; S507), each at its call's time, the call as its adapter
/// reads it ([GrokAdapter.callOf]). Its store writes a call once it ended,
/// and its line names no result (grok/p2 B), so the call itself tells the
/// write, as Claude's do. Null for any other line.
LineWork? grokWork(String line) {
  if (!line.contains('"toolCall"')) return null;
  final json = jsonObject(line);
  if (json == null || json['type'] != 'toolCall') return null;
  final (:tool, :args, :file) = GrokAdapter.callOf(json);
  final wrote = [
    if (grokWrites.contains(tool) && file != null && isFullPath(file)) file,
  ];
  final shell = tool == 'shellToolCall';
  final named = shell ? args['workingDirectory'] : null;
  final worked = [if (named is String && isFullPath(named)) named];
  // One that names no folder runs in its session's own.
  final ownFolder = shell && named == null;
  if (wrote.isEmpty && worked.isEmpty && !ownFolder) return null;
  return (
    wrote: wrote,
    worked: worked,
    ownFolder: ownFolder,
    at: entryTime(json['at']),
  );
}

/// What a line of a Grok chat's transcript, as the server writes it
/// (GrokMirror), tells of its requests (S357): a turn's line, at its end,
/// the input tokens of all its model's calls, its `usage.json` giving no
/// output, keyed by the line's id, none for a turn that counts none, with
/// how many messages went in before it, as its `sent` counts them
/// ([TurnRead]), which go by when the turn began; and a message's line,
/// `userText`, yours, or `notice`, Grok's own (S429), its going in
/// ([MessageIn]): the reader may write the next turn's message before the
/// line of the turn before, which its rest writes, so a sum takes its
/// messages by count and time, never by where their lines stand. Null for
/// any other line.
LineTokens? grokTokens(String line) {
  if (line.contains('"userText"') || line.contains('"notice"')) {
    return switch (jsonObject(line)) {
      {'type': 'userText' || 'notice', 'at': final String at}
          when DateTime.tryParse(at) != null =>
        MessageIn(DateTime.parse(at).toUtc()),
      _ => null,
    };
  }
  if (!line.contains('"grok":"turn"')) return null;
  final json = jsonObject(line);
  if (json?['grok'] != 'turn') return null;
  return TurnRead(
    key: stringOf(json?['id']),
    sent: switch (json?['sent']) {
      final int sent => sent,
      _ => null,
    },
    at: entryTime(json?['at']),
    tokens: switch (json?['tokens']) {
      final int tokens when tokens > 0 => tokens,
      _ => 0,
    },
  );
}
