import 'dart:async';
import 'dart:io';

import '../generated/protocol.dart';
import '../projects/folder_work.dart';

/// What git said when a unit's patches didn't apply, or its worktree
/// couldn't be made.
final class ReviewWorktreeException implements Exception {
  const ReviewWorktreeException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The worktrees a unit is reviewed in (S79; design page 10, the handing
/// on): `<repository>/.ruddr/review-<unit>`, inside the coordinator's main
/// repository, where a Codex reviewer's sandbox writes too, and kept out of
/// its status by the repository's `info/exclude`. Each review makes it, or
/// resets it, detached at the coordinator's HEAD, and applies the unit's
/// patches on it in order: the one it's built over first, then its own. A
/// land's worktree, `land-<units>`, is made the same way at its branch's
/// tip, the patches applied to its index too (S80).
final class ReviewWorktrees {
  ReviewWorktrees({this.git = 'git', this.environment, FolderWork? work})
    : work = work ?? FolderWork.server;

  /// The git to run.
  final String git;

  /// What git's environment adds to the server's, such as a test's
  /// scratch configuration.
  final Map<String, String>? environment;

  /// Where its git work is counted, by the folder it's asked in, which a
  /// project's rename waits on (S129).
  final FolderWork work;

  /// Git's work, one at a time.
  Future<void> _last = Future.value();

  /// The folder that holds the review worktrees of [cwd]'s repository.
  static const folder = '.ruddr';

  /// The commit [cwd]'s HEAD is at.
  ///
  /// Throws [ReviewWorktreeException] for a folder in no repository.
  Future<String> headOf(String cwd) async {
    final head = await _git(cwd, ['rev-parse', 'HEAD']);
    if (head.exitCode != 0) {
      throw ReviewWorktreeException('$cwd is in no git repository');
    }
    return (head.stdout as String).trim();
  }

  /// Null when [patches] apply in order on [cwd]'s HEAD, or on the commit
  /// [at], else git's words, tried on a scratch index: nothing in [cwd]
  /// changes. It's counted as [what]: a unit's done, its review's, or a
  /// land's.
  Future<String?> check(
    String cwd,
    List<String> patches, {
    String at = 'HEAD',
    required FolderWorkView what,
  }) => _locked(cwd, what, () async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-check.');
    try {
      final index = {'GIT_INDEX_FILE': '${scratch.path}/index'};
      final read = await _git(cwd, ['read-tree', at], index);
      if (read.exitCode != 0) return _words(read);
      for (final patch in patches) {
        final applied = await _git(cwd, [
          'apply',
          '--cached',
          patch,
        ], index);
        if (applied.exitCode != 0) return _words(applied);
      }
      return null;
    } finally {
      await scratch.delete(recursive: true);
    }
  });

  /// Unit [unit]'s review worktree for [cwd]'s repository, made or reset
  /// detached at [cwd]'s HEAD, with [patches] applied in order. Returns its
  /// path and the commit it's at.
  ///
  /// Throws [ReviewWorktreeException] with git's words when a patch doesn't
  /// apply, or the worktree can't be made.
  Future<({String path, String head})> prepare(
    String cwd,
    String unit,
    List<String> patches,
  ) => _locked(cwd, reviewOf([unit]), () async {
    final head = await headOf(cwd);
    final path = await _prepare(
      cwd,
      'review-${unit.toLowerCase()}',
      head,
      patches,
    );
    return (path: path, head: head);
  });

  /// The worktree the land of [units] checks and commits in (S80), as
  /// `<repository>/.ruddr/land-<units>`, made or reset detached at [at],
  /// with [patches] applied in order to its files and its index, so a
  /// commit there takes them alone. Returns its path.
  ///
  /// Throws [ReviewWorktreeException] as [prepare] does.
  Future<String> prepareLand(
    String cwd,
    List<String> units,
    String at,
    List<String> patches,
  ) => _locked(
    cwd,
    landOf(units),
    () => _prepare(cwd, _landTree(units), at, patches, index: true),
  );

  /// The worktree a PR's review reads its code in (S115), as
  /// `<repository>/.ruddr/<name>` in the server's clone [cwd], made or
  /// reset detached at [at], with [patches] applied in order to its files,
  /// as a team's review's unit's is (S131). Returns its path. It's counted
  /// as [what]: a review, of its unit when it has one.
  ///
  /// Throws [ReviewWorktreeException] as [prepare] does.
  Future<String> prepareAt(
    String cwd,
    String name,
    String at, {
    List<String> patches = const [],
    required FolderWorkView what,
  }) => _locked(cwd, what, () => _prepare(cwd, name, at, patches));

  /// Removes the worktree [name] of [cwd]'s repository, as [prepareAt]
  /// made it, if any (S131), counted as [what].
  Future<void> removeAt(
    String cwd,
    String name, {
    required FolderWorkView what,
  }) => _locked(cwd, what, () => _remove(cwd, name));

  /// Removes the worktree of the land of [units] in [cwd]'s repository, if
  /// any.
  Future<void> removeLand(String cwd, List<String> units) =>
      _locked(cwd, landOf(units), () => _remove(cwd, _landTree(units)));

  /// The name of the worktree the land of [units] runs in: `land-a126-l190`.
  static String _landTree(List<String> units) =>
      'land-${units.join('-').toLowerCase()}';

  /// The work of a review of [units], as a rename names it (L199).
  static FolderWorkView reviewOf(List<String> units) =>
      FolderWorkView(kind: FolderWorkKind.review, units: units);

  /// The work of the land of [units], as a rename names it (L199).
  static FolderWorkView landOf(List<String> units) =>
      FolderWorkView(kind: FolderWorkKind.land, units: units);

  /// The worktree [name] of [cwd]'s repository, made or reset detached at
  /// [at], with [patches] applied in order, to its index too with [index].
  Future<String> _prepare(
    String cwd,
    String name,
    String at,
    List<String> patches, {
    bool index = false,
  }) async {
    final (:repository, :common) = await _repositoryOf(cwd);
    await _exclude(common);
    final path = '$repository/$folder/$name';
    if (await Directory(path).exists()) {
      for (final args in [
        ['reset', '-q', '--hard', at],
        ['clean', '-fdq'],
      ]) {
        final result = await _git(path, args);
        if (result.exitCode != 0) {
          throw ReviewWorktreeException(_words(result));
        }
      }
    } else {
      await Directory('$repository/$folder').create(recursive: true);
      final added = await _git(repository, [
        'worktree',
        'add',
        '-q',
        '--detach',
        path,
        at,
      ]);
      if (added.exitCode != 0) throw ReviewWorktreeException(_words(added));
    }
    for (final patch in patches) {
      final applied = await _git(path, ['apply', if (index) '--index', patch]);
      if (applied.exitCode != 0) {
        throw ReviewWorktreeException(_words(applied));
      }
    }
    return path;
  }

  /// Where unit [unit]'s review worktree is for [cwd]'s repository, made
  /// or not; [cwd] itself's `.ruddr/` for a folder in no repository.
  Future<String> pathOf(String cwd, String unit) async {
    String repository;
    try {
      repository = (await _repositoryOf(cwd)).repository;
    } on ReviewWorktreeException {
      repository = cwd;
    }
    return '$repository/$folder/review-${unit.toLowerCase()}';
  }

  /// Removes unit [unit]'s review worktree of [cwd]'s repository, if any.
  Future<void> remove(String cwd, String unit) => _locked(
    cwd,
    reviewOf([unit]),
    () => _remove(cwd, 'review-${unit.toLowerCase()}'),
  );

  Future<void> _remove(String cwd, String name) async {
    final String repository;
    try {
      repository = (await _repositoryOf(cwd)).repository;
    } on ReviewWorktreeException {
      return;
    }
    final path = '$repository/$folder/$name';
    if (!await Directory(path).exists()) return;
    await _git(repository, ['worktree', 'remove', '--force', path]);
  }

  /// The main repository of [cwd]: its common git folder's parent, also
  /// when [cwd] is in another of its worktrees.
  Future<({String repository, String common})> _repositoryOf(
    String cwd,
  ) async {
    final common = await _git(cwd, [
      'rev-parse',
      '--path-format=absolute',
      '--git-common-dir',
    ]);
    if (common.exitCode != 0) {
      throw ReviewWorktreeException('$cwd is in no git repository');
    }
    final path = (common.stdout as String).trim();
    return (repository: Directory(path).parent.path, common: path);
  }

  /// Keeps [folder] out of the status of the repository whose common git
  /// folder is [common], in its `info/exclude`.
  Future<void> _exclude(String common) async {
    const line = '/$folder/';
    final exclude = File('$common/info/exclude');
    final text = await exclude.exists() ? await exclude.readAsString() : '';
    if (text.split('\n').contains(line)) return;
    await exclude.parent.create(recursive: true);
    await exclude.writeAsString(
      '${text.isEmpty || text.endsWith('\n') ? text : '$text\n'}$line\n',
    );
  }

  /// [run], once git's work before it ended, counted in [cwd] as [what]
  /// from the call on.
  Future<T> _locked<T>(
    String cwd,
    FolderWorkView what,
    Future<T> Function() run,
  ) => work.run(cwd, what, () {
    final done = _last.then((_) => run());
    _last = done.then<void>((_) {}, onError: (Object _) {});
    return done;
  });

  Future<ProcessResult> _git(
    String cwd,
    List<String> args, [
    Map<String, String> extra = const {},
  ]) => Process.run(
    git,
    [
      '-C',
      cwd,
      ...args,
    ],
    environment: {...?environment, ...extra},
  );

  static String _words(ProcessResult result) {
    final words = '${result.stderr}'.trim();
    return words.isEmpty ? '${result.stdout}'.trim() : words;
  }
}
