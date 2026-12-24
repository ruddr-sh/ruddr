import 'dart:convert';

import '../agents/agent_machine.dart' show CompactWindows;
import '../agents/settings_file.dart';

/// Claude's own settings at [path], `~/.claude/settings.json`: its JSON
/// object.
SettingsFile<Map<Object?, Object?>> claudeSettingsFile(
  String? path, {
  void Function(String message)? log,
}) => SettingsFile(path: path, parse: _jsonObject, empty: const {}, log: log);

/// The JSON object [text] holds. Throws [FormatException] for any other
/// text.
Map<Object?, Object?> _jsonObject(String text) => switch (jsonDecode(text)) {
  final Map<Object?, Object?> settings => settings,
  _ => throw const FormatException('it is not a JSON object'),
};

/// Claude's auto-compact windows (SPEC §22), as its own [settings] save
/// them: `modelSettings.<model>.autoCompactWindow` for the model a session
/// runs on, else the top-level `autoCompactWindow`, else Claude's own
/// `auto`; each a count of tokens, or `auto` (S596; Claude Code's
/// model-config page, *Set the auto-compact window*). The server only
/// reads the file, again whenever its size or modification time changes,
/// and never copies it.
final class ClaudeWindows {
  ClaudeWindows({required this.settings});

  /// What Claude's `auto` stands for on [model], in tokens: 400,000 on
  /// every current model, those with a native 1M window, as Claude Code's
  /// model-config page says, *Compaction near 400K on a 1M model*, and its
  /// `/autocompact` names it for Haiku 5.5 and Sonnet 5.6 (S596;
  /// docs/probes/s596-probe.md); 200,000 on Opus 4.6 and Sonnet 4.6
  /// without their `[1m]`, as the page has it for them.
  static int autoOf(String? model) => switch (model) {
    'claude-opus-4-6' || 'claude-sonnet-4-6' => 200000,
    _ => 400000,
  };

  /// `~/.claude/settings.json` ([claudeSettingsFile]).
  final SettingsFile<Map<Object?, Object?>> settings;

  /// The window for [model], in tokens: its own, else the top-level one,
  /// else Claude's `auto`, each `auto` as [autoOf] gives it.
  int of(String? model) =>
      int.tryParse(
        ownSettingOf(model) ??
            _setting(settings.current['autoCompactWindow']) ??
            'auto',
      ) ??
      autoOf(model);

  /// The window the settings save for [model] itself, as `/autocompact`
  /// takes it: its tokens, as `600000`, or `auto`; null where they save
  /// none of its own, as with a top-level one alone.
  String? ownSettingOf(String? model) {
    if (settings.current['modelSettings']
        case final Map<Object?, Object?> models) {
      if (models[model] case final Map<Object?, Object?> settings) {
        return _setting(settings['autoCompactWindow']);
      }
    }
    return null;
  }

  /// Every model's window the settings save, in tokens: each model's own
  /// by its id, its `auto` as [autoOf] gives it, and the top-level one,
  /// null for Claude's `auto` or none; null while the file can't be read
  /// ([SettingsFile.refused]), as one half written.
  CompactWindows? get saved {
    if (settings.refused) return null;
    final current = settings.current;
    return CompactWindows(
      {
        if (current['modelSettings'] case final Map<Object?, Object?> models)
          for (final MapEntry(:key, :value) in models.entries)
            if ((key, value) case (
              final String model,
              final Map<Object?, Object?> settings,
            ))
              if (_setting(settings['autoCompactWindow']) case final setting?)
                model: int.tryParse(setting) ?? autoOf(model),
      },
      other: int.tryParse(_setting(current['autoCompactWindow']) ?? ''),
    );
  }

  /// [value], a window's setting, as `/autocompact` takes it: a count of
  /// tokens, or `auto`; null for anything else.
  static String? _setting(Object? value) => switch (value) {
    final int tokens when tokens > 0 => '$tokens',
    'auto' => 'auto',
    _ => null,
  };
}

/// The auto-compact window that [line], a user line's text, says Claude's
/// session runs with now, as its `/autocompact` writes its output (S596;
/// docs/probes/s596-probe.md): "Auto-compact window for Haiku 5.5 set to
/// 100k tokens", "… unchanged: 100k tokens (from settings)" or "…
/// unchanged: auto (400k tokens)", its [tokens] as the line names them;
/// "… set to auto", Claude's `auto` for the model it runs on, whose tokens
/// the line doesn't name. Null for any other line.
({int? tokens, bool auto})? claudeWindowSet(String line) {
  final match = _windowSet.firstMatch(line);
  if (match == null) return null;
  final count = match[1] ?? match[3];
  if (count == null) return (tokens: null, auto: true);
  final scale = (match[2] ?? match[4])!.toLowerCase() == 'm' ? 1000000 : 1000;
  return (tokens: (double.parse(count) * scale).round(), auto: false);
}

final _windowSet = RegExp(
  r'^\s*<local-command-stdout>Auto-compact window for .+? '
  r'(?:set to|unchanged:) '
  r'(?:auto(?: \((\d+(?:\.\d+)?)([kKmM]) tokens\))?|(\d+(?:\.\d+)?)([kKmM]) tokens)',
);

/// Claude's own settings (S98, §22): its `model` and `effortLevel`, and
/// its auto-compact windows ([ClaudeWindows]), in its [file],
/// `~/.claude/settings.json`.
final class ClaudeSettings implements WindowSettings {
  ClaudeSettings(this.file) : _windows = ClaudeWindows(settings: file);

  final SettingsFile<Map<Object?, Object?>> file;
  final ClaudeWindows _windows;

  @override
  ({String? model, String? effort}) get named => (
    model: settingText(file.current['model']),
    effort: settingText(file.current['effortLevel']),
  );

  @override
  int? windowOf(String? model) => _windows.of(model);

  @override
  String? get path => file.path;

  @override
  CompactWindows? get windows => _windows.saved;

  @override
  String? ownSettingOf(String? model) => _windows.ownSettingOf(model);

  @override
  int autoOf(String? model) => ClaudeWindows.autoOf(model);
}
