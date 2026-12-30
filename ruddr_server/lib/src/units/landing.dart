import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' show max, min;

import '../agents/launch_recipe.dart' show LaunchPaths;
import '../machine/login_shell.dart';
import '../machine/system_reader.dart';
import '../git_folder.dart';
import '../git_runs.dart';
import '../process_tree.dart';
import '../said_duration.dart' show limitWords;
import '../server_clock.dart';
import '../shell_word.dart';
import '../starts/limits.dart';
import '../starts/starts.dart';
import '../worktree_turns.dart';
import 'job_flakes.dart';
import 'land_line.dart' show CommitOfLine, FailedTest;
import 'land_runner.dart';
import 'part_paths.dart' show changedArguments, changedIn;
import 'patch_apply.dart' show PatchConflict, squashedTree;
import 'land_steps.dart' show landRunsVariable, landStartVariable;
import 'remote_checks.dart';
import 'team_settings.dart' show LandHost, guardSettingsOf;

/// What git or a command said when a land's step failed.
final class LandException implements Exception {
  const LandException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// A download from GitHub that didn't come in its time, [waited] (L590;
/// [Landing.downloadWait]): another go would take as long.
final class LateDownload extends LandException {
  const LateDownload(super.message, this.waited);

  final Duration waited;
}

/// What a land's command did: its exit and its output's last lines.
typedef LandRun = ({int exit, String tail});

/// A commit a branch took since another ([Landing.commitsBetween]): its
/// [subject] (S473), and the [files] it changes, from the repository's root
/// (S807).
typedef LandedCommit = ({String commit, String subject, List<String> files});

/// A land's pull request as GitHub has it now (S425): its [number], its
/// [state], `OPEN`, `CLOSED` or `MERGED`, the commit its branch's [head]
/// is at, its merge's commit once [merged], and its [url].
typedef PullNow = ({
  int number,
  String state,
  String head,
  String? merged,
  String url,
});

/// A check of a pull request's head as GitHub reads it (S425; `gh pr
/// checks`): its job's [name], its [bucket], `pass`, `fail`, `pending`,
/// `skipping` or `cancel`, the [link] to its job, in its run, and whether
/// it [started].
typedef PullCheck = ({String name, String bucket, String link, bool started});

/// A run of a pull request's CI as GitHub has it now (S619; `gh run view`):
/// whether it's the run's [first] attempt, whether it [ended], how, its
/// [conclusion] (S431), its jobs that failed or were cancelled, by their
/// names, [failed], the gate's left out, and, [unread], those of them that
/// failed with nothing said of the pull request ([Landing.runOf]); how many
/// jobs GitHub lists of it yet, [listed], and those not ended, [going], each
/// a machine it holds or waits for (S679).
typedef PullRun = ({
  bool first,
  bool ended,
  String conclusion,
  List<String> failed,
  List<String> unread,
  int listed,
  int going,
});

/// An artifact a run on GitHub keeps still: its [name], how many [bytes] it
/// is to fetch, and when GitHub had it whole, [madeAt] (L590).
typedef RunArtifact = ({String name, int bytes, DateTime madeAt});

/// GitHub's rule for a run of ours that failed before its tests, a land's or
/// a try's.
extension PullRunAgain on PullRun {
  /// Whether its failed jobs run once more by themselves (S619, S694): its
  /// first attempt ended, and each job that failed says nothing of the
  /// change, as one whose setup's download failed or that GitHub lost
  /// ([Landing.runOf]).
  bool get goesAgain =>
      ended && first && failed.isNotEmpty && unread.length == failed.length;
}

/// Where a job of a run failed (S694; [Landing.stopsOf]): the [step], those
/// inside it after it when it uses an action of several, whether it's its
/// [setup]'s, as [Landing.runOf] tells one, and that step's own [lines].
typedef JobStop = ({String step, bool setup, List<String> lines});

/// Where a job failed, as a land's findings and a try's mail say it.
extension JobStopWords on JobStop {
  /// Job [name], and where it failed: `app 3 of 19: its setup failed at
  /// Flutter fetched once more`.
  String wordsOf(String name) =>
      '$name: ${setup ? 'its setup' : 'it'} failed at $step';
}

/// What a job of a pull request's CI kept of its tests that failed, then
/// passed as they ran once more (S619; job_flakes.dart): its [flakes], and
/// its [firstRun]'s output.
typedef PullFlakes = ({List<JobFlake> flakes, String firstRun});

/// A failed job's lines for a land's findings (S431; [Landing.failedLog]):
/// its name's line, its failures, each a failed test's block or the last
/// lines of the step that failed, [fromEnd] for those, which a cut keeps the
/// end of, and its `##[error]` lines after them.
typedef _JobFailures = ({
  List<String> head,
  List<List<String>> failures,
  bool fromEnd,
  List<String> tail,
});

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
    this.gh,
    this.ghWait = const Duration(minutes: 2),
    this.stopWait = const Duration(seconds: 30),
    this.asksWithin = answersWithin,
    this.startsWithin = landStartsWithin,
    this.environment,
    this.lowered = const [],
    this.shell = LoginShell.bash,
    List<String>? runner,
    Map<String, String>? serverEnvironment,
    Timer Function(Duration duration, void Function() callback)? timer,
    Future<void> Function()? untilNextLook,
    Starts? starts,
  }) : runner = runner ?? runnerHere(),
       serverEnvironment = serverEnvironment ?? Platform.environment,
       _timer = timer ?? Timer.new,
       _untilNextLook =
           untilNextLook ?? (() => Future<void>.delayed(indexLook)),
       _starts = starts ?? Starts.here;

  /// The `ssh` that reaches a checker's host (S281).
  final String ssh;

  /// The `gh` that opens, reads, merges and closes a land's pull request
  /// (S425), by its full path as the server found it, as your login: null
  /// for none, which lands no unit by pull request.
  final String? gh;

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

  /// [inScope], its command's words taken as written (S583): from 258 on,
  /// systemd expands `$` in a scope's words unless told not to, and a
  /// land's script is one of them. A systemd before 254 refuses the switch,
  /// and expands nothing in a scope's words.
  static const inScopeAsWritten = [
    'systemd-run',
    '--user',
    '--scope',
    '--quiet',
    '--expand-environment=no',
    '-p',
    'CPUWeight=20',
    '--',
  ];

  /// `nice`'s 10, where systemd's user manager doesn't run, as on a Mac.
  static const niced = ['nice', '-n', '10'];

  /// What this machine runs a land's commands under (S155), found once as
  /// the server starts, with [environment] over the server's, as a land's
  /// commands start ([Landing.environment]): a scope where a trial one
  /// starts, [inScopeAsWritten] where the user's systemd takes its switch,
  /// else [inScope] (S583); else [niced], else none. Whether it takes the
  /// switch is asked with `--version`, which starts nothing, so a trial
  /// scope that fails for a while never picks the form that expands. Each may
  /// take [within]: one that doesn't answer isn't what they run under.
  static Future<List<String>> lowFound({
    Map<String, String>? environment,
    Duration within = answersWithin,
  }) async {
    Future<bool> runs(List<String> command) async {
      try {
        final ran = await Starts.here.run(
          command.first,
          command.skip(1).toList(),
          environment: environment,
          within: within,
        );
        return ran.exitCode == 0;
      } on ProcessException {
        return false;
      }
    }

    final scope =
        await runs(['systemd-run', '--expand-environment=no', '--version'])
        ? inScopeAsWritten
        : inScope;
    for (final lowered in [scope, niced]) {
      if (await runs([...lowered, 'true'])) return lowered;
    }
    return const [];
  }

  /// The git to run.
  final String git;

  /// What starts its git runs (S546): the server's own spawner unless
  /// given.
  final Starts _starts;

  /// What git's and the commands' environment adds to the server's, such
  /// as a test's scratch configuration.
  final Map<String, String>? environment;

  /// Its git (S895).
  late final _runs = GitRuns(
    git: git,
    environment: environment,
    starts: _starts,
  );

  /// Has each remote whose password nobody gave asked for it once more, as a
  /// land or a try starts anew ([UnansweredRemotes]; S895).
  void askAgain() => _runs.unanswered.askAgain();

  /// How many of a command's last lines its [LandRun.tail] keeps.
  static const tailLines = 10;

  /// How long a land waits for a lock on an index it didn't make to go
  /// (S164), as git's own writes wait for theirs.
  static const indexWait = Duration(seconds: 1);

  /// How often it looks whether that lock went.
  static const indexLook = Duration(milliseconds: 50);

  /// How it waits between two looks: for [indexLook], unless a test holds it.
  final Future<void> Function() _untilNextLook;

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

  /// The commits in [cwd]'s repository after [from] up to [to], oldest
  /// first: what came in since a nightly's file last passed (S473).
  ///
  /// Throws [LandException] with git's words.
  Future<List<LandedCommit>> commitsBetween(
    String cwd,
    String from,
    String to,
  ) async {
    final listed = await _git(cwd, [
      'log',
      '--reverse',
      '--no-renames',
      '--name-only',
      '--format=%x00%H%x09%s',
      '$from..$to',
    ]);
    if (listed.exitCode != 0) throw LandException(gitWords(listed));
    return [
      for (final each in '${listed.stdout}'.split('\x00'))
        if (const LineSplitter().convert(each) case [
          final said,
          ...final files,
        ] when said.contains('\t'))
          (
            commit: said.substring(0, said.indexOf('\t')),
            subject: said.substring(said.indexOf('\t') + 1),
            files: [
              for (final file in files)
                if (file.isNotEmpty) file,
            ],
          ),
    ];
  }

  /// The commit [named] is in [folder]'s repository, its whole id (S806);
  /// null for none.
  Future<String?> commitOf(String folder, String named) async {
    final found = await _git(folder, [
      'rev-parse',
      '--verify',
      '-q',
      '--end-of-options',
      '$named^{commit}',
    ]);
    return found.exitCode == 0 ? '${found.stdout}'.trim() : null;
  }

  /// Brings [commit], with what it stands on, from the repository of
  /// [folder], on this PC, to [cwd]'s, on no branch (S806): a line laid in a
  /// repository of its own. Nothing is read where it's there already.
  ///
  /// Throws [LandException] with git's words.
  Future<void> bring(String cwd, String folder, String commit) async {
    if (await commitOf(cwd, commit) == commit) return;
    final brought = await WorktreeTurns.here.fetch(
      cwd,
      () => _git(cwd, [
        // Which any commit may be asked of, no branch's tip alone.
        '-c',
        'protocol.version=2',
        'fetch',
        '-q',
        '--no-tags',
        '--no-write-fetch-head',
        folder,
        commit,
      ]),
    );
    if (brought.exitCode != 0) throw LandException(gitWords(brought));
  }

  /// The last commit [a] and [b] of [cwd]'s repository share (S806); null
  /// for none.
  Future<String?> meetOf(String cwd, String a, String b) async {
    final met = await _git(cwd, ['merge-base', a, b]);
    if (met.exitCode == 0) return '${met.stdout}'.trim();
    if (met.exitCode == 1) return null;
    throw LandException(gitWords(met));
  }

  /// The commits of [cwd]'s repository after [from] up to [to], each after
  /// those it stands on (S806): a line's.
  ///
  /// Throws [LandException] with git's words.
  Future<List<CommitOfLine>> lineOf(String cwd, String from, String to) async {
    final listed = await _git(cwd, [
      'log',
      '--reverse',
      '--topo-order',
      '--no-show-signature',
      '--format=%H%x09%P%x09%T%x09%s',
      '$from..$to',
    ]);
    if (listed.exitCode != 0) throw LandException(gitWords(listed));
    return [
      for (final line in const LineSplitter().convert('${listed.stdout}'))
        if (line.split('\t') case [
          final commit,
          final parents,
          final tree,
          ...final subject,
        ])
          (
            commit: commit,
            parents: parents.split(' ').where((each) => each != '').toList(),
            tree: tree,
            subject: subject.join('\t'),
          ),
    ];
  }

  /// What `git patch-id --stable` gives the patch of each of [cwd]'s
  /// repository's commits after [from] up to [to], by the commit, its patch
  /// as [patchOf] gives it (S806): the same for the same change wherever its
  /// lines stand. None for a commit that changes nothing, or a merge.
  ///
  /// Throws [LandException] with git's words.
  Future<Map<String, String>> patchIdsOf(
    String cwd,
    String from,
    String to,
  ) async {
    final log = await _runs.start(cwd, [
      'log',
      '-p',
      '--no-show-signature',
      '--format=commit %H',
      ..._wholePatch,
      '$from..$to',
    ], pathsAsYours: true);
    unawaited(log.stdin.close());
    final words = log.stderr.transform(utf8.decoder).join();
    final read = await _patchIds(log.stdout);
    if (await log.exitCode != 0) throw LandException((await words).trim());
    return read;
  }

  /// [patchIdsOf]'s, for [patch] alone (S806); null for one that changes
  /// nothing.
  ///
  /// Throws [LandException] with git's words.
  Future<String?> patchIdOf(List<int> patch) async =>
      (await _patchIds(Stream.value(patch))).values.firstOrNull;

  /// What `git patch-id --stable` says of [patches], each id by the commit
  /// it's of, or by zeros for a patch that names none.
  Future<Map<String, String>> _patchIds(Stream<List<int>> patches) async {
    final read = await _runs.run(null, [
      'patch-id',
      '--stable',
    ], input: patches);
    if (read.exitCode != 0) throw LandException(gitWords(read));
    return {
      for (final line in const LineSplitter().convert('${read.stdout}'))
        if (line.trim().split(' ') case [final id, final commit]) commit: id,
    };
  }

  /// How git writes a patch whole: its binary files too, by no one's tool.
  static const _wholePatch = [
    '--binary',
    '--full-index',
    '--no-color',
    '--no-ext-diff',
    '--no-textconv',
  ];

  /// Commits [worktree]'s index, the units' patches applied there, with
  /// [message], as your git commits: its signing and its hooks; returns
  /// the commit. With [empty], one that changes nothing commits too: a
  /// unit's whose patch, its migration made again, holds nothing (S496).
  ///
  /// Throws [LandException] with git's words.
  Future<String> commit(
    String worktree,
    String message, {
    bool empty = false,
  }) async {
    final committed = await _runs.run(worktree, [
      'commit',
      '-q',
      if (empty) '--allow-empty',
      '-m',
      message,
    ], runsYourPrograms: true);
    if (committed.exitCode != 0) {
      throw LandException('the commit failed: ${gitWords(committed)}');
    }
    return '${(await _git(worktree, ['rev-parse', 'HEAD'])).stdout}'.trim();
  }

  /// Commits [tree], [tip] with the lands a land is checked over applied,
  /// on no branch, as [worktree]'s HEAD, its index and files as they are
  /// (S456; SPEC §19, Checkers, a pool): its check then finds its own
  /// patches alone staged against HEAD, as on the bare tip, and a checker
  /// on another machine is shipped them over that commit ([startOn]).
  /// Made by git's plumbing, as your git commits but unsigned, so no hook
  /// of the project's runs, nor git's maintenance; it never lands, and
  /// goes with the worktree. Returns the commit.
  ///
  /// Throws [LandException] with git's words.
  Future<String> committedOver(
    String worktree,
    String tree,
    String tip,
  ) async {
    final String commit;
    try {
      commit = await committedOn(
        worktree,
        tree,
        tip,
        'The lands this land is checked over',
      );
    } on LandException catch (error) {
      throw LandException(
        'the lands it\'s checked over couldn\'t be committed: $error',
      );
    }
    final moved = await _git(worktree, [
      'update-ref',
      '--no-deref',
      'HEAD',
      commit,
    ]);
    if (moved.exitCode != 0) {
      throw LandException(
        'its worktree couldn\'t be moved over the lands it\'s checked over: '
        '${gitWords(moved)}',
      );
    }
    return commit;
  }

  /// [tree] with [paths] as [tip] holds them, gone where it has none
  /// (S670): in [worktree]'s index and files too, whose other changes stay.
  /// Returns that tree ([treeWith]).
  ///
  /// Throws [LandException] with git's words.
  Future<String> asOnTip(
    String worktree,
    String tree,
    String tip,
    List<String> paths,
  ) async {
    if (paths.isEmpty) return tree;
    final restored = await _git(
      worktree,
      _restored(tip, paths, const ['--staged', '--worktree']),
    );
    if (restored.exitCode != 0) throw LandException(gitWords(restored));
    return treeWith(worktree, tree, tip, paths);
  }

  /// [tree], a tree or a commit, with [paths], from its root, as [tip]
  /// holds them, gone where it has none: a tree written to the objects of
  /// the worktree whose top is [top], whose index and files stay as they
  /// are (S689).
  ///
  /// Throws [LandException] with git's words.
  Future<String> treeWith(
    String top,
    String tree,
    String tip,
    List<String> paths,
  ) async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-index.');
    try {
      final index = {'GIT_INDEX_FILE': '${scratch.path}/index'};
      Future<String> must(List<String> args) async {
        final ran = await _git(top, args, index);
        if (ran.exitCode != 0) throw LandException(gitWords(ran));
        return '${ran.stdout}'.trim();
      }

      await must(['read-tree', tree]);
      if (paths.isNotEmpty) {
        await must(_restored(tip, paths, const ['--staged']));
      }
      return await must(['write-tree']);
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// git's arguments that give [paths] [tip]'s in each of [where], an
  /// index or a worktree's files.
  static List<String> _restored(
    String tip,
    List<String> paths,
    List<String> where,
  ) => [
    '--literal-pathspecs',
    'restore',
    '--source=$tip',
    ...where,
    '--',
    ...paths,
  ];

  /// Commits [tree] over [parent] with [message] in [cwd]'s repository, on
  /// no branch, as your git commits but unsigned, by its plumbing, so no
  /// hook of the project's runs. git reads the message from a file, as one
  /// that deals a try's thousand files is too long for its arguments (S733).
  /// Returns the commit.
  ///
  /// Throws [LandException] with git's words.
  Future<String> committedOn(
    String cwd,
    String tree,
    String parent,
    String message,
  ) async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-message.');
    try {
      final file = File('${scratch.path}/message');
      await file.writeAsString('${message.trimRight()}\n');
      final made = await _git(cwd, [
        'commit-tree',
        '--no-gpg-sign',
        '-p',
        parent,
        '-F',
        file.path,
        tree,
      ]);
      if (made.exitCode != 0) throw LandException(gitWords(made));
      return '${made.stdout}'.trim();
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// The message of [commit] in [cwd]'s repository (S733).
  ///
  /// Throws [LandException] with git's words.
  Future<String> messageOf(String cwd, String commit) async {
    final read = await _git(cwd, ['show', '-s', '--format=%B', commit]);
    if (read.exitCode != 0) throw LandException(gitWords(read));
    return '${read.stdout}'.trim();
  }

  /// The text of [path] in [tree] of [cwd]'s repository (S733); null for one
  /// it doesn't hold.
  Future<String?> textAt(String cwd, String tree, String path) async {
    final read = await _git(cwd, ['show', '$tree:$path']);
    return read.exitCode == 0 ? '${read.stdout}' : null;
  }

  /// What the worktree whose top is [top] holds over its commit, as a
  /// unit's patch of it would (S679): its [tree], every file git tracks
  /// there as it is now, a new one once `git add -N` told git of it, or one
  /// of [added], which Ruddr put there itself, and the files it leaves out,
  /// [untracked], neither tracked nor ignored. Nothing of the worktree's is
  /// written but git's objects.
  ///
  /// Throws [LandException] with git's words.
  Future<({String tree, List<String> untracked})> trackedIn(
    String top, {
    Set<String> added = const {},
  }) async {
    final index =
        indexFileOf(top, environment: environment) ??
        (throw LandException('$top is in no git repository'));
    Future<String> must(List<String> args, [String? copy]) async {
      final ran = await _git(top, args, {'GIT_INDEX_FILE': ?copy});
      if (ran.exitCode != 0) throw LandException(gitWords(ran));
      return '${ran.stdout}';
    }

    final scratch = await Directory.systemTemp.createTemp('ruddr-index.');
    try {
      final copy = File('${scratch.path}/index');
      final listed = await must([
        'ls-files',
        '--others',
        '--exclude-standard',
        '-z',
      ]);
      final others = [
        for (final path in listed.split('\u0000'))
          if (path.isNotEmpty) path,
      ];
      return (
        tree: await treeOfFolder(
          index: index,
          copy: copy,
          head: 'HEAD',
          taking: '-u',
          run: (args) => _git(top, args, {'GIT_INDEX_FILE': copy.path}),
          must: (args) => must(args, copy.path),
          also: [...others.where(added.contains)],
        ),
        untracked: [
          for (final path in others)
            if (!added.contains(path)) path,
        ],
      );
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// The files [tree] of [cwd]'s repository holds at or under [paths], from
  /// its root (S679).
  ///
  /// Throws [LandException] with git's words.
  Future<List<String>> filesAt(
    String cwd,
    String tree,
    List<String> paths,
  ) async {
    final listed = await _git(cwd, [
      '--literal-pathspecs',
      'ls-tree',
      '-r',
      '-z',
      '--name-only',
      '--full-tree',
      tree,
      '--',
      ...paths,
    ]);
    if (listed.exitCode != 0) throw LandException(gitWords(listed));
    return [
      for (final path in '${listed.stdout}'.split('\u0000'))
        if (path.isNotEmpty) path,
    ];
  }

  /// The commit [worktree]'s HEAD is at.
  ///
  /// Throws [LandException] with git's words.
  Future<String> headOf(String worktree) async {
    final head = await _git(worktree, ['rev-parse', 'HEAD']);
    if (head.exitCode != 0) throw LandException(gitWords(head));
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
  Future<bool> holds(String cwd, String branch, String commit) =>
      leadsTo(cwd, commit, 'refs/heads/$branch');

  /// Whether [to], a commit or a branch's ref of [cwd]'s repository, is
  /// [commit] or comes after it.
  ///
  /// Throws [LandException] with git's words when it can't tell.
  Future<bool> leadsTo(String cwd, String commit, String to) async {
    final ancestor = await _git(cwd, [
      'merge-base',
      '--is-ancestor',
      commit,
      to,
    ]);
    return switch (ancestor.exitCode) {
      0 => true,
      1 => false,
      _ => throw LandException(gitWords(ancestor)),
    };
  }

  /// The files [from] to [to] changes in [cwd]'s repository, both sides of
  /// a rename.
  Future<List<String>> changed(String cwd, String from, String to) async {
    final diff = await _git(cwd, changedArguments(from, to));
    if (diff.exitCode != 0) throw LandException(gitWords(diff));
    return changedIn('${diff.stdout}');
  }

  /// The commits from [from] to [to] in [cwd]'s repository that change
  /// [path], from the repository's top, whatever folder of it [cwd] is,
  /// oldest first, each as its commit and its subject (S443).
  ///
  /// Throws [LandException] with git's words.
  Future<List<({String commit, String subject})>> commitsOf(
    String cwd,
    String from,
    String to,
    String path,
  ) async {
    final log = await _git(cwd, [
      'log',
      '--reverse',
      '--format=%H%x09%s',
      '$from..$to',
      '--',
      ':(top,literal)$path',
    ]);
    if (log.exitCode != 0) throw LandException(gitWords(log));
    return [
      for (final line in '${log.stdout}'.split('\n'))
        if (line.split('\t') case [
          final commit,
          ...final subject,
        ] when commit.isNotEmpty)
          (commit: commit, subject: subject.join('\t')),
    ];
  }

  /// The worktree of [cwd]'s repository that has [branch] checked out;
  /// null for none.
  ///
  /// Throws [LandException] with git's words when it can't tell (S703).
  Future<String?> holderOf(String cwd, String branch) async {
    final listed = await WorktreeTurns.here.list(
      cwd,
      () => _git(cwd, ['worktree', 'list', '--porcelain']),
    );
    if (listed.exitCode != 0) throw LandException(gitWords(listed));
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
      _ => throw LandException(gitWords(diff)),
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
      _movedWithFiles,
      'refs/heads/$branch',
      to,
      from,
    ]);
    if (moved.exitCode == 0) return null;
    final now = await tipOf(cwd, branch);
    if (now != null && now != from) return now;
    throw LandException('$branch didn\'t move: ${gitWords(moved)}');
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
    if (named.exitCode != 0) throw LandException(gitWords(named));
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
    final waited = Stopwatch()..start();
    while (true) {
      try {
        await lock.create(exclusive: true);
        break;
      } on PathExistsException {
        if (waited.elapsed > indexWait) {
          throw LandException(lockedWords(index));
        }
        await _untilNextLook();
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
    final waited = Stopwatch()..start();
    while (await lock.exists()) {
      if (waited.elapsed > indexWait) return false;
      await _untilNextLook();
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

  /// [tree]'s files and its index, whose lock, the land's own, is held
  /// ([takeIndex]), take what [from] to [to] changes (S883): each path whose
  /// entry is still [from]'s takes [to]'s, one already [to]'s stays, and any
  /// other, a change you staged, is kept, its file too. The files come first
  /// ([_broughtTo]), all but those you changed in the tree, which stay as you
  /// have them, [Brought.stay]: their entries are [to]'s, so each reads as your
  /// change of it. Then the index, as git writes one: built from a copy,
  /// written into its lock, the lock renamed over it (S164), its commit point,
  /// so one cut short runs again whole, each file [from]'s or [to]'s.
  ///
  /// [first] is handed the paths kept before anything is written, and
  /// [keeping] what came of all of them before the rename.
  ///
  /// Throws [LandException] with git's words, its lock left for the caller;
  /// what [first] and [keeping] throw, the index not renamed.
  Future<Brought> syncTree(
    String tree,
    String index, {
    required String from,
    required String to,
    Future<void> Function(List<String> kept)? first,
    required Future<void> Function(Brought brought) keeping,
  }) async {
    final (:taken, :kept, already: _, changed: _) = await _sorted(
      tree,
      from: from,
      to: to,
    );
    await first?.call(kept);
    final scratch = await Directory.systemTemp.createTemp('ruddr-index.');
    try {
      final copy = await _copyOf(index, scratch);
      final (:stay, :behind) = await _broughtTo(
        tree,
        copy,
        from: from,
        to: to,
        taken: taken,
        kept: kept,
      );
      final lock = File('$index.lock');
      await lock.writeAsBytes(await File(copy).readAsBytes(), flush: true);
      final brought = (kept: kept, stay: stay, behind: behind);
      await keeping(brought);
      await lock.rename(index);
      return brought;
    } on FileSystemException catch (error) {
      throw LandException('$error');
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// [tree]'s files and [copy], a copy of its index, given [to]'s of [taken],
  /// by git's own fast-forward, which writes over nothing it doesn't know
  /// (S883). Those changed in the tree, or in the way of a new one, stay as
  /// they are, their entries in [copy] [to]'s: returned, but for one that holds
  /// what [to] does. Those [kept] stay in both. A submodule that's checked out
  /// goes to its new commit, where it has it, as `git submodule update` takes
  /// it there; one that couldn't is [Brought.behind].
  Future<({List<String> stay, List<String> behind})> _broughtTo(
    String tree,
    String copy, {
    required String from,
    required String to,
    required List<_Taken> taken,
    required List<String> kept,
  }) async {
    const none = (stay: <String>[], behind: <String>[]);
    if (taken.isEmpty) return none;
    final index = {'GIT_INDEX_FILE': copy};
    final stay = await _yoursOf(tree, copy, taken);
    final brought = await _runs.run(
      tree,
      [
        'read-tree',
        '-m',
        '-u',
        from,
        kept.isEmpty && stay.isEmpty
            ? to
            : await treeWith(tree, to, from, [
                ...kept,
                for (final each in stay) each.path,
              ]),
      ],
      adding: index,
      runsYourPrograms: true,
    );
    if (brought.exitCode != 0) throw LandException(gitWords(brought));
    // Its folder is there with none of it, where it isn't checked out.
    final links = [
      for (final each in taken)
        if (each.isLink &&
            !stay.contains(each) &&
            await FileSystemEntity.type('$tree/${each.path}/.git') !=
                FileSystemEntityType.notFound)
          each,
    ];
    if (stay.isEmpty && links.isEmpty) return none;
    if (stay.isNotEmpty) await _enter(tree, copy, stay);
    final moves = [
      for (final each in links)
        if (!each.isGone) each.path,
    ];
    if (moves.isNotEmpty) {
      // What it couldn't take there reads as changed below.
      await _runs.run(
        tree,
        [
          '--literal-pathspecs',
          'submodule',
          '--quiet',
          'update',
          '--no-fetch',
          '--checkout',
          '--',
          ...moves,
        ],
        adding: index,
        runsYourPrograms: true,
      );
    }
    final differ = await _changedIn(tree, copy);
    return (
      stay: [
        for (final each in stay)
          // One that goes has no entry left to differ from.
          if (each.isGone
              ? await FileSystemEntity.type(
                      '$tree/${each.path}',
                      followLinks: false,
                    ) !=
                    FileSystemEntityType.notFound
              : differ.contains(each.path))
            each.path,
      ],
      behind: [
        for (final each in links)
          if (each.isGone || differ.contains(each.path)) each.path,
      ],
    );
  }

  /// The files of [tree] that differ from [copy], a copy of its index, their
  /// times in it read again first.
  Future<Set<String>> _changedIn(String tree, String copy) async {
    final index = {'GIT_INDEX_FILE': copy};
    // Its exit says only that some need an update.
    await _git(tree, ['update-index', '-q', '--refresh'], index);
    final differ = await _git(tree, ['diff-files', '--name-only', '-z'], index);
    if (differ.exitCode != 0) throw LandException(gitWords(differ));
    return {
      for (final path in '${differ.stdout}'.split('\u0000'))
        if (path.isNotEmpty) path,
    };
  }

  /// Those of [taken] that are yours in [tree], by [copy], a copy of its index:
  /// changed there, or in the way of a new one.
  Future<List<_Taken>> _yoursOf(
    String tree,
    String copy,
    List<_Taken> taken,
  ) async {
    final changed = await _changedIn(tree, copy);
    final gone = {
      for (final each in taken)
        if (each.isGone && !changed.contains(each.path)) each.path,
    };
    return [
      for (final each in taken)
        if (changed.contains(each.path) ||
            each.isNew && await _isInTheWay(tree, each.path, gone))
          each,
    ];
  }

  /// Gives [copy], a copy of [tree]'s index, the entries of [taken].
  Future<void> _enter(String tree, String copy, List<_Taken> taken) async {
    final entered = await _runs.run(
      tree,
      ['update-index', '-z', '--index-info'],
      adding: {'GIT_INDEX_FILE': copy},
      input: Stream.value(
        utf8.encode(taken.map((each) => '${each.entry}\u0000').join()),
      ),
    );
    if (entered.exitCode != 0) throw LandException(gitWords(entered));
  }

  /// A copy of [index] in [scratch], as git may read it: its path.
  static Future<String> _copyOf(String index, Directory scratch) async {
    final copy = '${scratch.path}/index';
    final now = File(index);
    if (await now.exists()) {
      await now.copy(copy);
      // git reads again each file as new as its index: the copy's no newer.
      await File(copy).setLastModified(await now.lastModified());
    }
    return copy;
  }

  /// What a sync that didn't end leaves of the files [from] to [to] changes in
  /// [tree], whose index is [index] (S883): those that stand as before, for you
  /// to bring, and those you changed, in the tree or its index, which a file
  /// brought would write over. One [to]'s already is neither.
  ///
  /// Throws [LandException] with git's words.
  Future<({List<String> before, List<String> yours})> unbroughtOf(
    String tree,
    String index, {
    required String from,
    required String to,
  }) async {
    final (:taken, :kept, already: _, changed: _) = await _sorted(
      tree,
      from: from,
      to: to,
    );
    final scratch = await Directory.systemTemp.createTemp('ruddr-index.');
    try {
      final yours = await _yoursOf(tree, await _copyOf(index, scratch), taken);
      return (
        before: [
          for (final each in taken)
            if (!yours.contains(each)) each.path,
        ],
        yours: [for (final each in yours) each.path, ...kept],
      );
    } on FileSystemException catch (error) {
      throw LandException('$error');
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// Whether something in [tree] stands where new file [path] goes, that isn't
  /// one of [gone], the files that go from it: a file there, or in place of a
  /// folder it goes in. A folder there is git's to judge.
  Future<bool> _isInTheWay(String tree, String path, Set<String> gone) async {
    final names = path.split('/');
    for (var depth = 1; depth <= names.length; depth++) {
      final at = names.take(depth).join('/');
      switch (await FileSystemEntity.type('$tree/$at', followLinks: false)) {
        case FileSystemEntityType.notFound:
          return false;
        case FileSystemEntityType.directory:
          continue;
        default:
          // One renamed by its case alone is the same file on a Mac.
          return !gone.any((one) => one.toLowerCase() == at.toLowerCase());
      }
    }
    return false;
  }

  /// Of the files [tree]'s index stages against [tip], those that stand as
  /// they were before one of the last commits on it, in the tree as in the
  /// index (S883): [before], untouched since, so nobody's change, but what a
  /// folder shows that never got that commit's files; and [gone], each a file
  /// that isn't there, in a folder touched since, so its times don't tell
  /// whether you deleted it. Each comes with that commit: of one that's gone,
  /// the last that added it. A file written, moved or put back since is newer
  /// than the commit.
  ///
  /// Throws [LandException] with git's words.
  Future<
    ({
      List<({String path, String commit})> before,
      List<({String path, String commit})> gone,
    })
  >
  leftBefore(String tree, String tip) async {
    final staged = <String, String>{};
    final index = await _git(tree, [
      'diff-index',
      '--cached',
      '--raw',
      '--no-abbrev',
      '--no-renames',
      '-z',
      tip,
    ]);
    if (index.exitCode != 0) throw LandException(gitWords(index));
    for (final (:path, was: _, :now) in _rawIn('${index.stdout}')) {
      staged[path] = now;
    }
    const none = <({String path, String commit})>[];
    if (staged.isEmpty) return (before: none, gone: none);
    final differ = await _git(tree, ['diff', '--name-only', '-z']);
    if (differ.exitCode != 0) throw LandException(gitWords(differ));
    final unstaged = '${differ.stdout}'.split('\u0000').toSet();
    final touched = <String, DateTime>{
      for (final MapEntry(key: path, value: now) in staged.entries)
        if (!unstaged.contains(path))
          path: ?await _touchedAt(tree, path, gone: now.startsWith('000000')),
    };
    if (touched.isEmpty) return (before: none, gone: none);
    final since = touched.values.reduce((a, b) => a.isBefore(b) ? a : b);
    final log = await _git(tree, [
      '--literal-pathspecs',
      'log',
      '-m',
      '--first-parent',
      '--raw',
      '--no-abbrev',
      '--no-renames',
      '-z',
      '--format=%x01%H %ct%x02',
      '--since=${since.millisecondsSinceEpoch ~/ 1000}',
      tip,
      '--',
      ...touched.keys,
    ]);
    if (log.exitCode != 0) throw LandException(gitWords(log));
    final found = <String, String>{};
    for (final each in '${log.stdout}'.split('\u0001').skip(1)) {
      final end = each.indexOf('\u0002');
      final [commit, at] = each.substring(0, end).split(' ');
      final made = DateTime.fromMillisecondsSinceEpoch(int.parse(at) * 1000);
      for (final (:path, :was, now: _) in _rawIn(each.substring(end + 1))) {
        if (was == staged[path] && (touched[path]?.isBefore(made) ?? false)) {
          found[path] ??= commit;
        }
      }
    }
    final gone = [
      for (final path in touched.keys)
        if (!found.containsKey(path) && staged[path]!.startsWith('000000'))
          path,
    ];
    final added = gone.isEmpty
        ? const <String, String>{}
        : await _addedBy(tree, tip, gone);
    return (
      before: [
        for (final MapEntry(key: path, value: commit) in found.entries)
          (path: path, commit: commit),
      ],
      gone: [
        for (final MapEntry(key: path, value: commit) in added.entries)
          (path: path, commit: commit),
      ],
    );
  }

  /// The last commit on [tip] that added each of [paths], by its path.
  Future<Map<String, String>> _addedBy(
    String tree,
    String tip,
    List<String> paths,
  ) async {
    final log = await _git(tree, [
      '--literal-pathspecs',
      'log',
      '-m',
      '--first-parent',
      '--diff-filter=A',
      '--raw',
      '--no-abbrev',
      '--no-renames',
      '-z',
      '--format=%x01%H%x02',
      tip,
      '--',
      ...paths,
    ]);
    if (log.exitCode != 0) throw LandException(gitWords(log));
    final by = <String, String>{};
    for (final each in '${log.stdout}'.split('\u0001').skip(1)) {
      final end = each.indexOf('\u0002');
      for (final (:path, was: _, now: _) in _rawIn(each.substring(end + 1))) {
        by[path] ??= each.substring(0, end);
      }
    }
    return by;
  }

  /// What moved [branch] of [tree]'s repository to [commit], one of its own
  /// (S883), by git's record of its moves: a land, with that commit's files or
  /// before a land brought them ([move]); or git there, as your commit, your
  /// pull or your merge, which brings them with it, as does a move from before
  /// what the record still holds.
  ///
  /// Throws [LandException] with git's words.
  Future<BranchMove> movedTo(String tree, String branch, String commit) async {
    final (line, moves) = await (
      _git(tree, ['rev-list', '--first-parent', 'refs/heads/$branch']),
      _git(tree, [
        'reflog',
        'show',
        '--format=%H %gs',
        'refs/heads/$branch',
        '--',
      ]),
    ).wait;
    if (line.exitCode != 0) throw LandException(gitWords(line));
    if (moves.exitCode != 0) throw LandException(gitWords(moves));
    var place = 0;
    // Each commit's place on the branch, its tip's 0.
    final places = {
      for (final each in const LineSplitter().convert('${line.stdout}'))
        each: place++,
    };
    final at = places[commit];
    if (at == null) return BranchMove.byGit;
    // The last time it came to it, or past it, from before it.
    String? by;
    for (final move in const LineSplitter().convert('${moves.stdout}')) {
      final to = places[move.split(' ').first];
      // One amended or reset away since tells nothing.
      if (to == null) continue;
      if (to > at) break;
      by = move.substring(move.indexOf(' ') + 1);
    }
    return switch (by) {
      _movedWithFiles => BranchMove.withFiles,
      _movedAlone => BranchMove.alone,
      _ => BranchMove.byGit,
    };
  }

  /// What git's record of a branch says of a land's move ([move]): since S883,
  /// and before it.
  static const _movedWithFiles = 'ruddr: land, with its files';
  static const _movedAlone = 'ruddr: land';

  /// Whether [tree], whose branch is at [tip], shows any of [commit]'s files as
  /// that commit or the tip has it, and not as before it (S883): it got them
  /// then, by whatever brought them.
  ///
  /// Throws [LandException] with git's words.
  Future<bool> showsAny(
    String tree,
    String commit, {
    required String tip,
  }) async {
    final before = await parentOf(tree, commit);
    if (before == null) return true;
    final changed = await _namesIn(tree, ['diff-tree', '-r', before, commit]);
    Future<Set<String>> differ(List<String> revisions) =>
        _namesIn(tree, ['diff', ...revisions], paths: changed);
    final (there, now, back) = await (
      differ([commit]),
      differ([tip]),
      differ([before, tip]),
    ).wait;
    return changed.any(
      (path) =>
          !there.contains(path) || !now.contains(path) && back.contains(path),
    );
  }

  /// The paths a [diff] of git's in [tree] names, of [paths] alone where
  /// they're given.
  Future<Set<String>> _namesIn(
    String tree,
    List<String> diff, {
    Set<String>? paths,
  }) async {
    final [command, ...arguments] = diff;
    final names = await _git(tree, [
      '--literal-pathspecs',
      command,
      '--name-only',
      '--no-renames',
      '-z',
      ...arguments,
      '--',
      ...?paths,
    ]);
    if (names.exitCode != 0) throw LandException(gitWords(names));
    return {
      for (final path in '${names.stdout}'.split('\u0000'))
        if (path.isNotEmpty) path,
    };
  }

  /// When [path] in [tree] was last touched, its name or its rights included;
  /// for one [gone], the folder it was in, or the nearest there. Null for one
  /// that isn't as its index says, there or gone.
  Future<DateTime?> _touchedAt(
    String tree,
    String path, {
    required bool gone,
  }) async {
    final link = await FileSystemEntity.type('$tree/$path', followLinks: false);
    if ((link == FileSystemEntityType.notFound) != gone) return null;
    var at = '$tree/$path';
    while (await FileSystemEntity.type(at) == FileSystemEntityType.notFound) {
      if (at == tree) return null;
      at = File(at).parent.path;
    }
    final stat = await FileStat.stat(at);
    return stat.changed.isAfter(stat.modified) ? stat.changed : stat.modified;
  }

  /// The mode of a submodule's entry.
  static const _link = '160000';

  /// The changes in [raw], git's `--raw -z`: each path, with its mode and its
  /// object before and after, a missing one's all zeros.
  static Iterable<({String path, String was, String now})> _rawIn(
    String raw,
  ) sync* {
    final fields = raw.split('\u0000');
    for (var at = 0; at + 1 < fields.length; at++) {
      final meta = fields[at].trimLeft();
      if (!meta.startsWith(':')) continue;
      final [wasMode, nowMode, wasSha, nowSha, ...] = meta
          .substring(1)
          .split(' ');
      yield (
        path: fields[++at],
        was: '$wasMode $wasSha',
        now: '$nowMode $nowSha',
      );
    }
  }

  /// The paths [from] to [to] changes, both sides of a rename, as
  /// [changed] lists them, and those of them whose entries in [tree]'s
  /// index are [to]'s already, as a sync leaves them ([syncTree]; S227):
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

  /// The paths [from] to [to] changes that [tree]'s index hasn't as [to]
  /// does (S689): those it has as [from] still, in [before], and those it
  /// has as neither, a change you staged, in [yours], or, staged away, in
  /// [gone].
  ///
  /// Throws [LandException] with git's words.
  Future<({List<String> before, List<String> yours, List<String> gone})>
  lackingIn(
    String tree, {
    required String from,
    required String to,
  }) async {
    final (:taken, :kept, already: _, changed: _) = await _sorted(
      tree,
      from: from,
      to: to,
    );
    final there = kept.isEmpty
        ? const <String>{}
        : {
            for (final path
                in '${(await _git(tree, ['ls-files', '-z'])).stdout}'.split(
                  '\u0000',
                ))
              path,
          };
    return (
      before: [
        for (final each in taken) each.path,
      ],
      yours: kept.where(there.contains).toList(),
      gone: [
        for (final path in kept)
          if (!there.contains(path)) path,
      ],
    );
  }

  /// Whether [path] as [tree]'s index stages it lacks what [from] to [to]
  /// changed in it (S689), by git's own line merge of the two changes of
  /// [from]'s: where they meet nowhere, it lacks it when the merge gives
  /// another file. Where they meet, at a line you both changed or at lines
  /// side by side, it holds it once it has each line [to] put there, and
  /// none [to] took away. One that wasn't there before is read as empty
  /// then, and one [to] took away is lacking while it's there. Null for one
  /// that isn't text, which git merges no lines of.
  ///
  /// Throws [LandException] with git's words.
  Future<bool?> lacksIn(
    String tree,
    String path, {
    required String from,
    required String to,
  }) async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-merge.');
    try {
      final files = <String>[];
      for (final (name, object) in [
        ('staged', ':$path'),
        ('from', '$from:$path'),
        ('to', '$to:$path'),
      ]) {
        final read = await _runs.run(tree, [
          'cat-file',
          'blob',
          object,
        ], stdoutEncoding: null);
        if (read.exitCode != 0 && name == 'to') return true;
        final file = File('${scratch.path}/$name');
        await file.writeAsBytes(read.stdout as List<int>);
        files.add(file.path);
      }
      final merged = await _runs.run(tree, [
        'merge-file',
        '-p',
        '-q',
        '--diff3',
        '--marker-size=$_marks',
        ...files,
      ], stdoutEncoding: latin1);
      // How many conflicts it left, or past 127 that it can't merge them.
      if (merged.exitCode > 127) return null;
      final held = _heldIn('${merged.stdout}');
      if (held == null) return true;
      // A side of a conflict ends its last line, whether its file does.
      String ended(String text) => text.endsWith('\n') ? text : '$text\n';
      return ended(held) !=
          ended(latin1.decode(await File(files.first).readAsBytes()));
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// How long each mark of a conflict in [lacksIn]'s merge is: longer than
  /// one a file of yours holds as its own text.
  static const _marks = 60;

  /// [merged], a `git merge-file --diff3` of the staged file, with each
  /// conflict that holds the land's change as it's staged; null once one
  /// lacks it ([lacksIn]).
  static String? _heldIn(String merged) {
    final held = StringBuffer();
    // The conflict under way's three sides, the staged one first, and the
    // one its lines go to.
    List<List<String>>? sides;
    var side = 0;
    for (final line in merged.split(RegExp('(?<=\n)'))) {
      final mark = line.length > _marks ? line.substring(0, _marks) : '';
      if (mark == '<' * _marks) {
        sides = [[], [], []];
        side = 0;
      } else if (sides != null && mark == '|' * _marks) {
        side = 1;
      } else if (sides != null && mark == '=' * _marks) {
        side = 2;
      } else if (sides != null && mark == '>' * _marks) {
        final [staged, from, to] = sides;
        int count(List<String> lines, String line) =>
            lines.where((each) => each == line).length;
        for (final line in {...from, ...to}) {
          final (was, now) = (count(from, line), count(to, line));
          final here = count(staged, line);
          if (now > was && here < now || now < was && here > now) return null;
        }
        held.writeAll(staged);
        sides = null;
      } else {
        sides == null ? held.write(line) : sides[side].add(line);
      }
    }
    return '$held';
  }

  /// The files [from] to [to] changes in [tree]'s index, sorted as a sync
  /// takes them: each entry still [from]'s, with [to]'s of it, in [taken]; one already [to]'s in [already]; and
  /// any other, a change you staged, in [kept]. [changed] holds them all,
  /// in the diff's order.
  Future<
    ({
      List<_Taken> taken,
      List<String> kept,
      List<String> already,
      List<String> changed,
    })
  >
  _sorted(String tree, {required String from, required String to}) async {
    final diff = await _git(tree, [
      'diff-tree',
      '-r',
      '-z',
      '--no-renames',
      from,
      to,
    ]);
    if (diff.exitCode != 0) throw LandException(gitWords(diff));
    final listed = await _git(tree, ['ls-files', '-s', '-z']);
    if (listed.exitCode != 0) throw LandException(gitWords(listed));
    // Each path's entries in the index, a conflict's stages each.
    final entries = <String, List<({String mode, String sha, String stage})>>{};
    for (final record in '${listed.stdout}'.split('\u0000')) {
      final tab = record.indexOf('\t');
      if (tab < 0) continue;
      final [mode, sha, stage] = record.substring(0, tab).split(' ');
      (entries[record.substring(tab + 1)] ??= []).add((
        mode: mode,
        sha: sha,
        stage: stage,
      ));
    }
    final taken = <_Taken>[];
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
      taken.add((
        path: path,
        entry: newMode == '000000'
            ? '0 ${'0' * newSha.length}\t$path'
            : '$newMode $newSha\t$path',
        isNew: oldMode == '000000',
        isGone: newMode == '000000',
        isLink: oldMode == _link || newMode == _link,
      ));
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
      ['diff', '--cached', '--name-only', '--no-renames', '-z', from],
      {'GIT_INDEX_FILE': ?index},
    );
    if (diff.exitCode != 0) throw LandException(gitWords(diff));
    return [
      for (final path in '${diff.stdout}'.split('\u0000'))
        if (path.isNotEmpty) path,
    ];
  }

  /// The Dart files of [worktree]'s index that hold `TestOn(`, paths from it:
  /// those that may name the platforms their tests run on (S885).
  ///
  /// Throws [LandException] with git's words.
  Future<List<String>> platformed(String worktree) async {
    final found = await _git(worktree, [
      'grep', '--cached', '-l', '-z', '-F', 'TestOn(', '--', '*.dart', //
    ]);
    // It exits 1 for none.
    if (found.exitCode > 1) throw LandException(gitWords(found));
    return [
      for (final path in '${found.stdout}'.split('\u0000'))
        if (path.isNotEmpty) path,
    ];
  }

  /// The patch of what [tree]'s index stages against its HEAD, binary
  /// files whole (S227), as `ruddr unit commit` keeps it; empty for none.
  ///
  /// Throws [LandException] with git's words.
  Future<List<int>> stagedPatch(String tree) => patchOf(tree, 'HEAD');

  /// The patch of what [to], a tree or a commit, changes from [from] in
  /// [cwd]'s repository, or its index's staged changes when [to] is none,
  /// binary files whole (S227); empty for none: a land's unit's, its
  /// migration made again, which its land keeps and applies from then on
  /// (S496).
  ///
  /// Throws [LandException] with git's words.
  Future<List<int>> patchOf(String cwd, String from, [String? to]) async {
    final diff = await _runs.run(
      cwd,
      [
        'diff',
        if (to == null) '--cached',
        ..._wholePatch,
        from,
        ?to,
      ],
      stdoutEncoding: null,
      pathsAsYours: true,
    );
    if (diff.exitCode != 0) {
      throw LandException('${diff.stderr}'.trim());
    }
    return diff.stdout as List<int>;
  }

  /// Pushes [sha] as [branches] to the remote of [cwd]'s repository's
  /// [branch], else `origin`, each forced with [forced]: a land's pull
  /// request's branch, pushed again on another tip (S425); null once
  /// pushed, else git's words.
  Future<String?> push(
    String cwd,
    String branch,
    List<String> branches,
    String sha, {
    bool forced = false,
  }) async {
    final remote = await _remoteOf(cwd, branch);
    final pushed = await _runs.goesOut(
      cwd,
      [
        'push',
        '-q',
        remote,
        for (final each in branches)
          '${forced ? '+' : ''}$sha:refs/heads/$each',
      ],
      remote: remote,
      runsYourPrograms: true,
    );
    if (pushed.exitCode == 0) return null;
    return [
      for (final line in gitWords(pushed).split('\n'))
        if (!line.startsWith('hint:')) line,
    ].join('\n').trim();
  }

  /// What the push hook of [cwd]'s repository says against pushing [sha] as
  /// [name] to the remote of its [branch] (S679), asked with nothing sent,
  /// so with no connection either; null when it lets it go, or for a
  /// repository with none. The push asks it again ([push]).
  Future<String?> pushRefused(
    String cwd,
    String branch,
    String name,
    String sha,
  ) async {
    final remote = await _remoteOf(cwd, branch);
    final scratch = await Directory.systemTemp.createTemp('ruddr-push.');
    try {
      final refs = File('${scratch.path}/refs');
      // What git gives its hook: what's pushed, then what's there, nothing.
      await refs.writeAsString('$sha $sha refs/heads/$name ${'0' * 40}\n');
      final asked = await _runs.run(cwd, [
        'hook',
        'run',
        '--ignore-missing',
        '--to-stdin=${refs.path}',
        'pre-push',
        '--',
        remote,
        await _urlOf(cwd, remote) ?? remote,
      ], runsYourPrograms: true);
      return asked.exitCode == 0 ? null : gitWords(asked);
    } finally {
      await scratch.delete(recursive: true);
    }
  }

  /// The address of the remote of [cwd]'s repository's [branch] (S679),
  /// as its configuration gives it; null for no such remote.
  Future<String?> remoteUrlOf(String cwd, String branch) async =>
      _urlOf(cwd, await _remoteOf(cwd, branch));

  Future<String?> _urlOf(String cwd, String remote) async {
    final url = await _git(cwd, ['config', '--get', 'remote.$remote.url']);
    return url.exitCode == 0 ? '${url.stdout}'.trim() : null;
  }

  /// Why the remote refused a branch, when [words], what [push] said, are
  /// its own no to it, which it says of each it refuses (S679), as another
  /// push of it gets the same: the error of its own words, else their first
  /// line, else what git puts beside the branch (S807). Null for a
  /// connection that failed.
  static String? remoteRefusal(String words) {
    final refused = _refusedThere.firstMatch(words);
    if (refused == null) return null;
    final said = [for (final each in _saidThere.allMatches(words)) each];
    final error = said.where((each) => each[1] != null).firstOrNull;
    return (error ?? said.firstOrNull)?[2] ?? refused[1] ?? 'it says no more';
  }

  static final _refusedThere = RegExp(
    r'^ *! \[(?:remote )?rejected\][^\n]*?(?: \(([^\n]*)\))? *$',
    multiLine: true,
  );

  /// A line of a remote's own words that says something, as an error or not.
  static final _saidThere = RegExp(
    r'^remote: *(error: *)?(\S[^\n]*?)[. ]*$',
    multiLine: true,
  );

  /// Takes branch [name] off the remote of [cwd]'s repository's [branch]
  /// (S679), if it's there still.
  ///
  /// Throws [LandException] with git's words.
  Future<void> removePushed(String cwd, String branch, String name) async {
    if (await remoteTipOf(cwd, name, of: branch) == null) return;
    // Nothing pushed as it, which is git's delete of it.
    if (await push(cwd, branch, [name], '') case final words?) {
      throw LandException(words);
    }
  }

  /// The remote of [cwd]'s repository's [branch], else `origin`.
  Future<String> _remoteOf(String cwd, String branch) async {
    final remote = await _git(cwd, [
      'config',
      '--get',
      'branch.$branch.remote',
    ]);
    return remote.exitCode == 0 ? '${remote.stdout}'.trim() : 'origin';
  }

  /// Fetches [branch] of [cwd]'s repository from its remote, else
  /// `origin` (S425): its pull request's merge, or what someone else put
  /// there (S687), which the branch follows.
  ///
  /// Throws [LandException] with git's words.
  Future<void> fetch(String cwd, String branch) async {
    final remote = await _remoteOf(cwd, branch);
    final fetched = await WorktreeTurns.here.fetch(
      cwd,
      () => _runs.goesOut(cwd, [
        'fetch',
        '--progress',
        remote,
        'refs/heads/$branch',
      ], remote: remote),
    );
    if (fetched.exitCode != 0) throw LandException(gitWords(fetched));
  }

  /// The commit [branch] of [cwd]'s repository is at on its remote, or on
  /// the remote of the branch [of], else `origin`'s, as the remote says now
  /// (S425); null for none there.
  ///
  /// Throws [LandException] with git's words for a remote it can't ask.
  Future<String?> remoteTipOf(String cwd, String branch, {String? of}) async {
    final remote = await _remoteOf(cwd, of ?? branch);
    final listed = await _runs.goesOut(cwd, [
      'ls-remote',
      '--exit-code',
      remote,
      'refs/heads/$branch',
    ], remote: remote);
    // 2 is ls-remote's "no such ref".
    if (listed.exitCode == 2) return null;
    if (listed.exitCode != 0) throw LandException(gitWords(listed));
    return '${listed.stdout}'.split('\t').first.trim();
  }

  /// [commit]'s tree in [cwd]'s repository; null for no such commit there.
  Future<String?> treeOf(String cwd, String commit) async {
    final tree = await _git(cwd, [
      'rev-parse',
      '--verify',
      '-q',
      '$commit^{tree}',
    ]);
    return tree.exitCode == 0 ? '${tree.stdout}'.trim() : null;
  }

  /// Has [worktree], clean at the commit [head] is checked over, hold
  /// [head]'s files, its index [head]'s tree (S885): what's checked there is
  /// what stands on GitHub, its changes staged as a land's patches are.
  ///
  /// Throws [LandException] with git's words.
  Future<void> laidAs(String worktree, String head) async {
    final laid = await _runs.run(worktree, [
      'read-tree',
      '--reset',
      '-u',
      head,
    ], runsYourPrograms: true);
    if (laid.exitCode != 0) throw LandException(gitWords(laid));
  }

  /// The tree [head] squashed onto [onto], commits of [cwd]'s repository,
  /// leaves, as GitHub squashes a pull request (S670; [squashedTree]); null
  /// when they conflict, as it refuses to merge.
  ///
  /// Throws [LandException] with git's words.
  Future<String?> squashedOn(String cwd, String onto, String head) async {
    try {
      return await squashedTree(
        (args, {index}) => _git(cwd, args),
        onto,
        head,
      );
    } on PatchConflict catch (error) {
      throw LandException(error.message);
    }
  }

  /// The tree [worktree]'s index would commit (S425).
  ///
  /// Throws [LandException] with git's words.
  Future<String> stagedTree(String worktree) async {
    final tree = await _git(worktree, ['write-tree']);
    if (tree.exitCode != 0) throw LandException(gitWords(tree));
    return '${tree.stdout}'.trim();
  }

  /// The lines of the changelog's entries [from] to [to] adds or changes
  /// in [cwd]'s repository (S425; changelog.d/README.md), each file
  /// whole, in their paths' order: a land's pull request's body. Empty for
  /// none.
  ///
  /// Throws [LandException] with git's words.
  Future<String> entriesOf(String cwd, String from, String to) async {
    final diff = await _git(cwd, [
      'diff',
      '--name-only',
      '--no-renames',
      '--diff-filter=AM',
      '-z',
      from,
      to,
      '--',
      'changelog.d/',
    ]);
    if (diff.exitCode != 0) throw LandException(gitWords(diff));
    final lines = <String>[];
    for (final path in '${diff.stdout}'.split('\u0000')) {
      if (!_entryFile.hasMatch(path)) continue;
      final shown = await _git(cwd, ['show', '$to:$path']);
      if (shown.exitCode != 0) throw LandException(gitWords(shown));
      lines.add('${shown.stdout}'.trim());
    }
    return lines.where((each) => each.isNotEmpty).join('\n');
  }

  /// A changelog entry's file, as changelog.d/README.md names it.
  static final _entryFile = RegExp(
    r'^changelog\.d/\d{14}-[A-Z][1-9]\d*[a-z]?\.md$',
  );

  /// The pull request of [which], its number or its branch, in [cwd]'s
  /// repository on GitHub, as [gh] reads it (S425): for a branch, the one
  /// gh finds for it, open first; null for none.
  ///
  /// Throws [LandException] with gh's words for one it can't read.
  Future<PullNow?> pullOf(String cwd, String which) async {
    final viewed = await _gh(cwd, [
      'pr',
      'view',
      which,
      '--json',
      'number,state,headRefOid,mergeCommit,url',
    ]);
    if (viewed.exitCode != 0) {
      if (gitWords(viewed).contains('no pull requests found')) return null;
      throw LandException(gitWords(viewed));
    }
    try {
      final json = jsonDecode('${viewed.stdout}') as Map<String, Object?>;
      return (
        number: json['number']! as int,
        state: json['state']! as String,
        head: json['headRefOid']! as String,
        merged: switch (json['mergeCommit']) {
          {'oid': final String oid} => oid,
          _ => null,
        },
        url: json['url'] as String? ?? '',
      );
    } on Object catch (error) {
      throw LandException('gh\'s view of $which can\'t be read: $error');
    }
  }

  /// Opens a pull request in [cwd]'s repository on GitHub from [head], a
  /// branch pushed, to [base], with [title] and [body], as [gh] does
  /// (S425); returns its number.
  ///
  /// Throws [LandException] with gh's words.
  Future<int> openPull(
    String cwd, {
    required String base,
    required String head,
    required String title,
    required String body,
  }) async {
    final opened = await _gh(cwd, [
      'pr',
      'create',
      '--base',
      base,
      '--head',
      head,
      '--title',
      title,
      '--body',
      body,
    ]);
    if (opened.exitCode != 0) throw LandException(gitWords(opened));
    final url = '${opened.stdout}'.trim().split('\n').last.trim();
    return int.tryParse(url.split('/').last) ??
        (throw LandException('gh opened no pull request it names: $url'));
  }

  /// Gives pull request [number] of [cwd]'s repository [title] and [body]
  /// (S425), as a unit's next land reuses it.
  ///
  /// Throws [LandException] with gh's words.
  Future<void> editPull(
    String cwd,
    int number, {
    required String title,
    required String body,
  }) async {
    final edited = await _gh(cwd, [
      'pr',
      'edit',
      '$number',
      '--title',
      title,
      '--body',
      body,
    ]);
    if (edited.exitCode != 0) throw LandException(gitWords(edited));
  }

  /// The checks of pull request [number]'s head in [cwd]'s repository, as
  /// [gh] reads them (S425): none while none is reported.
  ///
  /// Throws [LandException] with gh's words for checks it can't read.
  Future<List<PullCheck>> checksOf(String cwd, int number) async {
    final read = await _gh(cwd, [
      'pr',
      'checks',
      '$number',
      '--json',
      'name,state,bucket,link,startedAt',
    ]);
    final Object? json;
    try {
      json = jsonDecode('${read.stdout}');
    } on FormatException {
      // gh says so on its errors, with no JSON, while none is reported.
      if (gitWords(read).contains('no checks reported')) return const [];
      throw LandException(gitWords(read));
    }
    if (json is! List<Object?>) throw LandException(gitWords(read));
    return [
      for (final each in json)
        if (each case {
          'name': final String name,
          'bucket': final String bucket,
        })
          (
            name: name,
            bucket: bucket,
            link: each['link'] as String? ?? '',
            started:
                bucket != 'pending' ||
                each['state'] == 'IN_PROGRESS' ||
                switch (each['startedAt']) {
                  final String at => at.isNotEmpty && !at.startsWith('0001-'),
                  _ => false,
                },
          ),
    ];
  }

  /// What run [run] of [cwd]'s repository on GitHub failed of, as [gh]
  /// gives it: what a land's findings carry (S425; S431). Each job of it
  /// that failed or was cancelled, in the run's order, but [gateJob], whose
  /// lines say only that another failed, gives its name, then:
  /// - each of its failed tests' blocks whole, from its `##[group]❌` to its
  ///   `##[endgroup]`, then its `##[error]` lines;
  /// - with no such block, the last [jobTailLines] lines of the step that
  ///   failed ([stopsOf]), never those GitHub writes after it as it cleans
  ///   the job up, and for one of its setup, that step on its name's line
  ///   (S721): `app 3 of 19: its setup failed at Flutter fetched once more`;
  ///   the job's last, in a log that marks no failure;
  /// - with no log, as one cancelled, how it ended, on its name's line:
  ///   `app 7 of 8 · cancelled`.
  ///
  /// Each line is as the job wrote it, without gh's job, step and time
  /// before it; a blank line comes before each job but the first. The
  /// whole keeps within [runLogLines], each job keeping at least its first
  /// failure ([_fitted]).
  ///
  /// Throws [LandException] with gh's words.
  Future<String> failedLog(String cwd, String run) async {
    final logs = await _failedLogs(cwd, run);
    final read = await _gh(cwd, ['run', 'view', run, '--json', 'jobs']);
    if (read.exitCode != 0) throw LandException(gitWords(read));
    return _fitted([
      for (final (:name, :conclusion, :failed) in _jobsOf(read))
        if (name != gateJob && _failedJob.contains(conclusion))
          _failuresOf(name, conclusion, logs[name] ?? const [], failed),
    ]).join('\n').trim();
  }

  /// The tests that failed in run [run] of [cwd]'s repository on GitHub, as
  /// its failed jobs' logs name them ([failedLog]), each once (S806).
  ///
  /// Throws [LandException] with gh's words.
  Future<List<FailedTest>> failedTestsOf(String cwd, String run) async => {
    for (final MapEntry(key: job, value: lines) in (await _failedLogs(
      cwd,
      run,
    )).entries)
      for (final line in lines)
        if (_failedTest.firstMatch(line) case final test?)
          (job: job, file: test[1]!, name: test[2] ?? ''),
  }.toList();

  /// A failed test's own line: its file, then its name, none for a file that
  /// failed as it loaded.
  static final _failedTest = RegExp(
    r'^##\[group\]❌ (\S+_test\.dart)(?:: (.*?))?(?: \(failed\))?$',
  );

  /// The lines of each failed job of run [run] of [cwd]'s repository on
  /// GitHub, by its name, as the job wrote them.
  ///
  /// Throws [LandException] with gh's words.
  Future<Map<String, List<String>>> _failedLogs(String cwd, String run) async {
    final viewed = await _gh(cwd, ['run', 'view', run, '--log-failed']);
    if (viewed.exitCode != 0) throw LandException(gitWords(viewed));
    final logs = <String, List<String>>{};
    for (final line in const LineSplitter().convert('${viewed.stdout}')) {
      // gh's job, its step, then the line as the job wrote it.
      final fields = line.split('\t');
      if (fields.length < 3) continue;
      logs
          .putIfAbsent(fields.first, () => [])
          .add(_withoutTime(fields.skip(2).join('\t')));
    }
    return logs;
  }

  /// Where each job of run [run] of [cwd]'s repository on GitHub that failed
  /// in a step of its own did, by the job's name (S694): none for one GitHub
  /// cancelled, as past its time, or lost, none of whose steps failed. With
  /// no log it can read, each has its step alone.
  ///
  /// Throws [LandException] with gh's words for jobs it can't read.
  Future<Map<String, JobStop>> stopsOf(String cwd, String run) async {
    final read = await _gh(cwd, ['run', 'view', run, '--json', 'jobs']);
    if (read.exitCode != 0) throw LandException(gitWords(read));
    final failed = {
      for (final job in _jobsOf(read)) job.name: ?job.failed,
    };
    if (failed.isEmpty) return const {};
    var logs = const <String, List<String>>{};
    try {
      logs = await _failedLogs(cwd, run);
    } on LandException {
      // As one gone, or that gh reads none of.
    }
    return {
      for (final MapEntry(key: name, value: (:step, :setup)) in failed.entries)
        name: _stopIn(step, logs[name] ?? const [], setup: setup),
    };
  }

  /// Where in [step] a failed job stopped, as its log's [lines] tell: GitHub
  /// writes there as each step of an action it uses starts and ends, and how,
  /// and an error where one failed, after what that step wrote. One that
  /// failed and was let to, as a download fetched again after it, isn't it:
  /// it, or an action it's in, ends in success all the same. Another's
  /// success says nothing of it, as that of an action's own clean-up, which
  /// GitHub writes the same way once the job failed.
  static JobStop _stopIn(
    String step,
    List<String> lines, {
    required bool setup,
  }) {
    final within = <({String id, String words})>[];
    ({Set<String> ids, JobStop stop})? found;
    var from = 0;
    for (final (at, line) in lines.indexed) {
      if (_actionStarts.firstMatch(line) case final started?) {
        within.add((id: started[2]!, words: started[1]!));
      } else if (_actionEnds.firstMatch(line) case final ended?) {
        if (within.isNotEmpty) within.removeLast();
        if (ended[2] == 'success' &&
            found != null &&
            found.ids.contains(ended[1])) {
          found = null;
        }
      } else if (line.startsWith('##[endgroup]')) {
        from = at + 1;
      } else if (line.startsWith('##[error]')) {
        found ??= (
          ids: {for (final each in within) each.id},
          stop: (
            step: within.isEmpty
                ? _stepWords(step)
                : [
                    for (final each in within) _stepWords(each.words),
                  ].join(' · '),
            setup: setup,
            lines: [
              for (final line in [
                ...lines.sublist(from, at),
                line.substring('##[error]'.length),
              ])
                if (!line.startsWith('##[')) line.replaceAll(_colours, ''),
            ],
          ),
        );
      }
    }
    return found?.stop ??
        (step: _stepWords(step), setup: setup, lines: const []);
  }

  /// GitHub's lines in a job's log as a step of an action it uses starts,
  /// with what it shows it as and its id, and as it ends, with its id and
  /// how.
  static final _actionStarts = RegExp(
    r'^##\[start-action display=(.*);id=([^;\]]+)',
  );
  static final _actionEnds = RegExp(
    r'^##\[end-action id=([^;\]]+);.*conclusion=([a-z_]+)[;\]]',
  );
  static final _colours = RegExp('\x1B\\[[0-9;]*m');

  /// GitHub's name [step] for a step, or, for one that uses an action with
  /// no name of its own, that action's, without its commit.
  static String _stepWords(String step) =>
      RegExp(r'^Run ([^\s@]+/[^\s@]+)(@\S+)?$').firstMatch(step)?[1] ?? step;

  /// Run [run] of [cwd]'s repository on GitHub, as [gh] reads it now
  /// (S619). Its conclusion (S431) is `cancelled` for a run GitHub
  /// cancelled whole, `failure` for one a job failed, a job it cancelled
  /// among them, as one past its time; empty while it runs.
  ///
  /// A job that failed says nothing of the pull request when GitHub lost
  /// it, none of its steps failing, as when its machine went, or when each
  /// step that failed only uses an action, as a checkout, a setup's
  /// download or an upload: GitHub names those by the action, where a step
  /// that runs a check has a name of its own, or its command's
  /// ([_actionStep]).
  ///
  /// Throws [LandException] with gh's words.
  Future<PullRun> runOf(String cwd, String run) async {
    final read = await _gh(cwd, [
      'run',
      'view',
      run,
      '--json',
      'attempt,status,conclusion,jobs',
    ]);
    if (read.exitCode != 0) throw LandException(gitWords(read));
    final Object? json;
    try {
      json = jsonDecode('${read.stdout}');
    } on FormatException {
      throw LandException(gitWords(read));
    }
    if (json case {
      'conclusion': final String conclusion,
      'jobs': final List<Object?> jobs,
    }) {
      final failed = [
        for (final job in jobs)
          if (job case {
            'name': final String name,
            'conclusion': final ended,
          } when name != gateJob && _failedJob.contains(ended))
            (name: name, unread: ended == 'failure' && _unread(job['steps'])),
      ];
      return (
        first: json['attempt'] == 1,
        ended: json['status'] == 'completed',
        conclusion: conclusion,
        failed: [for (final job in failed) job.name],
        unread: [
          for (final job in failed)
            if (job.unread) job.name,
        ],
        listed: jobs.length,
        going: [
          for (final job in jobs)
            if (job case {'status': final status} when status != 'completed')
              job,
        ].length,
      );
    }
    throw LandException(gitWords(read));
  }

  /// Whether [steps], a failed job's as gh gives them, say nothing of the
  /// pull request ([runOf]).
  static bool _unread(Object? steps) =>
      steps is List<Object?> &&
      steps.every(
        (step) => switch (step) {
          {'conclusion': 'failure', 'name': final String name} =>
            _actionStep.hasMatch(name),
          _ => true,
        },
      );

  /// The name GitHub gives a step that's its own, or that uses an action,
  /// one of GitHub's, of another's or of the repository's
  /// `.github/actions/`, and has no name: before its job's others, or, as
  /// the action ends its work, after them.
  static final _actionStep = RegExp(
    r'^(Set up job|Complete job|'
    r'(Post )?Run (\./\.github/actions/\S+|[^\s/]+/[^\s@]+@\S+))$',
  );

  /// Has GitHub run the failed jobs of run [run] of [cwd]'s repository
  /// again, and those that need them (S619): the run's next attempt.
  ///
  /// Throws [LandException] with gh's words.
  Future<void> rerunFailed(String cwd, String run) async {
    final asked = await _gh(cwd, ['run', 'rerun', run, '--failed']);
    if (asked.exitCode != 0) throw LandException(gitWords(asked));
  }

  /// Has GitHub cancel run [run] of [cwd]'s repository (S670), as its pull
  /// request is made again on another commit.
  ///
  /// Throws [LandException] with gh's words.
  Future<void> cancelRun(String cwd, String run) async {
    final asked = await _gh(cwd, ['run', 'cancel', run]);
    if (asked.exitCode != 0) throw LandException(gitWords(asked));
  }

  /// What each job of run [run] of [cwd]'s repository on GitHub kept of its
  /// flakes (S619; [jobFlakesPrefix]), in their artifacts' names' order;
  /// none for a run with no such artifact. An artifact of such a name that
  /// holds none, as another project's own, is left out.
  ///
  /// Throws [LandException] with gh's words.
  Future<List<PullFlakes>> flakesOf(String cwd, String run) async {
    final kept = [
      for (final artifact in await _artifactsOf(cwd, run))
        if (artifact.name.startsWith(jobFlakesPrefix)) artifact,
    ]..sort((a, b) => a.name.compareTo(b.name));
    if (kept.isEmpty) return const [];
    final folder = await Directory.systemTemp.createTemp('ruddr-flakes.');
    try {
      await _download(
        cwd,
        run,
        '$jobFlakesPrefix*',
        kept.fold(0, (sum, artifact) => sum + artifact.bytes),
        folder.path,
      );
      return [
        for (final (:name, bytes: _, madeAt: _) in kept)
          ?await _flakesIn('${folder.path}/$name'),
      ];
    } finally {
      await folder.delete(recursive: true);
    }
  }

  /// Artifact [name] of run [run] of [cwd]'s repository on GitHub (S679);
  /// null for a run that keeps no such artifact, or no more.
  ///
  /// Throws [LandException] with gh's words.
  Future<RunArtifact?> artifactOf(String cwd, String run, String name) async {
    for (final artifact in await _artifactsOf(cwd, run)) {
      if (artifact.name == name) return artifact;
    }
    return null;
  }

  /// Fetches [artifact] of run [run] of [cwd]'s repository on GitHub into
  /// [folder], made new, whole or not at all (S679).
  ///
  /// Throws [LateDownload] for one that didn't come in its time, and
  /// [LandException] with gh's words.
  Future<void> fetchArtifact(
    String cwd,
    String run,
    RunArtifact artifact,
    String folder,
  ) async {
    final part = Directory('$folder.part');
    if (await part.exists()) await part.delete(recursive: true);
    await part.create(recursive: true);
    try {
      await _download(cwd, run, artifact.name, artifact.bytes, part.path);
      final into = Directory(folder);
      if (await into.exists()) await into.delete(recursive: true);
      await Directory('${part.path}/${artifact.name}').rename(folder);
    } finally {
      await part.delete(recursive: true);
    }
  }

  /// The run a push of [commit] started of the workflow [workflow], a file
  /// in `.github/workflows/`, on [cwd]'s repository on GitHub (S679): its
  /// id and its page; null while GitHub lists none.
  ///
  /// Throws [LandException] with gh's words.
  Future<({String run, String url})?> runStartedBy(
    String cwd,
    String commit,
    String workflow,
  ) async {
    final listed = await _gh(cwd, [
      'api',
      'repos/{owner}/{repo}/actions/runs?head_sha=$commit&per_page=100',
    ]);
    if (listed.exitCode != 0) throw LandException(gitWords(listed));
    final Object? json;
    try {
      json = jsonDecode('${listed.stdout}');
    } on FormatException {
      throw LandException(gitWords(listed));
    }
    if (json case {'workflow_runs': final List<Object?> runs}) {
      for (final run in runs) {
        if (run case {
          'id': final int id,
          'path': final String path,
          'html_url': final String url,
        } when path.split('@').first == '.github/workflows/$workflow') {
          return (run: '$id', url: url);
        }
      }
      return null;
    }
    throw LandException(gitWords(listed));
  }

  /// The artifacts run [run] of [cwd]'s repository on GitHub keeps still.
  ///
  /// Throws [LandException] with gh's words.
  Future<List<RunArtifact>> _artifactsOf(String cwd, String run) async {
    final listed = await _gh(cwd, [
      'api',
      'repos/{owner}/{repo}/actions/runs/$run/artifacts?per_page=100',
    ]);
    if (listed.exitCode != 0) throw LandException(gitWords(listed));
    final Object? json;
    try {
      json = jsonDecode('${listed.stdout}');
    } on FormatException {
      throw LandException(gitWords(listed));
    }
    if (json case {'artifacts': final List<Object?> artifacts}) {
      return [
        for (final artifact in artifacts)
          if (artifact case {
            'name': final String name,
            'expired': false,
            'size_in_bytes': final int bytes,
            'created_at': final String madeAt,
          })
            (name: name, bytes: bytes, madeAt: DateTime.parse(madeAt)),
      ];
    }
    throw LandException(gitWords(listed));
  }

  /// How long a download of [bytes] from GitHub may take (L590): [ghWait],
  /// and a second more for each half MB.
  Duration downloadWait(int bytes) =>
      ghWait + Duration(seconds: (bytes / (512 * 1024)).ceil());

  /// The downloads under way.
  final _downloads = <Process>{};
  var _downloadsStopped = false;

  /// Ends the downloads under way and starts no more, as the server stops
  /// (L590): one may take minutes, and is asked for again once it's back.
  void stopDownloads() {
    _downloadsStopped = true;
    for (final process in _downloads) {
      process.kill(ProcessSignal.sigkill);
    }
  }

  /// Downloads the artifacts of run [run] of [cwd]'s repository on GitHub
  /// that [pattern] names, [bytes] between them, each into a folder of its
  /// name in [folder], in [downloadWait] at most. What gh keeps as they
  /// come is in [folder] too, so it goes with it, whatever ends the
  /// download.
  ///
  /// Throws [LateDownload] for one that didn't come in its time, and
  /// [LandException] with gh's words, or once [stopDownloads] was called.
  Future<void> _download(
    String cwd,
    String run,
    String pattern,
    int bytes,
    String folder,
  ) async {
    const stopped = LandException('its download ended, as the server stops');
    final coming = await Directory('$folder/.coming').create();
    if (_downloadsStopped) throw stopped;
    Process? download;
    final ProcessResult got;
    try {
      got = await _gh(
        cwd,
        ['run', 'download', run, '--pattern', pattern, '--dir', folder],
        wait: downloadWait(bytes),
        environment: {'TMPDIR': coming.path},
        started: (process) {
          // Stopped as it was starting.
          if (_downloadsStopped) process.kill(ProcessSignal.sigkill);
          _downloads.add(download = process);
        },
      );
    } finally {
      _downloads.remove(download);
    }
    if (_downloadsStopped) throw stopped;
    if (got.exitCode != 0) throw LandException(gitWords(got));
  }

  /// What a job kept of its flakes in [folder]; null for a folder that
  /// holds none.
  static Future<PullFlakes?> _flakesIn(String folder) async {
    try {
      return (
        flakes: jobFlakesIn(
          await File('$folder/$jobFlakesFile').readAsString(),
        ),
        firstRun: await File('$folder/$jobFirstRunFile').readAsString(),
      );
    } on FileSystemException {
      return null;
    } on FormatException {
      return null;
    }
  }

  /// How many lines of a failed run a land's findings carry at most
  /// (S425; [failedLog]).
  static const runLogLines = 200;

  /// How many of its last lines a failed job with no failed test's block
  /// gives, as its analysis or its wire check (S431; [failedLog]).
  static const jobTailLines = 60;

  /// The job of a run that fails whenever another failed or was cancelled,
  /// and runs last, as this repository's workflow has it
  /// (`.github/workflows/ci.yml`): its lines say nothing of their own
  /// (S431; [failedLog]).
  static const gateJob = 'checks';

  /// How a job that failed ended, as GitHub says it (S431): as gh reads
  /// one failed, or cancelled.
  static const _failedJob = {
    'failure',
    'timed_out',
    'startup_failure',
    'action_required',
    'cancelled',
  };

  /// The jobs of a run, in its order, as `gh run view --json jobs` gives
  /// them (S431), each with the first of its own steps that [failed], and
  /// whether that's its setup ([_unread]); null for one that didn't fail, or
  /// with no such step, as one GitHub lost.
  static List<
    ({String name, String conclusion, ({String step, bool setup})? failed})
  >
  _jobsOf(ProcessResult read) {
    final Object? json;
    try {
      json = jsonDecode('${read.stdout}');
    } on FormatException {
      throw LandException(gitWords(read));
    }
    if (json case {'jobs': final List<Object?> jobs}) {
      return [
        for (final job in jobs)
          if (job case {'name': final String name})
            (
              name: name,
              conclusion: job['conclusion'] as String? ?? '',
              failed: _failedStepOf(job),
            ),
      ];
    }
    throw LandException(gitWords(read));
  }

  /// The step [job], a run's as gh gives one, failed at ([_jobsOf]).
  static ({String step, bool setup})? _failedStepOf(Object? job) {
    if (job case {
      'conclusion': 'failure',
      'steps': final List<Object?> steps,
    }) {
      for (final step in steps) {
        if (step case {'name': final String at, 'conclusion': 'failure'}) {
          return (step: at, setup: _unread(steps));
        }
      }
    }
    return null;
  }

  /// [line] as its job wrote it: without the time GitHub stamps it with,
  /// and the byte-order mark before a step's first, but one the job wrote
  /// within it.
  static String _withoutTime(String line) =>
      (line.startsWith('\uFEFF') ? line.substring(1) : line).replaceFirst(
        _stamp,
        '',
      );

  static final _stamp = RegExp(
    r'^\d{4}-\d{2}-\d{2}T\d{2}:\d{2}:\d{2}(\.\d+)?Z ?',
  );

  /// Job [name]'s failures, which ended as [conclusion], at its step
  /// [failed], from its [lines]: its failed tests' blocks, else the last
  /// [jobTailLines] lines of that step, else how it ended ([failedLog]).
  static _JobFailures _failuresOf(
    String name,
    String conclusion,
    List<String> lines,
    ({String step, bool setup})? failed,
  ) {
    final blocks = <List<String>>[];
    final errors = <String>[];
    List<String>? block;
    for (final line in lines) {
      if (block != null) {
        block.add(line);
        if (line.startsWith('##[endgroup]')) block = null;
      } else if (line.startsWith('##[group]❌')) {
        blocks.add(block = [line]);
      } else if (line.startsWith('##[error]')) {
        errors.add(line);
      }
    }
    if (blocks.isNotEmpty) {
      return (head: [name], failures: blocks, fromEnd: false, tail: errors);
    }
    if (lines.isEmpty) {
      final ended = conclusion == 'failure'
          ? 'failed'
          : conclusion.replaceAll('_', ' ');
      return (
        head: ['$name · $ended'],
        failures: const [],
        fromEnd: false,
        tail: const [],
      );
    }
    final stop = failed == null
        ? null
        : _stopIn(failed.step, lines, setup: failed.setup);
    final own = stop == null || stop.lines.isEmpty ? lines : stop.lines;
    return (
      head: [stop != null && stop.setup ? stop.wordsOf(name) : name],
      failures: [own.sublist(max(0, own.length - jobTailLines))],
      fromEnd: true,
      tail: const [],
    );
  }

  /// [jobs]' lines, a blank line before each but the first, within
  /// [runLogLines]: each job's name and its first failure. When the first
  /// failures all fit whole beside the names, each job's error lines that
  /// fit come next, then its other failures that fit, all jobs' second
  /// before any's third. When they don't, each first failure is cut to as
  /// many lines as lets them and the error lines, the same for all: a
  /// test's block keeps its first lines, a job's last lines their last
  /// (S431).
  static List<String> _fitted(List<_JobFailures> jobs) {
    final firsts = [
      for (final job in jobs) job.failures.firstOrNull ?? const <String>[],
    ];
    int usedAt(int most) =>
        firsts.fold(0, (sum, each) => sum + min(each.length, most));
    // Each job's name, and the blank line before it.
    final named = jobs.indexed.fold(
      runLogLines,
      (room, each) => room - (each.$1 > 0 ? 1 : 0) - each.$2.head.length,
    );
    final longest = firsts.fold(0, (most, each) => max(most, each.length));
    final whole = usedAt(longest) <= named;
    var room = whole
        ? named
        : jobs.fold(named, (room, job) => room - job.tail.length);
    var most = longest;
    while (most > 1 && usedAt(most) > room) {
      most--;
    }
    final taken = [
      for (final (at, job) in jobs.indexed)
        [
          if (job.failures.isNotEmpty)
            job.fromEnd
                ? firsts[at].sublist(
                    firsts[at].length - min(firsts[at].length, most),
                  )
                : firsts[at].sublist(0, min(firsts[at].length, most)),
        ],
    ];
    room -= usedAt(most);
    final tails = <List<String>>[];
    for (final job in jobs) {
      // Their room kept already when the first failures are cut.
      final fits = !whole || job.tail.length <= room;
      tails.add(fits ? job.tail : const []);
      if (fits && whole) room -= job.tail.length;
    }
    for (var round = 1; whole; round++) {
      final others = [
        for (final (at, job) in jobs.indexed)
          if (round < job.failures.length) (at, job.failures[round]),
      ];
      if (others.isEmpty) break;
      for (final (at, failure) in others) {
        if (failure.length > room) continue;
        taken[at].add(failure);
        room -= failure.length;
      }
    }
    return [
      for (final (at, job) in jobs.indexed) ...[
        if (at > 0) '',
        ...job.head,
        for (final failure in taken[at]) ...failure,
        ...tails[at],
      ],
    ].take(runLogLines).toList();
  }

  /// Tells GitHub what [commit], a pull request's head in [cwd]'s repository,
  /// came to in its checks on this PC (S885): a status of that commit alone,
  /// named as the job its branch's protection asks for ([gateJob]), [passed]
  /// or failed, with [words]. Told again, it says the same.
  ///
  /// Throws [LandException] with gh's words.
  Future<void> tellChecked(
    String cwd,
    String commit, {
    required bool passed,
    required String words,
  }) async {
    final told = await _gh(cwd, [
      'api',
      'repos/{owner}/{repo}/statuses/$commit',
      '-f',
      'state=${passed ? 'success' : 'failure'}',
      '-f',
      'context=$gateJob',
      '-f',
      'description=$words',
    ]);
    if (told.exitCode != 0) throw LandException(gitWords(told));
  }

  /// Whether the protection of the branch that pull request [number] of
  /// [cwd]'s repository goes to keeps it from merging now, as GitHub says
  /// (S885).
  ///
  /// Throws [LandException] with gh's words.
  Future<bool> isBlocked(String cwd, int number) async {
    final read = await _gh(cwd, [
      'pr',
      'view',
      '$number',
      '--json',
      'mergeStateStatus',
    ]);
    if (read.exitCode != 0) throw LandException(gitWords(read));
    try {
      if (jsonDecode('${read.stdout}') case {
        'mergeStateStatus': final String state,
      }) {
        return state == 'BLOCKED';
      }
    } on FormatException {
      // Told below.
    }
    throw LandException('GitHub doesn\'t tell whether #$number may merge');
  }

  /// Merges pull request [number] of [cwd]'s repository squashed, its
  /// commit's message [subject] and [body], once its head is still [head],
  /// as [gh] does (S425).
  ///
  /// Throws [LandException] with gh's words.
  Future<void> mergePull(
    String cwd,
    int number, {
    required String subject,
    required String body,
    required String head,
  }) async {
    final merged = await _gh(cwd, [
      'pr',
      'merge',
      '$number',
      '--squash',
      '--subject',
      subject,
      '--body',
      body,
      '--match-head-commit',
      head,
    ]);
    if (merged.exitCode != 0) throw LandException(gitWords(merged));
  }

  /// Whether GitHub merges a pull request of [cwd]'s repository with its
  /// commits kept, as its setting `allow_rebase_merge` says (S806).
  ///
  /// Throws [LandException] with gh's words, or for a setting it doesn't
  /// tell.
  Future<bool> keepsCommits(String cwd) async {
    final read = await _gh(cwd, ['api', 'repos/{owner}/{repo}']);
    if (read.exitCode != 0) throw LandException(gitWords(read));
    try {
      if (jsonDecode('${read.stdout}') case {
        'allow_rebase_merge': final bool allowed,
      }) {
        return allowed;
      }
    } on FormatException {
      // Told below.
    }
    throw const LandException('GitHub doesn\'t tell its allow_rebase_merge');
  }

  /// Merges pull request [number] of [cwd]'s repository with its commits
  /// kept, each made again on the tip of the branch it goes to, once its
  /// head is still [head], as [gh] does (S806).
  ///
  /// Throws [LandException] with gh's words.
  Future<void> mergeKept(String cwd, int number, {required String head}) async {
    final merged = await _gh(cwd, [
      'pr',
      'merge',
      '$number',
      '--rebase',
      '--match-head-commit',
      head,
    ]);
    if (merged.exitCode != 0) throw LandException(gitWords(merged));
  }

  /// Closes pull request [number] of [cwd]'s repository, with nothing
  /// said on it, as [gh] does (S425).
  ///
  /// Throws [LandException] with gh's words.
  Future<void> closePull(String cwd, int number) async {
    final closed = await _gh(cwd, ['pr', 'close', '$number']);
    if (closed.exitCode != 0) throw LandException(gitWords(closed));
  }

  /// How long a call of [gh] may take (S425), 2 minutes unless given:
  /// one that hasn't ended by then is killed, by its pid, so a read waits
  /// a minute for the next, and a merge that stalls holds the commits'
  /// run no longer.
  final Duration ghWait;

  /// Makes the timer that kills a call of [gh] once [ghWait] passed:
  /// [Timer.new]'s unless given, as the units' timers are (S451).
  final Timer Function(Duration duration, void Function() callback) _timer;

  /// Runs [gh] in [cwd] with [args], never asking, as the server runs it,
  /// for [ghWait] at most, or [wait], with [environment] beside its own, its
  /// process given to [started].
  ///
  /// Throws [LandException] with no [gh], or [LateDownload] for one that
  /// didn't end in time.
  Future<ProcessResult> _gh(
    String cwd,
    List<String> args, {
    Duration? wait,
    Map<String, String> environment = const {},
    void Function(Process process)? started,
  }) async {
    final most = wait ?? ghWait;
    final gh =
        this.gh ?? (throw const LandException('gh isn\'t on this machine'));
    final Process process;
    try {
      process = await _starts.start(
        gh,
        args,
        workingDirectory: cwd,
        environment: {
          ...?this.environment,
          ...environment,
          'GH_PROMPT_DISABLED': '1',
          'GH_NO_UPDATE_NOTIFIER': '1',
          'NO_COLOR': '1',
        },
      );
    } on ProcessException catch (error) {
      throw LandException('gh didn\'t run: ${error.message}');
    }
    started?.call(process);
    unawaited(process.stdin.close());
    Future<String> textOf(Stream<List<int>> printed) =>
        printed.transform(const Utf8Decoder(allowMalformed: true)).join();
    try {
      final (exit, out, err) = await endedWithin(
        process,
        most,
        () => (
          process.exitCode,
          textOf(process.stdout),
          textOf(process.stderr),
        ).wait,
        executable: gh,
        arguments: args,
        starts: _starts,
        outright: true,
        timer: _timer,
      );
      return ProcessResult(process.pid, exit, out, err);
    } on TookTooLong {
      final words =
          'gh ${args.take(2).join(' ')} didn\'t answer within '
          '${most.inSeconds} s';
      throw wait == null ? LandException(words) : LateDownload(words, most);
    }
  }

  /// Starts the shell [script] in [cwd] with [args] after it, as `$1` on,
  /// by its runner ([runLand]), detached, so it runs on when the server
  /// stops (S164), through your login shell, as agents launch ([shell]), so
  /// it finds what your profile puts on its PATH, given none of what an
  /// agent's launch is (LaunchPaths), with [environment] beside it, as a
  /// checker's (S280); its output, the shell's own startup left out, goes
  /// to [files]' output. Returns once the runner holds its lock; [outcome]
  /// waits for its end. One [stops] can end (S510), a land's check here,
  /// is given the file its script notes its process groups in
  /// ([landStepsScript]), for [stop] to end them.
  ///
  /// Throws [LandException] for a runner that ended before it held it, or
  /// didn't hold it within [startsWithin], and was ended.
  Future<void> start(
    String cwd,
    String script,
    List<String> args,
    LandFiles files, {
    Map<String, String> environment = const {},
    bool stops = false,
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
    // What a run before it left beside its lock is none of its own.
    for (final path in [_pidOf(files), _askedOf(files), _quietOf(files)]) {
      final left = File(path);
      if (await left.exists()) await left.delete();
    }
    final start = _wordNow();
    if (stops) await _noteRun(files, 'start $start');
    final Process process;
    try {
      process = await Process.start(
        program,
        rest,
        workingDirectory: cwd,
        environment: {
          ...runnerEnvironment,
          ...environment,
          if (stops) ...{
            landRunsVariable: _runsOf(files),
            landStartVariable: start,
          },
        },
        includeParentEnvironment: false,
        mode: ProcessStartMode.detachedWithStdio,
      );
    } on ProcessException catch (error) {
      throw LandException('its runner didn\'t start: ${error.message}');
    }
    final itself = processNow(process.pid);
    // Its runner's pid, for its stop (S456; [stop]).
    await File(_pidOf(files)).writeAsString('${process.pid}\n');
    unawaited(process.stdin.close());
    final errors = StringBuffer();
    final ended = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .forEach(errors.write);
    final said = await process.stdout
        .transform(const Utf8Decoder(allowMalformed: true))
        .transform(const LineSplitter())
        .take(1)
        .toList()
        .then<List<String>?>((lines) => lines)
        .timeout(startsWithin, onTimeout: () => null);
    if (said == null) {
      // At once, so that it runs nothing after what this says.
      await endWhole(
        [
          ?itself,
          ...await startedBy(process.pid, starts: _starts),
        ],
        starts: _starts,
        outright: true,
      );
      throw LandException(
        'its runner didn\'t start within ${limitWords(startsWithin)}, and '
        'was ended',
      );
    }
    if (said.firstOrNull == landRunLocked) return;
    await ended;
    throw LandException(
      'its runner ended before it ran: ${errors.toString().trim()}',
    );
  }

  /// Where the pid of the runner [start] started with [files] is kept
  /// (S456): beside its lock, named by it.
  static String _pidOf(LandFiles files) => '${files.lock}.pid';

  /// Where it's kept that a coordinator asked the run [start] started with
  /// [files] to stop (S905; [stop]): beside its lock, named by it.
  static String _askedOf(LandFiles files) => '${files.lock}.asked';

  /// Where it's kept since when the log of the run [start] started with
  /// [files] was told to say nothing new (S905; [quietOf]): beside its lock,
  /// named by it.
  static String _quietOf(LandFiles files) => '${files.lock}.quiet';

  /// Whether a coordinator asked the run [start] started last with [files] to
  /// stop (S905), so its end is a stop's, whatever it came to.
  Future<bool> stopAsked(LandFiles files) => File(_askedOf(files)).exists();

  /// Whether the run [start] started last with [files] runs still (S905): its
  /// runner holds its lock, which the system frees once it ends however it
  /// ends. One that ended while no server ran doesn't.
  Future<bool> runs(LandFiles files) async {
    final lock = await File(files.lock).open(mode: FileMode.append);
    try {
      await lock.lock(FileLock.exclusive);
      return false;
    } on FileSystemException {
      return true;
    } finally {
      await lock.close();
    }
  }

  /// Since when the log of the run [start] started last with [files] was told
  /// to say nothing new (S905), and the lines that owes, by their ids, as
  /// [keepQuiet] kept them; null for never, or taken back.
  Future<({DateTime since, List<int> lines})?> quietOf(LandFiles files) async {
    final List<String> kept;
    try {
      kept = await File(_quietOf(files)).readAsLines();
    } on PathNotFoundException {
      return null;
    }
    final since = kept.isEmpty ? null : DateTime.tryParse(kept.first);
    return since == null
        ? null
        : (
            since: since,
            lines: [for (final id in kept.skip(1)) ?int.tryParse(id)],
          );
  }

  /// Keeps that the log of the run with [files] was told to say nothing new,
  /// as [quiet] says (S905; [quietOf]), or, null, that this was taken back.
  Future<void> keepQuiet(
    LandFiles files,
    ({DateTime since, List<int> lines})? quiet,
  ) async {
    final kept = File(_quietOf(files));
    if (quiet case (:final since, :final lines)) {
      await kept.writeAsString(
        '${[since.toUtc().toIso8601String(), ...lines].join('\n')}\n',
      );
    } else if (await kept.exists()) {
      await kept.delete();
    }
  }

  /// Where the checks [start] started with [files] note what they run in,
  /// and their stops ([stop]; S510), a line each, in their order: `start`
  /// with the word of each start; `group` with that word, a process group
  /// of its script's ([landStepsScript]) and when that group's leader
  /// started; `ended` with that word and a group that did; and `stopped`
  /// with the word of each stop. Beside their lock, named by it. Lines are
  /// only added, so one written as another is read is in one of the two
  /// reads.
  static String _runsOf(LandFiles files) => '${files.lock}.runs';

  static Future<void> _noteRun(LandFiles files, String line) => File(
    _runsOf(files),
  ).writeAsString('$line\n', mode: FileMode.append, flush: true);

  /// The word of a start or a stop [_noteRun] notes, apart from each other.
  static String _wordNow() => '${serverNow().microsecondsSinceEpoch}';

  /// How long the process groups of a check stopped may take to end before
  /// they're killed (S456; [stop]): its script ends its tests' run, a guard
  /// its own and its cleanup, in seconds.
  final Duration stopWait;

  /// How long `ps` and `kill` may take to answer as a check stops ([stop]).
  final Duration asksWithin;

  /// How long a runner may take to hold its lock ([start]).
  final Duration startsWithin;

  /// What tells when the leader of a group a check noted started ([stop]).
  late final _system = SystemReader.here();

  /// Ends the check [start] started with [files], whole (S456, S510; SPEC
  /// §19, Checkers, a pool: a land checked over one that left starts
  /// again): the process groups its script noted, its own and its tests'
  /// runs', then its runner's, where a guard ends what's left of its run,
  /// each sent TERM, then KILL once [stopWait] passed. So a check runs on
  /// for no guard that ends without its run, whose session and cgroup are
  /// its own. What its script starts meanwhile ends at once, as it sees
  /// the stop. Then what its runner had started, itself or through one of its
  /// own, that's there still, whatever group it's in (S905; [startedBy]): an
  /// after-land script notes none, and what it runs by `setsid`, as a guard
  /// its run, is in a session of its own. A check's runner on another
  /// machine's checker stops it there, whole, before it ends (`remoteRun`).
  /// Returns once none of them is left, so nothing of the check runs in its
  /// worktree as the next is made there; at once for one with none. A group
  /// whose leader isn't the one that noted it, or a pid whose process is no
  /// runner of [files], as one that ended and whose pid was given again, is
  /// left alone, as are a check started since and the server's own group. One
  /// its coordinator [asked] for is kept as asked first (S905; [stopAsked]),
  /// so it's told as a stop's end, after a restart too.
  Future<void> stop(LandFiles files, {bool asked = false}) async {
    if (asked) await File(_askedOf(files)).writeAsString('', flush: true);
    // Noted first: what its script starts from here on sees it.
    final stop = _wordNow();
    if (await File(_runsOf(files)).exists()) {
      await _noteRun(files, 'stopped $stop');
    }
    final found = await _runnerOf(files);
    final runner = found?.group;
    final own = await _groupOf('$pid');
    // Read before any of it ends, which leaves its own to another parent.
    final started = found == null
        ? const <StartedProcess>[]
        : await startedBy(found.pid, starts: _starts);
    Future<List<String>> left() async => [
      for (final group in await _groupsBefore(stop, files))
        if (group != runner && group != own) group,
      if (runner != null && runner != own && await _isThere(runner)) runner,
    ];

    // Its script's and its tests', then its runner's.
    await _end([
      for (final group in await left())
        if (group != runner) group,
    ], 'TERM');
    if (runner != null && runner != own) await _end([runner], 'TERM');
    var still = await left();
    while (still.isNotEmpty) {
      await _end(still, 'KILL');
      still = await left();
    }
    await endWhole(started, starts: _starts, within: stopWait);
  }

  /// [program], `ps` or `kill`, run with [arguments] to its end; asked again
  /// where its spawner ended first, as either is no harm twice, so a check
  /// that's stopped never runs on for a look that was lost (S825).
  Future<ProcessResult> _asked(String program, List<String> arguments) async {
    Future<ProcessResult> ran() =>
        _starts.run(program, arguments, within: asksWithin);
    try {
      return await ran();
    } on TookTooLong {
      rethrow;
    } on ProcessException {
      return await ran();
    }
  }

  /// Sends each of [groups] [signal], and returns once none is there, or
  /// [stopWait] passed.
  Future<void> _end(List<String> groups, String signal) async {
    for (final group in groups) {
      await _asked('kill', ['-$signal', '--', '-$group']);
    }
    final waited = Stopwatch()..start();
    for (final group in groups) {
      while (await _isThere(group)) {
        if (waited.elapsed > stopWait) return;
        await Future<void>.delayed(const Duration(milliseconds: 100));
      }
    }
  }

  /// Whether a process of [group] still runs: one that ended and waits for
  /// its parent to read so doesn't.
  Future<bool> _isThere(String group) async {
    final all = await _asked('ps', ['-A', '-o', 'pgid=,stat=']);
    return RegExp(
      '^ *$group +[^Z ]',
      multiLine: true,
    ).hasMatch('${all.stdout}');
  }

  /// The process group of process [pid]; null for none.
  Future<String?> _groupOf(String pid) async {
    final shown = await _asked('ps', ['-o', 'pgid=', '-p', pid]);
    final group = '${shown.stdout}'.trim();
    return group.isEmpty ? null : group;
  }

  /// The runner [start] started with [files], its [pid] and its process
  /// [group], while it runs, as its pid, kept, and its command say; null for
  /// none.
  Future<({int pid, String group})?> _runnerOf(LandFiles files) async {
    final String runner;
    try {
      runner = (await File(_pidOf(files)).readAsString()).trim();
    } on FileSystemException {
      return null;
    }
    final itself = int.tryParse(runner);
    if (itself == null) return null;
    final shown = await _asked('ps', [
      '-ww',
      '-o',
      'command=',
      '-p',
      runner,
    ]);
    if (!'${shown.stdout}'.contains(files.lock)) return null;
    final group = await _groupOf(runner);
    return group == null ? null : (pid: itself, group: group);
  }

  /// The process groups noted ([_runsOf]) by the checks [start] started
  /// with [files] before stop [stop] that are still there: none that its
  /// script says ended, nor one whose leader started at another time than
  /// noted, another's now. A group with no leader left is the one noted, as
  /// its id is given to no other while it's there.
  Future<List<String>> _groupsBefore(String stop, LandFiles files) async {
    final List<String> lines;
    try {
      lines = await File(_runsOf(files)).readAsLines();
    } on FileSystemException {
      return const [];
    }
    final starts = {
      for (final line in lines.takeWhile((line) => line != 'stopped $stop'))
        if (line.split(' ') case ['start', final start]) start,
    };
    final noted = <String, String>{};
    for (final line in lines) {
      switch (line.split(' ')) {
        case ['group', final start, final group, final since]
            when starts.contains(start):
          noted[group] = since;
        case ['ended', final start, final group] when starts.contains(start):
          noted.remove(group);
      }
    }
    return [
      for (final MapEntry(key: group, value: since) in noted.entries)
        if (await _isThere(group))
          if (_startedAt(group) case final now when now == null || now == since)
            group,
    ];
  }

  /// When process [pid] started, as a check's script notes it
  /// ([landStepsScript]), as the system tells it ([SystemReader.startOf]):
  /// its ticks since the machine's start, which no change of the clock
  /// moves, or on a Mac its date in UTC, its words joined by `_`; null for
  /// none there.
  String? _startedAt(String pid) =>
      _system.startOf(int.parse(pid))?.split(RegExp(r'\s+')).join('_');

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
  /// [command], which holds its steps' guard words (S537), its checker's
  /// [prepare] (S438), none for null, [environment], its [heartbeat] and
  /// the scripts that run it there ([remotePrepare], [remoteCheck]); then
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
    String? prepare,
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
      ('prepare', prepare ?? ''),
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
          ].map(shellWord).join(' '),
        ],
        environment: runnerEnvironment,
        includeParentEnvironment: false,
      );
    } on ProcessException catch (error) {
      return (
        answer: HostAnswer.away,
        words: 'it\'s away: ${error.message}',
        misfit: null,
      );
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
        answer: HostAnswer.away,
        words: 'it\'s away: it didn\'t answer within ${askWait.inSeconds} s',
        misfit: null,
      );
    }
    return hostSaidIn(host, ended, await output, await errors);
  }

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
      // One no longer than the window is read from where it opened.
      if (length > window) await file.setPosition(length - window);
      final text = utf8.decode(await file.read(window), allowMalformed: true);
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
  ]) => _runs.run(cwd, args, adding: extra);
}

/// A file a sync gives an index: its new entry, as git's `--index-info` takes
/// it, and whether the commits it brings add it or take it away.
typedef _Taken = ({
  String path,
  String entry,
  bool isNew,
  bool isGone,
  bool isLink,
});

/// What moved a branch to a commit ([Landing.movedTo]): a land, [withFiles],
/// the commit's brought to the folder that has the branch, or [alone], as
/// lands moved it before S883; or git there ([byGit]).
enum BranchMove { withFiles, alone, byGit }

/// What a sync did with the files a commit changes ([Landing.syncTree]): those
/// whose staged changes the index keeps ([kept]), those that stay as you
/// changed them in the tree ([stay]), and the submodules there still at the
/// commit before ([behind]). Every other is the commit's.
typedef Brought = ({
  List<String> kept,
  List<String> stay,
  List<String> behind,
});
