import 'dart:async';
import 'dart:io';

import '../generated/protocol.dart';
import '../projects/folder_work.dart';
import 'patch_apply.dart';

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
/// land's worktree, `land-<key>`, is made the same way at its branch's
/// tip, the patches applied to its index too (S80). Each patch applies
/// three-way (S298, [applyPatch]), so one whose lines only moved under it
/// applies, and only a real conflict doesn't.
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
  /// [at], each three-way ([applyPatch]), else why they don't, tried on a
  /// scratch index: nothing in [cwd] changes. It's counted as [what]: a
  /// unit's done, its review's, or a land's. Once they apply, [onApplied]
  /// is handed that index's path before it goes, to read what they change
  /// there (S243).
  Future<String?> check(
    String cwd,
    List<String> patches, {
    String at = 'HEAD',
    required FolderWorkView what,
    Future<void> Function(String index)? onApplied,
  }) => _locked(cwd, what, () async {
    final scratch = await Directory.systemTemp.createTemp('ruddr-check.');
    try {
      final index = {'GIT_INDEX_FILE': '${scratch.path}/index'};
      final read = await _git(cwd, ['read-tree', at], index);
      if (read.exitCode != 0) return _words(read);
      for (final patch in patches) {
        try {
          await applyPatch(
            (args) => _git(cwd, args, index),
            patch,
            cached: true,
          );
        } on PatchConflict catch (error) {
          return error.message;
        }
      }
      await onApplied?.call(index['GIT_INDEX_FILE']!);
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
    final (:path, threeWay: _) = await _prepare(
      cwd,
      'review-${unit.toLowerCase()}',
      head,
      patches,
    );
    return (path: path, head: head);
  });

  /// Where the worktree of the land whose key is [key] is, made or not, in
  /// [cwd]'s repository: `<repository>/.ruddr/land-<key>`, named by the
  /// land's key, never its units' or its row's id (S164), so what one land
  /// made is never another's. A land writes it before it's made
  /// ([prepareLand]), so a delete that comes meanwhile finds it.
  ///
  /// Throws [ReviewWorktreeException] for a folder in no repository.
  Future<String> landPathOf(String cwd, String key) async =>
      '${(await _repositoryOf(cwd)).repository}/$folder/${_landTree(key)}';

  /// The worktree land [key] of [units] checks and commits in (S80), at
  /// [landPathOf], made or reset detached at [at], with [patches] applied
  /// in order to its files and its index, so a commit there takes them
  /// alone. Returns its path, and those of [patches] that applied
  /// three-way, not as they stood (S298, [applyPatch]), in their order.
  ///
  /// Throws [ReviewWorktreeException] as [prepare] does.
  Future<({String path, List<String> threeWay})> prepareLand(
    String cwd,
    String key,
    List<String> units,
    String at,
    List<String> patches,
  ) => _locked(
    cwd,
    landOf(units),
    () => _prepare(cwd, _landTree(key), at, patches, index: true),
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
  }) => _locked(
    cwd,
    what,
    () async => (await _prepare(cwd, name, at, patches)).path,
  );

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
    var trees = false;
    await for (final entry in kept.list(followLinks: false)) {
      final name = entry.path.substring(entry.path.lastIndexOf('/') + 1);
      if (!gone(name)) continue;
      if (entry is Directory) {
        trees = true;
        await _removeTree(repository, entry.path);
      } else {
        await entry.delete();
      }
    }
    if (trees) await _git(repository, ['worktree', 'prune']);
  }

  /// Removes the worktree [path] of [repository]: by git, then what's left
  /// of it when git refused, as for one half made or locked (S177).
  Future<void> _removeTree(String repository, String path) async {
    await _git(repository, ['worktree', 'remove', '--force', path]);
    final left = Directory(path);
    if (await left.exists()) await left.delete(recursive: true);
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
  /// applied, so their changes read unstaged, new files untracked, as
  /// `git apply` alone left them before S298. Returns its path, and those
  /// of [patches] that applied three-way, in their order.
  Future<({String path, List<String> threeWay})> _prepare(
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
    final threeWay = <String>[];
    for (final patch in patches) {
      try {
        if (await applyPatch((args) => _git(path, args), patch)) {
          threeWay.add(patch);
        }
      } on PatchConflict catch (error) {
        throw ReviewWorktreeException(error.message);
      }
    }
    if (!index && patches.isNotEmpty) {
      final unstaged = await _git(path, ['reset', '-q']);
      if (unstaged.exitCode != 0) {
        throw ReviewWorktreeException(_words(unstaged));
      }
    }
    return (path: path, threeWay: threeWay);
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
    await _removeTree(repository, path);
    await _git(repository, ['worktree', 'prune']);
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
