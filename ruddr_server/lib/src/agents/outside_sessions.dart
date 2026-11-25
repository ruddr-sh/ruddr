import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../machine/process_command.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/session_titles.dart';
import '../transcripts/summary.dart' show titleOf;

/// A session of a folder whose transcript the server found (SPEC §8.5),
/// and its title, as its agent titles it, when it was read for it
/// ([OutsideSessions.find]; S197).
typedef FoundSession = ({
  String id,
  String path,
  String? firstMessage,
  String? title,
  DateTime lastActivityAt,
});

/// A session of any folder that Claude's or Codex's home holds (S100): its
/// folder as its own lines name it, and its title, as its agent titles it
/// (S197; SessionTitles), else its first message.
typedef OutsideSession = ({
  AgentKind kind,
  String id,
  String path,
  String folder,
  String? title,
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
    this.titles,
  });

  /// Claude's home: `~/.claude`, or `CLAUDE_CONFIG_DIR`.
  final String claudeHome;

  /// Codex's home: `~/.codex`, or `CODEX_HOME`.
  final String codexHome;

  /// Where the processes' `stat` files are.
  final String procRoot;

  /// Where each agent keeps its sessions' titles beside their transcripts
  /// (S197), read once for every session; none without it, but the titles
  /// in the transcripts.
  final SessionTitles? titles;

  /// How much of a transcript's start is read for its folder and its first
  /// message.
  static const headBytes = 1024 * 1024;

  /// A session id or thread id: a UUID, which also keeps it a plain file
  /// name.
  static final sessionIdPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// The directory Claude keeps [folder]'s sessions in, under its
  /// `projects/`, and its scratchpads under its temporary folder: the
  /// folder with every UTF-16 unit but an ASCII letter or digit as `-`;
  /// past [claudeKeyLength] of them, its first [claudeKeyLength] and `-`,
  /// then its hash in base 36, as Claude 2.1.328 names them (S129: a
  /// string's 32-bit hash, `h * 31 + unit` on each, its absolute value).
  static String claudeProjectOf(String folder) {
    final units = [
      for (final unit in folder.codeUnits)
        _isAsciiLetterOrDigit(unit) ? unit : 0x2d,
    ];
    if (units.length <= claudeKeyLength) return String.fromCharCodes(units);
    var hash = 0;
    for (final unit in folder.codeUnits) {
      hash = (hash * 31 + unit).toSigned(32);
    }
    return '${String.fromCharCodes(units.take(claudeKeyLength))}-'
        '${hash.abs().toRadixString(36)}';
  }

  /// How long a folder's name in Claude's `projects/` grows before its
  /// end is its hash.
  static const claudeKeyLength = 200;

  static bool _isAsciiLetterOrDigit(int unit) =>
      (unit >= 0x30 && unit <= 0x39) ||
      (unit >= 0x41 && unit <= 0x5a) ||
      (unit >= 0x61 && unit <= 0x7a);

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
  /// Its title is the newest its agent keeps beside its transcript (S197),
  /// else, for an agent that keeps none there, the newest its transcript
  /// tells, Claude's last AI title ([titleOf]).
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
    return _read(kind, folder, session, file, withTitle: true);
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
    return _holders(
          (target) => target == lock || target == resolved ? thread : null,
        )[thread] ??
        const [];
  }

  /// The processes that hold each Codex thread, as [codexHolders] reads
  /// them, all in one read of the processes (S100): the threads none holds
  /// left out.
  Map<String, List<int>> codexHeld() {
    final locks = '$codexHome/thread-writer-locks';
    final String resolved;
    try {
      resolved = Directory(locks).resolveSymbolicLinksSync();
    } on FileSystemException {
      return const {};
    }
    String? threadOf(String target) {
      for (final folder in {locks, resolved}) {
        if (!target.startsWith('$folder/') || !target.endsWith('.lock')) {
          continue;
        }
        final name = target.substring(
          folder.length + 1,
          target.length - '.lock'.length,
        );
        if (sessionIdPattern.hasMatch(name)) return name;
      }
      return null;
    }

    return _holders(threadOf);
  }

  /// The processes with a descriptor open on a file [threadOf] names a
  /// thread for, by that thread, each lowest first; read from
  /// `<procRoot>/<pid>/fd` as `fuser` reads them. A process whose
  /// descriptors can't be read, as one that ended meanwhile, holds
  /// nothing.
  Map<String, List<int>> _holders(String? Function(String target) threadOf) {
    final held = <String, List<int>>{};
    final List<FileSystemEntity> processes;
    try {
      processes = Directory(procRoot).listSync(followLinks: false);
    } on FileSystemException {
      return held;
    }
    for (final process in processes) {
      final name = process.path.substring(process.path.lastIndexOf('/') + 1);
      final pid = int.tryParse(name);
      if (pid == null) continue;
      try {
        final threads = <String>{};
        for (final fd in Directory(
          '${process.path}/fd',
        ).listSync(followLinks: false)) {
          final String target;
          try {
            target = Link(fd.path).targetSync();
          } on FileSystemException {
            continue;
          }
          if (threadOf(target) case final thread?) threads.add(thread);
        }
        for (final thread in threads) {
          (held[thread] ??= []).add(pid);
        }
      } on FileSystemException {
        continue;
      }
    }
    for (final pids in held.values) {
      pids.sort();
    }
    return held;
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
  Stream<File> _rollouts() => rolloutsIn(codexHome);

  /// Codex's rollouts under [codexHome], its home:
  /// `sessions/<y>/<m>/<d>/rollout-….jsonl`, its links left alone.
  static Stream<File> rolloutsIn(String codexHome) async* {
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

  /// The folder [rollout] ran in, as its first line, its `session_meta`,
  /// names it; null for one that doesn't read as a rollout, or can't be
  /// read.
  static Future<String?> rolloutFolder(File rollout) async {
    try {
      await for (final line in _head(rollout)) {
        final json = jsonObject(line);
        return switch (json?['payload']) {
          {'cwd': final String cwd} when json?['type'] == 'session_meta' => cwd,
          _ => null,
        };
      }
      return null;
    } on FileSystemException {
      return null;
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
  /// [withTitle], with its title, as [find] reads it.
  Future<FoundSession?> _read(
    AgentKind kind,
    String folder,
    String id,
    File file, {
    bool withTitle = false,
  }) async {
    final index = withTitle ? titles?.indexOf(kind) : null;
    final head = await _headOf(
      kind,
      id,
      file,
      until: folder,
      withTitle: withTitle && index == null,
    );
    if (head == null) return null;
    final cwd = head.cwd;
    if (kind == AgentKind.codex
        ? cwd != folder
        : cwd != null && cwd != folder) {
      return null;
    }
    await index?.read;
    return (
      id: id,
      path: file.path,
      firstMessage: head.firstMessage,
      title: _besideTitle(index, id) ?? head.title,
      lastActivityAt: await _modified(file),
    );
  }

  /// [id]'s newest title in [index], on one line; null for none.
  static String? _besideTitle(TitleIndex? index, String id) =>
      switch (index?.of(id)) {
        final title? => oneLine(title),
        null => null,
      };

  /// What the start of [file], [id]'s transcript, tells: the folder its
  /// own lines name, Claude's first line with a `cwd`, Codex's
  /// `session_meta`; its first message, yours or a task another agent sent
  /// it (SPEC §9.4); and, [withTitle], the title it tells, the newest
  /// ([titleOf]), Claude's last AI title. Null for a rollout that doesn't
  /// read as [id]'s, or a file that can't be read. With [until], the read
  /// stops at a folder that isn't it, as no session of that folder's.
  Future<({String? cwd, String? firstMessage, String? title})?> _headOf(
    AgentKind kind,
    String id,
    File file, {
    String? until,
    bool withTitle = false,
  }) async {
    final adapter = adapterFor(kind);
    String? cwd;
    String? firstMessage;
    String? title;
    var first = true;
    try {
      await for (final line in _head(file)) {
        final json = jsonObject(line);
        if (kind == AgentKind.codex && first) {
          first = false;
          final payload = json?['payload'];
          // A rollout that doesn't read as one is left out.
          if (json?['type'] != 'session_meta' || payload is! Map) return null;
          if (payload['id'] != id) return null;
          if (payload['cwd'] case final String value) cwd = value;
          if (until != null && cwd != until) break;
          continue;
        }
        if (kind == AgentKind.claude && cwd == null) {
          if (json?['cwd'] case final String value) {
            cwd = value;
            if (until != null && cwd != until) break;
          }
        }
        if (firstMessage == null) {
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
    if (withTitle) {
      if (await titleOf(file, adapter) case final told?) title = oneLine(told);
    }
    return (cwd: cwd, firstMessage: firstMessage, title: title);
  }

  /// Every session Claude's and Codex's homes hold, in any folder (S100;
  /// agents.md, A first start shows your running agents): its folder as
  /// its own lines name it, its title, and when it was last written. Its
  /// title is the newest its agent keeps beside its transcript (S197), else,
  /// for an agent that keeps none there, the newest its transcript tells,
  /// Claude's last AI title ([titleOf]), else its first message. Each
  /// transcript is read once while its size and time stay as they were;
  /// one that names no folder is left out.
  Future<List<OutsideSession>> all() async {
    final found = <OutsideSession>[];
    final seen = <String>{};
    for (final kind in const [AgentKind.claude, AgentKind.codex]) {
      final index = titles?.indexOf(kind);
      await index?.read;
      // Read as it is now, never kept with the transcript's start: a
      // later name comes with no line in the transcript.
      OutsideSession titled(OutsideSession session) =>
          switch (_besideTitle(index, session.id)) {
            final title? => (
              kind: session.kind,
              id: session.id,
              path: session.path,
              folder: session.folder,
              title: title,
              lastActivityAt: session.lastActivityAt,
            ),
            null => session,
          };
      final transcripts = switch (kind) {
        AgentKind.claude => await _claudeTranscripts(),
        _ => [
          await for (final file in _rollouts())
            if (_threadOf(file) case final id?) (id: id, file: file),
        ],
      };
      for (final (:id, :file) in transcripts) {
        seen.add(file.path);
        final FileStat stat;
        try {
          stat = await file.stat();
        } on FileSystemException {
          continue;
        }
        if (stat.type != FileSystemEntityType.file) continue;
        final kept = _heads[file.path];
        if (kept != null &&
            kept.size == stat.size &&
            kept.modified == stat.modified) {
          if (kept.session case final session?) found.add(titled(session));
          continue;
        }
        final head = await _headOf(kind, id, file, withTitle: index == null);
        final cwd = head?.cwd;
        final session = cwd == null
            ? null
            : (
                kind: kind,
                id: id,
                path: file.path,
                folder: _plain(cwd),
                title: head?.title ?? head?.firstMessage,
                lastActivityAt: stat.modified.toUtc(),
              );
        _heads[file.path] = (
          size: stat.size,
          modified: stat.modified,
          session: session,
        );
        if (session != null) found.add(titled(session));
      }
    }
    _heads.removeWhere((path, _) => !seen.contains(path));
    return found;
  }

  /// What [all] read of each transcript, by its path: its size and time
  /// then, and the session it found in it, if any.
  final _heads =
      <String, ({int size, DateTime modified, OutsideSession? session})>{};

  /// Every Claude transcript under `<claudeHome>/projects/`, by its name.
  Future<List<({String id, File file})>> _claudeTranscripts() async {
    final transcripts = <({String id, File file})>[];
    final projects = Directory('$claudeHome/projects');
    try {
      if (!await projects.exists()) return transcripts;
      await for (final directory in projects.list(followLinks: false)) {
        if (directory is! Directory) continue;
        await for (final entry in directory.list(followLinks: false)) {
          final name = entry.uri.pathSegments.last;
          if (entry is! File || !name.endsWith('.jsonl')) continue;
          final id = name.substring(0, name.length - '.jsonl'.length);
          if (sessionIdPattern.hasMatch(id)) {
            transcripts.add((id: id, file: entry));
          }
        }
      }
    } on FileSystemException {
      return transcripts;
    }
    return transcripts;
  }

  /// Process [pid]'s command line, its arguments in order; null when it's
  /// gone or can't be read.
  List<String>? commandOf(int pid) => commandAt(procRoot, pid);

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
