import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import '../agents/launch_recipe.dart' show LaunchPaths;
import '../machine/login_shell.dart';
import '../git_folder.dart';
import 'land_runner.dart';
import 'remote_checks.dart';
import 'team_settings.dart' show LandHost, guardSettingsOf;

/// What git or a command said when a land's step failed.
final class LandException implements Exception {
  const LandException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What a land's command did: its exit and its output's last lines.
typedef LandRun = ({int exit, String tail});

/// Where a land's command keeps what outlives the server (S164): the lock
/// its runner holds while it runs, the status it writes once the command
/// ended, and the command's output.
typedef LandFiles = ({String lock, String status, String output});

/// Whose lock the index of a tree has (S164): none, the land's own, by the
/// token it wrote in it, or another's.
enum IndexLock { none, own, other }

/// A land's git and its commands (S80; design page 10, The land), beside
/// the worktree it checks and commits in ([ReviewWorktrees.prepareLand]):
/// its branch's tip, the commit, the branch moved only from the tip it
/// checked, the index of the tree that has the branch taking the commit's
/// files under its lock, the push, and a command run by its runner
/// ([runLand]) through a login shell, as agents launch, its output kept to
/// a file, at a low CPU weight ([lowered]), so its outcome outlives the
/// server (S164).
final class Landing {
  Landing({
    this.git = 'git',
    this.ssh = 'ssh',
    this.environment,
    this.lowered = const [],
    this.shell = LoginShell.bash,
    List<String>? runner,
    Map<String, String>? serverEnvironment,
  }) : runner = runner ?? runnerHere(),
       serverEnvironment = serverEnvironment ?? Platform.environment;

  /// The `ssh` that reaches a checker's host (S281).
  final String ssh;

  /// How long asking a checker's host whether it takes a land may take
  /// (S281): its connection's 15 seconds ([sshOptions]) and the asking.
  static const askWait = Duration(seconds: 30);

  /// The server's own environment, which a land's runner starts from
  /// without what an agent's launch is given ([runnerEnvironment]).
  final Map<String, String> serverEnvironment;

  /// What a land's runner starts with: the server's environment, without
  /// the full paths an agent's launch is given (LaunchPaths.variables), so
  /// its checks never reach the server running (S267), and [environment]'s
  /// additions.
  Map<String, String> get runnerEnvironment => {
    for (final MapEntry(:key, :value) in serverEnvironment.entries)
      if (!LaunchPaths.variables.contains(key)) key: value,
    ...?environment,
  };

  /// The login shell a land's script goes through, in its form, as agents
  /// launch (S267; platform.md, What every machine needs).
  final LoginShell shell;

  /// What starts a land's runner ([runLand]), the runner's arguments after
  /// it ([runnerHere]).
  final List<String> runner;

  /// The runner as this server starts it (S164): its own executable's
  /// `--land-run`, or, run from its sources, the runner's own,
  /// `bin/land_run.dart`, by the Dart that runs them.
  static List<String> runnerHere() {
    if (const bool.fromEnvironment('dart.vm.product')) {
      return [Platform.resolvedExecutable, landRunArgument];
    }
    final library = Isolate.resolvePackageUriSync(
      Uri.parse('package:ruddr_server/src/units/land_runner.dart'),
    );
    if (library == null) {
      throw StateError('the server\'s sources have no land runner');
    }
    // lib/src/units/land_runner.dart, in the package's folder.
    final package = File.fromUri(library).parent.parent.parent.parent.path;
    return [Platform.resolvedExecutable, '$package/bin/land_run.dart'];
  }

  /// What each command runs under, so the server and your devices go first
  /// (S155; [lowFound]): none by default.
  final List<String> lowered;

  /// A scope of the user's systemd with a CPU weight of 20, as the tests'
  /// guard runs its own in.
  static const inScope = [
    'systemd-run',
    '--user',
    '--scope',
    '--quiet',
    '-p',
    'CPUWeight=20',
    '--',
  ];

  /// `nice`'s 10, where systemd's user manager doesn't run, as on a Mac.
  static const niced = ['nice', '-n', '10'];

  /// What this machine runs a land's commands under (S155), found once as
  /// the server starts: [inScope] where the user's systemd starts a scope,
  /// else [niced], else none.
  static Future<List<String>> lowFound() async {
    for (final (lowered, probe) in [
      (inScope, ['systemd-run', '--user', '--scope', '--quiet', 'true']),
      (niced, [...niced, 'true']),
    ]) {
      try {
        final ran = await Process.run(probe.first, probe.skip(1).toList());
        if (ran.exitCode == 0) return lowered;
      } on ProcessException {
        continue;
      }
    }
    return const [];
  }

  /// The git to run.
  final String git;

  /// What git's and the commands' environment adds to the server's, such
  /// as a test's scratch configuration.
  final Map<String, String>? environment;

  /// How many of a command's last lines its [LandRun.tail] keeps.
  static const tailLines = 10;

  /// How long a land waits for a lock on an index it didn't make to go
  /// (S164), as git's own writes wait for theirs.
  static const indexWait = Duration(seconds: 1);

  /// The commit [branch] of [cwd]'s repository is at; null for none.
  Future<String?> tipOf(String cwd, String branch) async {
    final tip = await _git(cwd, [
      'rev-parse',
      '--verify',
      '-q',
      'refs/heads/$branch^{commit}',
    ]);
    return tip.exitCode == 0 ? '${tip.stdout}'.trim() : null;
  }

  /// Commits [worktree]'s index, the units' patches applied there, with
  /// [message], as your git commits: its signing and its hooks; returns
  /// the commit.
  ///
  /// Throws [LandException] with git's words.
  Future<String> commit(String worktree, String message) async {
    final committed = await _git(worktree, ['commit', '-q', '-m', message]);
    if (committed.exitCode != 0) {
      throw LandException('the commit failed: ${_words(committed)}');
    }
    return '${(await _git(worktree, ['rev-parse', 'HEAD'])).stdout}'.trim();
  }

  /// The commit [worktree]'s HEAD is at.
  ///
  /// Throws [LandException] with git's words.
  Future<String> headOf(String worktree) async {
    final head = await _git(worktree, ['rev-parse', 'HEAD']);
    if (head.exitCode != 0) throw LandException(_words(head));
    return '${head.stdout}'.trim();
  }

  /// [commit]'s first parent in [cwd]'s repository; null for none.
  Future<String?> parentOf(String cwd, String commit) async {
    final parent = await _git(cwd, [
      'rev-parse',
      '--verify',
      '-q',
      '$commit^1',
    ]);
    return parent.exitCode == 0 ? '${parent.stdout}'.trim() : null;
  }

  /// Whether [branch] of [cwd]'s repository is at [commit] or after it.
  ///
  /// Throws [LandException] with git's words when it can't tell.
  Future<bool> holds(String cwd, String branch, String commit) async {
    final ancestor = await _git(cwd, [
      'merge-base',
      '--is-ancestor',
      commit,
      'refs/heads/$branch',
    ]);
    return switch (ancestor.exitCode) {
      0 => true,
      1 => false,
      _ => throw LandException(_words(ancestor)),
    };
  }

  /// The files [from] to [to] changes in [cwd]'s repository, both sides of
  /// a rename.
  Future<List<String>> changed(String cwd, String from, String to) async {
    final diff = await _git(cwd, [
      'diff',
      '--name-only',
      '--no-renames',
      '-z',
      from,
      to,
    ]);
    if (diff.exitCode != 0) throw LandException(_words(diff));
    return [
      for (final path in '${diff.stdout}'.split('\u0000'))
        if (path.isNotEmpty) path,
    ];
  }

  /// The worktree of [cwd]'s repository that has [branch] checked out;
  /// null for none.
  Future<String?> holderOf(String cwd, String branch) async {
    final listed = await _git(cwd, ['worktree', 'list', '--porcelain']);
    String? path;
    for (final line in '${listed.stdout}'.split('\n')) {
      if (line.startsWith('worktree ')) {
        path = line.substring('worktree '.length);
      } else if (line == 'branch refs/heads/$branch') {
        return path;
      }
    }
    return null;
  }

  /// Whether [tree]'s index holds staged changes to [paths].
  ///
  /// Throws [LandException] with git's words when it can't tell.
  Future<bool> staged(String tree, List<String> paths) async {
    if (paths.isEmpty) return false;
    final diff = await _git(tree, [
      '--literal-pathspecs',
      'diff',
      '--cached',
      '--quiet',
      '--',
      ...paths,
    ]);
    return switch (diff.exitCode) {
      0 => false,
      1 => true,
      _ => throw LandException(_words(diff)),
    };
  }

  /// Moves [branch] of [cwd]'s repository to [to] when it's still at
  /// [from]; returns null once it moved, else where it is now, moved
  /// meanwhile.
  ///
  /// Throws [LandException] with git's words when it can't move.
  Future<String?> move(
    String cwd,
    String branch,
    String to,
    String from,
  ) async {
    final moved = await _git(cwd, [
      'update-ref',
      '-m',
      'ruddr: land',
      'refs/heads/$branch',
      to,
      from,
    ]);
    if (moved.exitCode == 0) return null;
    final now = await tipOf(cwd, branch);
    if (now != null && now != from) return now;
    throw LandException('$branch didn\'t move: ${_words(moved)}');
  }

  /// The index of [tree], its own in a linked worktree, as git names it
  /// (S164): read from its `.git` with no git run ([indexFileOf], S312),
  /// else from git, which says why when it can't.
  ///
  /// Throws [LandException] with git's words for a [tree] in no
  /// repository.
  Future<String> indexOf(String tree) async {
    if (indexFileOf(tree, environment: environment) case final index?) {
      return index;
    }
    final named = await _git(tree, ['rev-parse', '--git-path', 'index']);
    if (named.exitCode != 0) throw LandException(_words(named));
    final path = '${named.stdout}'.trim();
    return path.startsWith('/') ? path : '$tree/$path';
  }

  /// Takes [index]'s lock, `<index>.lock`, as git takes it, made only when
  /// none is there, with [token] in it, so the land knows it's its own
  /// (S164): one there already is waited for, for [indexWait], and never
  /// removed.
  ///
  /// Throws [LandException] with git's words for one that stays.
  Future<void> takeIndex(String index, String token) async {
    final lock = File('$index.lock');
    final until = DateTime.now().add(indexWait);
    while (true) {
      try {
        await lock.create(exclusive: true);
        break;
      } on PathExistsException {
        if (DateTime.now().isAfter(until)) {
          throw LandException(lockedWords(index));
        }
        await Future<void>.delayed(const Duration(milliseconds: 50));
      } on FileSystemException catch (error) {
        throw LandException('$error');
      }
    }
    await lock.writeAsString(token, flush: true);
  }

  /// What git says of [index]'s lock when another holds it.
  static String lockedWords(String index) =>
      "Unable to create '$index.lock': File exists.";

  /// Whose [index]'s lock is now: none, the land's own, holding [token],
  /// or another's.
  Future<IndexLock> indexLockOf(String index, String token) async {
    try {
      return await File('$index.lock').readAsString() == token
          ? IndexLock.own
          : IndexLock.other;
    } on PathNotFoundException {
      return IndexLock.none;
    } on FileSystemException {
      return IndexLock.other;
    }
  }

  /// Whether [index]'s lock goes within [indexWait].
  Future<bool> indexFreed(String index) async {
    final lock = File('$index.lock');
    final until = DateTime.now().add(indexWait);
    while (await lock.exists()) {
      if (DateTime.now().isAfter(until)) return false;
      await Future<void>.delayed(const Duration(milliseconds: 50));
    }
    return true;
  }

  /// Removes [index]'s lock, the land's own, unrenamed.
  Future<void> releaseIndex(String index) async {
    try {
      await File('$index.lock').delete();
    } on PathNotFoundException {
      // Gone already.
    }
  }

  /// [tree]'s index, whose lock, the land's own, is held ([takeIndex]),
  /// takes the files [from] to [to] changes, as git writes an index: each
  /// path whose entry is still [from]'s takes [to]'s, one already [to]'s
  /// stays, and any other, a change you staged, is kept; the index is
  /// built from a copy, written into its lock, the paths kept handed to
  /// [keeping], and the lock renamed over it (S164), its commit point.
  /// Returns the paths kept.
  ///
  /// Throws [LandException] with git's words, its lock left for the
  /// caller; what [keeping] throws, the index not renamed.
  Future<List<String>> syncIndex(
    String tree,
    String index, {
    required String from,
    required String to,
    required Future<void> Function(List<String> kept) keeping,
  }) async {
    final (:taken, :kept, already: _, changed: _) = await _sorted(
      tree,
      from: from,
      to: to,
    );
    final scratch = await Directory.systemTemp.createTemp('ruddr-index.');
    try {
      final copy = '${scratch.path}/index';
      if (await File(index).exists()) await File(index).copy(copy);
      if (taken.isNotEmpty) {
        final process = await Process.start(
          git,
          ['-C', tree, 'update-index', '-z', '--index-info'],
          environment: {...?environment, 'GIT_INDEX_FILE': copy},
        );
        process.stdin.write(taken.map((line) => '$line\u0000').join());
        await process.stdin.close();
        final (out, err) = await (
          process.stdout.transform(utf8.decoder).join(),
          process.stderr.transform(utf8.decoder).join(),
        ).wait;
        if (await process.exitCode != 0) {
          throw LandException(err.trim().isEmpty ? out.trim() : err.trim());
        }
      }
      final lock = File('$index.lock');
      await lock.writeAsBytes(await File(copy).readAsBytes(), flush: true);
      await keeping(kept);
      await lock.rename(index);
    } on FileSystemException catch (error) {
      throw LandException('$error');
    } finally {
      await scratch.delete(recursive: true);
    }
    return kept;
  }

  /// The paths [from] to [to] changes, both sides of a rename, as
  /// [changed] lists them, and those of them whose entries in [tree]'s
  /// index are [to]'s already, as a sync leaves them ([syncIndex]; S227):
  /// your own commit's staged files, which a land's commit holds. Both
  /// come of one diff (S312).
  ///
  /// Throws [LandException] with git's words.
  Future<({List<String> changed, List<String> already})> alreadyIn(
    String tree, {
    required String from,
    required String to,
  }) async {
    final (:changed, :already, taken: _, kept: _) = await _sorted(
      tree,
      from: from,
      to: to,
    );
    return (changed: changed, already: already);
  }

  /// The files [from] to [to] changes in [tree]'s index, sorted as a sync
  /// takes them: each entry still [from]'s, as git's `--index-info` lines
  /// giving it [to]'s, in [taken]; one already [to]'s in [already]; and
  /// any other, a change you staged, in [kept]. [changed] holds them all,
  /// in the diff's order.
  Future<
    ({
      List<String> taken,
      List<String> kept,
      List<String> already,
      List<String> changed,
    })
  >
  _sorted(
    String tree, {
    required String from,
    required String to,
  }) async {
    final diff = await _git(tree, [
      'diff-tree',
      '-r',
      '-z',
      '--no-renames',
      from,
      to,
    ]);
    if (diff.exitCode != 0) throw LandException(_words(diff));
    final listed = await _git(tree, ['ls-files', '-s', '-z']);
    if (listed.exitCode != 0) throw LandException(_words(listed));
    // Each path's entries in the index, a conflict's stages each.
    final entries = <String, List<({String mode, String sha, String stage})>>{};
    for (final record in '${listed.stdout}'.split('\u0000')) {
      final tab = record.indexOf('\t');
      if (tab < 0) continue;
      final [mode, sha, stage] = record.substring(0, tab).split(' ');
      (entries[record.substring(tab + 1)] ??= []).add(
        (mode: mode, sha: sha, stage: stage),
      );
    }
    final taken = <String>[];
    final kept = <String>[];
    final already = <String>[];
    final changed = <String>[];
    final fields = '${diff.stdout}'.split('\u0000');
    for (var at = 0; at + 1 < fields.length; at += 2) {
      final meta = fields[at];
      if (!meta.startsWith(':')) continue;
      final path = fields[at + 1];
      changed.add(path);
      final [oldMode, newMode, oldSha, newSha, ...] = meta
          .substring(1)
          .split(' ');
      final now = entries[path] ?? const [];
      // Whether the entry is [mode] and [sha]'s, a path's absence the zero
      // mode's.
      bool isOf(String mode, String sha) => mode == '000000'
          ? now.isEmpty
          : now.length == 1 &&
                now.single.stage == '0' &&
                now.single.mode == mode &&
                now.single.sha == sha;
      if (isOf(newMode, newSha)) {
        already.add(path);
        continue;
      }
      if (!isOf(oldMode, oldSha)) {
        kept.add(path);
        continue;
      }
      taken.add(
        newMode == '000000'
            ? '0 ${'0' * newSha.length}\t$path'
            : '$newMode $newSha\t$path',
      );
    }
    return (taken: taken, kept: kept, already: already, changed: changed);
  }

  /// The files [worktree]'s index, or the index file [index], changes
  /// from [from], both sides of a rename (S227): what the patches applied
  /// there touch, as a land's check is chosen by, and as a land, called,
  /// is found to touch no part and go next (S243).
  ///
  /// Throws [LandException] with git's words.
  Future<List<String>> stagedFrom(
    String worktree,
    String from, {
    String? index,
  }) async {
    final diff = await _git(
      worktree,
      [
        'diff',
        '--cached',
        '--name-only',
        '--no-renames',
        '-z',
        from,
      ],
      {'GIT_INDEX_FILE': ?index},
    );
    if (diff.exitCode != 0) throw LandException(_words(diff));
    return [
      for (final path in '${diff.stdout}'.split('\u0000'))
        if (path.isNotEmpty) path,
    ];
  }

  /// The patch of what [tree]'s index stages against its HEAD, binary
  /// files whole (S227), as `ruddr unit commit` keeps it; empty for none.
  ///
  /// Throws [LandException] with git's words.
  Future<List<int>> stagedPatch(String tree) async {
    final diff = await Process.run(
      git,
      [
        '-C',
        tree,
        'diff',
        '--cached',
        '--binary',
        '--full-index',
        '--no-color',
        '--no-ext-diff',
        '--no-textconv',
        'HEAD',
      ],
      environment: environment,
      stdoutEncoding: null,
    );
    if (diff.exitCode != 0) {
      throw LandException('${diff.stderr}'.trim());
    }
    return diff.stdout as List<int>;
  }

  /// Pushes [sha] as [branches] to the remote of [cwd]'s repository's
  /// [branch], else `origin`; null once pushed, else git's words.
  Future<String?> push(
    String cwd,
    String branch,
    List<String> branches,
    String sha,
  ) async {
    final remote = await _git(cwd, [
      'config',
      '--get',
      'branch.$branch.remote',
    ]);
    final name = remote.exitCode == 0 ? '${remote.stdout}'.trim() : 'origin';
    final pushed = await _git(cwd, [
      'push',
      '-q',
      name,
      for (final each in branches) '$sha:refs/heads/$each',
    ]);
    if (pushed.exitCode == 0) return null;
    return [
      for (final line in _words(pushed).split('\n'))
        if (!line.startsWith('hint:')) line,
    ].join('\n').trim();
  }

  /// Starts the shell [script] in [cwd] with [args] after it, as `$1` on,
  /// by its runner ([runLand]), detached, so it runs on when the server
  /// stops (S164), through your login shell, as agents launch ([shell]), so
  /// it finds what your profile puts on its PATH, given none of what an
  /// agent's launch is (LaunchPaths), with [environment] beside it, as a
  /// checker's (S280); its output, the shell's own startup left out, goes
  /// to [files]' output. Returns once the runner holds its lock; [outcome]
  /// waits for its end.
  ///
  /// Throws [LandException] for a runner that ended before it held it.
  Future<void> start(
    String cwd,
    String script,
    List<String> args,
    LandFiles files, {
    Map<String, String> environment = const {},
  }) async {
    final [program, ...rest] = [
      ...lowered,
      ...runner,
      files.lock,
      files.status,
      files.output,
      ...shell.after(
        "printf '%s\\n' '$landRunStarts'; printf '%s\\n' '$landRunStarts' >&2",
      ),
      '/bin/bash',
      '-c',
      script,
      'ruddr-land',
      ...args,
    ];
    final Process process;
    try {
      process = await Process.start(
        program,
        rest,
        workingDirectory: cwd,
        environment: {...runnerEnvironment, ...environment},
        includeParentEnvironment: false,
        mode: ProcessStartMode.detachedWithStdio,
      );
    } on ProcessException catch (error) {
      throw LandException('its runner didn\'t start: ${error.message}');
    }
    unawaited(process.stdin.close());
    final errors = StringBuffer();
    final ended = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .forEach(errors.write);
    final said = await process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .take(1)
        .toList();
    if (said.firstOrNull == landRunLocked) return;
    await ended;
    throw LandException(
      'its runner ended before it ran: ${errors.toString().trim()}',
    );
  }

  /// What the command its runner runs with [files] did (S164), once the
  /// runner ended, which frees its lock: its exit and its output's last
  /// lines, as its status and its output say; null for one that ended
  /// with no status, lost, as by a kill.
  Future<LandRun?> outcome(LandFiles files) async {
    final lock = await File(files.lock).open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.blockingExclusive);
    } finally {
      await lock.close();
    }
    final status = File(files.status);
    if (!await status.exists()) return null;
    final exit = int.tryParse((await status.readAsString()).trim());
    if (exit == null) return null;
    return (exit: exit, tail: await lastLines(files.output));
  }

  /// Starts a land's check on a checker of another machine, [host] (S281;
  /// SPEC §19, Checkers, a pool), as [start] does a check here, so it
  /// outlives the server: its shipment made in [ship], a folder here, of
  /// [worktree]'s staged patch against its HEAD, [tip], the check's
  /// [command], its [guard] words, [environment], its [heartbeat] and the
  /// scripts that run it there ([remotePrepare], [remoteCheck]); then
  /// [remoteRun], by
  /// its runner with [files], which ships it, pushes [tip] there, runs the
  /// check, brings its log back to [log], and writes to [away] why a check
  /// didn't run to its end there.
  ///
  /// Throws [LandException] for a runner that ended before it held its
  /// lock, or a patch git can't make.
  Future<void> startOn(
    LandHost host, {
    required String worktree,
    required String tip,
    required String command,
    required String? guard,
    required Map<String, String> environment,
    required String ship,
    required String log,
    required String away,
    required LandFiles files,
  }) async {
    final shipment = Directory(ship);
    if (await shipment.exists()) await shipment.delete(recursive: true);
    await shipment.create(recursive: true);
    await File('$ship/patch').writeAsBytes(await stagedPatch(worktree));
    for (final (name, text) in [
      ('tip', '$tip\n'),
      ('command', command),
      ('guard', guard ?? ''),
      (
        'env',
        [
          for (final MapEntry(:key, :value) in environment.entries)
            '$key=$value\n',
        ].join(),
      ),
      ('heartbeat', '${heartbeat.inSeconds}\n'),
      ('prepare.sh', remotePrepare),
      ('check.sh', remoteCheck),
    ]) {
      await File('$ship/$name').writeAsString(text);
    }
    await start(worktree, remoteRun, [
      ssh,
      host.address,
      host.folder,
      ship,
      worktree,
      log,
      away,
    ], files);
  }

  /// Asks [host] whether it takes a land now (S281; [hostAsk]), its
  /// checker's checks under [guard], their guard words, whose settings it
  /// gives as [guardSettingsOf] reads them, never their words: over [ssh],
  /// its answer read once it ended ([hostSaidIn]). One that hasn't ended once
  /// [askWait] passed, or [stop] completed, is killed, by its pid, and the
  /// host is away.
  Future<HostSaid> askHost(
    LandHost host,
    String guard, {
    Future<void>? stop,
  }) async {
    final settings = guardSettingsOf(guard);
    final Process process;
    try {
      process = await Process.start(
        ssh,
        [
          ...sshOptions,
          host.address,
          [
            '/bin/sh',
            '-s',
            '--',
            host.folder,
            settings['GUARD_PROFILE'] ?? '',
            settings['GUARD_STATE'] ?? '',
            settings['MAX_MEMORY'] ?? '',
            settings['MIN_AVAILABLE_MB'] ?? '',
          ].map(_quoted).join(' '),
        ],
        environment: runnerEnvironment,
        includeParentEnvironment: false,
      );
    } on ProcessException catch (error) {
      return (takes: false, words: 'it\'s away: ${error.message}');
    }
    // A host that ended its ssh before reading it leaves its pipe broken.
    process.stdin.add(utf8.encode(hostAsk));
    unawaited(process.stdin.close().then((_) {}, onError: (Object _) {}));
    final output = process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    final errors = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    final ending = Completer<int?>();
    void end(int? exit) {
      if (!ending.isCompleted) ending.complete(exit);
    }

    final waited = Timer(askWait, () => end(null));
    unawaited(process.exitCode.then(end));
    unawaited(stop?.then((_) => end(null)));
    final ended = await ending.future;
    waited.cancel();
    if (ended == null) {
      process.kill(ProcessSignal.sigkill);
      await process.exitCode;
      return (
        takes: false,
        words: 'it\'s away: it didn\'t answer within ${askWait.inSeconds} s',
      );
    }
    return hostSaidIn(host, ended, await output, await errors);
  }

  /// [word] as one word to a POSIX shell, in single quotes.
  static String _quoted(String word) => "'${word.replaceAll("'", r"'\''")}'";

  /// Runs the shell [script] in [cwd] with [args] as [start] does, and
  /// waits for its [outcome], its files in a folder of their own, gone
  /// after.
  ///
  /// Throws [LandException] for one lost.
  Future<LandRun> run(String cwd, String script, List<String> args) async {
    final folder = await Directory.systemTemp.createTemp('ruddr-land.');
    try {
      final files = (
        lock: '${folder.path}/run.lock',
        status: '${folder.path}/run.exit',
        output: '${folder.path}/run.log',
      );
      await start(cwd, script, args, files);
      return await outcome(files) ??
          (throw const LandException('it ended with no exit status'));
    } finally {
      await folder.delete(recursive: true);
    }
  }

  /// The last [count] lines of [path], [tailLines] unless given, trimmed;
  /// none for no file.
  static Future<String> lastLines(String path, [int count = tailLines]) async {
    final RandomAccessFile file;
    try {
      file = await File(path).open();
    } on FileSystemException {
      return '';
    }
    try {
      final length = await file.length();
      const window = 64 * 1024;
      await file.setPosition(length > window ? length - window : 0);
      final text = utf8.decode(
        await file.read(window),
        allowMalformed: true,
      );
      final lines = const LineSplitter().convert(text);
      return lines
          .skip(lines.length > count ? lines.length - count : 0)
          .join('\n')
          .trim();
    } finally {
      await file.close();
    }
  }

  Future<ProcessResult> _git(
    String cwd,
    List<String> args, [
    Map<String, String> extra = const {},
  ]) => Process.run(
    git,
    ['-C', cwd, ...args],
    environment: extra.isEmpty ? environment : {...?environment, ...extra},
  );

  static String _words(ProcessResult result) {
    final words = '${result.stderr}'.trim();
    return words.isEmpty ? '${result.stdout}'.trim() : words;
  }
}
