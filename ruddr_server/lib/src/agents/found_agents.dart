import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';

import '../generated/protocol.dart';
import '../machine/folder_paths.dart';

import '../machine/programs.dart';
import '../projects/project_service.dart';
import '../projects/repositories.dart';
import 'agent_programs.dart';
import 'agent_service.dart';
import 'agent_views.dart';
import 'last_read.dart';
import 'outside_sessions.dart';

/// Your sessions, found where Claude, Codex, Grok and Antigravity keep
/// them (S388), by repository (S100; docs/features/agents.md, A first
/// start shows your running agents): every session no chat holds whose
/// folder is still there, in any folder you worked in, running or not,
/// for the app's Bring in.
///
/// A worktree's sessions stand under its repository by git's common
/// folder, and a clone's under the repository of its remote, both under
/// the project's folder, else the folder its project would get. Each says
/// how it stands, idle or busy for Claude, open for Codex, Grok and
/// Antigravity, and where it runs, read from its process: a terminal of
/// herdr's, which hc runs and the app didn't launch; Codex Desktop, whose
/// daemon holds the thread; an Orca worktree, as Orca's CLI lists them;
/// else a terminal of yours. One
/// that doesn't run says Orca too, by the worktree's name, when its folder
/// is in one of Orca's worktrees (S123): Orca keeps it, running or not.
///
/// Orca's worktrees are kept as last read, as its CLI takes seconds to
/// answer and Bring in never waits on it (S123): read in the background
/// from the server's start ([readWorktrees]), and again when a listing
/// finds them more than [worktreesFor] old. New project's folders are kept
/// so too (S126), read from the start ([readFolders]) and again at each
/// listing, and so is Bring in's list (S174): from its first look on, never
/// from the start (L594), at each look ([list], [watch]) and at each
/// session that starts coming in, which leaves it at once.
final class FoundAgents {
  FoundAgents({
    required this.agents,
    required this.outside,
    this.projects,
    Repositories? repositories,
    OrcaWorktrees? orca,
  }) : repositories = repositories ?? projects?.repositories ?? Repositories(),
       orca = orca ?? OrcaWorktrees() {
    _worktrees = LastRead(
      this.orca.list,
      initial: const {},
      maxAge: worktreesFor,
    );
    _folders = LastRead(_readFolders, initial: const [], maxAge: Duration.zero);
    _found = LastRead(
      _readFound,
      initial: const [],
      maxAge: Duration.zero,
      same: (a, b) => jsonEncode(a) == jsonEncode(b),
    );
    agents.comingIn.listen((session) {
      _found.edit((kept) => _without(kept, session));
      _found.read().ignore();
    });
    projects?.made.listen(
      (made) => _folders.edit(
        (kept) => [
          for (final each in kept)
            if (!each.tops.contains(made.project.folder) &&
                !each.remotes.any(made.clonesName.contains))
              each,
        ],
      ),
    );
  }

  final AgentService agents;
  final OutsideSessions outside;

  /// The projects a group stands under; with none, each repository stands
  /// under the folder its project would get.
  final ProjectService? projects;
  final Repositories repositories;
  final OrcaWorktrees orca;

  /// Orca's worktrees as last read, none before the first read ends.
  late final LastRead<Map<String, String>> _worktrees;

  /// New project's folders as last read, each with the main tops and the
  /// remotes of the repositories it stands for; none before the first read
  /// ends.
  late final LastRead<List<_Folder>> _folders;

  /// Bring in's list as last read; none before the first read ends.
  late final LastRead<List<FoundRepository>> _found;

  /// How long Orca's worktrees as read stand before a listing reads them
  /// again.
  static const worktreesFor = Duration(minutes: 1);

  /// How many folders are asked of git at once.
  static const _gitAtOnce = 8;

  /// The repositories and their sessions, those with a running one first,
  /// then the latest written. Orca's worktrees are as last read, and never
  /// waited on.
  ///
  /// They come at once (S174): as the last read found them, while each
  /// look starts a read in the background, one at a time, whose list
  /// replaces them as it ends. Before the first read ended, a look waits
  /// for it, which, while the server starts, waits for the chat rows and
  /// hc's first snapshot, as [AgentService.sessions] does. A session that
  /// starts coming in leaves them at once, and the read that runs then
  /// leaves it out too.
  Future<List<FoundRepository>> list() => _found.kept();

  /// [list], then each list a read finds after it that isn't the same,
  /// and each session coming in leaving it, as `agents.watchFound` streams
  /// them (S174): a look, which reads them from now on, the read after the
  /// one that runs when that one began before; and once that read ended,
  /// that it did, which a launch waits for, as the list it found is told
  /// before it when it changed.
  Stream<FoundEvent> watch() => _found.watch(
    snapshot: (repositories) =>
        FoundEvent(kind: FoundEventKind.snapshot, repositories: repositories),
    change: (repositories) =>
        FoundEvent(kind: FoundEventKind.changed, repositories: repositories),
    fresh: () => FoundEvent(kind: FoundEventKind.read),
  );

  /// Bring in's list once a read that began as it was asked ended, as
  /// [watch] tells it (S565): what the app's Bring in shows once its read
  /// ends, for a look that can't follow it as it changes, as a
  /// coordinator's `ruddr agent found`; as kept when that read fails.
  Future<List<FoundRepository>> listRead() async {
    var told = const <FoundRepository>[];
    await for (final event in watch()) {
      if (event.kind == FoundEventKind.read) break;
      told = event.repositories ?? told;
    }
    return told;
  }

  /// Reads Bring in's list again, or joins the read that runs, and ends
  /// with it.
  Future<void> readFound() => _found.read();

  /// Bring in's list as [_list] finds it now.
  Future<List<FoundRepository>> _readFound() async => [
    for (final (:repository, tops: _, remotes: _) in await _list(places: true))
      repository,
  ];

  /// [repositories] without [session], and without a repository it leaves
  /// empty.
  static List<FoundRepository> _without(
    List<FoundRepository> repositories,
    String session,
  ) => [
    for (final repository in repositories)
      if (!repository.agents.any((agent) => agent.session == session))
        repository
      else if (repository.agents.length > 1)
        repository.copyWith(
          agents: [
            for (final agent in repository.agents)
              if (agent.session != session) agent,
          ],
        ),
  ];

  /// Reads Orca's worktrees again, or joins the read that runs, and ends
  /// with it: the server's start reads them in the background.
  Future<void> readWorktrees() => _worktrees.read();

  /// New project's folders (S106; agents.md, A project of your own): the
  /// repositories [list] finds with no project yet, each by its name and
  /// its folder, in [list]'s order; a folder in no repository is left out,
  /// for Another folder…. Where the running ones run isn't read.
  ///
  /// They come at once (S126; agents.md, They come at once): as the last
  /// read found them, while each listing starts a read in the background,
  /// one at a time, whose folders replace them as it ends. Before the
  /// first read ended, a listing waits for it. A project made, by New
  /// project or a chat's start, leaves out at once the folder that stands
  /// for its repository, the repository's own or that of a clone of it
  /// [list] stands it with, and each folder of a clone of it, as the
  /// project then holds them; the read that runs then leaves them out too.
  Future<List<ProjectFolder>> folders() async => [
    for (final (:folder, tops: _, remotes: _) in await _folders.kept()) folder,
  ];

  /// Reads New project's folders again, or joins the read that runs, and
  /// ends with it: the server's start reads them in the background.
  Future<void> readFolders() => _folders.read();

  /// New project's folders as [_list] finds them now.
  Future<List<_Folder>> _readFolders() async => [
    for (final (:repository, :tops, :remotes) in await _list(places: false))
      if (repository.projectId == null &&
          repository.agents.first.via != FoundVia.folder)
        (
          folder: ProjectFolder(
            name: repository.name,
            folder: repository.folder,
          ),
          tops: tops,
          remotes: remotes,
        ),
  ];

  /// [list], reading the sessions' words, and where they run or are kept,
  /// only with [places]; each repository with the main tops of the
  /// repositories its sessions are in, and their remotes for one of no
  /// project.
  Future<
    List<({FoundRepository repository, Set<String> tops, Set<String> remotes})>
  >
  _list({required bool places}) async {
    await agents.untilRead();
    final held = await agents.heldSessions();
    final nowAt = <String, String>{};
    final sessions = [
      for (final session in await outside.all(held: held, words: places))
        (
          kind: session.kind,
          id: session.id,
          path: session.path,
          folder: nowAt[session.folder] ??= _folderNow(session.folder),
          title: session.title,
          lastActivityAt: session.lastActivityAt,
        ),
    ];
    // Each agent's runs as its records name them, as Claude's, else the
    // processes that hold its sessions, as Codex's (S180).
    final runs = <AgentKind, SessionRuns>{};
    final holding = <AgentKind, Map<String, List<int>>>{};
    for (final kind in outside.homes.keys) {
      if (programOf(kind)?.recordsRuns ?? false) {
        runs[kind] = await outside.runsOf(kind);
      } else {
        holding[kind] = outside.storeOf(kind)?.held() ?? const {};
      }
    }

    // What git says of each folder, and of each repository's remotes, a few
    // at a time, once each; then the project holding each folder, from
    // those (S174).
    final folders = {for (final session in sessions) session.folder}.toList();
    final projects = this.projects;
    final repositoryOf = await _atOnce(
      folders,
      // A folder in your home stands apart from your home's own (S831).
      projects == null
          ? repositories.of
          : (String folder) =>
                projects.repositoryFor(folder, read: repositories.of),
    );
    final readAt = <String, String>{};
    for (final folder in folders) {
      if (repositoryOf[folder] case final repository?) {
        readAt.putIfAbsent(repository.gitDir, () => repository.top);
      }
    }
    final remotesOf = await _atOnce(
      readAt.keys.toList(),
      (gitDir) async =>
          await repositories.remotesOf(readAt[gitDir]!) ?? const <String>{},
    );
    final projectOf =
        await projects?.projectsHolding(repositoryOf, remotesOf) ??
        const <String, int?>{};
    final projectViews = {
      for (final project in await projects?.list() ?? const <ProjectView>[])
        project.id: project,
    };

    // A repository of no project stands with every one it shares a remote
    // with, or whose folder is a remote of the other's, as a local clone's
    // is: joined by their common git folders.
    final joined = _Joined();
    final remotesFor = <String, Set<String>>{};
    final keysOf = <String, Set<String>>{};
    for (final folder in folders) {
      final repository = repositoryOf[folder];
      if (repository == null || projectOf[folder] != null) continue;
      final gitDir = repository.gitDir;
      if (keysOf.containsKey(gitDir)) continue;
      final remotes = remotesOf[gitDir] ?? const <String>{};
      remotesFor[gitDir] = remotes;
      keysOf[gitDir] = {repository.top, ...remotes};
      joined.add(gitDir);
    }
    final byKey = <String, String>{};
    for (final MapEntry(key: gitDir, value: keys) in keysOf.entries) {
      for (final key in keys) {
        if (byKey[key] case final other?) {
          joined.join(gitDir, other);
        } else {
          byKey[key] = gitDir;
        }
      }
    }
    // Each joined set's folder: the first of its main worktrees' tops.
    final topOf = {
      for (final folder in folders)
        if (repositoryOf[folder] case final repository?)
          repository.gitDir: repository.top,
    };
    final mainOf = <String, String>{};
    for (final gitDir in keysOf.keys) {
      final root = joined.rootOf(gitDir);
      final top = topOf[gitDir]!;
      final kept = mainOf[root];
      if (kept == null || top.compareTo(kept) < 0) mainOf[root] = top;
    }

    // herdr's terminals, read only when one runs; Orca's worktrees, where
    // the others are kept too, as last read.
    final running =
        places &&
        sessions.any((session) => _pidsOf(session, runs, holding).isNotEmpty);
    final where = (
      herdr: running ? await _herdrTerminals() : const <HcTerminal>[],
      worktrees: places ? _worktrees.now : const <String, String>{},
    );
    final groups = <String, _Group>{};
    for (final session in sessions) {
      final folder = session.folder;
      final repository = repositoryOf[folder];
      final projectId = projectOf[folder];
      final String key;
      final String groupFolder;
      final String name;
      if (projectId != null) {
        final project = projectViews[projectId];
        key = 'project:$projectId';
        groupFolder = project?.folder ?? repository?.top ?? folder;
        name = project?.name ?? _nameOf(groupFolder);
      } else if (repository != null) {
        final root = joined.rootOf(repository.gitDir);
        key = 'repository:$root';
        groupFolder = mainOf[root]!;
        name = _nameOf(groupFolder);
      } else {
        key = 'folder:$folder';
        groupFolder = folder;
        name = _nameOf(folder);
      }
      final via = switch (repository) {
        null => FoundVia.folder,
        (:final top, :final worktree, gitDir: _) when top == groupFolder =>
          worktree == top ? FoundVia.main : FoundVia.worktree,
        _ => FoundVia.clone,
      };
      final group = groups[key] ??= _Group(name, groupFolder, projectId);
      group.agents.add(_agentOf(session, via, runs, holding, where));
      if (repository != null) {
        group.tops.add(repository.top);
        group.remotes.addAll(remotesFor[repository.gitDir] ?? const {});
      }
    }
    final listed = [
      for (final group in groups.values)
        (
          repository: FoundRepository(
            name: group.name,
            folder: group.folder,
            projectId: group.projectId,
            agents: group.agents..sort(_byRunningThenLatest),
          ),
          tops: group.tops,
          remotes: group.remotes,
        ),
    ];
    listed.sort((a, b) {
      final (first, second) = (
        a.repository.agents.first,
        b.repository.agents.first,
      );
      final running = _runs(second) - _runs(first);
      if (running != 0) return running;
      return second.lastActivityAt.compareTo(first.lastActivityAt);
    });
    return listed;
  }

  /// [folder], a session's as its agent recorded it, as it is now: the
  /// folder a project's rename moved it to, through the link the rename
  /// leaves at its old path ([FolderPaths.real]; S388), else as recorded.
  /// A session comes in to run there, so the next rename moves its chat
  /// with its project.
  String _folderNow(String folder) {
    final real = FolderPaths.real(folder);
    return outside.paths.same(real, folder) ? folder : real;
  }

  /// What [read] answers of each of [keys], in their order, [_gitAtOnce]
  /// at a time.
  static Future<Map<K, V>> _atOnce<K, V>(
    List<K> keys,
    Future<V> Function(K key) read,
  ) async {
    final answers = <V>[];
    for (var at = 0; at < keys.length; at += _gitAtOnce) {
      answers.addAll(
        await Future.wait([
          for (final key in keys.skip(at).take(_gitAtOnce)) read(key),
        ]),
      );
    }
    return {for (var at = 0; at < keys.length; at++) keys[at]: answers[at]};
  }

  FoundAgent _agentOf(
    OutsideSession session,
    FoundVia via,
    Map<AgentKind, SessionRuns> runs,
    Map<AgentKind, Map<String, List<int>>> held,
    _Places places,
  ) {
    final state = switch (runs[session.kind]) {
      final runs? => runs.of(session.id).state,
      null =>
        (held[session.kind]?[session.id]?.isNotEmpty ?? false)
            ? SessionState.open
            : SessionState.notRunning,
    };
    final pids = _pidsOf(session, runs, held);
    final place = pids.isEmpty
        ? _keptIn(session, places)
        : _placeOf(session, pids, places);
    return FoundAgent(
      kind: session.kind,
      session: session.id,
      folder: session.folder,
      via: via,
      title: session.title,
      lastActivityAt: session.lastActivityAt,
      state: state,
      place: place?.place,
      placeName: place?.name,
      where: place?.where,
      avatarSeed: seedOf(session.id),
    );
  }

  /// The processes [session] runs in: the one its agent's record names,
  /// as Claude's, else those that hold it, as Codex's thread.
  static List<int> _pidsOf(
    OutsideSession session,
    Map<AgentKind, SessionRuns> runs,
    Map<AgentKind, Map<String, List<int>>> held,
  ) => switch (runs[session.kind]) {
    final runs? => [?runs.of(session.id).pid],
    null => held[session.kind]?[session.id] ?? const [],
  };

  /// hc's live terminals the app didn't launch: herdr's. None while hc
  /// can't be asked.
  Future<List<HcTerminal>> _herdrTerminals() async {
    try {
      return [
        for (final terminal in await agents.gateway.list())
          if (terminal.live && !_isTheApps(terminal)) terminal,
      ];
    } on Object {
      return const [];
    }
  }

  /// Where processes [pids] of [session] run: under one of herdr's
  /// terminals, by its name; a session its agent's own app holds, as a
  /// Codex thread a `codex app-server` holds, Codex Desktop's
  /// (AgentProgram.runsInItsApp); a session in a worktree Orca keeps, by
  /// that one's name; else a terminal of yours.
  _Place _placeOf(
    OutsideSession session,
    List<int> pids,
    _Places places,
  ) {
    for (final terminal in places.herdr) {
      final pid = terminal.pid;
      if (pid == null) continue;
      if (pids.any((process) => outside.runsUnder(process, pid))) {
        return (
          place: FoundPlace.herdr,
          where: FoundPlace.herdr,
          name: terminal.name ?? terminal.address,
        );
      }
    }
    if (programOf(session.kind) case final program?
        when pids.any(
          (pid) => switch (outside.commandOf(pid)) {
            final command? => program.runsInItsApp(command),
            null => false,
          },
        )) {
      return (
        place: program.appPlace,
        where: FoundPlace.desktop,
        name: null,
      );
    }
    return _keptIn(session, places) ??
        (place: FoundPlace.terminal, where: FoundPlace.terminal, name: null);
  }

  /// The worktree of Orca's [session]'s folder is in, by that one's name,
  /// each folder read as the server reads one another program names
  /// (FolderPaths; S271); null for none.
  _Place? _keptIn(
    OutsideSession session,
    _Places places,
  ) {
    for (final MapEntry(key: path, value: name) in places.worktrees.entries) {
      if (outside.paths.within(session.folder, path)) {
        return (place: FoundPlace.orca, where: FoundPlace.orca, name: name);
      }
    }
    return null;
  }

  /// Whether the app launched [terminal]: it's a chat's.
  static bool _isTheApps(HcTerminal terminal) => chatIdOf(terminal) != null;

  static int _runs(FoundAgent agent) =>
      agent.state == SessionState.notRunning ? 0 : 1;

  static int _byRunningThenLatest(FoundAgent a, FoundAgent b) {
    final running = _runs(b) - _runs(a);
    if (running != 0) return running;
    return b.lastActivityAt.compareTo(a.lastActivityAt);
  }

  static String _nameOf(String folder) =>
      folder == '/' ? '/' : folder.substring(folder.lastIndexOf('/') + 1);

  /// The seed of [session]'s face (S100): the same each time it's listed,
  /// drawn from its id as the server draws a new chat's, `a` and three of
  /// `0-9a-z`.
  static String seedOf(String session) {
    // FNV-1a over the id's bytes.
    var hash = 0x811c9dc5;
    for (final byte in utf8.encode(session)) {
      hash = ((hash ^ byte) * 0x01000193) & 0xffffffff;
    }
    const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
    final chars = [
      for (var i = 0; i < 3; i++) digits[(hash ~/ _powers[i]) % digits.length],
    ];
    return 'a${chars.join()}';
  }

  static const _powers = [1, 36, 1296];
}

/// Where sessions may run or be kept, as one listing reads it: herdr's
/// terminals, and Orca's worktrees by their folders.
typedef _Places = ({List<HcTerminal> herdr, Map<String, String> worktrees});

/// A repository's group as [FoundAgents.list] makes it.
final class _Group {
  _Group(this.name, this.folder, this.projectId);

  final String name;
  final String folder;
  final int? projectId;
  final agents = <FoundAgent>[];

  /// The main tops of the repositories its sessions are in.
  final tops = <String>{};

  /// Their remotes, for a group of no project.
  final remotes = <String>{};
}

/// One of New project's folders, with the main tops and the remotes of the
/// repositories it stands for: a project made of one of them leaves it out,
/// and so does a project one of them is a clone of, whose folder or remote
/// one of the remotes names (S126, S100).
typedef _Folder = ({
  ProjectFolder folder,
  Set<String> tops,
  Set<String> remotes,
});

/// Sets joined into one, by a member each: the repositories that are
/// clones of one another.
final class _Joined {
  final _parent = <String, String>{};

  void add(String item) => _parent.putIfAbsent(item, () => item);

  String rootOf(String item) {
    var root = item;
    while (_parent[root] != root) {
      root = _parent[root]!;
    }
    return root;
  }

  void join(String a, String b) {
    final rootA = rootOf(a);
    final rootB = rootOf(b);
    if (rootA == rootB) return;
    // The earlier by name leads, so a set's root is the same however it
    // was joined.
    if (rootA.compareTo(rootB) < 0) {
      _parent[rootB] = rootA;
    } else {
      _parent[rootA] = rootB;
    }
  }
}

/// The worktrees Orca keeps, as its CLI lists them (S100): `orca worktree
/// list --json`, read only, by their folders here, its linked worktrees
/// alone (S123): a main one is its repository's own folder, where any tool
/// runs. None when [orca] can't be found, and no answer, null, when it
/// can't be read now: it doesn't run, exits with an error, doesn't answer
/// within [timeout] or answers no list, or the login shell that looks for
/// it doesn't answer within [timeout] either. The log says the first three
/// once, and a timeout each time. A folder Orca names in Windows' way into
/// WSL, `\\wsl.localhost\<distro>\home\me`, reads as the folder it is here.
///
/// Orca's CLI is the one the server found at its start, as your login
/// shell would find it (S123, S137; ThisMachine): the server runs as a
/// service, whose PATH lacks the `~/.local/bin` where Orca puts its CLI in
/// WSL. Without one, none are read: the server named it missing at its
/// start.
///
/// A test may read its own worktrees in its place, as FoundAgents takes
/// any.
interface class OrcaWorktrees {
  OrcaWorktrees({
    this.orca,
    this.environment,
    this.timeout = const Duration(seconds: 30),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Orca's CLI, by its full path; null for none. And what the environment
  /// it runs in has over the server's.
  final String? orca;
  final Map<String, String>? environment;

  /// How long a read may take: no listing waits on it (S123), so it bounds
  /// only a CLI that hangs, well past the 9 s Orca's took here when it
  /// hadn't run for a minute, and 3.5 s when it had.
  final Duration timeout;
  final void Function(String message) _log;

  /// What went wrong and was logged already: a failure is said once.
  final _said = <String>{};

  /// Each linked worktree's folder, and its name: its display name, else
  /// its folder's; null when they can't be read now.
  Future<Map<String, String>?> list() async {
    final cli = orca;
    if (cli == null) return const {};
    final ProgramRun? ran;
    try {
      ran = await runWithin(
        cli,
        ['worktree', 'list', '--json', '--limit', '1000'],
        timeout: timeout,
        environment: environment,
      );
    } on ProcessException catch (error) {
      _once('missing', '$cli didn\'t start: ${error.message}');
      return null;
    }
    if (ran == null) {
      _log('orca worktree list didn\'t answer within ${timeout.inSeconds} s');
      return null;
    }
    if (ran.code != 0) {
      final why = ran.err.trim().split('\n').first;
      _once(
        'failed',
        '$cli worktree list exited ${ran.code}'
            '${why.isEmpty ? '' : ': $why'}',
      );
      return null;
    }
    final Object? json;
    try {
      json = jsonDecode(ran.out);
    } on FormatException {
      return null;
    }
    if (json case {'result': {'worktrees': final List<Object?> rows}}) {
      final worktrees = <String, String>{};
      for (final row in rows) {
        if (row case {'isMainWorktree': true}) continue;
        if (row case {'path': final String path}) {
          final folder = folderOf(path);
          if (folder == null) continue;
          worktrees[folder] = switch (row['displayName']) {
            final String name when name.isNotEmpty => name,
            _ => folder.substring(folder.lastIndexOf('/') + 1),
          };
        }
      }
      return worktrees;
    }
    return null;
  }

  /// Logs [message] the first time [failure] happens.
  void _once(String failure, String message) {
    if (_said.add(failure)) _log(message);
  }

  /// [path], as Orca names a folder, as the folder it is here: a POSIX
  /// path as it is, one into WSL from Windows, `\\wsl.localhost\<distro>\…`
  /// or `\\wsl$\<distro>\…`, as its path inside; null for any other, as a
  /// folder on Windows' own drives.
  static String? folderOf(String path) {
    if (path.startsWith('/')) return Repositories.trimmed(path);
    final match = RegExp(
      r'^\\\\wsl(?:\.localhost|\$)\\[^\\]+(\\.*)?$',
      caseSensitive: false,
    ).firstMatch(path);
    if (match == null) return null;
    final inside = (match.group(1) ?? '').replaceAll(r'\', '/');
    return inside.isEmpty ? '/' : Repositories.trimmed(inside);
  }
}

/// Where a found session runs: its place as the wire's `place` says it, as
/// for any agent (`where`), and the place's own name.
typedef _Place = ({FoundPlace place, FoundPlace where, String? name});
