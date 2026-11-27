import 'dart:convert';
import 'dart:io';

import '../claude/claude_sessions.dart';
import '../generated/protocol.dart';
import '../machine/process_command.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/session_titles.dart';
import '../transcripts/summary.dart' show titleOf;
import 'agent_programs.dart';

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

/// A session of any folder that an agent's home holds (S100): its folder
/// as its own lines name it, and its title, as its agent titles it (S197;
/// SessionTitles), else its first message.
typedef OutsideSession = ({
  AgentKind kind,
  String id,
  String path,
  String folder,
  String? title,
  DateTime lastActivityAt,
});

/// Whether a session runs outside the app, as its agent's records tell
/// (Claude's): the process its record names, while that process runs, and
/// why its state is unknown.
typedef SessionRun = ({
  SessionState state,
  int? pid,
  String? procStart,
  String? unknownBecause,
});

/// A transcript an agent's store holds: its session's id, and its file.
typedef StoredTranscript = ({String id, File file});

/// What a line of a transcript, read from its start, tells of the folder
/// its session ran in (SessionStore.folderIn): whether the transcript
/// still reads as the session's, the folder the line names, and whether
/// the line is the store's alone, which tells nothing else.
typedef HeadFolder = ({bool its, String? folder, bool consumed});

/// The sessions the agents ran outside the app (SPEC §8.5), read from
/// their homes, never written, each by its agent's store
/// (AgentProgram.sessionsIn; S180): Claude's transcripts under
/// `<home>/projects/` and the records of its running sessions, Codex's
/// rollouts under `<home>/sessions/` and the writer locks on its threads.
final class OutsideSessions {
  OutsideSessions({
    required Map<AgentKind, String> homes,
    String procRoot = '/proc',
    this.titles,
  }) : processes = Processes(procRoot),
       homes = Map.unmodifiable(homes) {
    for (final MapEntry(key: kind, value: home) in homes.entries) {
      if (programOf(kind)?.sessionsIn(home, processes) case final store?) {
        _stores[kind] = store;
      }
    }
  }

  /// The sessions of each agent whose home is in [homes], as the server
  /// found them (ThisMachine.homes): an agent with none here has no store,
  /// and the others' sessions still come in. Null when no agent has a
  /// home here, and the server reads no agent's sessions.
  static OutsideSessions? ofHomes(
    Map<AgentKind, String> homes, {
    SessionTitles? titles,
  }) => homes.isEmpty ? null : OutsideSessions(homes: homes, titles: titles);

  /// Each agent's home, as it finds it itself: Claude's `~/.claude`, or
  /// `CLAUDE_CONFIG_DIR`; Codex's `~/.codex`, or `CODEX_HOME`.
  final Map<AgentKind, String> homes;

  /// The processes, as their `stat` and `fd` files under its root tell.
  final Processes processes;

  /// Where the processes' `stat` files are.
  String get procRoot => processes.root;

  /// Where each agent keeps its sessions' titles beside their transcripts
  /// (S197), read once for every session; none without it, but the titles
  /// in the transcripts.
  final SessionTitles? titles;

  final _stores = <AgentKind, SessionStore>{};

  /// [kind]'s store; null for an agent with no home here, or a kind the
  /// server doesn't know.
  SessionStore? storeOf(AgentKind kind) => _stores[kind];

  /// The running state of each session [kind]'s records name
  /// (SessionStore.runs); none for an agent that keeps none.
  Future<SessionRuns> runsOf(AgentKind kind) async =>
      await storeOf(kind)?.runs() ?? SessionRuns(const {});

  /// The processes that hold [kind]'s [session] where it runs, as Codex's
  /// writer lock tells (SessionStore.holders); none for an agent whose
  /// sessions hold none.
  List<int> holdersOf(AgentKind kind, String session) =>
      storeOf(kind)?.holders(session) ?? const [];

  /// How much of a transcript's start is read for its folder and its first
  /// message.
  static const headBytes = 1024 * 1024;

  /// A session id or thread id: a UUID, which also keeps it a plain file
  /// name.
  static final sessionIdPattern = RegExp(
    r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
  );

  /// [folder]'s sessions of [kind] that [held] doesn't name, the most
  /// recently written first, at most [limit]. For an agent whose records
  /// say it, as Claude's, each says whether it runs.
  Future<List<AgentSession>> list(
    AgentKind kind,
    String folder, {
    required bool Function(String session) held,
    int limit = 20,
  }) async {
    final store = storeOf(kind);
    if (store == null) return const [];
    folder = _plain(folder);
    final candidates = [
      for (final (:id, :file) in await store.transcriptsOf(folder))
        if (!held(id)) (id: id, file: file, at: await _modified(file)),
    ]..sort((a, b) => b.at.compareTo(a.at));
    final found = <FoundSession>[];
    for (final candidate in candidates) {
      if (found.length == limit) break;
      final session = await _read(kind, folder, candidate.id, candidate.file);
      if (session != null) found.add(session);
    }
    final runs = (programOf(kind)?.recordsRuns ?? false)
        ? await store.runs()
        : null;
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
    final file = await storeOf(kind)?.transcriptOf(folder, session);
    if (file == null || !await file.exists()) return null;
    return _read(kind, folder, session, file, withTitle: true);
  }

  /// The folder [session] of [kind] ran in, as its own transcript names
  /// it (S54; SessionStore.folderOf): for Claude, the first `cwd` in its
  /// transcript, whichever of `projects/`'s directories holds it; for
  /// Codex, its rollout's `session_meta`. Null for none.
  Future<String?> folderOf(AgentKind kind, String session) async {
    if (!sessionIdPattern.hasMatch(session)) return null;
    try {
      return await storeOf(kind)?.folderOf(session);
    } on FileSystemException {
      return null;
    }
  }

  /// When process [pid] started, in clock ticks since boot, as its `stat`
  /// says, which Claude's records call `procStart`; null when it's gone.
  String? startOf(int pid) => processes.startOf(pid);

  /// The parent of process [pid], as its `stat` says; null when it's gone.
  int? parentOf(int pid) => processes.parentOf(pid);

  /// Whether process [pid] is [ancestor] or runs under it, as the parents
  /// their `stat` files name tell.
  bool runsUnder(int pid, int ancestor) => processes.runsUnder(pid, ancestor);

  /// [file] as [id]'s session, when its own lines name [folder] as theirs,
  /// as its store reads them (SessionStore.folderIn): Claude's first line
  /// with a `cwd`, Codex's `session_meta`. A transcript with no folder in
  /// its start counts as its directory's, for a store that keeps each
  /// folder's apart, as Claude's ([SessionStore.namesItsFolder]).
  /// [withTitle], with its title, as [find] reads it.
  Future<FoundSession?> _read(
    AgentKind kind,
    String folder,
    String id,
    File file, {
    bool withTitle = false,
  }) async {
    final store = storeOf(kind)!;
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
    if (store.namesItsFolder ? cwd != folder : cwd != null && cwd != folder) {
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
  /// own lines name, as its store reads them; its first message, yours or a
  /// task another agent sent it (SPEC §9.4); and, [withTitle], the title it
  /// tells, the newest ([titleOf]), Claude's last AI title. Null for a
  /// transcript that doesn't read as [id]'s, as a rollout that isn't, or a
  /// file that can't be read. With [until], the read stops at a folder that
  /// isn't it, as no session of that folder's.
  Future<({String? cwd, String? firstMessage, String? title})?> _headOf(
    AgentKind kind,
    String id,
    File file, {
    String? until,
    bool withTitle = false,
  }) async {
    final store = storeOf(kind)!;
    final adapter = adapterFor(kind);
    String? cwd;
    String? firstMessage;
    String? title;
    var first = true;
    try {
      await for (final line in headOf(file)) {
        final wasFirst = first;
        first = false;
        if (cwd == null) {
          final (:its, :folder, :consumed) = store.folderIn(
            jsonObject(line),
            id,
            first: wasFirst,
          );
          if (!its) return null;
          if (folder != null || consumed) {
            cwd = folder;
            if (until != null && cwd != until) break;
          }
          if (consumed) continue;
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

  /// Every session the agents' homes hold, in any folder (S100;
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
    for (final MapEntry(key: kind, value: store) in _stores.entries) {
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
      for (final (:id, :file) in await store.allTranscripts()) {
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

  /// Process [pid]'s command line, its arguments in order; null when it's
  /// gone or can't be read.
  List<String>? commandOf(int pid) => processes.commandOf(pid);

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

  /// Claude's folder name for [folder] ([ClaudeSessions.projectOf]), by
  /// its name from before S180, as S179's contract suite reads it.
  static String claudeProjectOf(String folder) =>
      ClaudeSessions.projectOf(folder);

  /// [file]'s lines from its start, up to [headBytes]; a line cut there
  /// comes as it is, and reads as no JSON.
  static Stream<String> headOf(File file) => file
      .openRead(0, headBytes)
      .cast<List<int>>()
      .transform(const Utf8Decoder(allowMalformed: true))
      .transform(const LineSplitter());

  static Future<DateTime> _modified(File file) async =>
      (await file.lastModified()).toUtc();
}

/// Where an agent keeps its sessions under its [home], read only (SPEC
/// §8.5; S180): its program's part of where its transcript is, and how a
/// session of its runs outside the app (AgentProgram.sessionsIn).
abstract base class SessionStore {
  SessionStore(this.home, this.processes);

  /// Its home: `~/.claude`, `~/.codex`, or the folder its variable names.
  final String home;

  /// The processes, to read who runs a session.
  final Processes processes;

  /// The transcripts that may be [folder]'s, by name only.
  Future<List<StoredTranscript>> transcriptsOf(String folder);

  /// Every transcript under its home, by name only.
  Future<List<StoredTranscript>> allTranscripts();

  /// [session]'s transcript, where it is when [folder] is its folder;
  /// null when none can be.
  Future<File?> transcriptOf(String folder, String session);

  /// The folder [session] ran in, as its own transcript names it (S54);
  /// null for none.
  Future<String?> folderOf(String session);

  /// What [json], a line of [id]'s transcript read from its start, the
  /// [first] or not, tells of its folder, while none was read yet.
  HeadFolder folderIn(
    Map<String, Object?>? json,
    String id, {
    required bool first,
  });

  /// Whether a session is a folder's only when its transcript names that
  /// folder, as Codex's are; else one that names none counts as the
  /// folder its transcript is kept under, as Claude's does.
  bool get namesItsFolder;

  /// The running state of each session its records name; none for a store
  /// that keeps no records.
  Future<SessionRuns> runs() async => SessionRuns(const {});

  /// Whether its record of [pid] says now, read at once with nothing
  /// awaited, that it runs [session] idle, and [pid] is still the process
  /// that started at [procStart]: the check right before the signal that
  /// stops it (§8.5). Never for a store that keeps no records.
  bool idleNow(int pid, String session, String procStart) => false;

  /// The processes that hold [session] where it runs, lowest first, as
  /// Codex's writer lock tells; none for a store whose sessions hold none.
  List<int> holders(String session) => const [];

  /// The processes that hold each session, as [holders] reads them, all in
  /// one read of the processes (S100); the sessions none holds left out.
  Map<String, List<int>> held() => const {};
}

/// The processes, as their files under [root], `/proc`, tell.
final class Processes {
  Processes(this.root);

  final String root;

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
      final stat = File('$root/$pid/stat').readAsStringSync();
      // The command may hold spaces and parentheses: the fields after it
      // start past its last `)`.
      final end = stat.lastIndexOf(')');
      if (end < 0 || end + 2 > stat.length) return null;
      return stat.substring(end + 2).split(' ');
    } on FileSystemException {
      return null;
    }
  }

  /// The processes with a descriptor open on a file [threadOf] names a
  /// thread for, by that thread, each lowest first; read from
  /// `<root>/<pid>/fd` as `fuser` reads them. A process whose descriptors
  /// can't be read, as one that ended meanwhile, holds nothing.
  Map<String, List<int>> holding(String? Function(String target) threadOf) {
    final held = <String, List<int>>{};
    final List<FileSystemEntity> processes;
    try {
      processes = Directory(root).listSync(followLinks: false);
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

  /// Process [pid]'s command line, its arguments in order; null when it's
  /// gone or can't be read.
  List<String>? commandOf(int pid) => commandAt(root, pid);
}

/// The running state of the sessions an agent's records name.
final class SessionRuns {
  SessionRuns(this._runs) : unknownBecause = null;

  SessionRuns.unknown(String this.unknownBecause) : _runs = const {};

  final Map<String, SessionRun> _runs;

  /// Why no session's state is known, when the records couldn't be read.
  final String? unknownBecause;

  /// Whether [session] runs.
  SessionRun of(String session) {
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
