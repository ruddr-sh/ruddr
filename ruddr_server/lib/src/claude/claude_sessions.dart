import 'dart:convert';
import 'dart:io';

import '../agents/outside_sessions.dart';
import '../agents/session_folders.dart';
import '../generated/protocol.dart';
import '../reads_aside.dart' show untilStop;
import '../transcripts/adapter.dart' show jsonObject;

/// Where Claude keeps its sessions (SPEC §8.5; S180), read from its home,
/// never written: its transcripts under `<home>/projects/`, and the
/// records of its running sessions in `<home>/sessions/<pid>.json`.
final class ClaudeSessions extends SessionStore {
  ClaudeSessions(super.home, super.processes);

  /// The directory Claude keeps [folder]'s sessions in, under its
  /// `projects/`, and its scratchpads under its temporary folder: the
  /// folder with every UTF-16 unit but an ASCII letter or digit as `-`;
  /// past [keyLength] of them, its first [keyLength] and `-`, then its
  /// hash in base 36, as Claude 2.1.328 names them (S129: a string's
  /// 32-bit hash, `h * 31 + unit` on each, its absolute value).
  static String projectOf(String folder) {
    final units = [
      for (final unit in folder.codeUnits)
        _isAsciiLetterOrDigit(unit) ? unit : 0x2d,
    ];
    if (units.length <= keyLength) return String.fromCharCodes(units);
    var hash = 0;
    for (final unit in folder.codeUnits) {
      hash = (hash * 31 + unit).toSigned(32);
    }
    return '${String.fromCharCodes(units.take(keyLength))}-'
        '${hash.abs().toRadixString(36)}';
  }

  /// How long a folder's name in Claude's `projects/` grows before its
  /// end is its hash.
  static const keyLength = 200;

  static bool _isAsciiLetterOrDigit(int unit) =>
      (unit >= 0x30 && unit <= 0x39) ||
      (unit >= 0x41 && unit <= 0x5a) ||
      (unit >= 0x61 && unit <= 0x7a);

  @override
  Future<List<StoredTranscript>> transcriptsOf(String folder) async {
    final transcripts = <StoredTranscript>[];
    final directory = Directory('$home/projects/${projectOf(folder)}');
    if (!await directory.exists()) return transcripts;
    await for (final entry in directory.list(followLinks: false)) {
      final name = entry.uri.pathSegments.last;
      if (entry is! File || !name.endsWith('.jsonl')) continue;
      final id = name.substring(0, name.length - '.jsonl'.length);
      if (OutsideSessions.sessionIdPattern.hasMatch(id)) {
        transcripts.add((id: id, file: entry));
      }
    }
    return transcripts;
  }

  /// Every Claude transcript under `<home>/projects/`, by its name.
  @override
  Future<List<StoredTranscript>> allTranscripts() async {
    final transcripts = <StoredTranscript>[];
    final projects = Directory('$home/projects');
    try {
      if (!await projects.exists()) return transcripts;
      await for (final directory in untilStop(
        projects.list(followLinks: false),
      )) {
        if (directory is! Directory) continue;
        await for (final entry in directory.list(followLinks: false)) {
          final name = entry.uri.pathSegments.last;
          if (entry is! File || !name.endsWith('.jsonl')) continue;
          final id = name.substring(0, name.length - '.jsonl'.length);
          if (OutsideSessions.sessionIdPattern.hasMatch(id)) {
            transcripts.add((id: id, file: entry));
          }
        }
      }
    } on FileSystemException {
      return transcripts;
    }
    return transcripts;
  }

  @override
  Future<File?> transcriptOf(String folder, String session) async =>
      File('$home/projects/${projectOf(folder)}/$session.jsonl');

  /// The transcripts right in each of `projects/`'s directories, by their
  /// sessions, gone through once for every one sought (S1040).
  late final _folders = SessionFolders(
    '$home/projects',
    sessionIn: _transcriptIn,
    deep: false,
    readAside: readAside,
  );

  static ({String session, String path})? _transcriptIn(
    FileSystemEntity entry,
  ) {
    final name = entry.uri.pathSegments.last;
    return name.endsWith(_lines)
        ? (
            session: name.substring(0, name.length - _lines.length),
            path: entry.path,
          )
        : null;
  }

  static const _lines = '.jsonl';

  /// [session]'s transcripts, in whichever of `projects/`'s directories.
  Future<List<File>> _filesOf(String session) async => [
    for (final path in await _folders.of(session)) File(path),
  ];

  /// In whichever of `projects/`'s directories holds it: the one written
  /// last, of two.
  @override
  Future<File?> fileOf(String session, {required String told}) async {
    ({File file, DateTime at})? newest;
    for (final file in await _filesOf(session)) {
      final DateTime at;
      try {
        at = await file.lastModified();
      } on PathNotFoundException {
        continue;
      }
      if (newest == null || at.isAfter(newest.at)) {
        newest = (file: file, at: at);
      }
    }
    return newest?.file;
  }

  /// The first `cwd` in [session]'s transcript, whichever of `projects/`'s
  /// directories holds it.
  @override
  Future<String?> folderOf(String session) async {
    for (final file in await _filesOf(session)) {
      await for (final line in OutsideSessions.headOf(file)) {
        if (jsonObject(line)?['cwd'] case final String cwd) return cwd;
      }
    }
    return null;
  }

  /// Its first line with a `cwd`; a transcript with none in its start
  /// counts as its directory's.
  @override
  HeadFolder folderIn(
    Map<String, Object?>? json,
    String id, {
    required bool first,
  }) => switch (json?['cwd']) {
    final String cwd => (its: true, folder: cwd, consumed: false),
    _ => (its: true, folder: null, consumed: false),
  };

  @override
  bool get namesItsFolder => false;

  /// The running state of each Claude session its records name.
  @override
  Future<SessionRuns> runs() async {
    final directory = Directory('$home/sessions');
    final runs = <String, SessionRun>{};
    try {
      if (!await directory.exists()) return SessionRuns(runs);
      await for (final entry in directory.list(followLinks: false)) {
        final name = entry.uri.pathSegments.last;
        final pid = int.tryParse(name.replaceFirst(RegExp(r'\.json$'), ''));
        if (entry is! File || !name.endsWith('.json') || pid == null) continue;
        final (:gone, :record) = await _record(entry);
        if (gone) continue;
        final json = record ?? const <String, Object?>{};
        final sessionId = json['sessionId'];
        final recordPid = json['pid'];
        if (sessionId is! String || recordPid is! int) {
          // A record being written, broken, or without its fields: its
          // process may run any session, unless it's gone.
          if (processes.startOf(recordPid is int ? recordPid : pid) == null) {
            continue;
          }
          return SessionRuns.unknown(
            record == null
                ? '$name could not be read'
                : '$name doesn\'t say which session it runs',
          );
        }
        final start = processes.startOf(recordPid);
        if (start == null) continue;
        final procStart = json['procStart'];
        if (procStart is! String) {
          runs[sessionId] = (
            state: SessionState.unknown,
            pid: recordPid,
            procStart: null,
            unknownBecause: '$name gives no process start',
          );
          continue;
        }
        // A reused pid runs something else.
        if (procStart != start) continue;
        runs[sessionId] = (
          state: json['status'] == 'idle'
              ? SessionState.runningIdle
              : SessionState.runningBusy,
          pid: recordPid,
          procStart: procStart,
          unknownBecause: null,
        );
      }
    } on FileSystemException catch (error) {
      return SessionRuns.unknown(
        'Claude\'s session records could not be read: ${error.message}',
      );
    }
    return SessionRuns(runs);
  }

  /// A record's JSON, read again while it's being written: none when it
  /// can't be read, and [gone] when its file went, as Claude removes it at
  /// the end.
  static Future<({bool gone, Map<String, Object?>? record})> _record(
    File file,
  ) async {
    for (var attempt = 0; attempt < 3; attempt++) {
      try {
        final json = jsonDecode(await file.readAsString());
        return (
          gone: false,
          record: json is Map<String, Object?> ? json : null,
        );
      } on FormatException {
        // Being written.
      } on FileSystemException {
        if (!await file.exists()) return (gone: true, record: null);
      }
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return (gone: false, record: null);
  }

  /// Whether Claude's record of [pid] says now, read at once with nothing
  /// awaited, that it runs [session] idle, and [pid] is still the process
  /// that started at [procStart]: the check right before the signal that
  /// stops it (§8.5).
  @override
  bool idleNow(int pid, String session, String procStart) {
    try {
      final json = jsonDecode(
        File('$home/sessions/$pid.json').readAsStringSync(),
      );
      return json is Map &&
          json['sessionId'] == session &&
          json['pid'] == pid &&
          json['status'] == 'idle' &&
          json['procStart'] == procStart &&
          processes.startOf(pid) == procStart;
    } on FormatException {
      return false;
    } on FileSystemException {
      return false;
    }
  }
}
