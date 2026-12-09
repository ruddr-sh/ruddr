import 'dart:convert';
import 'dart:io';

import '../claude/claude_sessions.dart';
import '../generated/protocol.dart';
import '../machine/folder_paths.dart';
import '../machine/system_reader.dart';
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
/// as its own lines name it, or its store's record of it (S388;
/// SessionStore.named), and its title, as its agent titles it (S197;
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

/// A session as its store's own record of it names it, beside its
/// transcript (S388; SessionStore.named): the folder it ran in, and its
/// title, as its agent titles it there; none for one titled elsewhere.
typedef NamedSession = ({String folder, String? title});

/// What the start of a session's transcript tells (OutsideSessions):
/// the folder its own lines name, its first message, and its title.
typedef _Head = ({String? cwd, String? firstMessage, String? title});

/// The sessions the agents ran outside the app (SPEC §8.5), read from
/// their homes, never written, each by its agent's store
/// (AgentProgram.sessionsIn; S180): Claude's transcripts under
/// `<home>/projects/` and the records of its running sessions, Codex's
/// rollouts under `<home>/sessions/` and the writer locks on its threads,
/// Grok's sessions under `<home>/agent-host/sessions/` and the leases on
/// them, Antigravity's conversations in its brain and its summaries, and
/// the locks of those it has open (S388).
final class OutsideSessions {
  OutsideSessions({
    required Map<AgentKind, String> homes,
    SystemReader? system,
    this.paths = FolderPaths.exact,
    this.titles,
  }) : processes = system ?? SystemReader.here(),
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
    SystemReader? system,
    FolderPaths paths = FolderPaths.exact,
    SessionTitles? titles,
  }) => homes.isEmpty
      ? null
      : OutsideSessions(
          homes: homes,
          system: system,
          paths: paths,
          titles: titles,
        );

  /// Each agent's home, as it finds it itself: Claude's `~/.claude`, or
  /// `CLAUDE_CONFIG_DIR`; Codex's `~/.codex`, or `CODEX_HOME`.
  final Map<AgentKind, String> homes;

  /// The system's processes, as the server's one reader reads them
  /// (S271): this machine's when none is given.
  final SystemReader processes;

  /// How a folder an agent's transcript names compares with the one asked
  /// of (S271): each side as [FolderPaths.keyOf] reads it.
  final FolderPaths paths;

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
    folder = FolderPaths.plain(folder);
    final named = await store.named();
    final candidates = [
      for (final (:id, :file) in await store.transcriptsOf(folder))
        if (!held(id) && (named == null || _namedIn(named[id], folder)))
          (id: id, file: file, at: await _modified(file)),
    ]..sort((a, b) => b.at.compareTo(a.at));
    final found = <FoundSession>[];
    for (final candidate in candidates) {
      if (found.length == limit) break;
      final session = await _read(
        kind,
        folder,
        candidate.id,
        candidate.file,
        named: named,
      );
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
  /// else the one its store's record of it names (S388), else, for an
  /// agent that keeps none there, the newest its transcript tells,
  /// Claude's last AI title ([titleOf]).
  Future<FoundSession?> find(
    AgentKind kind,
    String folder,
    String session,
  ) async {
    if (!sessionIdPattern.hasMatch(session)) return null;
    folder = FolderPaths.plain(folder);
    final store = storeOf(kind);
    final file = await store?.transcriptOf(folder, session);
    if (store == null || file == null || !await file.exists()) return null;
    return _read(
      kind,
      folder,
      session,
      file,
      withTitle: true,
      named: await store.named(),
    );
  }

  /// The folder [session] of [kind] ran in, as its own transcript names
  /// it (S54; SessionStore.folderOf): for Claude, the first `cwd` in its
  /// transcript, whichever of `projects/`'s directories holds it; for
  /// Codex, its rollout's `session_meta`; for Grok and Antigravity, their
  /// stores' records of it (S388). Null for none.
  Future<String?> folderOf(AgentKind kind, String session) async {
    if (!sessionIdPattern.hasMatch(session)) return null;
    try {
      return await storeOf(kind)?.folderOf(session);
    } on FileSystemException {
      return null;
    }
  }

  /// When process [pid] started, as Claude's records name it,
  /// `procStart` (SystemReader.startOf); null when it's gone.
  String? startOf(int pid) => processes.startOf(pid);

  /// The parent of process [pid]; null when it's gone.
  int? parentOf(int pid) => processes.parentOf(pid);

  /// Whether process [pid] is [ancestor] or runs under it, as the parents
  /// tell.
  bool runsUnder(int pid, int ancestor) => processes.runsUnder(pid, ancestor);

  /// [file] as [id]'s session, when its own lines name [folder] as theirs,
  /// as its store reads them (SessionStore.folderIn): Claude's first line
  /// with a `cwd`, Codex's `session_meta`. A transcript with no folder in
  /// its start counts as its directory's, for a store that keeps each
  /// folder's apart, as Claude's ([SessionStore.namesItsFolder]). For a
  /// store whose records name its sessions, [named], as Grok's and
  /// Antigravity's (S388), when its record of [id] names [folder].
  /// [withTitle], with its title, as [find] reads it.
  Future<FoundSession?> _read(
    AgentKind kind,
    String folder,
    String id,
    File file, {
    bool withTitle = false,
    required Map<String, NamedSession>? named,
  }) async {
    final store = storeOf(kind)!;
    final record = named?[id];
    if (named != null && !_namedIn(record, folder)) return null;
    final index = withTitle ? titles?.indexOf(kind) : null;
    final head = record?.title != null
        ? _titled
        : await _headOf(
            kind,
            id,
            file,
            until: named == null ? folder : null,
            withTitle: withTitle && index == null,
            named: named != null,
          );
    if (head == null) return null;
    final cwd = head.cwd;
    if (named == null &&
        (cwd == null ? store.namesItsFolder : !_sameFolder(cwd, folder))) {
      return null;
    }
    await index?.read;
    return (
      id: id,
      path: file.path,
      firstMessage: head.firstMessage,
      title: _besideTitle(index, id) ?? record?.title ?? head.title,
      lastActivityAt: await _modified(file),
    );
  }

  /// What a session's start tells when its store's record titles it
  /// (S388): nothing its record doesn't name, its folder and its title,
  /// which come before its first message, as a session's name, so its
  /// start isn't read, as Grok's store is only through its reader.
  static const _Head _titled = (cwd: null, firstMessage: null, title: null);

  /// Whether [record], a store's record of a session, names [folder] as
  /// the one it ran in ([_sameFolder]).
  bool _namedIn(NamedSession? record, String folder) =>
      record != null && _sameFolder(record.folder, folder);

  /// Whether [ran], the folder a session's agent recorded, is [folder], as
  /// [paths] compares them, as named or with the links of both resolved
  /// ([FolderPaths.real]; S388): a session recorded before its project's
  /// rename is the renamed folder's, as the rename's link reaches it,
  /// where its agent resumes it.
  bool _sameFolder(String ran, String folder) =>
      paths.same(ran, folder) ||
      paths.same(FolderPaths.real(ran), FolderPaths.real(folder));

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
  /// isn't it, as no session of that folder's. For a store whose records
  /// name its sessions' folders, [named] (S388), none is read from its
  /// lines, and the read stops at its first message.
  Future<_Head?> _headOf(
    AgentKind kind,
    String id,
    File file, {
    String? until,
    bool withTitle = false,
    bool named = false,
  }) async {
    final store = storeOf(kind)!;
    final adapter = adapterFor(kind);
    String? cwd;
    String? firstMessage;
    String? title;
    var first = true;
    try {
      await for (final line in store.linesOf(id, file)) {
        final wasFirst = first;
        first = false;
        if (!named && cwd == null) {
          final (:its, :folder, :consumed) = store.folderIn(
            jsonObject(line),
            id,
            first: wasFirst,
          );
          if (!its) return null;
          if (folder != null || consumed) {
            cwd = folder;
            if (until != null && (cwd == null || !_sameFolder(cwd, until))) {
              break;
            }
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
        if (firstMessage != null && (named || cwd != null)) break;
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
  /// its own lines name it, or as its store's record of it names it, as
  /// Grok's and Antigravity's (S388), its title, and when it was last
  /// written. Its title is the newest its agent keeps beside its
  /// transcript (S197), else the one its store's record names, else, for
  /// an agent that keeps none there, the newest its transcript tells,
  /// Claude's last AI title ([titleOf]), else its first message. Each
  /// transcript is read once while its size and time stay as they were;
  /// one that names no folder is left out, as is one its store keeps no
  /// record of.
  Future<List<OutsideSession>> all() async {
    final found = <OutsideSession>[];
    final seen = <String>{};
    for (final MapEntry(key: kind, value: store) in _stores.entries) {
      final index = titles?.indexOf(kind);
      await index?.read;
      // Read as they are now, never kept with the transcript's start: a
      // later name, or a store's record of it, comes with no line in the
      // transcript.
      final named = await store.named();
      for (final (:id, :file) in await store.allTranscripts()) {
        seen.add(file.path);
        final FileStat stat;
        try {
          stat = await file.stat();
        } on FileSystemException {
          continue;
        }
        if (stat.type != FileSystemEntityType.file) continue;
        final record = named?[id];
        final kept = _heads[file.path];
        final _Head? head;
        if (record?.title != null) {
          head = _titled;
        } else if (kept != null &&
            kept.size == stat.size &&
            kept.modified == stat.modified) {
          head = kept.head;
        } else {
          head = await _headOf(
            kind,
            id,
            file,
            withTitle: index == null,
            named: named != null,
          );
          _heads[file.path] = (
            size: stat.size,
            modified: stat.modified,
            head: head,
          );
        }
        if (head == null) continue;
        final folder = named == null ? head.cwd : record?.folder;
        if (folder == null) continue;
        found.add((
          kind: kind,
          id: id,
          path: file.path,
          folder: FolderPaths.plain(folder),
          title:
              _besideTitle(index, id) ??
              record?.title ??
              head.title ??
              head.firstMessage,
          lastActivityAt: stat.modified.toUtc(),
        ));
      }
    }
    _heads.removeWhere((path, _) => !seen.contains(path));
    return found;
  }

  /// What [all] read of each transcript's start, by its path: its size and
  /// time then, and what its start told, null for one that didn't read as
  /// its session's.
  final _heads = <String, ({int size, DateTime modified, _Head? head})>{};

  /// Process [pid]'s command line, its arguments in order; null when it's
  /// gone or can't be read.
  ///
  /// Throws [FormatException] for one that isn't UTF-8.
  List<String>? commandOf(int pid) => processes.commandOf(pid);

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

  /// Its home: `~/.claude`, `~/.codex`, `~/.grok`,
  /// `~/.gemini/antigravity-cli`, or the folder its variable names.
  final String home;

  /// The system's processes, to read who runs a session.
  final SystemReader processes;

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

  /// [id]'s lines from its start, as its agent's adapter reads them, for
  /// its folder and its first message: its [transcript]'s
  /// ([OutsideSessions.headOf]), unless its store keeps its words apart
  /// from it, as Grok's (S388).
  Stream<String> linesOf(String id, File transcript) =>
      OutsideSessions.headOf(transcript);

  /// Each session its own records name, by its id, with the folder it ran
  /// in and its title there, read afresh at each call (S388): Grok's
  /// `meta.json` beside each session's store, Antigravity's summaries of
  /// its conversations. Null for a store whose transcripts name their
  /// folders in their own lines ([folderIn]), as Claude's and Codex's do.
  /// A session that isn't there, or whose folder isn't named, is none of
  /// them.
  Future<Map<String, NamedSession>?> named() async => null;

  /// The running state of each session its records name; none for a store
  /// that keeps no records.
  Future<SessionRuns> runs() async => SessionRuns(const {});

  /// Whether its record of [pid] says now, read at once with nothing
  /// awaited, that it runs [session] idle, and [pid] is still the process
  /// that started at [procStart]: the check right before the signal that
  /// stops it (§8.5). Never for a store that keeps no records.
  bool idleNow(int pid, String session, String procStart) => false;

  /// The processes that hold [session] where it runs, lowest first, as
  /// Codex's writer lock tells, Grok's lease or Antigravity's presence
  /// lock (S388); none for a store whose sessions hold none.
  List<int> holders(String session) => const [];

  /// The processes that hold each session, as [holders] reads them, all in
  /// one read of the processes (S100); the sessions none holds left out.
  Map<String, List<int>> held() => const {};

  /// The processes that hold session [id] by its lock in [locks],
  /// `<id>.lock`, lowest first: those with it open, as the system's reader
  /// reads them (SystemReader.holding; SPEC §8.5), the lock never opened
  /// here, let alone taken, as its holder may be writing the session. None
  /// when there is no lock file, as an agent may remove it once it lets
  /// the session go (docs/probes/s70-probe.txt): Codex's writer locks,
  /// Grok's leases and Antigravity's presence locks (S388).
  List<int> holdersByLock(String locks, String id) {
    if (!OutsideSessions.sessionIdPattern.hasMatch(id)) return const [];
    if (FileSystemEntity.typeSync('$locks/$id.lock') ==
        FileSystemEntityType.notFound) {
      return const [];
    }
    return processes.holding(locks)['$id.lock'] ?? const [];
  }

  /// The processes that hold each session by its lock in [locks], as
  /// [holdersByLock] reads them, all in one read of the processes (S100):
  /// the sessions none holds, and any file but a session's lock, left
  /// out.
  Map<String, List<int>> heldByLocks(String locks) => {
    for (final MapEntry(key: file, value: pids)
        in processes.holding(locks).entries)
      if (file.endsWith('.lock'))
        if (file.substring(0, file.length - '.lock'.length) case final id
            when OutsideSessions.sessionIdPattern.hasMatch(id))
          id: pids,
  };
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
