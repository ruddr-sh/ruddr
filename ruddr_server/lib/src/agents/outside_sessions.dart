import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';

/// A session of a folder whose transcript the server found (SPEC §8.5).
typedef FoundSession = ({
  String id,
  String path,
  String? firstMessage,
  DateTime lastActivityAt,
});

/// Whether a Claude session runs outside the app: the process its record
/// names, while that process runs, and why its state is unknown.
typedef ClaudeRun = ({
  SessionState state,
  int? pid,
  String? procStart,
  String? unknownBecause,
});

/// The sessions Claude and Codex ran outside the app (SPEC §8.5), read
/// from their homes, never written: the transcripts under
/// `<claudeHome>/projects/` and `<codexHome>/sessions/`, and the records of
/// Claude's running sessions in `<claudeHome>/sessions/<pid>.json`.
final class OutsideSessions {
  OutsideSessions({
    required this.claudeHome,
    required this.codexHome,
    this.procRoot = '/proc',
  });

  /// Claude's home: `~/.claude`, or `CLAUDE_CONFIG_DIR`.
  final String claudeHome;

  /// Codex's home: `~/.codex`, or `CODEX_HOME`.
  final String codexHome;

  /// Where the processes' `stat` files are.
  final String procRoot;

  /// How much of a transcript's start is read for its folder and its first
  /// message.
  static const headBytes = 1024 * 1024;

  /// A session id or thread id: a UUID, which also keeps it a plain file
  /// name.
  static final sessionIdPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// The directory Claude keeps [folder]'s sessions in, under its
  /// `projects/`: the folder with every character but an ASCII letter or
  /// digit as `-`, as the directories' names show.
  static String claudeProjectOf(String folder) =>
      folder.replaceAll(RegExp('[^A-Za-z0-9]'), '-');

  /// [folder]'s sessions of [kind] that [held] doesn't name, the most
  /// recently written first, at most [limit]. For Claude, each says whether
  /// it runs.
  Future<List<AgentSession>> list(
    AgentKind kind,
    String folder, {
    required bool Function(String session) held,
    int limit = 20,
  }) async {
    folder = _plain(folder);
    final candidates = [
      for (final (:id, :file) in await _transcriptsOf(kind, folder))
        if (!held(id)) (id: id, file: file, at: await _modified(file)),
    ]..sort((a, b) => b.at.compareTo(a.at));
    final found = <FoundSession>[];
    for (final candidate in candidates) {
      if (found.length == limit) break;
      final session = await _read(kind, folder, candidate.id, candidate.file);
      if (session != null) found.add(session);
    }
    final runs = kind == AgentKind.claude ? await claudeRuns() : null;
    return [
      for (final session in found)
        AgentSession(
          id: session.id,
          firstMessage: session.firstMessage,
          lastActivityAt: session.lastActivityAt,
          state: runs?.of(session.id).state,
        ),
    ];
  }

  /// [session] of [kind], when its transcript is in [folder]; else null.
  Future<FoundSession?> find(
    AgentKind kind,
    String folder,
    String session,
  ) async {
    if (!sessionIdPattern.hasMatch(session)) return null;
    folder = _plain(folder);
    final file = switch (kind) {
      AgentKind.claude => File(
        '$claudeHome/projects/${claudeProjectOf(folder)}/$session.jsonl',
      ),
      AgentKind.codex => await _rolloutOf(session),
      AgentKind.unknown => null,
    };
    if (file == null || !await file.exists()) return null;
    return _read(kind, folder, session, file);
  }

  /// The folder [session] of [kind] ran in, as its own transcript names
  /// it (S54): for Claude, the first `cwd` in its transcript, whichever of
  /// `projects/`'s directories holds it; for Codex, its rollout's
  /// `session_meta`. Null for none.
  Future<String?> folderOf(AgentKind kind, String session) async {
    if (!sessionIdPattern.hasMatch(session)) return null;
    try {
      switch (kind) {
        case AgentKind.claude:
          final projects = Directory('$claudeHome/projects');
          if (!await projects.exists()) return null;
          await for (final entry in projects.list(followLinks: false)) {
            final file = File('${entry.path}/$session.jsonl');
            if (entry is! Directory || !await file.exists()) continue;
            await for (final line in _head(file)) {
              if (jsonObject(line)?['cwd'] case final String cwd) return cwd;
            }
          }
          return null;
        case AgentKind.codex:
          final file = await _rolloutOf(session);
          if (file == null) return null;
          await for (final line in _head(file)) {
            final json = jsonObject(line);
            return switch (json?['payload']) {
              {'id': final String id, 'cwd': final String cwd}
                  when json?['type'] == 'session_meta' && id == session =>
                cwd,
              _ => null,
            };
          }
          return null;
        case AgentKind.unknown:
          return null;
      }
    } on FileSystemException {
      return null;
    }
  }

  /// The running state of each Claude session its records name.
  Future<ClaudeRuns> claudeRuns() async {
    final directory = Directory('$claudeHome/sessions');
    final runs = <String, ClaudeRun>{};
    try {
      if (!await directory.exists()) return ClaudeRuns(runs);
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
          if (startOf(recordPid is int ? recordPid : pid) == null) continue;
          return ClaudeRuns.unknown(
            record == null
                ? '$name could not be read'
                : '$name doesn\'t say which session it runs',
          );
        }
        final start = startOf(recordPid);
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
      return ClaudeRuns.unknown(
        'Claude\'s session records could not be read: ${error.message}',
      );
    }
    return ClaudeRuns(runs);
  }

  /// When process [pid] started, in clock ticks since boot, as its `stat`
  /// says, which Claude's records call `procStart`; null when it's gone.
  String? startOf(int pid) {
    final fields = _statOf(pid);
    // The start is the 22nd field.
    return fields != null && fields.length > 19 ? fields[19] : null;
  }

  /// The parent of process [pid], as its `stat` says; null when it's gone.
  int? parentOf(int pid) {
    final fields = _statOf(pid);
    return fields != null && fields.length > 1 ? int.tryParse(fields[1]) : null;
  }

  /// Whether process [pid] is [ancestor] or runs under it, as the parents
  /// their `stat` files name tell.
  bool runsUnder(int pid, int ancestor) {
    int? current = pid;
    for (var depth = 0; depth < 64 && current != null && current > 0; depth++) {
      if (current == ancestor) return true;
      current = parentOf(current);
    }
    return false;
  }

  /// The fields of process [pid]'s `stat` from its state on, or null when
  /// it's gone.
  List<String>? _statOf(int pid) {
    try {
      final stat = File('$procRoot/$pid/stat').readAsStringSync();
      // The command may hold spaces and parentheses: the fields after it
      // start past its last `)`.
      final end = stat.lastIndexOf(')');
      if (end < 0 || end + 2 > stat.length) return null;
      return stat.substring(end + 2).split(' ');
    } on FileSystemException {
      return null;
    }
  }

  /// The writer lock Codex holds on thread [thread] while a process writes
  /// it (SPEC §8.5): `<codexHome>/thread-writer-locks/<thread>.lock`.
  String codexLockOf(String thread) =>
      '$codexHome/thread-writer-locks/$thread.lock';

  /// The processes that hold Codex's thread [thread], lowest first: the
  /// ones with its writer lock open, read from `<procRoot>/<pid>/fd` as
  /// `fuser` reads them (SPEC §8.5). The lock itself is never opened, let
  /// alone taken: its holder may be writing the thread. None when there is
  /// no lock file, as Codex removes it once it lets the thread go
  /// (docs/probes/s70-probe.txt). A process whose descriptors can't be read,
  /// as one that ended meanwhile, holds nothing.
  List<int> codexHolders(String thread) {
    if (!sessionIdPattern.hasMatch(thread)) return const [];
    final lock = codexLockOf(thread);
    final String resolved;
    try {
      resolved = File(lock).resolveSymbolicLinksSync();
    } on FileSystemException {
      return const [];
    }
    final holders = <int>[];
    final List<FileSystemEntity> processes;
    try {
      processes = Directory(procRoot).listSync(followLinks: false);
    } on FileSystemException {
      return const [];
    }
    for (final process in processes) {
      final name = process.path.substring(process.path.lastIndexOf('/') + 1);
      final pid = int.tryParse(name);
      if (pid == null) continue;
      try {
        for (final fd in Directory(
          '${process.path}/fd',
        ).listSync(followLinks: false)) {
          final String target;
          try {
            target = Link(fd.path).targetSync();
          } on FileSystemException {
            continue;
          }
          if (target == lock || target == resolved) {
            holders.add(pid);
            break;
          }
        }
      } on FileSystemException {
        continue;
      }
    }
    return holders..sort();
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
  bool idleNow(int pid, String session, String procStart) {
    try {
      final json = jsonDecode(
        File('$claudeHome/sessions/$pid.json').readAsStringSync(),
      );
      return json is Map &&
          json['sessionId'] == session &&
          json['pid'] == pid &&
          json['status'] == 'idle' &&
          json['procStart'] == procStart &&
          startOf(pid) == procStart;
    } on FormatException {
      return false;
    } on FileSystemException {
      return false;
    }
  }

  /// [kind]'s transcripts that may be [folder]'s, by name only.
  Future<List<({String id, File file})>> _transcriptsOf(
    AgentKind kind,
    String folder,
  ) async {
    final transcripts = <({String id, File file})>[];
    switch (kind) {
      case AgentKind.claude:
        final directory = Directory(
          '$claudeHome/projects/${claudeProjectOf(folder)}',
        );
        if (!await directory.exists()) return transcripts;
        await for (final entry in directory.list(followLinks: false)) {
          final name = entry.uri.pathSegments.last;
          if (entry is! File || !name.endsWith('.jsonl')) continue;
          final id = name.substring(0, name.length - '.jsonl'.length);
          if (sessionIdPattern.hasMatch(id)) {
            transcripts.add((id: id, file: entry));
          }
        }
      case AgentKind.codex:
        await for (final file in _rollouts()) {
          final id = _threadOf(file);
          if (id != null) transcripts.add((id: id, file: file));
        }
      case AgentKind.unknown:
    }
    return transcripts;
  }

  /// Codex's rollouts, `<codexHome>/sessions/<y>/<m>/<d>/rollout-….jsonl`.
  Stream<File> _rollouts() async* {
    final directory = Directory('$codexHome/sessions');
    if (!await directory.exists()) return;
    await for (final entry in directory.list(
      recursive: true,
      followLinks: false,
    )) {
      final name = entry.uri.pathSegments.last;
      if (entry is File &&
          name.startsWith('rollout-') &&
          name.endsWith('.jsonl')) {
        yield entry;
      }
    }
  }

  /// The thread id a rollout's name ends with.
  static String? _threadOf(File file) {
    final name = file.uri.pathSegments.last;
    final stem = name.substring(0, name.length - '.jsonl'.length);
    if (stem.length < 36) return null;
    final id = stem.substring(stem.length - 36);
    return sessionIdPattern.hasMatch(id) ? id : null;
  }

  Future<File?> _rolloutOf(String thread) async {
    await for (final file in _rollouts()) {
      if (_threadOf(file) == thread) return file;
    }
    return null;
  }

  /// [file] as [id]'s session, when its own lines name [folder] as theirs:
  /// Claude's first line with a `cwd`, Codex's `session_meta`. A Claude
  /// transcript with no `cwd` in its start counts as its directory's.
  Future<FoundSession?> _read(
    AgentKind kind,
    String folder,
    String id,
    File file,
  ) async {
    final adapter = adapterFor(kind);
    String? cwd;
    String? firstMessage;
    var first = true;
    try {
      await for (final line in _head(file)) {
        final json = jsonObject(line);
        if (kind == AgentKind.codex && first) {
          first = false;
          final payload = json?['payload'];
          // A rollout that doesn't read as one is left out.
          if (json?['type'] != 'session_meta' || payload is! Map) return null;
          if (payload['id'] != id || payload['cwd'] != folder) return null;
          cwd = folder;
          continue;
        }
        if (kind == AgentKind.claude && cwd == null) {
          if (json?['cwd'] case final String value) {
            cwd = value;
            if (cwd != folder) return null;
          }
        }
        if (firstMessage == null) {
          // Yours, or a task another agent sent it (SPEC §9.4).
          if (adapter.parse(line) case ItemEntry(:final item)
              when (item.kind == ChatItemKind.userText ||
                      item.kind == ChatItemKind.fromAgent) &&
                  !item.queued) {
            firstMessage = oneLine(item.text ?? '');
          }
        }
        if (firstMessage != null && cwd != null) break;
      }
    } on FileSystemException {
      return null;
    }
    if (kind == AgentKind.codex && cwd != folder) return null;
    return (
      id: id,
      path: file.path,
      firstMessage: firstMessage,
      lastActivityAt: await _modified(file),
    );
  }

  /// [folder] without the trailing `/` the agents never write in a `cwd`.
  static String _plain(String folder) {
    var plain = folder;
    while (plain.length > 1 && plain.endsWith('/')) {
      plain = plain.substring(0, plain.length - 1);
    }
    return plain;
  }

  /// [text] on one line, its spaces collapsed, at most 200 characters.
  static String? oneLine(String text) {
    final line = text.replaceAll(RegExp(r'\s+'), ' ').trim();
    if (line.isEmpty) return null;
    final runes = line.runes.toList();
    return runes.length <= 200
        ? line
        : '${String.fromCharCodes(runes.take(199))}…';
  }

  /// [file]'s lines from its start, up to [headBytes]; a line cut there
  /// comes as it is, and reads as no JSON.
  static Stream<String> _head(File file) => file
      .openRead(0, headBytes)
      .cast<List<int>>()
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter());

  static Future<DateTime> _modified(File file) async =>
      (await file.lastModified()).toUtc();
}

/// The running state of the Claude sessions the records name.
final class ClaudeRuns {
  ClaudeRuns(this._runs) : unknownBecause = null;

  ClaudeRuns.unknown(String this.unknownBecause) : _runs = const {};

  final Map<String, ClaudeRun> _runs;

  /// Why no session's state is known, when the records couldn't be read.
  final String? unknownBecause;

  /// Whether [session] runs.
  ClaudeRun of(String session) {
    final why = unknownBecause;
    if (why != null) {
      return (
        state: SessionState.unknown,
        pid: null,
        procStart: null,
        unknownBecause: why,
      );
    }
    return _runs[session] ??
        (
          state: SessionState.notRunning,
          pid: null,
          procStart: null,
          unknownBecause: null,
        );
  }
}
