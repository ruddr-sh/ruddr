import 'dart:convert';

import '../agents/agent_programs.dart';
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
/// work, as its program reads it (S180); null for nothing, as for a kind
/// the server doesn't know.
LineWork? workOf(AgentKind kind, String line) => programOf(kind)?.workOf(line);

/// A line's `cwd`, its value a JSON string with its quotes.
final cwdField = RegExp(r'"cwd":("(?:[^"\\]|\\.)*")');

final _timestamp = RegExp(r'"timestamp":"([^"]+)"');

/// [literal], a JSON string with its quotes, as its text; null for none.
String? stringIn(String literal) {
  try {
    final value = jsonDecode(literal);
    return value is String ? value : null;
  } on FormatException {
    return null;
  }
}

/// Whether [path] is a full path.
bool isFullPath(String? path) => path != null && path.startsWith('/');

/// The time [line] was written, its `timestamp`.
DateTime lineTimeOf(String line) =>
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

  /// The reading's rule: one kept under another is read anew, as one
  /// kept before S387, which read no work of Grok's and Antigravity's.
  static const rule = 2;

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
