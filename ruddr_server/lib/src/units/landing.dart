import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../agents/launch_recipe.dart';

/// What git or a command said when a land's step failed.
final class LandException implements Exception {
  const LandException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// What a land's command did: its exit and its output's last lines.
typedef LandRun = ({int exit, String tail});

/// A land's git and its commands (S80; design page 10, The land), beside
/// the worktree it checks and commits in ([ReviewWorktrees.prepareLand]):
/// its branch's tip, the commit, the branch moved only from the tip it
/// checked, the index of the tree that has the branch taking the commit's
/// files, the push, and a command run through a login shell, as agents
/// launch, its output kept to a log, at a low CPU weight ([lowered]).
final class Landing {
  Landing({this.git = 'git', this.environment, this.lowered = const []});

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

  /// The line a command's shell writes to its output and its errors once
  /// its own startup is done, before it runs the command: what came
  /// before, a profile's greeting or an interactive shell's word on its
  /// terminal, isn't the command's.
  static const _starts = 'ruddr-land: its command starts';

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

  /// [tree]'s index takes [paths] as its HEAD, moved, has them: its
  /// working tree keeps its files.
  ///
  /// Throws [LandException] with git's words.
  Future<void> sync(String tree, List<String> paths) async {
    if (paths.isEmpty) return;
    final reset = await _git(tree, [
      '--literal-pathspecs',
      'reset',
      '-q',
      '--',
      ...paths,
    ]);
    if (reset.exitCode != 0) throw LandException(_words(reset));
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

  /// Runs the shell [script] in [cwd] with [args] after it, as `$1` on,
  /// through a login shell, as agents launch ([LaunchRecipe.loginShell]),
  /// so it finds what your profile puts on its PATH; its output, the
  /// shell's own startup left out, goes to [log] when given. Returns its
  /// exit and its last lines.
  Future<LandRun> run(
    String cwd,
    String script,
    List<String> args, {
    String? log,
  }) async {
    final [shell, flags, ...] = LaunchRecipe.loginShell;
    final [program, ...lowering] = [...lowered, shell];
    final process = await Process.start(
      program,
      [
        ...lowering,
        flags,
        "printf '%s\\n' '$_starts'; printf '%s\\n' '$_starts' >&2; "
            r'exec "$0" "$@"',
        '/bin/bash',
        '-c',
        script,
        'ruddr-land',
        ...args,
      ],
      workingDirectory: cwd,
      environment: environment,
    );
    unawaited(process.stdin.close());
    final sink = log == null ? null : File(log).openWrite();
    final tail = <String>[];
    Future<void> read(Stream<List<int>> output) {
      var started = false;
      return output
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .forEach((line) {
            if (!started) {
              started = line == _starts;
              return;
            }
            sink?.writeln(line);
            tail.add(line);
            if (tail.length > tailLines) tail.removeAt(0);
          });
    }

    await Future.wait([read(process.stdout), read(process.stderr)]);
    final exit = await process.exitCode;
    await sink?.close();
    return (exit: exit, tail: tail.join('\n').trim());
  }

  Future<ProcessResult> _git(String cwd, List<String> args) => Process.run(
    git,
    ['-C', cwd, ...args],
    environment: environment,
  );

  static String _words(ProcessResult result) {
    final words = '${result.stderr}'.trim();
    return words.isEmpty ? '${result.stdout}'.trim() : words;
  }
}
