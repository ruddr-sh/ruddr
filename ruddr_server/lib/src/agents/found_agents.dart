import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../hc/terminal.dart';
import '../projects/project_service.dart';
import '../projects/repositories.dart';
import 'agent_service.dart';
import 'agent_views.dart';
import 'outside_sessions.dart';

/// Your sessions, found where Claude and Codex keep them, by repository
/// (S100; docs/features/agents.md, A first start shows your running
/// agents): every session no chat holds whose folder is still there, in
/// any folder you worked in, running or not, for the app's Bring in.
///
/// A worktree's sessions stand under its repository by git's common
/// folder, and a clone's under the repository of its remote, both under
/// the project's folder, else the folder its project would get. Each says
/// how it stands, idle or busy for Claude, open for Codex, and where it
/// runs, read from its process: a terminal of herdr's, which hc runs and
/// the app didn't launch; Codex Desktop, whose daemon holds the thread; an
/// Orca worktree, as Orca's CLI lists them; else a terminal of yours.
final class FoundAgents {
  FoundAgents({
    required this.agents,
    required this.outside,
    this.projects,
    Repositories? repositories,
    OrcaWorktrees? orca,
  }) : repositories = repositories ?? projects?.repositories ?? Repositories(),
       orca = orca ?? OrcaWorktrees();

  final AgentService agents;
  final OutsideSessions outside;

  /// The projects a group stands under; with none, each repository stands
  /// under the folder its project would get.
  final ProjectService? projects;
  final Repositories repositories;
  final OrcaWorktrees orca;

  /// How many folders are asked of git at once.
  static const _gitAtOnce = 8;

  /// The repositories and their sessions, those with a running one first,
  /// then the latest written. While the server starts, it waits for the
  /// chat rows and hc's first snapshot, as [AgentService.sessions] does.
  Future<List<FoundRepository>> list() => _list(places: true);

  /// New project's folders (S106; agents.md, A project of your own): the
  /// repositories [list] finds with no project yet, each by its name and
  /// its folder, in [list]'s order; a folder in no repository is left out,
  /// for Another folder…. Where the running ones run isn't read.
  Future<List<ProjectFolder>> folders() async => [
    for (final repository in await _list(places: false))
      if (repository.projectId == null &&
          repository.agents.first.via != FoundVia.folder)
        ProjectFolder(name: repository.name, folder: repository.folder),
  ];

  /// [list], reading where the running ones run only with [places].
  Future<List<FoundRepository>> _list({required bool places}) async {
    await agents.untilRead();
    final held = await agents.heldSessions();
    final sessions = [
      for (final session in await outside.all())
        if (!held.contains(session.id) &&
            Directory(session.folder).existsSync())
          session,
    ];
    final runs = await outside.claudeRuns();
    final codexHeld = outside.codexHeld();

    // What git and the projects say of each folder, a few at a time.
    final folders = {for (final session in sessions) session.folder}.toList();
    final repositoryOf = <String, Repository?>{};
    final projectOf = <String, int?>{};
    for (var at = 0; at < folders.length; at += _gitAtOnce) {
      await Future.wait([
        for (final folder in folders.skip(at).take(_gitAtOnce))
          repositories.of(folder).then((found) => repositoryOf[folder] = found),
      ]);
    }
    for (final folder in folders) {
      projectOf[folder] = await projects?.projectHolding(folder);
    }
    final projectViews = {
      for (final project in await projects?.list() ?? const <ProjectView>[])
        project.id: project,
    };

    // A repository of no project stands with every one it shares a remote
    // with, or whose folder is a remote of the other's, as a local clone's
    // is: joined by their common git folders.
    final joined = _Joined();
    final keysOf = <String, Set<String>>{};
    for (final folder in folders) {
      final repository = repositoryOf[folder];
      if (repository == null || projectOf[folder] != null) continue;
      final gitDir = repository.gitDir;
      if (keysOf.containsKey(gitDir)) continue;
      keysOf[gitDir] = {
        repository.top,
        ...await repositories.remotesOf(repository.top),
      };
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

    // Where the running ones run, read only when one runs.
    final running =
        places &&
        sessions.any((session) => _pidsOf(session, runs, codexHeld).isNotEmpty);
    final where = (
      herdr: running ? await _herdrTerminals() : const <HcTerminal>[],
      worktrees: running ? await orca.list() : const <String, String>{},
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
      group.agents.add(_agentOf(session, via, runs, codexHeld, where));
    }
    final listed = [
      for (final group in groups.values)
        FoundRepository(
          name: group.name,
          folder: group.folder,
          projectId: group.projectId,
          agents: group.agents..sort(_byRunningThenLatest),
        ),
    ];
    listed.sort((a, b) {
      final running = _runs(b.agents.first) - _runs(a.agents.first);
      if (running != 0) return running;
      return b.agents.first.lastActivityAt.compareTo(
        a.agents.first.lastActivityAt,
      );
    });
    return listed;
  }

  FoundAgent _agentOf(
    OutsideSession session,
    FoundVia via,
    ClaudeRuns runs,
    Map<String, List<int>> codexHeld,
    _Places places,
  ) {
    final state = switch (session.kind) {
      AgentKind.claude => runs.of(session.id).state,
      _ =>
        (codexHeld[session.id]?.isNotEmpty ?? false)
            ? SessionState.open
            : SessionState.notRunning,
    };
    final pids = _pidsOf(session, runs, codexHeld);
    final place = pids.isEmpty ? null : _placeOf(session, pids, places);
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
      avatarSeed: seedOf(session.id),
    );
  }

  /// The processes [session] runs in: Claude's as its record names it,
  /// Codex's those that hold its thread.
  static List<int> _pidsOf(
    OutsideSession session,
    ClaudeRuns runs,
    Map<String, List<int>> codexHeld,
  ) => switch (session.kind) {
    AgentKind.claude => [?runs.of(session.id).pid],
    _ => codexHeld[session.id] ?? const [],
  };

  /// hc's live terminals the app didn't launch: herdr's. None while hc
  /// can't be asked.
  Future<List<HcTerminal>> _herdrTerminals() async {
    try {
      return [
        for (final terminal in await agents.gateway.listAll())
          if (terminal.live && !_isTheApps(terminal)) terminal,
      ];
    } on Object {
      return const [];
    }
  }

  /// Where processes [pids] of [session] run: under one of herdr's
  /// terminals, by its name; a Codex thread a `codex app-server` holds,
  /// Codex Desktop's; a session in a worktree Orca keeps, by that one's
  /// name; else a terminal of yours.
  ({FoundPlace place, String? name}) _placeOf(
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
          name: terminal.name ?? terminal.address,
        );
      }
    }
    if (session.kind == AgentKind.codex &&
        pids.any(
          (pid) => outside.commandOf(pid)?.contains('app-server') ?? false,
        )) {
      return (place: FoundPlace.codexDesktop, name: null);
    }
    for (final MapEntry(key: path, value: name) in places.worktrees.entries) {
      if (session.folder == path || session.folder.startsWith('$path/')) {
        return (place: FoundPlace.orca, name: name);
      }
    }
    return (place: FoundPlace.terminal, name: null);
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

/// Where running sessions may run, as one listing reads it: herdr's
/// terminals, and Orca's worktrees by their folders.
typedef _Places = ({List<HcTerminal> herdr, Map<String, String> worktrees});

/// A repository's group as [FoundAgents.list] makes it.
final class _Group {
  _Group(this.name, this.folder, this.projectId);

  final String name;
  final String folder;
  final int? projectId;
  final agents = <FoundAgent>[];
}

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
/// list --json`, read only, by their folders here. None when [orca] isn't
/// there or doesn't answer within [timeout]. A folder Orca names in
/// Windows' way into WSL, `\\wsl.localhost\<distro>\home\me`, reads as the
/// folder it is here.
final class OrcaWorktrees {
  OrcaWorktrees({
    this.orca = 'orca',
    this.environment,
    this.timeout = const Duration(seconds: 10),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Orca's CLI, and the environment it runs in.
  final String orca;
  final Map<String, String>? environment;
  final Duration timeout;
  final void Function(String message) _log;

  /// Each worktree's folder, and its name: its display name, else its
  /// folder's.
  Future<Map<String, String>> list() async {
    final Process process;
    try {
      process = await Process.start(orca, [
        'worktree',
        'list',
        '--json',
        '--limit',
        '1000',
      ], environment: environment);
    } on ProcessException {
      return const {};
    }
    final out = process.stdout.transform(utf8.decoder).join();
    final drained = process.stderr.drain<void>();
    final int code;
    try {
      code = await process.exitCode.timeout(timeout);
    } on TimeoutException {
      process.kill();
      _log('orca worktree list didn\'t answer within ${timeout.inSeconds} s');
      return const {};
    }
    await drained;
    if (code != 0) return const {};
    final Object? json;
    try {
      json = jsonDecode(await out);
    } on FormatException {
      return const {};
    }
    final worktrees = <String, String>{};
    if (json case {'result': {'worktrees': final List<Object?> rows}}) {
      for (final row in rows) {
        if (row case {'path': final String path}) {
          final folder = folderOf(path);
          if (folder == null) continue;
          worktrees[folder] = switch (row['displayName']) {
            final String name when name.isNotEmpty => name,
            _ => folder.substring(folder.lastIndexOf('/') + 1),
          };
        }
      }
    }
    return worktrees;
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
