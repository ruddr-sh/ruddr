import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';

import '../generated/protocol.dart';
import '../projects/project_service.dart';
import '../projects/repositories.dart';
import 'agent_service.dart';
import 'agent_views.dart';
import 'last_read.dart';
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
/// Orca worktree, as Orca's CLI lists them; else a terminal of yours. One
/// that doesn't run says Orca too, by the worktree's name, when its folder
/// is in one of Orca's worktrees (S123): Orca keeps it, running or not.
///
/// Orca's worktrees are kept as last read, as its CLI takes seconds to
/// answer and Bring in never waits on it (S123): read in the background
/// from the server's start ([readWorktrees]), and again when a listing
/// finds them more than [worktreesFor] old. New project's folders are kept
/// so too (S126), read from the start ([readFolders]) and again at each
/// listing.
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

  /// How long Orca's worktrees as read stand before a listing reads them
  /// again.
  static const worktreesFor = Duration(minutes: 1);

  /// How many folders are asked of git at once.
  static const _gitAtOnce = 8;

  /// The repositories and their sessions, those with a running one first,
  /// then the latest written. While the server starts, it waits for the
  /// chat rows and hc's first snapshot, as [AgentService.sessions] does.
  /// Orca's worktrees are as last read, and never waited on.
  Future<List<FoundRepository>> list() async => [
    for (final (:repository, tops: _, remotes: _) in await _list(places: true))
      repository,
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

  /// [list], reading where the sessions run or are kept only with
  /// [places]; each repository with the main tops of the repositories its
  /// sessions are in, and their remotes for one of no project.
  Future<
    List<({FoundRepository repository, Set<String> tops, Set<String> remotes})>
  >
  _list({required bool places}) async {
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
    final remotesFor = <String, Set<String>>{};
    final keysOf = <String, Set<String>>{};
    for (final folder in folders) {
      final repository = repositoryOf[folder];
      if (repository == null || projectOf[folder] != null) continue;
      final gitDir = repository.gitDir;
      if (keysOf.containsKey(gitDir)) continue;
      final remotes = await repositories.remotesOf(repository.top);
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
        sessions.any((session) => _pidsOf(session, runs, codexHeld).isNotEmpty);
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
      group.agents.add(_agentOf(session, via, runs, codexHeld, where));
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
        for (final terminal in await agents.gateway.list())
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
    return _keptIn(session, places) ?? (place: FoundPlace.terminal, name: null);
  }

  /// The worktree of Orca's [session]'s folder is in, by that one's name;
  /// null for none.
  static ({FoundPlace place, String? name})? _keptIn(
    OutsideSession session,
    _Places places,
  ) {
    for (final MapEntry(key: path, value: name) in places.worktrees.entries) {
      if (session.folder == path || session.folder.startsWith('$path/')) {
        return (place: FoundPlace.orca, name: name);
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
/// Orca's CLI is found as your login shell would find it (S123): the
/// server runs as a service, whose PATH lacks the `~/.local/bin` where
/// Orca puts its CLI in WSL, and agents launch through a login shell for
/// the same reason (D12, `LaunchRecipe.loginShell`).
///
/// A test may read its own worktrees in its place, as FoundAgents takes
/// any.
interface class OrcaWorktrees {
  OrcaWorktrees({
    this.orca = 'orca',
    this.environment,
    this.timeout = const Duration(seconds: 30),
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Orca's CLI, a path or a name to find, and what the environment it
  /// runs in has over the server's.
  final String orca;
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
    final String? cli;
    try {
      cli = await _cli();
    } on TimeoutException {
      _log(
        'the login shell didn\'t answer within ${timeout.inSeconds} s, '
        'looking for orca',
      );
      return null;
    }
    if (cli == null) {
      _once(
        'missing',
        'no orca on the server\'s PATH or the login shell\'s, nor in '
            '~/.local/bin: Orca\'s worktrees go unread',
      );
      return const {};
    }
    final ({int code, String out, String err})? ran;
    try {
      ran = await _run(cli, ['worktree', 'list', '--json', '--limit', '1000']);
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

  /// Orca's CLI as a path: [orca] itself when it names one, else the first
  /// on the server's PATH, else the login shell's, else in `~/.local/bin`;
  /// null when none is there.
  ///
  /// Throws [TimeoutException] when the login shell didn't answer within
  /// [timeout] and `~/.local/bin` holds none: whether Orca's CLI is there
  /// isn't known, so the read fails, and what was read before stands.
  Future<String?> _cli() async {
    if (orca.contains('/')) return orca;
    final env = {...Platform.environment, ...?environment};
    for (final folder in (env['PATH'] ?? '').split(':')) {
      if (folder.isNotEmpty && _runnable('$folder/$orca')) {
        return '$folder/$orca';
      }
    }
    // The login shell's PATH, through `-lc` and never `-lic`: what an
    // interactive shell's `.bashrc` prints would spoil the answer. What a
    // profile prints comes before the path, its last line.
    var unanswered = false;
    try {
      final shell = await _run('/bin/bash', [
        '-lc',
        r'command -v -- "$0"',
        orca,
      ]);
      final lines = [
        for (final line in shell?.out.split('\n') ?? const <String>[])
          if (line.trim().isNotEmpty) line.trim(),
      ];
      unanswered = shell == null;
      if (shell?.code == 0 &&
          lines.isNotEmpty &&
          lines.last.startsWith('/') &&
          _runnable(lines.last)) {
        return lines.last;
      }
    } on ProcessException {
      // No bash: ~/.local/bin still is.
    }
    if (env['HOME'] case final home? when _runnable('$home/.local/bin/$orca')) {
      return '$home/.local/bin/$orca';
    }
    if (unanswered) {
      throw TimeoutException('the login shell didn\'t answer', timeout);
    }
    return null;
  }

  /// [executable] run with [arguments], its exit code and what it printed;
  /// null when it didn't end and close its output within [timeout], and
  /// was stopped. Its output counts in the time: a child it leaves running,
  /// as a profile may start, can hold the output open past its exit, and
  /// what it printed is left unread then.
  Future<({int code, String out, String err})?> _run(
    String executable,
    List<String> arguments,
  ) async {
    final process = await Process.start(
      executable,
      arguments,
      environment: environment,
    );
    const text = Utf8Decoder(allowMalformed: true);
    final out = StringBuffer();
    final err = StringBuffer();
    final outRead = process.stdout.transform(text).listen(out.write);
    final errRead = process.stderr.transform(text).listen(err.write);
    try {
      final (code, _, _) = await (
        process.exitCode,
        outRead.asFuture<void>(),
        errRead.asFuture<void>(),
      ).wait.timeout(timeout);
      return (code: code, out: '$out', err: '$err');
    } on TimeoutException {
      process.kill();
      await (outRead.cancel(), errRead.cancel()).wait;
      return null;
    }
  }

  /// Whether [path] is a file that runs: any of its execute bits (0o111).
  static bool _runnable(String path) {
    final stat = FileStat.statSync(path);
    return stat.type == FileSystemEntityType.file && (stat.mode & 0x49) != 0;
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
