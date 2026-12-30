import 'dart:async';
import 'dart:convert';
import 'dart:io';

import '../generated/protocol.dart';
import '../projects/folder_work.dart';
import '../projects/repositories.dart';
import '../projects/ruddr_folder.dart';
import '../git_folder.dart';
import '../serial.dart';
import '../starts/starts.dart';
import '../worktree_turns.dart';
import 'migration_remake.dart';
import 'patch_apply.dart';
import 'team_settings.dart' show LandGenerator;
import 'tests_patch.dart' show patchWithout;

/// A repository's main folder, and its common git folder, which its
/// worktrees share, as one call of git finds them (S312).
typedef GitHome = ({String repository, String common});

/// What git said when a unit's patches didn't apply, or its worktree
/// couldn't be made: [patch], the first of them that git refused after
/// those before it (S361); null for a failure of git's own, whose words
/// say nothing of any patch, as when the worktree couldn't be made (S703).
/// And [files], those it conflicts in (S443); none for git's words.
final class ReviewWorktreeException implements Exception {
  const ReviewWorktreeException(
    this.message, {
    this.patch,
    this.files = const [],
    this.unmade = false,
    this.output,
  });

  /// What [error] says of [patch], which didn't apply.
  ReviewWorktreeException.of(PatchConflict error, String patch)
    : this(
        error.message,
        patch: error.refused ? patch : null,
        files: error.files,
        unmade: error.unmade,
        output: error.output,
      );

  final String message;
  final String? patch;
  final List<String> files;

  /// Whether [patch]'s sources merge, and it's what's made from them that
  /// couldn't be made again ([PatchConflict.unmade]).
  final bool unmade;

  /// What the tool that couldn't make [patch]'s migration or its generated
  /// code again printed, whole (L540; [PatchConflict.output]); null when
  /// none failed.
  final String? output;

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
/// land's worktree, `land_<key>` ([landPathOf]), is made the same way at
/// its branch's tip, the patches applied to its index too (S80). Each patch applies
/// three-way (S298, [applyPatch]), so one whose lines only moved under it
/// applies, and only a real conflict doesn't, by git's own merge, so it
/// applies exactly its changes (S325). One that conflicts in nothing but
/// its Serverpod server package's migration registry (S496) and the files
/// that its project's generators write, which each caller names (S759), as a
/// sibling's land leaves a unit's, or whose migration isn't the last there
/// (S769), has them made again, or is sorted, as each caller says
/// ([MigrationRemake]), by [remakes].
///
/// What git fails at for a reason of its own, no patch's, is done once
/// more, then thrown in git's words with no patch named (S703;
/// [ReviewWorktreeException.patch]).
final class ReviewWorktrees {
  ReviewWorktrees({
    this.git = 'git',
    this.environment,
    this.repositoryIn,
    FolderWork? work,
    MigrationRemakes? remakes,
    Starts? starts,
  }) : work = work ?? FolderWork.server,
       remakes = remakes ?? MigrationRemakes(environment: environment),
       _starts = starts ?? Starts.here;

  /// The git to run.
  final String git;

  /// What starts its git runs (S546): the server's own spawner unless
  /// given.
  final Starts _starts;

  /// What git's environment adds to the server's, such as a test's
  /// scratch configuration.
  final Map<String, String>? environment;

  /// Which repository a chat's folder is in (S845), its team's units' too;
  /// what [git] says without it.
  final RepositoryIn? repositoryIn;

  late final _repositories = Repositories(
    git: git,
    environment: environment,
    starts: _starts,
  );

  /// Where its git work is counted, by the folder it's asked in, which a
  /// project's rename waits on (S129).
  final FolderWork work;

  /// Where a patch's migration (S496) and its generated code (S759) are
  /// made again.
  final MigrationRemakes remakes;

  /// The work on scratch indexes, as a done's check or a reviewer's tests'
  /// read, one at a time in each repository: it never waits for a worktree
  /// being made or removed, nor for another repository's (S599).
  final _checks = KeyedSerial<String>('worktrees');

  /// The work on each worktree, by its repository and its name, one at a
  /// time: its files laid out, its patches applied, its removal. Two
  /// worktrees' never wait for each other but where git makes or removes
  /// them, each in its turn in the repository, with every such command of
  /// the server's (S703; [WorktreeTurns]).
  final _trees = KeyedSerial<(String, String)>('worktrees');

  final _turns = WorktreeTurns.here;

  /// The folder that holds the review worktrees of [cwd]'s repository.
  static const folder = RuddrFolder.name;

  /// The commit [cwd]'s HEAD is at.
  ///
  /// Throws [ReviewWorktreeException] for a folder in no repository.
  Future<String> headOf(String cwd) async =>
      (await homeWithHead(cwd) ??
              (throw ReviewWorktreeException('$cwd is in no git repository')))
          .head;

  /// Null when [patches] apply in order on [cwd]'s HEAD, or on the commit
  /// [at], each three-way ([applyPatch]), else why they don't, tried on a
  /// scratch index: nothing in [cwd] changes. It's counted as [what]: a
  /// unit's done, its review's, or a land's. Once they apply, [onApplied]
  /// is handed that index's path before it goes, to read what they change
  /// there (S243), the tree each patch left, in their order, written
  /// to the repository's objects, to read what each changes (S373), and the
  /// generated files they conflict in, which a sorted patch leaves as they
  /// were (S759). A patch that conflicts in nothing but its migration
  /// registry (S496) and what [generators], its project's, write is taken
  /// as [migrations] says.
  ///
  /// Throws [ReviewWorktreeException] for a failure of git's own, which
  /// says nothing of them (S703).
  Future<String?> check(
    String cwd,
    List<String> patches, {
    String at = 'HEAD',
    required FolderWorkView what,
    MigrationRemake migrations = MigrationRemake.none,
    List<LandGenerator> generators = const [],
    Future<void> Function(
      String index,
      List<String> trees,
      List<String> generated,
    )?
    onApplied,
  }) async {
    final conflict = await conflictOf(
      cwd,
      patches,
      at: at,
      what: what,
      migrations: migrations,
      generators: generators,
      onApplied: onApplied,
    );
    if (conflict != null && conflict.patch == null) throw conflict;
    return conflict?.message;
  }

  /// [check]'s answer, whole: null when [patches] apply, else why they
  /// don't, with the first that didn't apply after those before it and
  /// the files it conflicts in, from the repository's top, as a land's
  /// worktree says them ([prepareLand]), so a land that waits is tried on
  /// a new tip as its own check will apply it (S443). They apply from the
  /// top of [cwd]'s work tree, as git applies nothing outside the folder
  /// it runs in, whatever folder of it [cwd] is, each as [migrations] says
  /// of one that conflicts in nothing but its migration registry (S496) and
  /// what [generators] write (S759). One that names no patch is git's own
  /// failure (S703).
  Future<ReviewWorktreeException?> conflictOf(
    String cwd,
    List<String> patches, {
    String at = 'HEAD',
    required FolderWorkView what,
    MigrationRemake migrations = MigrationRemake.none,
    List<LandGenerator> generators = const [],
    Future<void> Function(
      String index,
      List<String> trees,
      List<String> generated,
    )?
    onApplied,
  }) async {
    try {
      await _applied(
        cwd,
        patches,
        at: at,
        what: what,
        migrations: migrations,
        generators: generators,
        onApplied: onApplied,
      );
      return null;
    } on ReviewWorktreeException catch (conflict) {
      return conflict;
    }
  }

  /// [conflictOf]'s try, which throws what it gives.
  Future<void> _applied(
    String cwd,
    List<String> patches, {
    required String at,
    required FolderWorkView what,
    required MigrationRemake migrations,
    required List<LandGenerator> generators,
    required Future<void> Function(
      String index,
      List<String> trees,
      List<String> generated,
    )?
    onApplied,
  }) => _onScratch(cwd, what, () async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-check.');
    try {
      final (:top, :home) = await _standsIn(cwd);
      // Its repository's folder where a check makes a migration again
      // (S496), its own, so it never waits for a worktree's (S599).
      final folderOfRemakes = migrations == MigrationRemake.none
          ? null
          : remakes.of(home.repository, checks: true);
      final scratchIndex = '${scratch.path}/index';
      final read = await _git(
        top,
        ['read-tree', at],
        {
          'GIT_INDEX_FILE': scratchIndex,
        },
      );
      if (read.exitCode != 0) throw ReviewWorktreeException(_words(read));
      final trees = <String>[];
      final generated = <String>[];
      for (final (nth, patch) in patches.indexed) {
        try {
          final applied = await applyPatch(
            (args, {index}) =>
                _git(top, args, {'GIT_INDEX_FILE': index ?? scratchIndex}),
            patch,
            index: scratchIndex,
            cached: true,
            migrations: migrations,
            remakes: folderOfRemakes,
            generators: generators,
            under: patches.sublist(0, nth),
          );
          generated.addAll(applied.remade?.generated ?? const []);
        } on PatchConflict catch (error) {
          throw ReviewWorktreeException.of(error, patch);
        }
        if (onApplied != null) {
          trees.add(await _treeOf(top, index: scratchIndex));
        }
      }
      await onApplied?.call(scratchIndex, trees, generated);
    } finally {
      await scratch.delete(recursive: true);
    }
  });

  /// Null when the migration [own], which [tree] adds over the commit [from],
  /// is what the project's own generator makes there, else what it is instead,
  /// or why that can't be told here ([generatedApart]; S806), made in the
  /// folder of [cwd]'s repository's checks: nothing in [cwd] changes. Counted
  /// as [what].
  ///
  /// Throws [ReviewWorktreeException] for a failure of git's own.
  Future<String?> migrationApart(
    String cwd,
    PatchMigration own, {
    required String from,
    required String tree,
    required FolderWorkView what,
  }) => _onScratch(cwd, what, () async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-made.');
    try {
      final (:top, :home) = await _standsIn(cwd);
      return await generatedApart(
        (args, {index}) => _git(top, args, {
          'GIT_INDEX_FILE': index ?? '${scratch.path}/index',
        }),
        own,
        from: from,
        tree: tree,
        remakes: remakes.of(home.repository, checks: true),
        scratch: scratch.path,
      );
    } on PatchConflict catch (error) {
      if (!error.refused) throw ReviewWorktreeException(error.message);
      return error.message;
    } finally {
      await scratch.delete(recursive: true);
    }
  });

  /// What a unit lands as with its reviewer's tests (S513), in [cwd]'s
  /// repository at its HEAD, each patch applied three-way on a scratch
  /// index, as [check] applies them, nothing in [cwd] changing: its
  /// [own] patch, over its [chain]'s patches, the units it's built over,
  /// with its reviewer's changes to [files], what its reviewer's [tests]
  /// patch changes. [tests] is its review worktree's diff from the commit
  /// that worktree was made at, so a file's changes are what [tests]
  /// applied on that commit, [reviewed]'s `head`, holds against the tree
  /// the worktree was laid out as, its `tree`; when that one isn't known,
  /// or git no longer holds it, what [tests] applied on HEAD holds against
  /// [own] applied now. A file [tests] has as the worktree was laid out is
  /// left as it is now, whatever moved under it since; one changed
  /// where nothing did since takes [tests]'s; one where the units under
  /// it moved since takes both, merged as git merges a file, or is
  /// [unmerged] when they don't merge. A file only [chain] changes that
  /// [tests] changes is [foreign]: its reviewer's of another unit.
  /// Returns, with neither, [own] as its member handed it in, but for
  /// [files], which it has as they stand so from [chain] applied, its
  /// [base], a tree, as git writes them, binary files whole, the blobs they
  /// name written to the repository's objects; with either, no patch. So a
  /// migration of [own]'s is its member's still, after the one it was made
  /// over: this check makes none again, nor keeps a name of its own making
  /// (S719); and so is what [generators], its project's, write, its caller
  /// naming none of it in [files] (S759). Counted as [what].
  ///
  /// Throws [ReviewWorktreeException] with git's words, naming the patch
  /// that doesn't apply, [tests] for one that doesn't where it's read, or
  /// none for a failure of git's own (S703).
  Future<
    ({
      List<int> patch,
      String base,
      List<String> foreign,
      List<String> unmerged,
    })
  >
  withTests(
    String cwd, {
    required List<String> chain,
    required String own,
    required String tests,
    required List<String> files,
    ({String tree, String head})? reviewed,
    List<LandGenerator> generators = const [],
    required FolderWorkView what,
  }) => _onScratch(cwd, what, () async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-tests.');
    try {
      final (:top, :home) = await _standsIn(cwd);
      final folderOfRemakes = remakes.of(home.repository, checks: true);
      Future<ProcessResult> inIndex(String index, List<String> args) =>
          _git(top, args, {'GIT_INDEX_FILE': index});
      // A scratch index at [at], with [patches] applied: the tree each
      // left, [at]'s first.
      Future<List<String>> applied(
        String into,
        List<String> patches,
        MigrationRemake migrations, {
        String at = 'HEAD',
      }) async {
        final read = await inIndex(into, ['read-tree', at]);
        if (read.exitCode != 0) throw ReviewWorktreeException(_words(read));
        final trees = [await _treeOf(top, index: into)];
        for (final patch in patches) {
          try {
            await applyPatch(
              (args, {index}) => inIndex(index ?? into, args),
              patch,
              index: into,
              cached: true,
              migrations: migrations,
              remakes: folderOfRemakes,
              generators: generators,
            );
          } on PatchConflict catch (error) {
            throw ReviewWorktreeException.of(error, patch);
          }
          trees.add(await _treeOf(top, index: into));
        }
        return trees;
      }

      final index = '${scratch.path}/index';
      final unitTrees = await applied(index, [
        ...chain,
        own,
      ], MigrationRemake.sort);
      final head = unitTrees.first;
      final base = unitTrees[chain.length];
      final unit = unitTrees.last;
      // Where its reviewer's worktree was laid out, while git holds it.
      final made = reviewed == null
          ? null
          : await _holds(top, '${reviewed.tree}^{tree}') &&
                await _holds(top, '${reviewed.head}^{commit}')
          ? reviewed
          : null;
      final theirs = (await applied(
        '${scratch.path}/tests',
        [tests],
        MigrationRemake.none,
        at: made?.head ?? 'HEAD',
      )).last;
      final laidOut = made?.tree ?? unit;
      final foreign = <String>[];
      final unmerged = <String>[];
      for (final file in files) {
        final taken = await _entryOf(top, theirs, file);
        final was = await _entryOf(top, laidOut, file);
        if (taken == was) continue;
        final under = await _entryOf(top, base, file);
        final now = await _entryOf(top, unit, file);
        if (now == under && under != await _entryOf(top, head, file)) {
          foreign.add(file);
          continue;
        }
        final ({String mode, String object})? into;
        if (now == was) {
          into = taken;
        } else if ((was, now, taken) case (
          (mode: _, object: final from)?,
          (:final mode, object: final ours)?,
          (mode: _, object: final mine)?,
        )) {
          final merged = await _merged(top, scratch.path, from, ours, mine);
          if (merged == null) {
            unmerged.add(file);
            continue;
          }
          into = (mode: mode, object: merged);
        } else {
          unmerged.add(file);
          continue;
        }
        final set = await inIndex(index, switch (into) {
          null => ['update-index', '--force-remove', '--', file],
          (:final mode, :final object) => [
            'update-index',
            '--add',
            '--cacheinfo',
            '$mode,$object,$file',
          ],
        });
        if (set.exitCode != 0) throw ReviewWorktreeException(_words(set));
      }
      if (foreign.isNotEmpty || unmerged.isNotEmpty) {
        return (
          patch: const <int>[],
          base: base,
          foreign: foreign,
          unmerged: unmerged,
        );
      }
      final (:kept, :out) = patchWithout(await File(own).readAsBytes(), files);
      // None to read again: with no path, git would give every file's.
      if (out.isEmpty) {
        return (
          patch: kept,
          base: base,
          foreign: const <String>[],
          unmerged: const <String>[],
        );
      }
      final diff = await _starts.run(
        git,
        [
          '-C',
          top,
          'diff',
          '--binary',
          '--full-index',
          '--find-renames',
          '--no-color',
          '--no-ext-diff',
          '--no-textconv',
          '--no-relative',
          '--src-prefix=a/',
          '--dst-prefix=b/',
          base,
          await _treeOf(top, index: index),
          '--',
          for (final file in out) ':(top,literal)$file',
        ],
        environment: environment,
        stdoutEncoding: null,
      );
      if (diff.exitCode != 0) throw ReviewWorktreeException(_words(diff));
      return (
        patch: [...kept, ...diff.stdout as List<int>],
        base: base,
        foreign: const <String>[],
        unmerged: const <String>[],
      );
    } finally {
      await scratch.delete(recursive: true);
    }
  });

  /// The blob of [ours] with what [mine] changes from [from], each a blob
  /// of [top]'s repository, merged as git merges a file, written to its
  /// objects, in the folder [scratch]; null when they conflict.
  ///
  /// Throws [ReviewWorktreeException] with git's words.
  Future<String?> _merged(
    String top,
    String scratch,
    String from,
    String ours,
    String mine,
  ) async {
    final paths = <String>[];
    for (final (at, blob) in [ours, from, mine].indexed) {
      final read = await _starts.run(
        git,
        ['-C', top, 'cat-file', 'blob', blob],
        environment: environment,
        stdoutEncoding: null,
      );
      if (read.exitCode != 0) throw ReviewWorktreeException(_words(read));
      final path = '$scratch/merge.$at';
      await File(path).writeAsBytes(read.stdout as List<int>);
      paths.add(path);
    }
    final merged = await _git(top, ['merge-file', '-q', ...paths]);
    if (merged.exitCode != 0) return null;
    final written = await _git(top, ['hash-object', '-w', '--', paths.first]);
    if (written.exitCode != 0) throw ReviewWorktreeException(_words(written));
    return '${written.stdout}'.trim();
  }

  /// Whether [top]'s repository holds [object], as `<sha>^{tree}`.
  Future<bool> _holds(String top, String object) async =>
      (await _git(top, ['cat-file', '-e', object])).exitCode == 0;

  /// [file]'s entry in [tree], in [top]'s repository: its mode and its
  /// object; null for none.
  ///
  /// Throws [ReviewWorktreeException] with git's words.
  Future<({String mode, String object})?> _entryOf(
    String top,
    String tree,
    String file,
  ) async {
    final listed = await _git(top, ['ls-tree', '-z', tree, '--', file]);
    if (listed.exitCode != 0) throw ReviewWorktreeException(_words(listed));
    final entry = '${listed.stdout}'.split('\x00').first;
    if (entry.isEmpty) return null;
    final [mode, _, object] = entry.split('\t').first.split(' ');
    return (mode: mode, object: object);
  }

  /// Unit [unit]'s review worktree for [cwd]'s repository, made or reset
  /// detached at [cwd]'s HEAD, with [patches] applied in order, each one's
  /// migration (S496) and what [generators], its project's, write of it
  /// (S759) made again over HEAD when it conflicts in nothing else. Returns
  /// its path, the commit it's at, the tree each patch left there, in their
  /// order, and what was made again of each, in theirs: null for one that
  /// applied.
  ///
  /// Throws [ReviewWorktreeException] with git's words when a patch doesn't
  /// apply, or the worktree can't be made.
  Future<
    ({
      String path,
      String head,
      List<String> trees,
      List<RemadePatch?> remade,
    })
  >
  prepare(
    String cwd,
    String unit,
    List<String> patches, {
    List<LandGenerator> generators = const [],
  }) => _onTree(
    cwd,
    _reviewTreeOf(unit),
    reviewOf([unit]),
    () async {
      final (:home, :head) =
          await homeWithHead(cwd) ??
          (throw ReviewWorktreeException('$cwd is in no git repository'));
      final prepared = await _prepare(
        cwd,
        _reviewTreeOf(unit),
        head,
        patches,
        home: home,
        migrations: MigrationRemake.remake,
        generators: generators,
      );
      return (
        path: prepared.path,
        head: head,
        trees: prepared.trees,
        remade: prepared.remade,
      );
    },
  );

  /// Where the worktree of the land whose key is [key] is, made or not, in
  /// [cwd]'s repository: `<repository>/.ruddr/land_<key>`, named by the
  /// land's key, never its units' or its row's id (S164), so what one land
  /// made is never another's, and with no hyphen, as the app's faster
  /// testing compiles under none (S538; tool/ci/app.sh). A land writes it
  /// before it's made ([prepareLand]), so a delete that comes meanwhile
  /// finds it. With it, the repository it found, which [prepareLand] takes
  /// then, so it's found once (S312).
  ///
  /// Throws [ReviewWorktreeException] for a folder in no repository.
  Future<({String path, GitHome home})> landPathOf(
    String cwd,
    String key,
  ) async {
    final home = await _repositoryOf(cwd);
    return (path: '${home.repository}/$folder/${_landTree(key)}', home: home);
  }

  /// The worktree land of [units] checks and commits in (S80), [worktree],
  /// the path [landPathOf] gave it, as its row keeps it, made or reset
  /// detached at [at], with [patches] applied in order to its files and
  /// its index, so a commit there takes them alone. A land under way as
  /// S538 renamed lands' worktrees, its row naming `land-<key>`, goes on
  /// in that one. Returns its path, those of [patches] that applied three-way,
  /// not as they stood (S298, [applyPatch]), in their order, the tree
  /// each patch left, in theirs, to read what each lands (S373), and what
  /// was made again of each, its migration (S496) and what [generators],
  /// its project's, write of it (S759), over the tree it applied to when it
  /// conflicted in nothing else, in theirs, null for one that applied.
  /// [home], [cwd]'s repository as
  /// [landPathOf] found it, spares finding it again.
  ///
  /// Throws [ReviewWorktreeException] as [prepare] does.
  Future<
    ({
      String path,
      List<String> threeWay,
      List<String> trees,
      List<RemadePatch?> remade,
    })
  >
  prepareLand(
    String cwd,
    String worktree,
    List<String> units,
    String at,
    List<String> patches, {
    GitHome? home,
    List<LandGenerator> generators = const [],
  }) {
    final name = worktree.substring(worktree.lastIndexOf('/') + 1);
    return _onTree(
      cwd,
      name,
      landOf(units),
      () => _prepare(
        cwd,
        name,
        at,
        patches,
        index: true,
        home: home,
        migrations: MigrationRemake.remake,
        generators: generators,
      ),
    );
  }

  /// The worktree a PR's review reads its code in (S115), as
  /// `<repository>/.ruddr/<name>` in the server's clone [cwd], made or
  /// reset detached at [at], with [patches] applied in order to its files,
  /// as a team's review's unit's is (S131), one that conflicts in nothing
  /// but its migration registry (S496) and what [generators], its project's,
  /// write (S759) sorted, its own migration as written.
  /// Returns its path. It's counted as [what]: a review, of its unit when
  /// it has one.
  ///
  /// Throws [ReviewWorktreeException] as [prepare] does.
  Future<String> prepareAt(
    String cwd,
    String name,
    String at, {
    List<String> patches = const [],
    List<LandGenerator> generators = const [],
    required FolderWorkView what,
  }) => _onTree(
    cwd,
    name,
    what,
    () async => (await _prepare(
      cwd,
      name,
      at,
      patches,
      migrations: MigrationRemake.sort,
      generators: generators,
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
  }) => _onTree(cwd, name, what, () => _remove(cwd, name));

  /// Removes the worktree of land [key] of [units] in [cwd]'s repository,
  /// if any, with every file of its check beside it, `land_<key>.log` and
  /// the rest, or `land-<key>.log` as before S538, what the check's guard
  /// wrote there too (S177). Its after-land script's stay, its row's till
  /// it goes ([forgetLand]).
  Future<void> removeLand(String cwd, String key, List<String> units) =>
      _sweep(cwd, landOf(units), (name) => _landOwn(name) == key);

  /// Removes all land [key] of [units] made in [cwd]'s repository (S164):
  /// its worktree, registered or half made, and every file of its key
  /// beside it, its check's and its after-land script's. Safe to repeat.
  Future<void> forgetLand(String cwd, String key, List<String> units) =>
      _sweep(cwd, landOf(units), (name) => landKeyOf(name) == key);

  /// Removes, in [cwd]'s repository's `.ruddr/`, each worktree and file
  /// whose name [gone] says (S177), as the server's start finds what
  /// Ruddr left there: a worktree by git, with what's left of a half made
  /// one, then git's record of it, and a file as it is. [gone] is asked
  /// of each name as it's found, and of a worktree's again once the work
  /// on it before this one ended.
  Future<void> sweep(String cwd, bool Function(String name) gone) =>
      _sweep(cwd, reviewOf(const []), gone);

  /// The name of the worktree land [key] runs in: `land_<key>` (S538).
  static String _landTree(String key) => 'land_$key';

  /// What a land names in `.ruddr/` by its key (S164): its worktree,
  /// `land_<key>`, its check's files beside it, `land_<key>.log` and the
  /// rest, and its after-land script's, `after-land-<key>.log` and the
  /// rest; and a worktree and its files as a land made them before S538,
  /// `land-<key>` and `land-<key>.log`, which one under way then keeps.
  static final _landName = RegExp(
    r'^(?:after-land-|land[-_])([0-9a-f]{16})(\..+)?$',
  );

  /// The key of the land whose worktree or file in `.ruddr/` is [name]
  /// ([_landName]); null for any other name.
  static String? landKeyOf(String name) => _landName.firstMatch(name)?[1];

  /// The key of the land whose worktree, or file of its check, is [name]:
  /// `land_<key>` or `land_<key>.<what>`, or as before S538 with a hyphen,
  /// its after-land script's left out.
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

  /// The name of unit [unit]'s review worktree ([reviewUnitOf]).
  static String _reviewTreeOf(String unit) => 'review-${unit.toLowerCase()}';

  /// [sweep], counted as [what] (S177). A worktree under way as it's asked
  /// goes too, whether its folder is there yet or not: it's named by the
  /// work on it.
  Future<void> _sweep(
    String cwd,
    FolderWorkView what,
    bool Function(String name) gone,
  ) => work.run(cwd, what, () async {
    final common = WorktreeTurns.repositoryOf(cwd);
    final trees = {
      for (final (repository, name) in _trees.keys)
        if (repository == common && gone(name)) name,
    };
    final String repository;
    try {
      repository = (await _repositoryOf(cwd)).repository;
    } on ReviewWorktreeException {
      return;
    }
    final kept = Directory('$repository/$folder');
    if (await kept.exists()) {
      await for (final entry in kept.list(followLinks: false)) {
        final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
        if (!gone(name)) continue;
        if (entry is Directory) {
          trees.add(name);
        } else {
          try {
            await entry.delete();
          } on PathNotFoundException {
            // Another sweep of the same land's took it as this one read it.
          }
        }
      }
    }
    await Future.wait([
      for (final name in trees)
        _trees.run((common, name), () async {
          if (gone(name)) await _remove(cwd, name);
        }),
    ]);
  });

  /// Removes the worktree [path] of [repository]: by git, then what's left
  /// of it when git refused, as for one half made or locked (S177).
  /// Returns whether git's record of it may be left, for a prune to take:
  /// git refused it, or left its folder (S312). One git removed took its
  /// record with it.
  Future<bool> _removeTree(String repository, String path) async {
    final removed = await _turns.remove(repository, path, git: _git);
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
  /// was made of each that conflicted in nothing but its migration registry
  /// (S496) and what [generators] write (S759), as [migrations] says, in
  /// theirs. [home] is [cwd]'s repository when its caller found it
  /// already.
  ///
  /// A new one takes its turn for its record alone, its files laid out
  /// after (S703; [WorktreeTurns.layOut]), so what waits for its turn never
  /// waits for a checkout. A folder at its path with no `.git` goes first:
  /// git run in it would work on the repository's own files.
  Future<
    ({
      String path,
      List<String> threeWay,
      List<String> trees,
      List<RemadePatch?> remade,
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
    List<LandGenerator> generators = const [],
  }) async {
    final (:repository, :common) = home ?? await _repositoryOf(cwd);
    // In a turn, as two worktrees' may come at once and each writes it whole.
    await _turns.turn(repository, () => RuddrFolder.keepOutOfStatus(common));
    final path = '$repository/$folder/$name';
    if (await FileSystemEntity.type('$path/.git', followLinks: false) !=
        FileSystemEntityType.notFound) {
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
      if (await Directory(path).exists()) await _remove(cwd, name);
      await Directory('$repository/$folder').create(recursive: true);
      final added = await _turns.turn(
        repository,
        () => _git(repository, [
          'worktree',
          'add',
          '-q',
          '--no-checkout',
          '--detach',
          path,
          at,
        ]),
      );
      if (added.exitCode != 0) throw ReviewWorktreeException(_words(added));
      final failed = await _turns.layOut(
        repository,
        path,
        git: _git,
        starts: _starts,
        environment: environment,
      );
      if (failed != null) throw ReviewWorktreeException(_words(failed));
    }
    final threeWay = <String>[];
    final trees = <String>[];
    final remade = <RemadePatch?>[];
    if (patches.isEmpty) {
      return (path: path, threeWay: threeWay, trees: trees, remade: remade);
    }
    final indexFile =
        indexFileOf(path, environment: environment) ??
        (throw ReviewWorktreeException('$path is in no git repository'));
    for (final (nth, patch) in patches.indexed) {
      try {
        final applied = await applyPatch(
          (args, {index}) => _git(path, args, {'GIT_INDEX_FILE': ?index}),
          patch,
          index: indexFile,
          migrations: migrations,
          remakes: remakes.of(repository),
          generators: generators,
          under: patches.sublist(0, nth),
        );
        if (applied.threeWay) threeWay.add(patch);
        remade.add(applied.remade);
      } on PatchConflict catch (error) {
        throw ReviewWorktreeException.of(error, patch);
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
    return (path: path, threeWay: threeWay, trees: trees, remade: remade);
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
    final diff = await _starts.run(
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
    final read = await _starts.run(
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

  /// Keeps Ruddr's folder out of the status of [cwd]'s repository
  /// ([RuddrFolder.keepOutOfStatus]), as a try's report goes in it (S679).
  Future<void> keepOutOfStatus(String cwd) async =>
      RuddrFolder.keepOutOfStatus((await _repositoryOf(cwd)).common);

  /// Where unit [unit]'s review worktree is for [cwd]'s repository, made
  /// or not; [cwd] itself's `.ruddr/` for a folder in no repository.
  Future<String> pathOf(String cwd, String unit) async {
    String repository;
    try {
      repository = (await _repositoryOf(cwd)).repository;
    } on ReviewWorktreeException {
      repository = cwd;
    }
    return '$repository/$folder/${_reviewTreeOf(unit)}';
  }

  /// Removes unit [unit]'s review worktree of [cwd]'s repository, if any.
  Future<void> remove(String cwd, String unit) =>
      removeAt(cwd, _reviewTreeOf(unit), what: reviewOf([unit]));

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
      await _turns.turn(
        repository,
        () => _git(repository, ['worktree', 'prune']),
      );
    }
  }

  /// [cwd]'s repository, as [_repositoryOf] finds it, and the commit its
  /// HEAD is at, as [headOf] reads it, in one call of git (S312); null for
  /// a folder git can't read so, whose caller asks as before to say why.
  Future<({GitHome home, String head})?> homeWithHead(String cwd) async {
    String? head;
    final found = await _in(cwd, (cwd) async {
      final said = await _git(cwd, [...Repositories.asks, 'HEAD']);
      final lines = '${said.stdout}'.trim().split('\n');
      if (said.exitCode != 0) return null;
      head = lines.removeLast();
      return Repositories.read(lines.join('\n'));
    });
    return found == null ? null : (home: _homeOf(found), head: head!);
  }

  /// The repository [cwd] is in ([repositoryIn]), as [read] has git say it;
  /// null for none.
  Future<Repository?> _in(
    String cwd,
    Future<Repository?> Function(String cwd) read,
  ) => repositoryIn?.call(cwd, read: read) ?? read(cwd);

  static GitHome _homeOf(Repository found) => (
    repository: Directory(found.gitDir).parent.path,
    common: found.gitDir,
  );

  /// The top of the worktree [cwd] is in, and its repository, as
  /// [_repositoryOf] finds it.
  Future<({String top, GitHome home})> _standsIn(String cwd) async {
    final found =
        await treeOf(cwd) ??
        (throw ReviewWorktreeException('$cwd is in no git repository'));
    return (top: found.worktree, home: _homeOf(found));
  }

  /// The repository [cwd] is in and the top of its worktree there; null for a
  /// folder in none, or one that's gone, git not asked (S312).
  Future<Repository?> treeOf(String cwd) async =>
      await Directory(cwd).exists() ? _in(cwd, _repositories.saidOf) : null;

  /// The main repository of [cwd]: its common git folder's parent, also
  /// when [cwd] is in another of its worktrees. A folder that's gone is in
  /// none, git not asked (S312), as a land's row of a removed repository
  /// names one.
  Future<GitHome> _repositoryOf(String cwd) async =>
      (await _standsIn(cwd)).home;

  /// [run], a scratch index's work, once those before it in [cwd]'s
  /// repository ended (S599), counted in [cwd] as [what] from the call on.
  Future<T> _onScratch<T>(
    String cwd,
    FolderWorkView what,
    Future<T> Function() run,
  ) => work.run(
    cwd,
    what,
    () => _checks.run(
      WorktreeTurns.repositoryOf(cwd),
      () => _onceMore(cwd, run),
    ),
  );

  /// [run], work on the worktree [name] of [cwd]'s repository, once what
  /// was given before it on that one ended (S703), counted in [cwd] as
  /// [what] from the call on.
  Future<T> _onTree<T>(
    String cwd,
    String name,
    FolderWorkView what,
    Future<T> Function() run,
  ) => work.run(
    cwd,
    what,
    () => _trees.run(
      (WorktreeTurns.repositoryOf(cwd), name),
      () => _onceMore(cwd, run),
    ),
  );

  /// [run], in [cwd]'s repository, and once more when git failed it for a
  /// reason of its own, no patch's (S703): another git's worktree half made
  /// is whole by then ([WorktreeTurns.settled]).
  Future<T> _onceMore<T>(String cwd, Future<T> Function() run) async {
    try {
      return await run();
    } on ReviewWorktreeException catch (error) {
      if (error.patch != null) rethrow;
      await _turns.settled(cwd);
      return run();
    }
  }

  Future<ProcessResult> _git(
    String cwd,
    List<String> args, [
    Map<String, String> extra = const {},
  ]) => _starts.run(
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
