import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import '../generated/protocol.dart';
import '../machine/folder_paths.dart';
import '../machine/system_reader.dart';
import '../one_line.dart';
import '../reads_aside.dart' show LoopTurns, ReadAside, ReadsOver, readOnLoop;
import '../serial.dart';
import '../transcripts/adapter.dart';
import '../transcripts/entry.dart';
import '../transcripts/packed_transcript.dart';
import '../transcripts/session_titles.dart';
import '../transcripts/file_tail.dart' show FileTail;
import '../transcripts/summary.dart' show TitleRead, titleOf;
import '../whole_file.dart';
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

/// Those of the sessions given that the app holds, which no list of the
/// others shows (AgentService.heldAmong).
typedef HeldAmong = FutureOr<Set<String>> Function(Iterable<String> sessions);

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
/// the folder its own lines name, and its first message.
typedef _Head = ({String? cwd, String? firstMessage});

/// What [OutsideSessions.all] read of a transcript (L594): its size, its time
/// and when its file last [changed] then, which one put in its place with its own
/// size and time moves; [mark], its first bytes', up to [marked]; what its start
/// told, null for one that didn't read as its session's; whether that was
/// read for its [words] too, not its folder alone, and whether it's all
/// [told], so that what's written after it tells no more; and its title,
/// for an agent that keeps it there.
typedef _Kept = ({
  int size,
  DateTime modified,
  DateTime changed,
  int mark,
  int marked,
  _Head? head,
  bool words,
  bool told,
  TitleRead? title,
});

/// What [OutsideSessions.all] asks of a transcript, read apart from the
/// server's loop (S1004): its session, its file, the folder its store's
/// record names, where one does; whether that session is [titled] beside its
/// transcript, so that its words aren't wanted; and what was kept of it.
typedef _Ask = ({
  String id,
  String path,
  String? folder,
  bool titled,
  _Kept? was,
});

/// What a look at one tells: when it was last written; what's [kept] of its
/// start, null where its store's record tells all that's asked; and whether
/// that was read [now].
typedef _Look = ({DateTime modified, _Kept? kept, bool now});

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
    this.readAside = readOnLoop,
    this.keptAt,
    void Function(String message)? log,
  }) : processes = system ?? SystemReader.here(),
       homes = Map.unmodifiable(homes),
       _log = log ?? ((_) {}) {
    for (final MapEntry(key: kind, value: home) in homes.entries) {
      if (programOf(kind)?.sessionsIn(home, processes) case final store?) {
        _stores[kind] = store..readAside = readAside;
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
    ReadAside readAside = readOnLoop,
    String? keptAt,
    void Function(String message)? log,
  }) => homes.isEmpty
      ? null
      : OutsideSessions(
          homes: homes,
          system: system,
          paths: paths,
          titles: titles,
          readAside: readAside,
          keptAt: keptAt,
          log: log,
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

  /// What reads the start of each session for [all], and looks through its
  /// agent's folders for one ([SessionFolders]), off the server's loop
  /// (S1004): Codex packs those it hasn't written in a week, 3,133 of them on
  /// one PC, and each is unpacked to be read.
  final ReadAside readAside;

  /// The file that keeps where each session ran across a restart (S1004), so
  /// that a start opens only what moved since; in memory alone without one. It
  /// has no word of theirs: their first messages and their titles are read
  /// again as Bring in asks.
  final String? keptAt;

  final void Function(String message) _log;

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

  /// [folder]'s sessions of [kind] that [held] doesn't give, the most
  /// recently written first, at most [limit]. For an agent whose records
  /// say it, as Claude's, each says whether it runs.
  Future<List<AgentSession>> list(
    AgentKind kind,
    String folder, {
    required HeldAmong held,
    int limit = 20,
  }) async {
    final store = storeOf(kind);
    if (store == null) return const [];
    folder = FolderPaths.plain(folder);
    final named = await store.named();
    final there = [
      for (final each in await store.transcriptsOf(folder))
        if (named == null || _namedIn(named[each.id], folder)) each,
    ];
    final inApp = await held([for (final (:id, file: _) in there) id]);
    final candidates = [
      for (final (:id, :file) in there)
        if (!inApp.contains(id))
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

  /// The transcript of [session] of [kind] in [folder] and where it ends
  /// now, as a launch that brings it in finds it before its agent writes a
  /// line (S701); null for a session its store holds none of there.
  Future<({String path, int offset})?> endOf(
    AgentKind kind,
    String folder,
    String session,
  ) async {
    final file = await storeOf(
      kind,
    )?.transcriptOf(FolderPaths.plain(folder), session);
    if (file == null) return null;
    try {
      return (path: file.path, offset: await file.length());
    } on FileSystemException {
      return null;
    }
  }

  /// Whether [session] of [kind] holds something (S770), as its agent's
  /// store tells: a line of its conversation in its transcript, at [path]
  /// where its agent said it is, else where its store keeps [folder]'s, or
  /// in another folder of its store's. A session Claude began holds none
  /// until its first message, and has no file. Null when it can't be told:
  /// no store here, or a file that can't be read.
  Future<bool?> holds(
    AgentKind kind,
    String folder,
    String session, {
    String? path,
  }) async {
    final store = storeOf(kind);
    if (store == null) return null;
    try {
      final file = path == null
          ? await store.transcriptOf(FolderPaths.plain(folder), session)
          : transcriptAt(path);
      final int size;
      try {
        size = await file?.length() ?? -1;
      } on PathNotFoundException {
        return await store.folderOf(session) != null;
      }
      if (file == null) return await store.folderOf(session) != null;
      // Its start alone is read: one that goes on past it holds something.
      if (size > headBytes) return true;
      final adapter = adapterFor(kind);
      await for (final line in store.linesOf(session, file)) {
        if (adapter.parse(line) is ItemEntry) return true;
      }
      return false;
    } on FileSystemException {
      return null;
    }
  }

  /// The file [kind] keeps [session]'s transcript in now, whichever folder
  /// it's in, where it was named at [told] (S778; SessionStore.fileOf).
  /// Null for none, and for an agent with no home here; [ReadsOver] once the
  /// server stops ([_unlessCut]).
  Future<String?> fileOf(
    AgentKind kind,
    String session, {
    required String told,
  }) async {
    if (!sessionIdPattern.hasMatch(session)) return null;
    try {
      return _unlessCut(await storeOf(kind)?.fileOf(session, told: told))?.path;
    } on FileSystemException {
      return _unlessCut(null);
    }
  }

  /// [found], what a look for a session gave. One that found none as the server
  /// stops tells nothing, wherever the stop cut it, a folder with nothing in it
  /// too (S1004).
  static T? _unlessCut<T>(T? found) =>
      found == null && ReadsOver.stands ? throw ReadsOver() : found;

  /// The folder [session] of [kind] ran in, as its own transcript names
  /// it (S54; SessionStore.folderOf): for Claude, the first `cwd` in its
  /// transcript, whichever of `projects/`'s directories holds it; for
  /// Codex, its rollout's `session_meta`; for Grok and Antigravity, their
  /// stores' records of it (S388). Null for none.
  Future<String?> folderOf(AgentKind kind, String session) async {
    if (!sessionIdPattern.hasMatch(session)) return null;
    try {
      return _unlessCut(await storeOf(kind)?.folderOf(session));
    } on FileSystemException {
      return _unlessCut(null);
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
            store,
            kind,
            id,
            file,
            wants: named == null ? (cwd) => _sameFolder(cwd, folder) : null,
            named: named != null,
          );
    if (head == null) return null;
    final cwd = head.cwd;
    if (named == null &&
        (cwd == null ? store.namesItsFolder : !_sameFolder(cwd, folder))) {
      return null;
    }
    final told = withTitle && index == null && record?.title == null
        ? await titleOf(file, adapterFor(kind))
        : null;
    await index?.read;
    return (
      id: id,
      path: file.path,
      firstMessage: head.firstMessage,
      title: _besideTitle(index, id, record) ?? _toldTitle(told),
      lastActivityAt: await _modified(file),
    );
  }

  /// What a session's start tells when its store's record titles it
  /// (S388): nothing its record doesn't name, its folder and its title,
  /// which come before its first message, as a session's name, so its
  /// start isn't read, as Grok's store is only through its reader.
  static const _Head _titled = (cwd: null, firstMessage: null);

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

  /// [id]'s newest title in [index], else [record]'s, as it names its
  /// session ([_named]); null for none.
  static String? _besideTitle(
    TitleIndex? index,
    String id,
    NamedSession? record,
  ) => switch (index?.of(id) ?? record?.title) {
    final title? => _named(title),
    null => null,
  };

  /// The title a transcript [told], as it names its session ([_named]); null
  /// for none.
  static String? _toldTitle(TitleRead? told) => switch (told?.title) {
    final title? => _named(title),
    null => null,
  };

  /// What the start of [file], [id]'s transcript, tells: the folder its
  /// own lines name, as its store reads them, and its first message, yours
  /// or a task another agent sent it (SPEC §9.4). Null for a transcript
  /// that doesn't read as [id]'s, as a rollout that isn't, or a file that
  /// can't be read. The read stops at a folder whose sessions' words
  /// aren't wanted, as [wants] tells of it. For a store whose records name
  /// its sessions' folders, [named] (S388), none is read from its lines,
  /// and the read stops at its first message.
  static Future<_Head?> _headOf(
    SessionStore store,
    AgentKind kind,
    String id,
    File file, {
    bool Function(String cwd)? wants,
    bool named = false,
  }) async {
    final adapter = adapterFor(kind);
    String? cwd;
    String? firstMessage;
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
            if (wants != null && (cwd == null || !wants(cwd))) break;
          }
          if (consumed) continue;
        }
        if (firstMessage == null) {
          if (adapter.parse(line) case ItemEntry(:final item)
              when (item.kind == ChatItemKind.userText ||
                      item.kind == ChatItemKind.fromAgent) &&
                  !item.queued) {
            firstMessage = _named(item.text ?? '');
          }
        }
        if (firstMessage != null && (named || cwd != null)) break;
      }
    } on FileSystemException {
      return null;
    }
    return (cwd: cwd, firstMessage: firstMessage);
  }

  /// Every session the agents' homes hold, in any folder that's still
  /// there, but the [held] (S100; agents.md, A first start shows your
  /// running agents): its folder as its own lines name it, or as its
  /// store's record of it names it, as Grok's and Antigravity's (S388),
  /// its title, and when it was last written. Its title is the newest its
  /// agent keeps beside its transcript (S197), else the one its store's
  /// record names, else, for an agent that keeps none there, the newest
  /// its transcript tells, Claude's last AI title ([titleOf]), else its
  /// first message; without [words], for who asks for the folders and the
  /// times alone, as New project does, none is read. One that names no
  /// folder is left out, as is one its store keeps no record of.
  ///
  /// A transcript's start is read once (L594): one at least as long as it
  /// was, its first bytes the same, was written on, and is read only for a
  /// title in what it gained. One shorter, or whose first bytes changed,
  /// is read anew, as is one whose start hadn't told all it tells. Nothing
  /// is read of one [held] gives, and no more than its folder of one whose
  /// folder is gone.
  ///
  /// They're read apart from the server's loop ([readAside]), and where each
  /// ran is kept across a restart ([keptAt]; S1004). As the server stops, what
  /// was read by then is kept, and who asked is told [ReadsOver].
  Future<List<OutsideSession>> all({
    HeldAmong held = _noneHeld,
    bool words = true,
  }) => _reads.run(() async {
    await _takeKept();
    try {
      return await _all(held, words);
    } finally {
      unawaited(keepNow());
    }
  });

  static Set<String> _noneHeld(Iterable<String> sessions) => const {};

  /// The reads of [all], one at a time, so that each finds what the one
  /// before it read.
  final _reads = Serial('outside sessions');

  /// How many transcripts [all] reads at once, at most: a part of them, whose
  /// answers come together.
  static const _atOnce = 64;

  Future<List<OutsideSession>> _all(HeldAmong held, bool words) async {
    final found = <OutsideSession>[];
    final seen = <String>{};
    final there = <String, bool>{};
    bool isThere(String folder) =>
        there[folder] ??= Directory(folder).existsSync();
    for (final MapEntry(key: kind, value: store) in _stores.entries) {
      final index = titles?.indexOf(kind);
      await index?.read;
      // Read as they are now, never kept with the transcript's start: a
      // later name, or a store's record of it, comes with no line in the
      // transcript.
      final named = await store.named();
      final transcripts = await store.allTranscripts();
      seen.addAll([for (final (id: _, :file) in transcripts) file.path]);
      final inApp = await held([
        for (final (:id, file: _) in transcripts)
          if (named == null || named.containsKey(id)) id,
      ]);
      final asks = <_Ask>[
        for (final (:id, :file) in transcripts)
          if (!inApp.contains(id) && (named == null || named.containsKey(id)))
            (
              id: id,
              path: file.path,
              folder: named?[id]?.folder,
              titled: _besideTitle(index, id, named?[id]) != null,
              was: _heads[file.path],
            ),
      ];
      // One part after another, so that a stop has only the one under way read
      // again.
      for (var from = 0; from < asks.length; from += _atOnce) {
        final sessions = await _sessionsOf(
          kind,
          asks.sublist(from, min(from + _atOnce, asks.length)),
          named: named,
          index: index,
          words: words,
        );
        found.addAll(sessions.where((session) => isThere(session.folder)));
      }
    }
    final kept = _heads.length;
    _heads.removeWhere((path, _) => !seen.contains(path));
    if (_heads.length < kept) _headsMoved = true;
    return found;
  }

  /// The sessions [asks] ask of, for [all], each from its transcript, its
  /// store's record of it in [named], and [index], its agent's titles; none
  /// for one that isn't there. Their [words] are read where their folder's
  /// there. What's read of each is kept as it comes.
  Future<List<OutsideSession>> _sessionsOf(
    AgentKind kind,
    List<_Ask> asks, {
    required Map<String, NamedSession>? named,
    required TitleIndex? index,
    required bool words,
  }) async {
    final looks = await _asked(
      readAside,
      kind,
      homes[kind]!,
      asks,
      words: words,
      titled: index == null,
    );
    final sessions = <OutsideSession>[];
    for (final (at, look) in looks.indexed) {
      if (look == null) continue;
      final (:id, :path, :folder, titled: _, was: _) = asks[at];
      final (:modified, :kept, :now) = look;
      if (now) {
        _heads[path] = kept!;
        _headsMoved = true;
      }
      final ran = folder ?? kept?.head?.cwd;
      if (ran == null || (kept != null && kept.head == null)) continue;
      sessions.add((
        kind: kind,
        id: id,
        path: path,
        folder: FolderPaths.plain(ran),
        title:
            _besideTitle(index, id, named?[id]) ??
            _toldTitle(kept?.title) ??
            kept?.head?.firstMessage,
        lastActivityAt: modified.toUtc(),
      ));
    }
    return sessions;
  }

  /// [_looksAt], made by [readAside]: it's given plain data alone, which goes
  /// to an isolate as a copy.
  static Future<List<_Look?>> _asked(
    ReadAside readAside,
    AgentKind kind,
    String home,
    List<_Ask> asks, {
    required bool words,
    required bool titled,
  }) => readAside(
    () => _looksAt(kind, home, asks, words: words, titled: titled),
  );

  /// Looks at each transcript of a [kind] agent, whose home is [home], that
  /// [asks] ask of, null for none there. Its [words], its first message and,
  /// for an agent that keeps it there, [titled], its title, are read where
  /// they're asked for, it has no title beside it, and its folder's there.
  static Future<List<_Look?>> _looksAt(
    AgentKind kind,
    String home,
    List<_Ask> asks, {
    required bool words,
    required bool titled,
  }) async {
    final store = programOf(kind)!.sessionsIn(home, SystemReader.here());
    final there = <String, bool>{};
    bool isThere(String folder) =>
        there[folder] ??= Directory(folder).existsSync();
    Future<_Look?> look(_Ask ask) async {
      final (:id, :path, :folder, titled: beside, :was) = ask;
      final file = transcriptAt(path);
      final FileStat stat;
      try {
        stat = await file.stat();
      } on FileSystemException {
        return null;
      }
      if (stat.type != FileSystemEntityType.file) return null;
      // One titled beside its transcript is named by that, its words unread.
      bool wants(String folder) => !beside && words && isThere(folder);
      final kept = folder != null && !wants(folder)
          ? null
          : await _keptOf(
              store,
              kind,
              id,
              file,
              stat,
              was: was,
              wants: wants,
              named: folder != null,
              titled: titled,
            );
      return (
        modified: stat.modified,
        kept: kept,
        now: kept != null && !identical(kept, was),
      );
    }

    return Future.wait(asks.map(look));
  }

  /// What [all] read of each transcript, by its path.
  final _heads = <String, _Kept>{};

  /// Whether [_heads] moved since they were last kept ([keepNow]).
  var _headsMoved = false;
  var _tookKept = false;

  /// The writes of [keepNow], one at a time.
  final _keeping = Serial('outside sessions kept');

  /// Keeps where each session ran, as [all] knows it now, at [keptAt], for the
  /// next start (S1004); nothing where that's as it was last kept. Asked as the
  /// server stops, and after each listing.
  Future<void> keepNow() => _keeping.run(() async {
    final path = keptAt;
    if (path == null || !_headsMoved) return;
    _headsMoved = false;
    final turns = LoopTurns();
    final lines = StringBuffer('$_format\n');
    for (final MapEntry(key: path, value: kept) in {..._heads}.entries) {
      if (_lineOf(path, kept) case final line?) lines.writeln(line);
      await turns.due;
    }
    try {
      await writeFileWhole(path, '$lines');
    } on FileSystemException catch (error) {
      _headsMoved = true;
      _log('could not keep where the sessions outside Ruddr ran: $error');
    }
  });

  /// Takes what the server kept before it stopped, once, before the first
  /// listing: one that isn't there, or isn't its own words any more, has every
  /// session's start read again.
  Future<void> _takeKept() async {
    final path = keptAt;
    if (path == null || _tookKept) return;
    _heads.addAll(await _keptIn(readAside, path));
    _tookKept = true;
  }

  static Future<Map<String, _Kept>> _keptIn(ReadAside readAside, String path) =>
      readAside(() async {
        final kept = <String, _Kept>{};
        try {
          final lines = await File(path).readAsLines();
          if (lines.firstOrNull != _format) return kept;
          for (final line in lines.skip(1)) {
            final (path, each) = _ofLine(line);
            kept[path] = each;
          }
          return kept;
        } on Object {
          return const <String, _Kept>{};
        }
      });

  /// The first line of what's kept at [keptAt]: which reading of the sessions'
  /// starts it's of. Another is for one that would tell a session's folder
  /// otherwise ([SessionStore.folderIn]): what was kept by the one before is
  /// read again.
  static const _format = '{"v":1}';

  /// The line that keeps [kept], what was read of the transcript at [path],
  /// across a restart: where its session ran, or that it doesn't read as a
  /// session's, and the mark of its first bytes, never its words. Null for one
  /// that tells neither, as an agent's whose records name its sessions, and for
  /// one that couldn't be read, which the next start tries again.
  static String? _lineOf(String path, _Kept kept) {
    final head = kept.head;
    if (head == null ? kept.mark == _noMark : head.cwd == null) return null;
    return jsonEncode([
      path,
      kept.size,
      kept.modified.microsecondsSinceEpoch,
      kept.changed.microsecondsSinceEpoch,
      kept.mark,
      kept.marked,
      head?.cwd,
    ]);
  }

  /// What [_lineOf] kept, as a listing for the folders alone reads it.
  static (String, _Kept) _ofLine(String line) {
    final [path, size, modified, changed, mark, marked, cwd] =
        jsonDecode(line) as List<Object?>;
    return (
      path! as String,
      (
        size: size! as int,
        modified: DateTime.fromMicrosecondsSinceEpoch(modified! as int),
        changed: DateTime.fromMicrosecondsSinceEpoch(changed! as int),
        mark: mark! as int,
        marked: marked! as int,
        head: cwd == null ? null : (cwd: cwd as String, firstMessage: null),
        words: cwd == null,
        told: cwd != null,
        title: null,
      ),
    );
  }

  /// What [all] keeps of [file], [id]'s transcript, as long and written
  /// when [stat] says: [was], what it kept of it, while that still holds and
  /// tells what's asked of it, else read now. Its words, its first message
  /// and its title, for an agent that keeps it there, [titled], are read
  /// when its folder [wants] them.
  static Future<_Kept> _keptOf(
    SessionStore store,
    AgentKind kind,
    String id,
    File file,
    FileStat stat, {
    required _Kept? was,
    required bool Function(String folder) wants,
    required bool named,
    required bool titled,
  }) async {
    /// Whether [head] tells enough, read with its [words] or not.
    bool enough(_Head? head, {required bool words}) =>
        words || (head?.cwd != null && !wants(head!.cwd!));
    final same =
        was != null &&
        was.size == stat.size &&
        was.modified == stat.modified &&
        was.changed == stat.changed;
    if (same && enough(was.head, words: was.words)) return was;
    // Written on: its start tells what it told.
    final stands =
        was != null &&
        was.told &&
        was.size <= stat.size &&
        (same || await _markOf(file, was.marked) == was.mark);
    final keeps = stands && enough(was.head, words: was.words);
    final head = keeps
        ? was.head
        : await _headOf(store, kind, id, file, wants: wants, named: named);
    final cwd = head?.cwd;
    final words = keeps ? was.words : named || cwd == null || wants(cwd);
    final marked = stands ? was.marked : min(stat.size, FileTail.checked);
    return (
      size: stat.size,
      modified: stat.modified,
      changed: stat.changed,
      mark: stands ? was.mark : await _markOf(file, marked) ?? _noMark,
      marked: marked,
      head: head,
      words: words,
      told:
          head != null &&
          (stat.size >= headBytes ||
              ((named || cwd != null) &&
                  (!words || head.firstMessage != null))),
      title: titled && words && head != null
          ? await titleOf(
              file,
              adapterFor(kind),
              told: stands ? was.title : null,
            )
          : null,
    );
  }

  /// The mark of a transcript whose first bytes couldn't be read.
  static const _noMark = 0;

  /// The mark of [file]'s first [count] bytes ([FileTail.markOf]); null
  /// when they can't be read.
  static Future<int?> _markOf(File file, int count) async {
    try {
      final raf = await file.open();
      try {
        return FileTail.markOf(await raf.read(count));
      } finally {
        await raf.close();
      }
    } on FileSystemException {
      return null;
    }
  }

  /// Process [pid]'s command line, its arguments in order; null when it's
  /// gone or can't be read.
  ///
  /// Throws [FormatException] for one that isn't UTF-8.
  List<String>? commandOf(int pid) => processes.commandOf(pid);

  /// [text], a title or a first message, as it names its session: all of it
  /// on one line ([onOneLine]), with no closing full stop ([withoutStop];
  /// L605).
  static String? _named(String text) => switch (onOneLine(text, max: 200)) {
    '' => null,
    final line => withoutStop(line),
  };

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

  /// What looks through its folders for a session, off the server's loop
  /// ([SessionFolders]; S1040); on it, unless set before the first is sought.
  ReadAside readAside = readOnLoop;

  /// The transcripts that may be [folder]'s, by name only.
  Future<List<StoredTranscript>> transcriptsOf(String folder);

  /// Every transcript under its home, by name only.
  Future<List<StoredTranscript>> allTranscripts();

  /// [session]'s transcript, where it is when [folder] is its folder;
  /// null when none can be.
  Future<File?> transcriptOf(String folder, String session);

  /// The file [session]'s transcript is in now, whichever folder that is,
  /// where its agent named it at [told] before (S778); null for none.
  Future<File?> fileOf(String session, {required String told}) async => null;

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
