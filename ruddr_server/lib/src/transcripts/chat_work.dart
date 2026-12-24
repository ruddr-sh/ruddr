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
/// worked in, each in full; whether it worked in its session's own folder,
/// its chat's, which the line names none of ([ownFolder]; S507), as a
/// Grok shell call that names no folder runs; with when the line was
/// written.
typedef LineWork = ({
  List<String> wrote,
  List<String> worked,
  bool ownFolder,
  DateTime at,
});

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

/// What one transcript told of its work, read up to [readTo], by the rule
/// [readBy].
final class _Told implements TranscriptReading {
  /// A reading of a [kind] agent's transcript, by its agent's rule.
  _Told(AgentKind kind) : this._(ruleOf(kind), outdated: false);

  _Told._(this.readBy, {required this.outdated});

  /// What takes the lines of a [kind] agent's transcript into [told].
  static LineTaker takerOf(_Told told, AgentKind kind) => (line) {
    if (workOf(kind, line) case final work?) told.take(work);
  };

  @override
  var readTo = 0;

  /// The rule it was read by: its agent's ([ruleOf]), or an earlier one
  /// of its agent's for one kept under it, [outdated].
  final int readBy;

  @override
  final bool outdated;

  final wrote = <String, DateTime>{};
  final worked = <String, DateTime>{};

  /// The last time it worked in its session's own folder, which its lines
  /// name none of (LineWork.ownFolder; S507): its chat's, as its reader
  /// gives it ([ChatWorkReader.read]). Null for never.
  DateTime? ownFolder;

  /// The rule a [kind] agent's reading is read by, its agent's own (the
  /// ruling on S507's round 3): 2 since S387, which read Grok's and
  /// Antigravity's work, and Grok's 3 since S507, which reads a shell call
  /// that names no folder in its chat's. A reading kept under its agent's
  /// earlier rule is [outdated]: where its transcript is, it's read anew
  /// whole, and where it went, what it told stays. One kept under a later
  /// rule is read anew whole.
  static int ruleOf(AgentKind kind) => switch (kind) {
    AgentKind.grok => 3,
    _ => 2,
  };

  /// What [json], a [kind] agent's reading as [toJson] wrote it, tells;
  /// null for anything else, or a reading under a later rule.
  static _Told? fromJson(Object? json, AgentKind kind) {
    if (json case {
      'rule': final int kept,
      'readTo': final int readTo,
      'wrote': final Map<String, Object?> wrote,
      'worked': final Map<String, Object?> worked,
    } when kept <= ruleOf(kind)) {
      final told = _Told._(kept, outdated: kept < ruleOf(kind))
        ..readTo = readTo
        ..ownFolder = switch (json) {
          {'ownFolder': final String at} => DateTime.tryParse(at)?.toUtc(),
          _ => null,
        };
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
    'rule': readBy,
    'readTo': readTo,
    'wrote': {
      for (final MapEntry(:key, :value) in wrote.entries)
        key: value.toIso8601String(),
    },
    'worked': {
      for (final MapEntry(:key, :value) in worked.entries)
        key: value.toIso8601String(),
    },
    'ownFolder': ?ownFolder?.toIso8601String(),
  };

  void take(LineWork work) {
    for (final path in work.wrote) {
      _later(wrote, path, work.at);
    }
    for (final folder in work.worked) {
      _later(worked, folder, work.at);
    }
    if (work.ownFolder && !(ownFolder?.isAfter(work.at) ?? false)) {
      ownFolder = work.at;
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

  /// The work of chat [chatId], whose transcripts at [paths] each the
  /// agent [agents] names for it wrote (S648), else its own, of [kind]:
  /// its transcripts' together, each file and folder once, with the latest
  /// time. What it did in its session's own folder, which its lines name
  /// none of (LineWork.ownFolder; S507), it did in [folder], its chat's,
  /// where its agents run; none, and that counts nowhere. A chat's
  /// readings run one at a time.
  Future<ChatWork> read(
    int chatId,
    AgentKind kind,
    List<String> paths, {
    String? folder,
    Map<String, AgentKind> agents = const {},
  }) => _readings.read(chatId, kind, paths, agents: agents, (readings) {
    final wrote = <String, DateTime>{};
    final worked = <String, DateTime>{};
    for (final told in readings) {
      for (final MapEntry(:key, :value) in told.wrote.entries) {
        _Told._later(wrote, key, value);
      }
      for (final MapEntry(:key, :value) in told.worked.entries) {
        _Told._later(worked, key, value);
      }
      if (told.ownFolder case final at? when isFullPath(folder)) {
        _Told._later(worked, folder!, at);
      }
    }
    return ChatWork(wrote: wrote, worked: worked);
  });

  /// Forgets what chat [chatId]'s readings kept, its file too (S101;
  /// Delete).
  Future<void> forget(int chatId) => _readings.forget(chatId);
}
