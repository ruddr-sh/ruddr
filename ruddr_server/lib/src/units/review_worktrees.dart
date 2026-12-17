import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../projects/folder_work.dart';
import '../projects/ruddr_folder.dart';
import '../git_folder.dart';
import 'migration_remake.dart';
import 'patch_apply.dart';

/// A repository's main folder, and its common git folder, which its
/// worktrees share, as one call of git finds them (S312).
typedef GitHome = ({String repository, String common});

/// What git said when a unit's patches didn't apply, or its worktree
/// couldn't be made: [patch], the first of them that didn't apply after
/// those before it (S361); null when the worktree couldn't be made. And
/// [files], those it conflicts in (S443); none for git's words.
final class ReviewWorktreeException implements Exception {
  const ReviewWorktreeException(
    this.message, {
    this.patch,
    this.files = const [],
  });

  final String message;
  final String? patch;
  final List<String> files;

  @override
  String toString() => message;
}

/// The worktrees a unit is reviewed in (S79; design page 10, the handing
/// on): `<repository>/.ruddr/review-<unit>`, inside the coordinator's main
/// repository, where a Codex reviewer's sandbox writes too, and kept out of
/// its status by the repository's `info/exclude`, as a page's file in it
/// is ([RuddrFolder.keepOutOfStatus]). Each review makes it, or
/// resets it, detached at the coordinator's HEAD, and applies the unit's
/// patches on it in order: the one it's built over first, then its own. A
/// land's worktree, `land-<key>`, is made the same way at its branch's
/// tip, the patches applied to its index too (S80). Each patch applies
/// three-way (S298, [applyPatch]), so one whose lines only moved under it
/// applies, and only a real conflict doesn't, by git's own merge, so it
/// applies exactly its changes (S325). One whose one conflict is its
/// Serverpod server package's migration registry, as a sibling's land
/// leaves a unit's, has its migration made again, or sorted, as each
/// caller says (S496; [MigrationRemake]), by [remakes].
final class ReviewWorktrees {
  ReviewWorktrees({
    this.git = 'git',
    this.environment,
    FolderWork? work,
    MigrationRemakes? remakes,
  }) : work = work ?? FolderWork.server,
       remakes = remakes ?? MigrationRemakes(environment: environment);

  /// The git to run.
  final String git;

  /// What git's environment adds to the server's, such as a test's
  /// scratch configuration.
  final Map<String, String>? environment;

  /// Where its git work is counted, by the folder it's asked in, which a
  /// project's rename waits on (S129).
  final FolderWork work;

  /// Where a patch's migration is made again (S496).
  final MigrationRemakes remakes;

  /// Git's work, one at a time.
  Future<void> _last = Future.value();

  /// The folder that holds the review worktrees of [cwd]'s repository.
  static const folder = RuddrFolder.name;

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
  /// [at], each three-way ([applyPatch]), else why they don't, tried on a
  /// scratch index: nothing in [cwd] changes. It's counted as [what]: a
  /// unit's done, its review's, or a land's. Once they apply, [onApplied]
  /// is handed that index's path before it goes, to read what they change
  /// there (S243), and the tree each patch left, in their order, written
  /// to the repository's objects, to read what each changes (S373). A
  /// patch whose one conflict is its migration registry is taken as
  /// [migrations] says (S496).
  Future<String?> check(
    String cwd,
    List<String> patches, {
    String at = 'HEAD',
    required FolderWorkView what,
    MigrationRemake migrations = MigrationRemake.none,
    Future<void> Function(String index, List<String> trees)? onApplied,
  }) async => (await conflictOf(
    cwd,
    patches,
    at: at,
    what: what,
    migrations: migrations,
    onApplied: onApplied,
  ))?.message;

  /// [check]'s answer, whole: null when [patches] apply, else why they
  /// don't, with the first that didn't apply after those before it and
  /// the files it conflicts in, from the repository's top, as a land's
  /// worktree says them ([prepareLand]), so a land that waits is tried on
  /// a new tip as its own check will apply it (S443). They apply from the
  /// top of [cwd]'s work tree, as git applies nothing outside the folder
  /// it runs in, whatever folder of it [cwd] is, each as [migrations] says
  /// of one whose one conflict is its migration registry (S496).
  Future<ReviewWorktreeException?> conflictOf(
    String cwd,
    List<String> patches, {
    String at = 'HEAD',
    required FolderWorkView what,
    MigrationRemake migrations = MigrationRemake.none,
    Future<void> Function(String index, List<String> trees)? onApplied,
  }) => _locked(cwd, what, () async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-check.');
    try {
      final shown = await _git(cwd, ['rev-parse', '--show-toplevel']);
      if (shown.exitCode != 0) return ReviewWorktreeException(_words(shown));
      final top = '${shown.stdout}'.trim();
      // Its repository's folder where a migration is made again (S496).
      final MigrationRemakeFolder? folderOfRemakes;
      try {
        folderOfRemakes = migrations == MigrationRemake.none
            ? null
            : remakes.of((await _repositoryOf(cwd)).repository);
      } on ReviewWorktreeException catch (error) {
        return error;
      }
      final scratchIndex = '${scratch.path}/index';
      final read = await _git(
        top,
        ['read-tree', at],
        {
          'GIT_INDEX_FILE': scratchIndex,
        },
      );
      if (read.exitCode != 0) return ReviewWorktreeException(_words(read));
      final trees = <String>[];
      for (final patch in patches) {
        try {
          await applyPatch(
            (args, {index}) =>
                _git(top, args, {'GIT_INDEX_FILE': index ?? scratchIndex}),
            patch,
            index: scratchIndex,
            cached: true,
            migrations: migrations,
            remakes: folderOfRemakes,
          );
        } on PatchConflict catch (error) {
          return ReviewWorktreeException(
            error.message,
            patch: patch,
            files: error.files,
          );
        }
        if (onApplied != null) {
          trees.add(await _treeOf(top, index: scratchIndex));
        }
      }
      await onApplied?.call(scratchIndex, trees);
      return null;
    } finally {
      await scratch.delete(recursive: true);
    }
  });

  /// Unit [unit]'s review worktree for [cwd]'s repository, made or reset
  /// detached at [cwd]'s HEAD, with [patches] applied in order, each one's
  /// migration made again over HEAD when its registry is its one conflict
  /// (S496). Returns its path, the commit it's at, and what was made of
  /// each patch's migration, in their order: null for one that applied.
  ///
  /// Throws [ReviewWorktreeException] with git's words when a patch doesn't
  /// apply, or the worktree can't be made.
  Future<({String path, String head, List<RemadeMigration?> migrations})>
  prepare(String cwd, String unit, List<String> patches) => _locked(
    cwd,
    reviewOf([unit]),
    () async {
      final (:home, :head) =
          await homeWithHead(cwd) ??
          (throw ReviewWorktreeException('$cwd is in no git repository'));
      final prepared = await _prepare(
        cwd,
        'review-${unit.toLowerCase()}',
        head,
        patches,
        home: home,
        migrations: MigrationRemake.remake,
      );
      return (path: prepared.path, head: head, migrations: prepared.migrations);
    },
  );

  /// Where the worktree of the land whose key is [key] is, made or not, in
  /// [cwd]'s repository: `<repository>/.ruddr/land-<key>`, named by the
  /// land's key, never its units' or its row's id (S164), so what one land
  /// made is never another's. A land writes it before it's made
  /// ([prepareLand]), so a delete that comes meanwhile finds it. With it,
  /// the repository it found, which [prepareLand] takes then, so it's
  /// found once (S312).
  ///
  /// Throws [ReviewWorktreeException] for a folder in no repository.
  Future<({String path, GitHome home})> landPathOf(
    String cwd,
    String key,
  ) async {
    final home = await _repositoryOf(cwd);
    return (path: '${home.repository}/$folder/${_landTree(key)}', home: home);
  }

  /// The worktree land [key] of [units] checks and commits in (S80), at
  /// [landPathOf], made or reset detached at [at], with [patches] applied
  /// in order to its files and its index, so a commit there takes them
  /// alone. Returns its path, those of [patches] that applied three-way,
  /// not as they stood (S298, [applyPatch]), in their order, the tree
  /// each patch left, in theirs, to read what each lands (S373), and what
  /// was made of each one's migration, made again over the tree it
  /// applied to when its registry was its one conflict (S496), in theirs,
  /// null for one that applied. [home], [cwd]'s repository as
  /// [landPathOf] found it, spares finding it again.
  ///
  /// Throws [ReviewWorktreeException] as [prepare] does.
  Future<
    ({
      String path,
      List<String> threeWay,
      List<String> trees,
      List<RemadeMigration?> migrations,
    })
  >
  prepareLand(
    String cwd,
    String key,
    List<String> units,
    String at,
    List<String> patches, {
    GitHome? home,
  }) => _locked(
    cwd,
    landOf(units),
    () => _prepare(
      cwd,
      _landTree(key),
      at,
      patches,
      index: true,
      home: home,
      migrations: MigrationRemake.remake,
    ),
  );

  /// The worktree a PR's review reads its code in (S115), as
  /// `<repository>/.ruddr/<name>` in the server's clone [cwd], made or
  /// reset detached at [at], with [patches] applied in order to its files,
  /// as a team's review's unit's is (S131), one whose one conflict is its
  /// migration registry sorted, its own migration as written (S496).
  /// Returns its path. It's counted as [what]: a review, of its unit when
  /// it has one.
  ///
  /// Throws [ReviewWorktreeException] as [prepare] does.
  Future<String> prepareAt(
    String cwd,
    String name,
    String at, {
    List<String> patches = const [],
    required FolderWorkView what,
  }) => _locked(
    cwd,
    what,
    () async => (await _prepare(
      cwd,
      name,
      at,
      patches,
      migrations: MigrationRemake.sort,
    )).path,
  );

  /// Where [prepareAt] makes the worktree [name] of [cwd]'s repository
  /// (S473): `<repository>/.ruddr/<name>`, as a nightly writes it before
  /// it's made.
  ///
  /// Throws [ReviewWorktreeException] for a folder in no repository.
  Future<String> pathAt(String cwd, String name) async =>
      '${(await _repositoryOf(cwd)).repository}/$folder/$name';

  /// Removes the worktree [name] of [cwd]'s repository, as [prepareAt]
  /// made it, if any (S131), counted as [what].
  Future<void> removeAt(
    String cwd,
    String name, {
    required FolderWorkView what,
  }) => _locked(cwd, what, () => _remove(cwd, name));

  /// Removes the worktree of land [key] of [units] in [cwd]'s repository,
  /// if any, with every file of its check beside it, `land-<key>.log` and
  /// the rest, what the check's guard wrote there too (S177). Its
  /// after-land script's stay, its row's till it goes ([forgetLand]).
  Future<void> removeLand(String cwd, String key, List<String> units) =>
      _locked(
        cwd,
        landOf(units),
        () => _sweep(cwd, (name) => _landOwn(name) == key),
      );

  /// Removes all land [key] of [units] made in [cwd]'s repository (S164):
  /// its worktree, registered or half made, and every file of its key
  /// beside it, its check's and its after-land script's. Safe to repeat.
  Future<void> forgetLand(String cwd, String key, List<String> units) =>
      _locked(
        cwd,
        landOf(units),
        () => _sweep(cwd, (name) => landKeyOf(name) == key),
      );

  /// Removes, in [cwd]'s repository's `.ruddr/`, each worktree and file
  /// whose name [gone] says (S177), as the server's start finds what
  /// Ruddr left there: a worktree by git, with what's left of a half made
  /// one, then git's record of it, and a file as it is. [gone] is asked
  /// of each name as it's found, after git's work before it ended.
  Future<void> sweep(String cwd, bool Function(String name) gone) =>
      _locked(cwd, reviewOf(const []), () => _sweep(cwd, gone));

  /// The name of the worktree land [key] runs in: `land-<key>`.
  static String _landTree(String key) => 'land-$key';

  /// What a land names in `.ruddr/` by its key (S164): its worktree,
  /// `land-<key>`, its check's files beside it, `land-<key>.log` and the
  /// rest, and its after-land script's, `after-land-<key>.log` and the rest.
  static final _landName = RegExp(r'^(?:after-)?land-([0-9a-f]{16})(\..+)?$');

  /// The key of the land whose worktree or file in `.ruddr/` is [name]
  /// ([_landName]); null for any other name.
  static String? landKeyOf(String name) => _landName.firstMatch(name)?[1];

  /// The key of the land whose worktree, or file of its check, is [name]:
  /// `land-<key>` or `land-<key>.<what>`, its after-land script's left out.
  static String? _landOwn(String name) =>
      name.startsWith('after-') ? null : landKeyOf(name);

  /// What a land before S164 named in `.ruddr/` (S177): its worktree by its
  /// units, `land-a126-l190`, and its check's files beside it,
  /// `land-a126-l190.log` and the rest.
  static final _unitsLand = RegExp(r'^land-([a-z0-9-]+?)(\..+)?$');

  /// The units, lower case, of the land before S164 whose worktree or file
  /// in `.ruddr/` is [name] ([_unitsLand]); null for a land named by its
  /// key, and for any other name.
  static List<String>? landUnitsOf(String name) {
    if (landKeyOf(name) != null) return null;
    final units = _unitsLand.firstMatch(name)?[1];
    return units?.split('-');
  }

  /// The unit, lower case, whose review worktree in `.ruddr/` is [name],
  /// `review-<unit>` as [prepare] makes it; null for any other name. A
  /// PR's review worktree, `review-<topic>`, reads as one too: whoever
  /// asks keeps a name no unit holds.
  static String? reviewUnitOf(String name) => _reviewTree.firstMatch(name)?[1];

  static final _reviewTree = RegExp(r'^review-([a-z0-9]+)$');

  Future<void> _sweep(String cwd, bool Function(String name) gone) async {
    final String repository;
    try {
      repository = (await _repositoryOf(cwd)).repository;
    } on ReviewWorktreeException {
      return;
    }
    final kept = Directory('$repository/$folder');
    if (!await kept.exists()) return;
    var records = false;
    await for (final entry in kept.list(followLinks: false)) {
      final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
      if (!gone(name)) continue;
      if (entry is Directory) {
        if (await _removeTree(repository, entry.path)) records = true;
      } else {
        await entry.delete();
      }
    }
    if (records) await _git(repository, ['worktree', 'prune']);
  }

  /// Removes the worktree [path] of [repository]: by git, then what's left
  /// of it when git refused, as for one half made or locked (S177).
  /// Returns whether git's record of it may be left, for a prune to take:
  /// git refused it, or left its folder (S312). One git removed took its
  /// record with it.
  Future<bool> _removeTree(String repository, String path) async {
    final removed = await _git(repository, [
      'worktree',
      'remove',
      '--force',
      path,
    ]);
    final left = Directory(path);
    if (!await left.exists()) return removed.exitCode != 0;
    await left.delete(recursive: true);
    return true;
  }

  /// The work of a review of [units], as a rename names it (L199).
  static FolderWorkView reviewOf(List<String> units) =>
      FolderWorkView(kind: FolderWorkKind.review, units: units);

  /// The work of the land of [units], as a rename names it (L199).
  static FolderWorkView landOf(List<String> units) =>
      FolderWorkView(kind: FolderWorkKind.land, units: units);

  /// The worktree [name] of [cwd]'s repository, made or reset detached at
  /// [at], with [patches] applied in order ([applyPatch]), to its index too
  /// with [index]; without, its index is put back at [at] once they
  /// applied, by git, so their changes read unstaged, new files untracked,
  /// as `git apply` alone left them before S298. Returns its path, those
  /// of [patches] that applied three-way, in their order, the tree each
  /// left, in theirs, written to the repository's objects (S373), and what
  /// was made of each one's migration, as [migrations] says (S496), in
  /// theirs. [home] is [cwd]'s repository when its caller found it
  /// already.
  Future<
    ({
      String path,
      List<String> threeWay,
      List<String> trees,
      List<RemadeMigration?> migrations,
    })
  >
  _prepare(
    String cwd,
    String name,
    String at,
    List<String> patches, {
    bool index = false,
    GitHome? home,
    MigrationRemake migrations = MigrationRemake.none,
  }) async {
    final (:repository, :common) = home ?? await _repositoryOf(cwd);
    await RuddrFolder.keepOutOfStatus(common);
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
    final threeWay = <String>[];
    final trees = <String>[];
    final made = <RemadeMigration?>[];
    if (patches.isEmpty) {
      return (path: path, threeWay: threeWay, trees: trees, migrations: made);
    }
    final indexFile =
        indexFileOf(path, environment: environment) ??
        (throw ReviewWorktreeException('$path is in no git repository'));
    for (final patch in patches) {
      try {
        final applied = await applyPatch(
          (args, {index}) => _git(path, args, {'GIT_INDEX_FILE': ?index}),
          patch,
          index: indexFile,
          migrations: migrations,
          remakes: remakes.of(repository),
        );
        if (applied.threeWay) threeWay.add(patch);
        made.add(applied.migration);
      } on PatchConflict catch (error) {
        throw ReviewWorktreeException(
          error.message,
          patch: patch,
          files: error.files,
        );
      }
      trees.add(await _treeOf(path, index: indexFile));
    }
    // A review's index back at [at] by git, never a copy of its file,
    // which would bring back its stat data, its assume-unchanged bits, a
    // split index's expired shared file, past any other git's lock.
    if (!index) {
      final unstaged = await _git(path, ['reset', '-q']);
      if (unstaged.exitCode != 0) {
        throw ReviewWorktreeException(_words(unstaged));
      }
    }
    return (path: path, threeWay: threeWay, trees: trees, migrations: made);
  }

  /// The tree the index file [index] holds, written to [cwd]'s
  /// repository's objects (S373).
  ///
  /// Throws [ReviewWorktreeException] with git's words when it can't be
  /// written.
  Future<String> _treeOf(String cwd, {required String index}) async {
    final tree = await _git(cwd, ['write-tree'], {'GIT_INDEX_FILE': index});
    if (tree.exitCode != 0) throw ReviewWorktreeException(_words(tree));
    return '${tree.stdout}'.trim();
  }

  /// The patch of what the tree or commit [to] changes from [from] in its
  /// Dart test files, `*_test.dart`, in [cwd]'s repository, as git writes
  /// one, whatever its config: each file's `a/` and `b/` paths from the
  /// repository's top, renames found, its `index` lines whole (S373). It's
  /// what a unit's patch changes as it applied on its land's branch, read
  /// for the tests it changes (pinnedChangesOf).
  ///
  /// Throws [ReviewWorktreeException] with git's words.
  Future<String> testsChanged(String cwd, String from, String to) async {
    final diff = await Process.run(
      git,
      [
        '-C',
        cwd,
        'diff',
        '--no-color',
        '--no-ext-diff',
        '--no-textconv',
        '--no-relative',
        '--full-index',
        '--find-renames',
        '--src-prefix=a/',
        '--dst-prefix=b/',
        from,
        to,
        '--',
        '*_test.dart',
      ],
      environment: environment,
      stdoutEncoding: const Utf8Codec(allowMalformed: true),
    );
    if (diff.exitCode != 0) throw ReviewWorktreeException(_words(diff));
    return diff.stdout as String;
  }

  /// The text of the blob [object] in [cwd]'s repository: its id, whole
  /// or abbreviated, as a patch's `index` line names a file before it, or
  /// `HEAD:<path>`, for a file whose patch names none (S373); null for one
  /// it hasn't.
  Future<String?> blobOf(String cwd, String object) async {
    final read = await Process.run(
      git,
      ['-C', cwd, 'cat-file', 'blob', object],
      environment: environment,
      stdoutEncoding: const Utf8Codec(allowMalformed: true),
    );
    return read.exitCode == 0 ? read.stdout as String : null;
  }

  /// The main repository of [cwd], also when [cwd] is in another of its
  /// worktrees; null for a folder in no repository.
  Future<String?> repositoryOf(String cwd) async {
    try {
      return (await _repositoryOf(cwd)).repository;
    } on ReviewWorktreeException {
      return null;
    }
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
    if (await _removeTree(repository, path)) {
      await _git(repository, ['worktree', 'prune']);
    }
  }

  /// [cwd]'s repository, as [_repositoryOf] finds it, and the commit its
  /// HEAD is at, as [headOf] reads it, in one call of git (S312); null for
  /// a folder git can't read so, whose caller asks as before to say why.
  Future<({GitHome home, String head})?> homeWithHead(String cwd) async {
    final found = await _git(cwd, [
      'rev-parse',
      '--path-format=absolute',
      '--git-common-dir',
      'HEAD',
    ]);
    final lines = '${found.stdout}'.trim().split('\n');
    if (found.exitCode != 0 || lines.length != 2) return null;
    final [common, head] = lines;
    return (
      home: (repository: Directory(common).parent.path, common: common),
      head: head,
    );
  }

  /// The main repository of [cwd]: its common git folder's parent, also
  /// when [cwd] is in another of its worktrees. A folder that's gone is in
  /// none, git not asked (S312), as a land's row of a removed repository
  /// names one.
  Future<GitHome> _repositoryOf(String cwd) async {
    if (!await Directory(cwd).exists()) {
      throw ReviewWorktreeException('$cwd is in no git repository');
    }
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
