import 'dart:async';
import 'dart:io';

import 'git_folder.dart';
import 'git_runs.dart';
import 'serial.dart';

/// The turns the server's git takes on a repository's worktrees (S703).
///
/// Git keeps a record of each worktree in the repository's common git
/// folder, `worktrees/<name>`, and reads every one of them as it makes,
/// lists or removes any, and as it ends a fetch. It writes a record in
/// steps, and dies on one that another git has half made: "failed to read
/// .git/worktrees/half/commondir". So each such command of the server's,
/// whoever asks it, takes its turn here: one at a time in a repository,
/// named by its common git folder ([commonGitFolderOf]), beside those of
/// any other. Lists, which write no record, take theirs together ([list]).
/// What reads no worktree's record, as `show`, `diff` or `cat-file`, waits
/// for none.
///
/// A turn is short, as what's long goes on outside it: a new worktree's
/// files are laid out once its record is made ([layOut]), one that goes is
/// emptied before its record is ([remove]), and a fetch asks its remote
/// ([fetch]).
///
/// A git the server didn't start, as a member's own `git worktree add`,
/// takes no turn: a command that fails is run once more, once no record is
/// half made ([settled]).
final class WorktreeTurns {
  WorktreeTurns._();

  /// The server's one, as its repositories are the machine's.
  static final here = WorktreeTurns._();

  final _turns = KeyedSerial<String>('worktrees');

  /// The lists that share the last turn given in each repository, while
  /// nothing else was given one after it.
  final _lists = <String, _Lists>{};

  /// How long a command that failed waits, at most, for the records other
  /// gits are making to be whole ([settled]): git makes one in some
  /// milliseconds, so one half made for longer was left so.
  static const settleWait = Duration(seconds: 2);

  /// What names [folder]'s repository here: its common git folder, else
  /// itself, for a folder in no repository, whose git then says so.
  static String repositoryOf(String folder) =>
      commonGitFolderOf(folder) ?? folder;

  /// [commands], git's on the worktrees of [folder]'s repository, once
  /// those before them there ended.
  Future<T> turn<T>(String folder, Future<T> Function() commands) {
    final repository = repositoryOf(folder);
    _lists.remove(repository);
    return _turns.run(repository, commands);
  }

  /// [command], which writes the records of [folder]'s repository's
  /// worktrees, in its turn, and once more in it when it failed
  /// ([settled]).
  Future<ProcessResult> run(
    String folder,
    Future<ProcessResult> Function() command,
  ) => turn(folder, () => twice(folder, command, failed: _failed));

  /// [command], a list of the worktrees of [folder]'s repository, as [run]
  /// runs one that writes, but in one turn with the lists given just before
  /// it: a slow one holds back no other, and what's made next waits for
  /// them all.
  Future<ProcessResult> list(
    String folder,
    Future<ProcessResult> Function() command,
  ) async {
    final repository = repositoryOf(folder);
    final lists = _lists[repository] ??= _Lists((all) {
      unawaited(_turns.run(repository, all));
    });
    try {
      await lists.joined();
      return await twice(folder, command, failed: _failed);
    } finally {
      if (lists.left() && identical(_lists[repository], lists)) {
        _lists.remove(repository);
      }
    }
  }

  /// What [command], git's on [folder]'s repository, gives, run once more when
  /// git failed it for a reason of its own, as [failed] tells of what it gave
  /// and [failedBy] of what it threw: another git's worktree half made is whole
  /// by then ([settled]).
  Future<T> twice<T>(
    String folder,
    Future<T> Function() command, {
    bool Function(T ran)? failed,
    bool Function(Object error)? failedBy,
  }) async {
    try {
      final ran = await command();
      if (!(failed?.call(ran) ?? false)) return ran;
    } on Object catch (error) {
      if (!(failedBy?.call(error) ?? false)) rethrow;
    }
    await settled(folder);
    return command();
  }

  static bool _failed(ProcessResult ran) => ran.exitCode != 0;

  /// [command], a fetch into [folder]'s repository. The whole of it takes
  /// no turn: git sets no limit of its own on its network, so one whose
  /// remote stopped answering would hold every worktree of the repository
  /// till it ends. Git reads the worktrees' records around its download
  /// alone, and a fetch spoils none being made. One that died reading a
  /// record, as git's words name it, runs again in its turn, what it
  /// fetched here already; any other failure is given as it is.
  Future<ProcessResult> fetch(
    String folder,
    Future<ProcessResult> Function() command,
  ) async {
    final ran = await command();
    if (ran.exitCode == 0 || !'${ran.stderr}'.contains('/worktrees/')) {
      return ran;
    }
    return turn(folder, () async {
      await settled(folder);
      return command();
    });
  }

  /// Done once no worktree of [folder]'s repository has its record half
  /// made, its `commondir` there and empty, as git dies on it; or after
  /// [settleWait], for one left so.
  Future<void> settled(String folder) async {
    final records = Directory('${repositoryOf(folder)}/worktrees');
    final waited = Stopwatch()..start();
    while (waited.elapsed < settleWait && await _halfMadeIn(records)) {
      await Future<void>.delayed(const Duration(milliseconds: 20));
    }
  }

  static Future<bool> _halfMadeIn(Directory records) async {
    try {
      await for (final record in records.list(followLinks: false)) {
        final common = await FileStat.stat('${record.path}/commondir');
        if (common.type == FileSystemEntityType.file && common.size == 0) {
          return true;
        }
      }
    } on FileSystemException {
      // None, or one that went as it was read.
    }
    return false;
  }

  /// Lays out the worktree [path], which its turn made with `git worktree
  /// add --no-checkout`, as git does itself without that: its HEAD's
  /// files, then the repository's post-checkout hook, told by its zeros
  /// that the worktree is new, with none of git's variables that would hold
  /// it to this repository. Run by [git], and the hook as its runs are started,
  /// in its environment. Returns null once it's laid out, else
  /// what failed: one whose files can't be is removed, as git does, and
  /// one whose hook failed stays.
  Future<ProcessResult?> layOut(
    String repository,
    String path, {
    required GitRuns git,
  }) async {
    final laid = await git.run(path, [
      'reset',
      '-q',
      '--hard',
      '--no-recurse-submodules',
    ], runsYourPrograms: true);
    if (laid.exitCode != 0) {
      await remove(repository, path, git: git);
      return laid;
    }
    final named = await git.run(path, [
      'rev-parse',
      'HEAD',
      '--path-format=absolute',
      '--git-path',
      'hooks/post-checkout',
    ]);
    if (named.exitCode != 0) return named;
    final [head, hook] = '${named.stdout}'.trim().split('\n');
    final found = await FileStat.stat(hook);
    if (found.type != FileSystemEntityType.file || found.mode & 0x49 == 0) {
      return null;
    }
    final ran = await git.starts.run(
      hook,
      ['0' * head.length, head, '1'],
      workingDirectory: path,
      environment: git.environment,
      // Yours, it takes what it takes.
      within: null,
    );
    return ran.exitCode == 0 ? null : ran;
  }

  /// Removes the worktree [path] of [repository] by [git]: its files, as
  /// many as a build may have left, then, in its turn, its folder and its
  /// record. Returns what git said, which refuses one locked, or that it
  /// has no record of.
  Future<ProcessResult> remove(
    String repository,
    String path, {
    required GitRuns git,
  }) async {
    final folder = Directory(path);
    if (await folder.exists()) {
      try {
        await for (final entry in folder.list(followLinks: false)) {
          if (entry.path != '$path/.git') await entry.delete(recursive: true);
        }
      } on PathNotFoundException {
        // Another program takes its files too: git takes what's left.
      }
    }
    return turn(
      repository,
      () => git.run(repository, ['worktree', 'remove', '--force', path]),
    );
  }
}

/// The lists of a repository's worktrees that share one turn
/// ([WorktreeTurns.list]), given with [_Lists.new]: it begins with the
/// first, and ends once the last of them ended.
final class _Lists {
  _Lists(void Function(Future<void> Function() all) turn) {
    turn(() {
      _begun.complete();
      return _ended.future;
    });
  }

  final _begun = Completer<void>();
  final _ended = Completer<void>();
  var _going = 0;

  /// One more list, done once the turn began.
  Future<void> joined() {
    _going++;
    return _begun.future;
  }

  /// One of them ended. Returns whether it was the last, which ends the
  /// turn.
  bool left() {
    if (--_going > 0) return false;
    _ended.complete();
    return true;
  }
}
