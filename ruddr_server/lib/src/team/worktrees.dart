import 'dart:async';
import 'dart:io';

import '../generated/protocol.dart';
import '../projects/repositories.dart';
import '../reviews/review_git.dart' show ListedWorktree, ReviewGit;
import '../serial.dart';
import '../starts/starts.dart';
import '../worktree_turns.dart';
import 'branches.dart';

/// The worktrees members run in (SPEC §20, `ruddr worktree add`): one per
/// branch, beside the repository the caller works in, made with git.
final class Worktrees {
  Worktrees({
    this.git = 'git',
    this.environment,
    this.repositoryIn,
    Starts? starts,
  }) : _starts = starts ?? Starts.here;

  /// The git to run.
  final String git;

  /// What starts its git runs (S546): the server's own spawner unless
  /// given.
  final Starts _starts;

  /// What git's environment adds to the server's, such as a test's
  /// scratch configuration.
  final Map<String, String>? environment;

  /// Which repository a chat's folder is in (S845); what [git] says without
  /// it.
  final RepositoryIn? repositoryIn;

  late final _repositories = Repositories(
    git: git,
    environment: environment,
    starts: _starts,
  );

  /// The adds of each branch, by its repository and its name, run one at a
  /// time, so two asks for one branch make one worktree, and the second is
  /// given it once it's laid out.
  final _adds = KeyedSerial<(String, String)>('team worktrees');

  final _turns = WorktreeTurns.here;

  /// The worktree of [branch] for the repository [cwd] is in, made when
  /// there's none: `<repository's parent>/<repository>-<branch>`, a `/` in
  /// the branch as `-`, on that branch when it exists, else on a new one
  /// from [cwd]'s HEAD. One whose folder you deleted by hand is made again
  /// so (S831). Returns its absolute path. The repository is the
  /// main one, also when [cwd] is in another of its worktrees. It's found
  /// or made in one turn of the repository's, its files laid out after
  /// (S703; [WorktreeTurns]).
  ///
  /// Throws [AgentException]: `invalid` for a name git takes for no
  /// branch ([isBranchName]), a folder in no repository, or a path taken by something
  /// else; `failed` when git fails otherwise.
  Future<String> add(String cwd, String branch) =>
      _adds.run((WorktreeTurns.repositoryOf(cwd), branch), () async {
        final (:repository, :path, :made) = await _turns.turn(
          cwd,
          () => _foundTwice(cwd, branch),
        );
        if (!made) return path;
        final failed = await _turns.layOut(
          repository,
          path,
          git: _git,
          starts: _starts,
          environment: environment,
        );
        if (failed != null) throw _failed('add', failed);
        return path;
      });

  /// [_found], and once more when git failed it, as another git's worktree
  /// half made is whole by then ([WorktreeTurns.settled]).
  Future<({String repository, String path, bool made})> _foundTwice(
    String cwd,
    String branch,
  ) async {
    try {
      return await _found(cwd, branch);
    } on AgentException catch (error) {
      if (error.kind != AgentErrorKind.failed) rethrow;
      await _turns.settled(cwd);
      return _found(cwd, branch);
    }
  }

  /// The worktree of [branch] for the repository [cwd] is in, and whether
  /// its files are to be laid out: [made] now, when there's none, or by an
  /// add a stop cut short before they were; and that [repository].
  Future<({String repository, String path, bool made})> _found(
    String cwd,
    String branch,
  ) async {
    if (!isBranchName(branch)) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'not a branch name: $branch',
      );
    }
    final asked = _repositories.saidOf;
    final found = await (repositoryIn?.call(cwd, read: asked) ?? asked(cwd));
    if (found == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: '$cwd is in no git repository',
      );
    }
    // The main repository's folder: its .git's parent.
    final repository = Directory(found.gitDir).parent.path;
    final listed = await _worktreeOf(repository, branch);
    if (listed != null && !listed.gone) {
      return (
        repository: repository,
        path: listed.path,
        made: await _notLaidOut(listed.path),
      );
    }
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
    // Its folder deleted by hand, git still holds its branch by its record,
    // which goes alone: its branch stays (S831).
    if (listed != null) {
      final removed = await _git(repository, [
        'worktree',
        'remove',
        listed.path,
      ]);
      if (removed.exitCode != 0) throw _failed('remove', removed);
    }
    final exists =
        (await _git(repository, [
          'show-ref',
          '--verify',
          '--quiet',
          'refs/heads/$branch',
        ])).exitCode ==
        0;
    final added = await _git(cwd, [
      'worktree',
      'add',
      '--no-checkout',
      ...exists ? [path, branch] : ['-b', branch, path],
    ]);
    if (added.exitCode != 0) throw _failed('add', added);
    return (repository: repository, path: path, made: true);
  }

  static AgentException _failed(String verb, ProcessResult failed) =>
      AgentException(
        kind: AgentErrorKind.failed,
        message:
            'git worktree $verb failed: ${(failed.stderr as String).trim()}',
      );

  /// Whether the worktree [path] is one whose add a stop cut short before
  /// its files were laid out: it holds nothing, and has no index, which git
  /// writes with them. One that holds anything is left as it is, and so is
  /// one another git is making, which is locked until its index is there,
  /// so its lock is looked for first.
  Future<bool> _notLaidOut(String path) async {
    final folder = Directory(path);
    if (!await folder.exists()) return false;
    final named = await _git(path, [
      'rev-parse',
      '--path-format=absolute',
      '--git-path',
      'locked',
      '--git-path',
      'index',
    ]);
    if (named.exitCode != 0) return false;
    final [lock, index] = (named.stdout as String).trim().split('\n');
    return !await File(lock).exists() &&
        !await File(index).exists() &&
        await folder
            .list(followLinks: false)
            .every((entry) => entry.path == '$path/.git');
  }

  /// [repository]'s worktree on [branch], if git lists one, one whose
  /// folder is gone too.
  Future<ListedWorktree?> _worktreeOf(
    String repository,
    String branch,
  ) async {
    final listed = await _git(repository, ReviewGit.listsWorktrees);
    if (listed.exitCode != 0) throw _failed('list', listed);
    return ReviewGit.worktreesListed(
      listed.stdout as String,
    ).where((worktree) => worktree.branch == branch).firstOrNull;
  }

  Future<ProcessResult> _git(String cwd, List<String> args) =>
      _starts.run(git, ['-C', cwd, ...args], environment: environment);
}
