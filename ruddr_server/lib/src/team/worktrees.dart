import 'dart:async';
import 'dart:io';

import '../generated/protocol.dart';
import '../starts/starts.dart';
import 'branches.dart';

/// The worktrees members run in (SPEC §20, `ruddr worktree add`): one per
/// branch, beside the repository the caller works in, made with git.
final class Worktrees {
  Worktrees({this.git = 'git', this.environment, Starts? starts})
    : _starts = starts ?? Starts.here;

  /// The git to run.
  final String git;

  /// What starts its git runs (S546): the server's own spawner unless
  /// given.
  final Starts _starts;

  /// What git's environment adds to the server's, such as a test's
  /// scratch configuration.
  final Map<String, String>? environment;

  /// Adds run one at a time, so two asks for one branch make one worktree.
  Future<void> _last = Future.value();

  /// The worktree of [branch] for the repository [cwd] is in, made when
  /// there's none: `<repository's parent>/<repository>-<branch>`, a `/` in
  /// the branch as `-`, on that branch when it exists, else on a new one
  /// from [cwd]'s HEAD. Returns its absolute path. The repository is the
  /// main one, also when [cwd] is in another of its worktrees.
  ///
  /// Throws [AgentException]: `invalid` for a name git takes for no
  /// branch ([isBranchName]), a folder in no repository, or a path taken by something
  /// else; `failed` when git fails otherwise.
  Future<String> add(String cwd, String branch) {
    final done = Completer<String>();
    final previous = _last;
    _last = done.future.then<void>((_) {}, onError: (_) {});
    unawaited(
      previous
          .then((_) => _add(cwd, branch))
          .then(
            done.complete,
            onError: done.completeError,
          ),
    );
    return done.future;
  }

  Future<String> _add(String cwd, String branch) async {
    if (!isBranchName(branch)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a branch name: $branch',
      );
    }
    final common = await _git(cwd, [
      'rev-parse',
      '--path-format=absolute',
      '--git-common-dir',
    ]);
    if (common.exitCode != 0) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '$cwd is in no git repository',
      );
    }
    // The main repository's folder: its .git's parent.
    final repository = Directory(
      (common.stdout as String).trim(),
    ).parent.path;
    final existing = await _worktreeOf(repository, branch);
    if (existing != null) return existing;
    final name = repository.substring(repository.lastIndexOf('/') + 1);
    final parent = Directory(repository).parent.path;
    final path = '$parent/$name-${branch.replaceAll('/', '-')}';
    if (await FileSystemEntity.type(path, followLinks: false) !=
        FileSystemEntityType.notFound) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '$path is there already, and is no worktree of $branch',
      );
    }
    final exists =
        (await _git(repository, [
          'show-ref',
          '--verify',
          '--quiet',
          'refs/heads/$branch',
        ])).exitCode ==
        0;
    final added = await _git(
      cwd,
      exists
          ? ['worktree', 'add', path, branch]
          : ['worktree', 'add', '-b', branch, path],
    );
    if (added.exitCode != 0) {
      throw AgentException(
        kind: AgentErrorKind.failed,
        message: 'git worktree add failed: ${(added.stderr as String).trim()}',
      );
    }
    return path;
  }

  /// The path of [repository]'s worktree on [branch], if it has one.
  Future<String?> _worktreeOf(String repository, String branch) async {
    final listed = await _git(repository, ['worktree', 'list', '--porcelain']);
    if (listed.exitCode != 0) return null;
    String? path;
    for (final line in (listed.stdout as String).split('\n')) {
      if (line.startsWith('worktree ')) {
        path = line.substring('worktree '.length);
      } else if (line == 'branch refs/heads/$branch') {
        return path;
      }
    }
    return null;
  }

  Future<ProcessResult> _git(String cwd, List<String> args) =>
      _starts.run(git, ['-C', cwd, ...args], environment: environment);
}
