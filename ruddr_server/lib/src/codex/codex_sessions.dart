import 'dart:io';

import '../agents/outside_sessions.dart';
import '../agents/session_folders.dart';
import '../reads_aside.dart' show untilStop;
import '../transcripts/adapter.dart' show jsonObject;
import '../transcripts/packed_transcript.dart';

/// Where Codex keeps its sessions (SPEC §8.5; S180), read from its home,
/// never written: its rollouts under `<home>/sessions/`, and the writer
/// locks its processes hold on the threads they write. It keeps no record
/// of a running session: its lock's holders tell one runs.
final class CodexSessions extends SessionStore {
  CodexSessions(super.home, super.processes);

  /// The writer lock Codex holds on thread [thread] while a process writes
  /// it (SPEC §8.5): `<home>/thread-writer-locks/<thread>.lock`.
  String lockOf(String thread) => '$home/thread-writer-locks/$thread.lock';

  /// The folder of Codex's writer locks, one for each thread a process
  /// writes.
  String get _locks => '$home/thread-writer-locks';

  /// The processes that hold Codex's thread [thread], lowest first: the
  /// ones with its writer lock open ([holdersByLock]). None when there is
  /// no lock file, as Codex removes it once it lets the thread go
  /// (docs/probes/s70-probe.txt).
  @override
  List<int> holders(String thread) => holdersByLock(_locks, thread);

  /// The processes that hold each Codex thread, as [holders] reads them,
  /// all in one read of the processes (S100): the threads none holds left
  /// out.
  @override
  Map<String, List<int>> held() => heldByLocks(_locks);

  @override
  Future<List<StoredTranscript>> transcriptsOf(String folder) =>
      allTranscripts();

  @override
  Future<List<StoredTranscript>> allTranscripts() async => [
    await for (final file in rolloutsIn(home))
      if (_threadOf(file) case final id?) (id: id, file: file),
  ];

  @override
  Future<File?> transcriptOf(String folder, String session) =>
      _rolloutOf(session);

  @override
  Future<File?> fileOf(String session, {required String told}) =>
      _rolloutOf(session);

  /// Its rollout's `session_meta`.
  @override
  Future<String?> folderOf(String session) async {
    final file = await _rolloutOf(session);
    if (file == null) return null;
    await for (final line in OutsideSessions.headOf(file)) {
      final json = jsonObject(line);
      return switch (json?['payload']) {
        {'id': final String id, 'cwd': final String cwd}
            when json?['type'] == 'session_meta' && id == session =>
          cwd,
        _ => null,
      };
    }
    return null;
  }

  /// Its first line, its `session_meta`: a rollout that doesn't read as
  /// one, or as [id]'s, is left out, and so is a subagent's (S975), whose
  /// thread its agent started, never you: its `thread_source` says so, or, in
  /// one of before Codex named that, its `source`.
  @override
  HeadFolder folderIn(
    Map<String, Object?>? json,
    String id, {
    required bool first,
  }) {
    if (!first) return (its: true, folder: null, consumed: false);
    final payload = json?['payload'];
    if (json?['type'] != 'session_meta' || payload is! Map) {
      return (its: false, folder: null, consumed: true);
    }
    if (payload['id'] != id || _isSubagents(payload)) {
      return (its: false, folder: null, consumed: true);
    }
    return (
      its: true,
      folder: switch (payload['cwd']) {
        final String cwd => cwd,
        _ => null,
      },
      consumed: true,
    );
  }

  static bool _isSubagents(Map<dynamic, dynamic> meta) =>
      meta['thread_source'] == 'subagent' ||
      switch (meta['source']) {
        final Map<dynamic, dynamic> source => source.containsKey('subagent'),
        _ => false,
      };

  @override
  bool get namesItsFolder => true;

  /// Codex's rollouts under [home], its home:
  /// `sessions/<y>/<m>/<d>/rollout-….jsonl`, its links left alone, each
  /// once, packed away or not ([transcriptAt]). A look through them ends as
  /// the server stops ([untilStop]).
  static Stream<File> rolloutsIn(String home) async* {
    final directory = Directory('$home/sessions');
    if (!await directory.exists()) return;
    final seen = <String>{};
    await for (final entry in untilStop(
      directory.list(recursive: true, followLinks: false),
    )) {
      final path = _rolloutPathOf(entry);
      if (path != null && seen.add(path)) yield transcriptAt(path);
    }
  }

  /// The path of the rollout [entry] of the sessions' folders is, packed away
  /// or not; null for anything else.
  static String? _rolloutPathOf(FileSystemEntity entry) =>
      entry is File && entry.uri.pathSegments.last.startsWith('rollout-')
      ? transcriptNamed(entry.path)
      : null;

  /// The folder [rollout] ran in, as its first line, its `session_meta`,
  /// names it; null for one that doesn't read as a rollout, or can't be
  /// read.
  static Future<String?> rolloutFolder(File rollout) async {
    try {
      await for (final line in OutsideSessions.headOf(rollout)) {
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
    return OutsideSessions.sessionIdPattern.hasMatch(id) ? id : null;
  }

  /// Its rollouts by their threads, gone through once for every one sought
  /// (S1040).
  late final _folders = SessionFolders(
    '$home/sessions',
    sessionIn: _rolloutIn,
    readAside: readAside,
  );

  /// The rollout [entry] is ([_rolloutPathOf]), and its thread.
  static ({String session, String path})? _rolloutIn(FileSystemEntity entry) {
    final path = _rolloutPathOf(entry);
    if (path == null) return null;
    final thread = _threadOf(File(path));
    return thread == null ? null : (session: thread, path: path);
  }

  Future<File?> _rolloutOf(String thread) async =>
      switch (await _folders.of(thread)) {
        [final path, ...] => transcriptAt(path),
        _ => null,
      };
}
