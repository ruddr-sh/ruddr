import 'dart:convert';

import '../generated/protocol.dart';
import 'adapter.dart';
import 'transcript_readings.dart';

// A chat's work, as its agent's record tells it (S130; review.md, Round 3):
// the files its own tools wrote and the folders it worked in, which a
// chat's review reads its folders from.

/// What a line of an agent's transcript tells of its work (S130): the
/// files its own tools wrote, each by its full path, and the folders it
/// worked in, each in full; with when the line was written.
typedef LineWork = ({List<String> wrote, List<String> worked, DateTime at});

/// What [line], a whole line of a [kind] agent's transcript, tells of its
/// work; null for nothing.
///
/// Claude Code's: the file of each Write, Edit, MultiEdit and NotebookEdit
/// call its agent makes, and the folder each line was written in, its
/// `cwd`. Codex's (0.169's probe): each file a patch of its own wrote,
/// removed or moved, as its `FileChange` item names them in full once the
/// patch went in; the folder each of its turns runs in; and the `workdir`
/// its `exec` gives a command, or, as Codex before 0.169 recorded its
/// commands, a command's `cwd`.
LineWork? workOf(AgentKind kind, String line) => switch (kind) {
  AgentKind.claude => _claudeWork(line),
  AgentKind.codex => _codexWork(line),
  AgentKind.unknown => null,
};

/// The calls of Claude Code's that write a file, with the key of their
/// input that names it.
const _claudeWrites = {
  'Write': 'file_path',
  'Edit': 'file_path',
  'MultiEdit': 'file_path',
  'NotebookEdit': 'notebook_path',
};

final _cwd = RegExp(r'"cwd":("(?:[^"\\]|\\.)*")');

final _timestamp = RegExp(r'"timestamp":"([^"]+)"');

/// [literal], a JSON string with its quotes, as its text; null for none.
String? _stringIn(String literal) {
  try {
    final value = jsonDecode(literal);
    return value is String ? value : null;
  } on FormatException {
    return null;
  }
}

/// Whether [path] is a full path.
bool _full(String? path) => path != null && path.startsWith('/');

LineWork? _claudeWork(String line) {
  final worked = <String>[];
  if (_cwd.firstMatch(line) case final match?) {
    if (_stringIn(match[1]!) case final cwd? when _full(cwd)) worked.add(cwd);
  }
  final wrote = <String>[];
  if (line.contains('"tool_use"') &&
      _claudeWrites.keys.any((name) => line.contains('"$name"'))) {
    final json = jsonObject(line);
    final message = json?['message'];
    final content = message is Map ? message['content'] : null;
    if (json?['type'] == 'assistant' && content is List) {
      for (final block in content.whereType<Map>()) {
        final key = _claudeWrites[block['name']];
        final input = block['input'];
        if (block['type'] != 'tool_use' || key == null || input is! Map) {
          continue;
        }
        if (input[key] case final String path when _full(path)) {
          wrote.add(path);
        }
      }
    }
  }
  if (worked.isEmpty && wrote.isEmpty) return null;
  return (wrote: wrote, worked: worked, at: _timeOf(line));
}

/// A `workdir` given in a script, its value a JavaScript string.
final _workdir = RegExp(
  r'''\bworkdir\s*:\s*("(?:[^"\\]|\\.)*"|'(?:[^'\\]|\\.)*')''',
);

LineWork? _codexWork(String line) {
  final hints =
      line.contains('"FileChange"') ||
      line.contains('"turn_context"') ||
      (line.contains('"custom_tool_call"') && line.contains('workdir')) ||
      (line.contains('"CommandExecution"') && line.contains('"cwd"'));
  if (!hints) return null;
  final json = jsonObject(line);
  final payload = json?['payload'];
  if (json == null || payload is! Map) return null;
  final wrote = <String>[];
  final worked = <String>[];
  switch ((json['type'], payload['type'])) {
    case ('turn_context', _):
      if (payload['cwd'] case final String cwd when _full(cwd)) {
        worked.add(cwd);
      }
    case ('event_msg', 'item_completed'):
      final item = payload['item'];
      if (item is! Map) break;
      if (item['type'] == 'FileChange' &&
          item['status'] == 'completed' &&
          item['changes'] is Map) {
        for (final MapEntry(:key, :value) in (item['changes'] as Map).entries) {
          if (key case final String path when _full(path)) wrote.add(path);
          if (value is Map) {
            if (value['move_path'] case final String to when _full(to)) {
              wrote.add(to);
            }
          }
        }
      }
      if (item['type'] == 'CommandExecution') {
        if (item['cwd'] case final String cwd when _full(cwd)) {
          worked.add(cwd);
        }
      }
    case ('response_item', 'custom_tool_call'):
      if (payload['name'] != 'exec' || payload['input'] is! String) break;
      for (final match in _workdir.allMatches(payload['input'] as String)) {
        final literal = match[1]!;
        final folder = literal.startsWith('"')
            ? _stringIn(literal)
            : literal.contains(r'\')
            ? null
            : literal.substring(1, literal.length - 1);
        if (_full(folder)) worked.add(folder!);
      }
  }
  if (worked.isEmpty && wrote.isEmpty) return null;
  return (
    wrote: wrote,
    worked: worked,
    at: entryTime(json['timestamp']),
  );
}

DateTime _timeOf(String line) =>
    entryTime(_timestamp.firstMatch(line)?.group(1));

/// A chat's work, as all its transcripts tell it (S130): each file its own
/// tools wrote, and each folder it worked in, each by its full path, with
/// the last time it did.
final class ChatWork {
  ChatWork({required this.wrote, required this.worked});

  ChatWork.none() : wrote = const {}, worked = const {};

  final Map<String, DateTime> wrote;
  final Map<String, DateTime> worked;
}

/// What one transcript told of its work, read up to [readTo].
final class _Told implements TranscriptReading {
  _Told();

  /// What takes the lines of a [kind] agent's transcript into [told].
  static LineTaker takerOf(_Told told, AgentKind kind) => (line) {
    if (workOf(kind, line) case final work?) told.take(work);
  };

  @override
  var readTo = 0;
  final wrote = <String, DateTime>{};
  final worked = <String, DateTime>{};

  /// The reading's rule: one kept under another is read anew.
  static const rule = 1;

  static _Told? fromJson(Object? json) {
    if (json case {
      'rule': rule,
      'readTo': final int readTo,
      'wrote': final Map<String, Object?> wrote,
      'worked': final Map<String, Object?> worked,
    }) {
      final told = _Told()..readTo = readTo;
      for (final (into, from) in [(told.wrote, wrote), (told.worked, worked)]) {
        for (final MapEntry(:key, :value) in from.entries) {
          if (value is String) {
            if (DateTime.tryParse(value) case final at?) into[key] = at.toUtc();
          }
        }
      }
      return told;
    }
    return null;
  }

  @override
  Map<String, Object?> toJson() => {
    'rule': rule,
    'readTo': readTo,
    'wrote': {
      for (final MapEntry(:key, :value) in wrote.entries)
        key: value.toIso8601String(),
    },
    'worked': {
      for (final MapEntry(:key, :value) in worked.entries)
        key: value.toIso8601String(),
    },
  };

  void take(LineWork work) {
    for (final path in work.wrote) {
      _later(wrote, path, work.at);
    }
    for (final folder in work.worked) {
      _later(worked, folder, work.at);
    }
  }

  static void _later(Map<String, DateTime> into, String key, DateTime at) {
    final before = into[key];
    if (before == null || at.isAfter(before)) into[key] = at;
  }
}

/// Every chat's work, read from its agent's records (S130) as its links
/// are, through [TranscriptReadings]: each transcript read once, what was
/// added to it read the next time, so a chat's review reads only what went
/// by since, and what each chat's transcripts told kept in [directory],
/// `<chat>.json`, across restarts too.
final class ChatWorkReader {
  ChatWorkReader({String? directory, void Function(String message)? log})
    : _readings = TranscriptReadings(
        what: 'work',
        fresh: _Told.new,
        fromJson: _Told.fromJson,
        takerOf: _Told.takerOf,
        directory: directory,
        log: log,
      );

  final TranscriptReadings<_Told> _readings;

  /// Where each chat's readings are kept; none, and they're kept in memory
  /// alone.
  String? get directory => _readings.directory;

  /// The work of chat [chatId], whose agent, of [kind], wrote [paths]: its
  /// transcripts' together, each file and folder once, with the latest
  /// time. A chat's readings run one at a time.
  Future<ChatWork> read(int chatId, AgentKind kind, List<String> paths) =>
      _readings.read(chatId, kind, paths, (readings) {
        final all = _Told();
        for (final told in readings) {
          for (final MapEntry(:key, :value) in told.wrote.entries) {
            _Told._later(all.wrote, key, value);
          }
          for (final MapEntry(:key, :value) in told.worked.entries) {
            _Told._later(all.worked, key, value);
          }
        }
        return ChatWork(wrote: all.wrote, worked: all.worked);
      });

  /// Forgets what chat [chatId]'s readings kept, its file too (S101;
  /// Delete).
  Future<void> forget(int chatId) => _readings.forget(chatId);
}
