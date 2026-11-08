import 'dart:convert';
import 'dart:io';

/// Claude's auto-compact window for a model (SPEC §22), as Claude's own
/// settings at [settingsPath] set it: `modelSettings.<model>.autoCompactWindow`
/// for the model a transcript's assistant entries name, else the top-level
/// `autoCompactWindow`, else none. The server only reads the file, again
/// whenever its size or modification time changes, and never copies it.
final class ClaudeWindows {
  ClaudeWindows({
    required this.settingsPath,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// `~/.claude/settings.json`; null when the server has no home.
  final String? settingsPath;
  final void Function(String message) _log;
  String? _mark;
  Map<Object?, Object?> _settings = const {};

  /// The window for [model], in tokens, or null when the settings set none.
  int? of(String? model) {
    _refresh();
    if (_settings['modelSettings'] case final Map<Object?, Object?> models) {
      if (models[model] case final Map<Object?, Object?> settings) {
        if (_window(settings['autoCompactWindow']) case final window?) {
          return window;
        }
      }
    }
    return _window(_settings['autoCompactWindow']);
  }

  static int? _window(Object? value) =>
      value is int && value > 0 ? value : null;

  void _refresh() {
    final path = settingsPath;
    if (path == null) return;
    final stat = FileStat.statSync(path);
    final mark = stat.type == FileSystemEntityType.notFound
        ? '-'
        : '${stat.size} ${stat.modified.microsecondsSinceEpoch}';
    if (mark == _mark) return;
    _mark = mark;
    if (mark == '-') {
      _settings = const {};
      return;
    }
    try {
      final settings = jsonDecode(File(path).readAsStringSync());
      _settings = settings is Map<Object?, Object?> ? settings : const {};
    } on Object catch (error) {
      // Its kind only: its text can quote the file.
      _log('could not read $path (${error.runtimeType}): no windows from it');
      _settings = const {};
    }
  }
}
