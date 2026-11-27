import 'dart:convert';

import '../agents/settings_file.dart';

/// Cursor's own config at [path], `~/.cursor/cli-config.json`: the model it
/// starts on, as its `selectedModel` names it, else its `model`, and that
/// model's effort, its `reasoning_effort` or `effort` parameter; each null
/// when it names none.
SettingsFile<({String? model, String? effort})> cursorConfigFile(
  String? path, {
  void Function(String message)? log,
}) => SettingsFile(
  path: path,
  parse: cursorDefaultOf,
  empty: (model: null, effort: null),
  log: log,
);

/// The model and effort [text], Cursor's `cli-config.json`, starts on.
/// Throws [FormatException] for a text that isn't JSON, as a file still
/// being written can be, so that none of it counts.
({String? model, String? effort}) cursorDefaultOf(String text) {
  final json = jsonDecode(text);
  if (json is! Map) return (model: null, effort: null);
  final selected = json['selectedModel'];
  final model = json['model'];
  String? effort;
  if (selected is Map && selected['parameters'] is List) {
    for (final parameter in (selected['parameters'] as List).whereType<Map>()) {
      if (parameter['id'] case 'reasoning_effort' || 'effort' || 'reasoning') {
        effort = settingText(parameter['value']);
      }
    }
  }
  return (
    model:
        (selected is Map ? settingText(selected['modelId']) : null) ??
        (model is Map ? settingText(model['modelId']) : null),
    effort: effort,
  );
}

/// Cursor's own config (S98, S187): the model it starts on and its effort,
/// in its [file], `~/.cursor/cli-config.json`. It gives no context window.
final class CursorSettings implements AgentSettings {
  CursorSettings(this.file);

  final SettingsFile<({String? model, String? effort})> file;

  @override
  ({String? model, String? effort}) get named => file.current;

  @override
  int? windowOf(String? model) => null;
}
