import 'dart:io';

import '../agents/outside_sessions.dart';
import '../transcripts/adapter.dart' show jsonObject;

/// Where Codex keeps its sessions (SPEC §8.5; S180), read from its home,
/// never written: its rollouts under `<home>/sessions/`, and the writer
/// locks its processes hold on the threads they write. It keeps no record
/// of a running session: its lock's holders tell one runs.
final class CodexSessions extends SessionStore {
  CodexSessions(super.home, super.processes);

  /// The writer lock Codex holds on thread [thread] while a process writes
  /// it (SPEC §8.5): `<home>/thread-writer-locks/<thread>.lock`.
  String lockOf(String thread) => '$home/thread-writer-locks/$thread.lock';

  /// The processes that hold Codex's thread [thread], lowest first: the
  /// ones with its writer lock open, read from `<procRoot>/<pid>/fd` as
  /// `fuser` reads them (SPEC §8.5). The lock itself is never opened, let
  /// alone taken: its holder may be writing the thread. None when there is
  /// no lock file, as Codex removes it once it lets the thread go
  /// (docs/probes/s70-probe.txt). A process whose descriptors can't be read,
  /// as one that ended meanwhile, holds nothing.
  @override
  List<int> holders(String thread) {
    if (!OutsideSessions.sessionIdPattern.hasMatch(thread)) return const [];
    final lock = lockOf(thread);
    final String resolved;
    try {
      resolved = File(lock).resolveSymbolicLinksSync();
    } on FileSystemException {
      return const [];
    }
    return processes.holding(
          (target) => target == lock || target == resolved ? thread : null,
        )[thread] ??
        const [];
  }

  /// The processes that hold each Codex thread, as [holders] reads them,
  /// all in one read of the processes (S100): the threads none holds left
  /// out.
  @override
  Map<String, List<int>> held() {
    final locks = '$home/thread-writer-locks';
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
        if (OutsideSessions.sessionIdPattern.hasMatch(name)) return name;
      }
      return null;
    }

    return processes.holding(threadOf);
  }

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
  /// one, or as [id]'s, is left out.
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
    if (payload['id'] != id) return (its: false, folder: null, consumed: true);
    return (
      its: true,
      folder: switch (payload['cwd']) {
        final String cwd => cwd,
        _ => null,
      },
      consumed: true,
    );
  }

  @override
  bool get namesItsFolder => true;

  /// Codex's rollouts under [home], its home:
  /// `sessions/<y>/<m>/<d>/rollout-….jsonl`, its links left alone.
  static Stream<File> rolloutsIn(String home) async* {
    final directory = Directory('$home/sessions');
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

  Future<File?> _rolloutOf(String thread) async {
    await for (final file in rolloutsIn(home)) {
      if (_threadOf(file) == thread) return file;
    }
    return null;
  }
}
