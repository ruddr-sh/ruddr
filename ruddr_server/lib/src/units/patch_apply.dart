import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import '../git_runs.dart' show gitWords;
import '../reviews/review_diff.dart' show patchedFilesOf;
import '../word_list.dart';
import 'migration_remake.dart';
import 'part_paths.dart';
import 'team_settings.dart' show LandGenerator;

/// Runs git with the arguments it's given where a unit's patch applies:
/// its caller's folder, index and objects; with [index], that index file
/// in place of its caller's.
typedef PatchGit =
    Future<ProcessResult> Function(List<String> args, {String? index});

/// Why a unit's patch didn't apply (S298): the files it conflicts in, as
/// `a conflict in notes.txt`, else git's words; and those [files], from
/// the repository's top, or with git's words the files whose own changes
/// don't apply (S443).
final class PatchConflict implements Exception {
  const PatchConflict(
    this.message, {
    this.files = const [],
    this.unmade = false,
    this.output,
  }) : refused = true;

  /// Git's own failure as it applied a patch (S703), in its words.
  const PatchConflict.ofGit(this.message)
    : files = const [],
      unmade = false,
      output = null,
      refused = false;

  final String message;
  final List<String> files;

  /// Whether the patch was refused; false when git failed for a reason of
  /// its own, as an index another git holds or a full disk, which says
  /// nothing of the patch (S703).
  final bool refused;

  /// Whether its sources merge, and it's its migration (S496) or its
  /// generated code (S759) that couldn't be made again here.
  final bool unmade;

  /// What the tool that couldn't make its migration or its generated code
  /// again printed, whole (L540; [MigrationRemakeFolder.said]); null when
  /// none failed.
  final String? output;

  @override
  String toString() => message;
}

/// Applies [patch] through [there] (S298), to the index alone with
/// [cached], else to the files and the index: three-way, as git's
/// `--3way` does, from the blobs it names, which the members' worktrees
/// share with the repository. It merges first, so a patch whose lines
/// only moved under it applies, one whose context repeats elsewhere
/// lands where it was made or conflicts, never in a look-alike, and only
/// a real conflict doesn't apply. Returns whether it applied three-way:
/// the merge gave another tree than the patch applied as it stands, or
/// it doesn't apply as it stands at all, as when its lines moved or it
/// would have landed in a look-alike of them.
///
/// It applies exactly the patch's changes (S325): its merge is git's own
/// line merge ([_asWritten]), whatever merge driver your git config
/// defines, and never git's union, so a clean merge holds each line it
/// changes as written, in its place, and anything else is a conflict. A driver such as
/// mergiraf merges your own rebases still.
///
/// To the index alone, it touches nothing in the folder [there] runs in
/// (S812): git tries it in folders of its own ([_apart]), so that folder's
/// files and index stay as they were, whatever comes of it, and what
/// stands there, changed or missing, changes nothing of its answer.
///
/// [index] is the index file [there] applies it to. A copy of it from
/// before the patch, taken as a file, is what the patch applies to as it
/// stands, once it merged, and what one that doesn't apply puts back
/// (S312): no tree written before it, and nothing to read back between
/// the two applies.
///
/// A patch that conflicts in nothing but what's made from its sources, its
/// Serverpod server package's migration registry (S496) and the files that
/// [generators], its project's, write (S759), applies as [migrations] says,
/// with [remakes], its repository's folder for them: sorted, without them,
/// or its generated code and its migration made again over the tree its
/// sources give ([MigrationRemake]); one whose migration a person wrote SQL
/// in conflicts, saying so. Its [AppliedPatch.remade] says what was made of
/// it. One whose migration isn't the last there conflicts in that registry,
/// though git merges it (S769; [_misplacedOf]).
///
/// [under] is the patches applied there before it, in their order: the
/// migration its own follows may be one of theirs, which was made again
/// under another name as they applied (S719).
///
/// An empty file applies as nothing: a land's unit's patch, made again,
/// whose whole change a sibling's land made (S496), as a hand-in's never
/// is (`Units.done`). Any other text in which git reads no change is
/// refused, as before.
///
/// Throws [PatchConflict] when it doesn't apply: the files it conflicts
/// in, else git's words, a failure of git's own among them, told apart
/// ([PatchConflict.refused]). Its index, and applied to files and index, its
/// files too, are put back as they were before it, so nothing of it stays.
Future<AppliedPatch> applyPatch(
  PatchGit there,
  String patch, {
  required String index,
  bool cached = false,
  MigrationRemake migrations = MigrationRemake.none,
  MigrationRemakeFolder? remakes,
  List<LandGenerator> generators = const [],
  List<String> under = const [],
}) async {
  if (await File(patch).length() == 0) {
    return (threeWay: false, remade: null);
  }
  final into = cached ? '--cached' : '--index';
  final scratch = await Directory.systemTemp.createTemp('ruddr-apply.');
  try {
    final apart = await _apart(there, scratch.path);
    final git = cached ? apart : there;
    final exact = await _asWritten(git);
    final before = '${scratch.path}/index';
    await File(index).copy(before);
    final misplaced = await _misplacedOf(git, patch);
    final String merged;
    try {
      final applied = await git([...exact, 'apply', into, '--3way', patch]);
      if (applied.exitCode != 0) {
        final conflicts = await _unmerged(git);
        if (conflicts.isEmpty &&
            await _failedItself(
              git,
              applied,
              patch,
              before: before,
              scratch: scratch.path,
            )) {
          throw PatchConflict.ofGit(gitWords(applied));
        }
        throw PatchConflict(
          switch (conflicts) {
            [] => gitWords(applied),
            [final only] => 'a conflict in $only',
            _ => 'conflicts in ${wordList(conflicts)}',
          },
          files: conflicts.isEmpty
              ? await _refusing(apart, exact, patch, before, scratch.path)
              : conflicts,
        );
      }
      if (misplaced != null) throw misplaced;
      merged = await _treeOf(git);
    } on PatchConflict catch (conflict) {
      await _back(git, index, before, cached: cached);
      final remade = switch ((migrations, remakes)) {
        (MigrationRemake.none, _) || (_, null) => null,
        (_, final remakes?) => await _remadeOf(
          git,
          exact,
          patch,
          conflict,
          misplaced: misplaced,
          index: index,
          before: before,
          cached: cached,
          migrations: migrations,
          remakes: remakes,
          generators: generators,
          under: under,
          scratch: scratch.path,
        ),
      };
      if (remade == null) rethrow;
      return (threeWay: true, remade: remade);
    }
    // The tree the patch gives applied as it stands, its lines where its
    // context first matches, on the index from before it.
    final stood = await git([
      ...exact,
      'apply',
      '--cached',
      patch,
    ], index: before);
    if (stood.exitCode != 0) return (threeWay: true, remade: null);
    return (
      threeWay: await _treeOf(git, index: before) != merged,
      remade: null,
    );
  } finally {
    await scratch.delete(recursive: true);
  }
}

/// [git], each of its runs in a new, empty folder of [scratch], its work
/// tree, on the same repository and index (S812). Git's three-way apply
/// reads a file that a patch adds, and its index holds already, from its
/// work tree, even applied to the index alone (`--cached`): it writes there
/// one that's missing, and leaves it, and refuses the patch for one that
/// stands there otherwise than its index knows. In a folder of its own, it
/// has the index's, whatever stands in the one [git] runs in. And it hands
/// a merge driver, as [_asWritten]'s, its files in the folder it runs in.
///
/// Throws [PatchConflict] with git's words when it can't say whose
/// repository that is.
Future<PatchGit> _apart(PatchGit git, String scratch) async {
  final repository = await _gitDirOf(git);
  return (args, {index}) async {
    final tree = (await Directory(scratch).createTemp('tree.')).path;
    return _within(git, repository, tree)(args, index: index);
  };
}

/// [git], each of its runs in the folder [tree], its work tree, on
/// [repository] ([_gitDirOf]).
PatchGit _within(PatchGit git, String repository, String tree) =>
    (args, {index}) => git([
      ...['-C', tree, '--git-dir=$repository', '--work-tree=$tree'],
      ...args,
    ], index: index);

/// The folder of the repository [git] runs in, `.git` or a worktree's own.
///
/// Throws [PatchConflict] with git's words for none.
Future<String> _gitDirOf(PatchGit git) async {
  final found = await git(['rev-parse', '--absolute-git-dir']);
  if (found.exitCode != 0) throw PatchConflict.ofGit(gitWords(found));
  return '${found.stdout}'.trim();
}

/// Whether [applied], an apply of [patch] that failed, is a failure of
/// [git]'s own (S703), which says nothing of the patch. Git ends with 1 for
/// a patch it refuses by its lines, and with another both for what stopped
/// it, as an index another git holds, and for a patch it refuses by its
/// names ([_namesRefused], on [before], the index from before it, in
/// [scratch]) or can't read at all.
Future<bool> _failedItself(
  PatchGit git,
  ProcessResult applied,
  String patch, {
  required String before,
  required String scratch,
}) async =>
    applied.exitCode != 1 &&
    (await git(['apply', '--numstat', '-z', patch])).exitCode == 0 &&
    !await _namesRefused(git, patch, before: before, scratch: scratch);

/// Whether a git index can't hold a file at a path [patch] changes, beside
/// the rest of [before], the index the patch was to apply to (S703): a file
/// where that holds a folder, or in what it holds as a file, or a path git
/// takes for none, as one in `.git` or outside the repository. Git's own
/// index says so, asked for each path alone on a copy of [before] in
/// [scratch], the patch's own paths out of it first, as a file it moves or
/// deletes makes room: no worktree, no lock and no object is in it, which
/// could fail for a reason of its own.
Future<bool> _namesRefused(
  PatchGit git,
  String patch, {
  required String before,
  required String scratch,
}) async {
  final names = {
    ...await _namesIn(git, patch),
    ...await _namesIn(git, patch, reversed: true),
  };
  // An object's name of this repository's, whichever: the index takes it as
  // it is.
  final named = await git(['hash-object', '--', patch]);
  if (named.exitCode != 0) return false;
  final object = '${named.stdout}'.trim();
  final others = '$scratch/others';
  await File(before).copy(others);
  for (final name in names) {
    // Fails for a path git takes for none, which it holds nowhere.
    await git(['update-index', '--force-remove', '--', name], index: others);
  }
  final asked = '$scratch/asked';
  for (final name in names) {
    await File(others).copy(asked);
    final held = await git([
      'update-index',
      '--add',
      '--cacheinfo',
      '100644,$object,$name',
    ], index: asked);
    if (held.exitCode != 0) return true;
  }
  return false;
}

/// What [applyPatch] did: whether it applied three-way, not as it stood,
/// and what it made of its migration (S496) and its generated code (S759),
/// when it conflicted in nothing else.
typedef AppliedPatch = ({bool threeWay, RemadePatch? remade});

/// What [applyPatch] makes of [patch], as [migrations] says, when its
/// [conflict] is in nothing but its Serverpod server package's registry
/// (S496), which merged where its migration is only [misplaced] (S769), and
/// files that [generators] write (S759): [git]'s index, the file [index],
/// put back as it was before it, [before] its copy. Null for one that
/// conflicts anywhere else, or that does more under its `migrations/` than
/// add its own migrations, which conflicts as before.
///
/// Throws [PatchConflict] for a migration a person wrote SQL in, as its
/// verdict says, or a patch that can't be made again here, saying why, its
/// index and files put back.
Future<RemadePatch?> _remadeOf(
  PatchGit git,
  List<String> exact,
  String patch,
  PatchConflict conflict, {
  required PatchConflict? misplaced,
  required String index,
  required String before,
  required bool cached,
  required MigrationRemake migrations,
  required MigrationRemakeFolder remakes,
  required List<LandGenerator> generators,
  required List<String> under,
  required String scratch,
}) async {
  // The generators whose files it conflicts in, and those files.
  final running = [
    for (final each in generators)
      if (conflict.files.any((file) => partHas(each.paths, file))) each,
  ];
  bool isGenerated(String file) =>
      running.any((each) => partHas(each.paths, file));
  final generated = conflict.files.where(isGenerated).toList();
  final _OwnMigration? migration;
  switch ({
    ...conflict.files.where((file) => !isGenerated(file)),
    ...?misplaced?.files,
  }.toList()) {
    case [] when generated.isNotEmpty:
      migration = null;
    case [final registry]
        when registry.endsWith('migrations/${PatchMigration.registryName}'):
      migration = await _migrationOf(git, patch, registry, remakes);
      if (migration == null) return null;
    default:
      return null;
  }
  final own = migration?.own;
  final verdict = migration?.verdict;
  if (migration != null &&
      verdict != null &&
      verdict != MigrationRemakes.generated) {
    throw PatchConflict(
      _notMadeAgain(verdict, migration.follows),
      files: [migration.own.registry],
    );
  }
  final sorts = migrations == MigrationRemake.sort;
  await _applyLeaving(
    git,
    exact,
    patch,
    [
      if (own != null) _literally(own.registry),
      if (sorts)
        ...generated.map(_literally)
      else ...[
        if (own != null)
          for (final version in own.versions)
            '${_literally('${own.folder}$version')}/*',
        // Every file its generators write, those that merged too.
        for (final name in await _namesIn(git, patch))
          if (isGenerated(name)) _literally(name),
      ],
    ],
    conflict,
    into: cached ? '--cached' : '--index',
    index: index,
    before: before,
    cached: cached,
    scratch: scratch,
  );
  if (sorts) {
    return RemadePatch(
      made: false,
      generated: generated,
      migration: migration == null
          ? null
          : RemadeMigration(
              replaced: migration.own.versions,
              follows: migration.follows,
            ),
    );
  }
  final tree = await _treeOf(git);
  return remakes.locked(() async {
    try {
      return await _madeAgain(
        git,
        exact,
        patch,
        conflict,
        remakes,
        generators: running,
        generated: generated,
        migration: migration,
        under: under,
        tree: tree,
        before: before,
        cached: cached,
        scratch: scratch,
      );
    } on PatchConflict {
      await _back(git, index, before, cached: cached);
      rethrow;
    }
  });
}

/// The conflict of [patch] whose own migrations don't come last where it
/// applies, on [git]'s index from before it (S769): one is older by its
/// name, the order Serverpod reads them in, whatever a registry's lines
/// say, than the last there, as when a person merged it in there by hand.
/// A new database is made from the last one's definition, with nothing of
/// it. Its files are the registries of the server packages they're in; null
/// for a patch whose own all come last, or that adds none as [_ownOf] reads
/// them.
Future<PatchConflict?> _misplacedOf(PatchGit git, String patch) async {
  final text = utf8.decode(
    await File(patch).readAsBytes(),
    allowMalformed: true,
  );
  if (!text.contains(PatchMigration.registryName)) return null;
  final words = <String>[];
  final files = <String>[];
  for (final file in patchedFilesOf(text)) {
    final registry = file.to;
    if (registry == null ||
        !registry.endsWith('migrations/${PatchMigration.registryName}')) {
      continue;
    }
    final read = await _ownOf(git, patch, text, registry);
    if (read == null) continue;
    final (:own, :follows) = read;
    final misplaced = own.versions
        .where((version) => version.compareTo(follows) < 0)
        .firstOrNull;
    if (misplaced == null) continue;
    words.add(
      'its migration $misplaced comes before $follows, the last there',
    );
    files.add(registry);
  }
  return files.isEmpty ? null : PatchConflict(words.join(', '), files: files);
}

/// A patch's own migrations as they're made again (S496): what its files
/// say of them, the last migration of the tree they're made over, which
/// they follow, and the verdict kept for the patch, whose sha256 is [sha],
/// null for one not judged yet.
typedef _OwnMigration = ({
  PatchMigration own,
  String follows,
  String sha,
  String? verdict,
});

/// [patch]'s own migrations (S496) in the Serverpod server package whose
/// registry is at [registry] ([_ownOf]), with the verdict kept for it in
/// [remakes].
Future<_OwnMigration?> _migrationOf(
  PatchGit git,
  String patch,
  String registry,
  MigrationRemakeFolder remakes,
) async {
  final bytes = await File(patch).readAsBytes();
  final read = await _ownOf(
    git,
    patch,
    utf8.decode(bytes, allowMalformed: true),
    registry,
  );
  if (read == null) return null;
  final sha = sha256.convert(bytes).toString();
  return (
    own: read.own,
    follows: read.follows,
    sha: sha,
    verdict: await remakes.verdictOf(sha),
  );
}

/// [patch]'s own migrations, as its [text] says them, in the Serverpod
/// server package whose registry is at [registry], and the last migration
/// there, read on [git]'s index as it was before it; null for a patch that
/// does more under its `migrations/` than add them, or a package that's no
/// Serverpod server's.
Future<({PatchMigration own, String follows})?> _ownOf(
  PatchGit git,
  String patch,
  String text,
  String registry,
) async {
  final own = PatchMigration.of(text, registry);
  if (own == null) return null;
  // Each file git reads of it under its migrations' folder is one its
  // text says it adds there, or its registry.
  for (final name in await _namesIn(git, patch)) {
    if (name.startsWith(own.folder) &&
        name != registry &&
        !own.files.contains(name)) {
      return null;
    }
  }
  final prefix = own.package.isEmpty ? '' : '${own.package}/';
  // A Serverpod server package: its generator's settings, and its own
  // serverpod_cli, which makes its migrations.
  final config = await git([
    'cat-file',
    '-e',
    ':${prefix}config/generator.yaml',
  ]);
  final pubspec = await git(['cat-file', 'blob', ':${prefix}pubspec.yaml']);
  if (config.exitCode != 0 ||
      pubspec.exitCode != 0 ||
      !_namesServerpodCli('${pubspec.stdout}')) {
    return null;
  }
  final follows = await _lastIn(git, registry);
  return follows == null ? null : (own: own, follows: follows);
}

/// What's made from [patch]'s sources made again in [remakes] over [tree],
/// the tree [git]'s index holds now, [patch] applied there without it, and
/// added to that index, and with [cached] false to its files too: the tree
/// checked out in the folder's own, then
/// - its [migration]'s packages fetched and its migrations judged on their
///   own files, unless their verdict is known (S496);
/// - its [generators] run there, each file of theirs taken as they left it
///   (S759), where it conflicted in [generated];
/// - its migration made by the project's `create-migration`, over the
///   sources those generators read.
///
/// [before] is the index from before [patch], which its own migrations'
/// files are read on in [scratch]. The migration each of them follows is
/// looked for in the patches [under] it too
/// ([MigrationRemakeFolder.predecessorsOf]).
///
/// Throws [PatchConflict] for a migration that isn't the generator's
/// output, or a patch that can't be made again here, saying why;
/// [RemakeStopped] when the server's stop ended it.
Future<RemadePatch> _madeAgain(
  PatchGit git,
  List<String> exact,
  String patch,
  PatchConflict conflict,
  MigrationRemakeFolder remakes, {
  required List<LandGenerator> generators,
  required List<String> generated,
  required _OwnMigration? migration,
  required List<String> under,
  required String tree,
  required String before,
  required bool cached,
  required String scratch,
}) async {
  await _laidOut(
    git,
    remakes,
    tree,
    (why) => _cannot(
      conflict,
      remakes,
      migration == null ? _itsGenerated : _itsMigration,
      why,
    ),
  );
  if (migration != null) {
    await _judged(
      git,
      exact,
      patch,
      conflict,
      migration,
      remakes,
      under: under,
      before: before,
      scratch: scratch,
    );
  }
  for (final each in generators) {
    if (await remakes.generate(each) case final why?) {
      throw _cannot(conflict, remakes, _itsGenerated, why);
    }
  }
  if (generators.isNotEmpty) {
    await _takeGenerated(
      git,
      conflict,
      remakes,
      generators,
      tree: tree,
      cached: cached,
    );
  }
  return RemadePatch(
    made: true,
    generated: generated,
    migration: migration == null
        ? null
        : await _createdOver(
            git,
            conflict,
            migration,
            remakes,
            cached: cached,
          ),
  );
}

const _itsMigration = 'its migration';
const _itsGenerated = 'its generated code';

/// That [what] of a patch, whose [conflict] it is, can't be made again in
/// [remakes], and [why], with what the tool that failed there printed.
PatchConflict _cannot(
  PatchConflict conflict,
  MigrationRemakeFolder remakes,
  String what,
  String why,
) => PatchConflict(
  '${conflict.message}, and $what can\'t be made again here: $why',
  files: conflict.files,
  unmade: true,
  output: remakes.said,
);

/// Fetches the packages of [migration]'s server package in [remakes]' tree,
/// and, with no verdict kept for it, judges its migrations on their own
/// files, as [patch] holds them (S496), as [_madeAgain] says.
///
/// Throws [PatchConflict] for one that isn't the generator's output, or
/// can't be judged here, saying why.
Future<void> _judged(
  PatchGit git,
  List<String> exact,
  String patch,
  PatchConflict conflict,
  _OwnMigration migration,
  MigrationRemakeFolder remakes, {
  required List<String> under,
  required String before,
  required String scratch,
}) async {
  PatchConflict cannot(String why) =>
      _cannot(conflict, remakes, _itsMigration, why);
  final own = migration.own;
  if (await remakes.fetch(own.package) case final why?) {
    throw cannot(why);
  }
  if (migration.verdict != null) return;
  final mine = remakes.own;
  if (await Directory(mine).exists()) {
    await Directory(mine).delete(recursive: true);
  }
  final read = '$scratch/own';
  await File(before).copy(read);
  final applied = await git([
    ...exact,
    'apply',
    '--cached',
    for (final version in own.versions)
      '--include=${_literally('${own.folder}$version')}/*',
    patch,
  ], index: read);
  final written = applied.exitCode != 0
      ? applied
      : await git([
          'checkout-index',
          '-f',
          '--prefix=$mine/',
          '--',
          ...own.files,
        ], index: read);
  if (written.exitCode != 0) throw cannot(gitWords(written));
  final befores = {
    for (final (at, version) in own.versions.indexed)
      version: await remakes.predecessorsOf(own, at, under: under),
  };
  if (befores[own.versions.first]!.isEmpty) {
    final follows = own.predecessors.first;
    throw cannot(
      follows == null
          ? 'its registry\'s lines name no migration it follows'
          : 'the migration it follows, $follows, isn\'t in '
                'this tree, in a patch before it or in a land that made '
                'it again',
    );
  }
  String? failure;
  final verdict = await remakes.judge(
    own.package,
    befores: befores,
    failed: (why) => failure = why,
  );
  if (verdict == null) throw cannot(failure ?? 'it couldn\'t be judged');
  await remakes.keepVerdict(migration.sha, verdict);
  if (verdict != MigrationRemakes.generated) {
    throw PatchConflict(
      _notMadeAgain(verdict, migration.follows),
      files: conflict.files,
    );
  }
}

/// Takes what [generators] left in [remakes]' tree, checked out as [tree],
/// of the files they write, into [git]'s index (S759), and with [cached]
/// false into its files too: each one they changed or added as they wrote
/// it, and each one they deleted gone. What git ignores there stays there.
///
/// Throws [PatchConflict] with git's words when it can't.
Future<void> _takeGenerated(
  PatchGit git,
  PatchConflict conflict,
  MigrationRemakeFolder remakes,
  List<LandGenerator> generators, {
  required String tree,
  required bool cached,
}) async {
  Future<String> run(List<String> args, {String? index}) async {
    final ran = await git(args, index: index);
    if (ran.exitCode == 0) return '${ran.stdout}';
    throw _cannot(conflict, remakes, _itsGenerated, gitWords(ran));
  }

  final at = ['--work-tree=${remakes.tree}'];
  await run([...at, 'add', '-A'], index: remakes.treeIndex);
  final changed = await run([
    ...at,
    'diff-index',
    '--cached',
    '--raw',
    '--no-abbrev',
    '--no-renames',
    '-z',
    tree,
  ], index: remakes.treeIndex);
  final written = <String, String>{};
  final gone = <String>[];
  // Each `:<mode> <mode> <object> <object> <state>`, then its path.
  final told = changed.split('\u0000');
  for (var each = 0; each + 1 < told.length; each += 2) {
    final path = told[each + 1];
    if (!generators.any((generator) => partHas(generator.paths, path))) {
      continue;
    }
    final [_, mode, _, object, state] = told[each].split(' ');
    if (state == 'D') {
      gone.add(path);
    } else {
      written[path] = '$mode,$object';
    }
  }
  if (gone.isNotEmpty) {
    await run([
      '--literal-pathspecs',
      'rm',
      '-qf',
      if (cached) '--cached',
      '--',
      ...gone,
    ]);
  }
  if (written.isEmpty) return;
  await run([
    'update-index',
    '--add',
    for (final MapEntry(key: path, value: entry) in written.entries) ...[
      '--cacheinfo',
      '$entry,$path',
    ],
  ]);
  // With their times, as a migration's files ([_createdOver]).
  if (!cached) {
    await run(['checkout-index', '-f', '-u', '--', ...written.keys]);
  }
}

/// [migration] made again in [remakes]' tree by the project's
/// `create-migration` (S496), and added to [git]'s index, and with [cached]
/// false to its files too.
///
/// Throws [PatchConflict] for one that can't be made here, saying why.
Future<RemadeMigration> _createdOver(
  PatchGit git,
  PatchConflict conflict,
  _OwnMigration migration,
  MigrationRemakeFolder remakes, {
  required bool cached,
}) async {
  PatchConflict cannot(String why) =>
      _cannot(conflict, remakes, _itsMigration, why);
  final own = migration.own;
  final (:made, :paths) = await _created(remakes, own, cannot);
  for (final path in paths) {
    await _added(git, '${remakes.tree}/$path', path, cannot);
  }
  if (!cached) {
    // Its files' times noted in the index as they're written (`-u`), so a
    // later patch of the same land that changes one of them applies: an
    // entry added by its object alone holds none, and git's apply to the
    // index refuses its file as one that "does not match index" (S620).
    final written = await git(['checkout-index', '-f', '-u', '--', ...paths]);
    if (written.exitCode != 0) throw cannot(gitWords(written));
  }
  return RemadeMigration(
    replaced: own.versions,
    follows: migration.follows,
    version: made.isEmpty ? null : made.last,
  );
}

/// Checks [tree] out in [remakes]' own, to make a patch's generated files
/// over it.
///
/// Throws what [cannot] makes of why not.
Future<void> _laidOut(
  PatchGit git,
  MigrationRemakeFolder remakes,
  String tree,
  PatchConflict Function(String why) cannot,
) async {
  final checkout = remakes.tree;
  await Directory(checkout).create(recursive: true);
  final at = ['--work-tree=$checkout'];
  for (final args in [
    [...at, 'read-tree', '-u', '--reset', tree],
    [...at, 'clean', '-fdq'],
  ]) {
    final moved = await git(args, index: remakes.treeIndex);
    if (moved.exitCode != 0) throw cannot(gitWords(moved));
  }
}

/// Makes the migration of [own]'s server package, its packages fetched, over
/// the tree laid out in [remakes] ([_laidOut]), by the project's
/// `create-migration`: the names of what it [made], none when it found
/// nothing to make, and the [paths], from the top, of its registry and of
/// each file it wrote.
///
/// Throws what [cannot] makes of why not.
Future<({List<String> made, List<String> paths})> _created(
  MigrationRemakeFolder remakes,
  PatchMigration own,
  PatchConflict Function(String why) cannot,
) async {
  final checkout = remakes.tree;
  final registry = File('$checkout/${own.registry}');
  final listed = await registry.readAsLines();
  if (await remakes.create(own.package) case final why?) throw cannot(why);
  final made = [
    for (final line in await registry.readAsLines())
      if (!listed.contains(line) && line.trim().isNotEmpty) line.trim(),
  ];
  return (
    made: made,
    paths: [
      own.registry,
      for (final version in made)
        for (final file in await Directory(
          '$checkout/${own.folder}$version',
        ).list(recursive: true).where((entry) => entry is File).toList())
          file.path.substring(checkout.length + 1),
    ],
  );
}

/// Adds the file [from] to [git]'s index as [path].
///
/// Throws what [cannot] makes of why not.
Future<void> _added(
  PatchGit git,
  String from,
  String path,
  PatchConflict Function(String why) cannot,
) async {
  final hashed = await git(['hash-object', '-w', '--', from]);
  if (hashed.exitCode != 0) throw cannot(gitWords(hashed));
  final added = await git([
    'update-index',
    '--add',
    '--cacheinfo',
    '100644,${'${hashed.stdout}'.trim()},$path',
  ]);
  if (added.exitCode != 0) throw cannot(gitWords(added));
}

/// Null when the migration [own], which [tree] adds over the commit [from],
/// is the one the project's own generator makes there (S806), as a land makes
/// a migration again ([MigrationRemake.remake]): over [tree], its package's
/// migrations as [from] has them, `create-migration` gives [tree] itself, but
/// for the migration's name. So nothing in it, in its SQL, its definitions or
/// its registry, is anybody's own. Else what it is instead. Through [git], on
/// the index file it's given, in [remakes], which keeps the verdict;
/// [scratch] is a folder of its caller's.
///
/// Throws [PatchConflict] for one that can't be made here, saying why, or
/// for git's own failure; [RemakeStopped] when the server's stop ended it.
Future<String?> generatedApart(
  PatchGit git,
  PatchMigration own, {
  required String from,
  required String tree,
  required MigrationRemakeFolder remakes,
  required String scratch,
}) async {
  PatchConflict cannot(String why) => PatchConflict(
    'its migration can\'t be made again here: $why',
    output: remakes.said,
  );
  final version = own.versions.singleOrNull;
  if (version == null) {
    return 'it adds ${own.versions.length} migrations, where the generator '
        'makes one';
  }
  final key = sha256.convert(utf8.encode('$from $tree')).toString();
  final verdict = await remakes.verdictOf(key);
  if (verdict == MigrationRemakes.generated) return null;
  if (verdict != null) return verdict;
  final folder = own.folder.substring(0, own.folder.length - 1);
  for (final args in [
    ['read-tree', tree],
    ['--literal-pathspecs', 'rm', '-rfq', '--cached', '--', folder],
    ['read-tree', '--prefix=$folder/', '$from:$folder'],
  ]) {
    final ran = await git(args);
    if (ran.exitCode != 0) throw PatchConflict.ofGit(gitWords(ran));
  }
  final without = await _treeOf(git);
  return remakes.locked(() async {
    await _laidOut(git, remakes, without, cannot);
    if (await remakes.fetch(own.package) case final why?) throw cannot(why);
    final (:made, :paths) = await _created(remakes, own, cannot);
    if (made.singleOrNull case final again?) {
      final named = File('$scratch/named');
      for (final path in paths) {
        final text = await File('${remakes.tree}/$path').readAsString();
        await named.writeAsString(text.replaceAll(again, version));
        await _added(
          git,
          named.path,
          path.replaceAll(again, version),
          cannot,
        );
      }
    }
    final same = await _treeOf(git) == tree;
    final said = same
        ? MigrationRemakes.generated
        : 'its migration $version isn\'t what the project\'s generator makes '
              'there';
    await remakes.keepVerdict(key, said);
    return same ? null : said;
  });
}

/// Applies [patch] three-way through [git], [into] its index, or its
/// files too, without the files [leaving] matches (S496); its index, the
/// file [index], and files put back as [before] held them, and
/// [conflict] thrown, when it doesn't apply so; or git's own failure
/// (S703).
Future<void> _applyLeaving(
  PatchGit git,
  List<String> exact,
  String patch,
  List<String> leaving,
  PatchConflict conflict, {
  required String into,
  required String index,
  required String before,
  required bool cached,
  required String scratch,
}) async {
  final applied = await git([
    ...exact,
    'apply',
    into,
    '--3way',
    for (final path in leaving) '--exclude=$path',
    patch,
  ]);
  if (applied.exitCode == 0) return;
  final itself = await _failedItself(
    git,
    applied,
    patch,
    before: before,
    scratch: scratch,
  );
  await _back(git, index, before, cached: cached);
  throw itself ? PatchConflict.ofGit(gitWords(applied)) : conflict;
}

/// Why a patch's migration isn't made again over [follows] (S496): its
/// [verdict], that its migration holds SQL the generator doesn't make,
/// and that.
String _notMadeAgain(String verdict, String follows) =>
    '$verdict, so it isn\'t made again over $follows';

/// Whether [pubspec]'s text names `serverpod_cli` among its dependencies
/// or its dev dependencies (S496).
bool _namesServerpodCli(String pubspec) {
  try {
    final yaml = loadYaml(pubspec);
    if (yaml is! Map) return false;
    return [yaml['dependencies'], yaml['dev_dependencies']].any(
      (each) => each is Map && each.containsKey('serverpod_cli'),
    );
  } on Object {
    return false;
  }
}

/// The last migration [registry], from the top, names in [git]'s index
/// (S496): the last by its name, as Serverpod orders them, whatever the
/// order of its lines (S769); null for none.
Future<String?> _lastIn(PatchGit git, String registry) async {
  final read = await git(['cat-file', 'blob', ':$registry']);
  if (read.exitCode != 0) return null;
  final lines = [
    for (final line in '${read.stdout}'.split('\n'))
      if (line.trim().isNotEmpty && !line.trim().startsWith('#')) line.trim(),
  ]..sort();
  return lines.lastOrNull;
}

/// The tree [head] squashed onto [onto] leaves, commits of [there]'s
/// repository (S670), as GitHub squashes a pull request ([carriedTree]); null
/// when they conflict.
///
/// Throws [PatchConflict] with git's words when it can't be read.
Future<String?> squashedTree(PatchGit there, String onto, String head) async {
  final (:tree, :conflicts) = await carriedTree(there, onto, head);
  return conflicts == null ? tree : null;
}

/// The tree [head] leaves carried onto [onto], commits of [there]'s
/// repository: its changes from where the two meet, merged by git's own line
/// merge ([_asWritten]), as no driver of this machine's runs there; and the
/// files they conflict in, which it holds with git's marks, null when they
/// don't. It touches nothing in the folder [there] runs in (S812): git writes
/// what it hands a driver in the folder it runs in, so it runs in one of its
/// own, which holds the attributes files of [onto] alone, as this merge reads
/// what they say of a file, such as `-merge`, from its work tree and never from
/// its commits.
///
/// Throws [PatchConflict] with git's words when it can't be read.
Future<({String tree, List<String>? conflicts})> carriedTree(
  PatchGit there,
  String onto,
  String head,
) async {
  final scratch = await Directory.systemTemp.createTemp('ruddr-squash.');
  try {
    final tree = '${scratch.path}/tree';
    await Directory(tree).create();
    final git = _within(there, await _gitDirOf(there), tree);
    final index = '${scratch.path}/index';
    Future<String> read(List<String> args) async {
      final ran = await git(args, index: index);
      if (ran.exitCode != 0) throw PatchConflict.ofGit(gitWords(ran));
      return '${ran.stdout}';
    }

    await read(['read-tree', onto]);
    final attributes = [
      for (final path in (await read(['ls-files', '-z'])).split('\x00'))
        if (path.split('/').last == '.gitattributes') path,
    ];
    if (attributes.isNotEmpty) {
      await read(['checkout-index', '-f', '--', ...attributes]);
    }
    final merged = await git([
      ...await _asWritten(git),
      'merge-tree',
      '--write-tree',
      '--no-messages',
      '--name-only',
      '-z',
      onto,
      head,
    ]);
    // 1 is a merge that conflicts, its tree written with its markers.
    if (merged.exitCode > 1 || merged.exitCode < 0) {
      throw PatchConflict.ofGit(gitWords(merged));
    }
    final [written, ...conflicts] = '${merged.stdout}'.split('\x00');
    return (
      tree: written,
      conflicts: merged.exitCode == 0
          ? null
          : [
              for (final path in conflicts)
                if (path.isNotEmpty) path,
            ],
    );
  } finally {
    await scratch.delete(recursive: true);
  }
}

/// What [git] applies a patch with so it applies exactly its changes
/// (S325), before its command: git's own line merge, `git merge-file`,
/// in place of each merge driver its config defines, so no program
/// merges it otherwise, as mergiraf once left out a line of L317's while
/// it said it merged cleanly, and in place of git's own `union`, which
/// keeps both sides of a conflict, wherever a project's attributes or
/// `merge.default` name it; and the patch's added lines as written,
/// never whitespace fixed, as `apply.whitespace` can. Git's `binary`, a
/// file's `-merge`, conflicts as it does.
///
/// Throws [PatchConflict] with git's words when its config can't be read.
Future<List<String>> _asWritten(PatchGit git) async {
  final listed = await git([
    'config',
    '--name-only',
    '--get-regexp',
    r'^merge\..+\.driver$',
  ]);
  // 1 is git's "none set".
  if (listed.exitCode > 1) throw PatchConflict.ofGit(gitWords(listed));
  final drivers = {
    for (final key in '${listed.stdout}'.split('\n'))
      if (key.trim().isNotEmpty) key.trim(),
    // Git looks a driver's name up in its config before its own, so a
    // `union` the config defines is the one it runs.
    'merge.union.driver',
  };
  return [
    for (final key in drivers) ...['-c', '$key=$_gitMerge'],
    ...['-c', 'apply.whitespace=nowarn'],
  ];
}

/// Git's own merge of a file as a merge driver runs it: the result in
/// `%A`, conflicts marked at `%L`'s size, its exit the conflicts' count.
const _gitMerge = 'git merge-file -q --marker-size=%L %A %O %B';

/// The tree [git]'s index holds now, written, or the index file [index]'s.
///
/// Throws [PatchConflict] with git's words when it can't be written.
Future<String> _treeOf(PatchGit git, {String? index}) async {
  final tree = await git(['write-tree'], index: index);
  if (tree.exitCode != 0) throw PatchConflict.ofGit(gitWords(tree));
  return '${tree.stdout}'.trim();
}

/// Puts [git]'s index, the file [index], back as [before], its copy from
/// before the patch; with no [cached], its files too, to that copy's
/// tree, a file the patch added gone.
///
/// Throws [PatchConflict] with git's words when it can't.
Future<void> _back(
  PatchGit git,
  String index,
  String before, {
  required bool cached,
}) async {
  if (cached) {
    await File(before).copy(index);
    return;
  }
  final back = await git([
    'read-tree',
    '-u',
    '--reset',
    await _treeOf(git, index: before),
  ]);
  if (back.exitCode != 0) throw PatchConflict.ofGit(gitWords(back));
}

/// The files of [patch] whose own changes don't apply (S443), for git's
/// words that name no file unmerged, as when a file it changes is gone:
/// each file's changes applied alone, three-way, with [exact] as the
/// patch was ([_asWritten]), on a copy of [before], the index from before
/// it, in [scratch], [git] run apart ([_apart]); a rename's or a copy's
/// both paths, its old one first. Git stops a patch at the first file its
/// index can't take and says so in words alone, so each file is tried by
/// git's own apply, never read from its words.
Future<List<String>> _refusing(
  PatchGit git,
  List<String> exact,
  String patch,
  String before,
  String scratch,
) async {
  final names = await _namesIn(git, patch);
  // Reversed, a rename's or a copy's file goes under its old path, and
  // git lists the files last first, as a reverse undoes them in turn.
  final reversed = (await _namesIn(
    git,
    patch,
    reversed: true,
  )).reversed.toList();
  final tried = '$scratch/tried';
  final refusing = <String>[];
  for (var at = 0; at < names.length; at++) {
    final name = names[at];
    await File(before).copy(tried);
    final alone = await git([
      ...exact,
      'apply',
      '--cached',
      '--3way',
      '--include=${_literally(name)}',
      patch,
    ], index: tried);
    if (alone.exitCode == 0) continue;
    final old = reversed.length == names.length ? reversed[at] : name;
    for (final path in [old, name]) {
      if (!refusing.contains(path)) refusing.add(path);
    }
  }
  return refusing;
}

/// The path of each file [patch] changes, in its order, as git's include
/// matches it: its new one, or a deleted file's old one; [reversed], the
/// patch's reverse's. None when git can't read it.
Future<List<String>> _namesIn(
  PatchGit git,
  String patch, {
  bool reversed = false,
}) async {
  final listed = await git([
    'apply',
    '--numstat',
    '-z',
    if (reversed) '-R',
    patch,
  ]);
  if (listed.exitCode != 0) return const [];
  return [
    // Each `<added>\t<deleted>\t<path>`, the path as it stands.
    for (final entry in '${listed.stdout}'.split('\u0000'))
      if (entry.split('\t') case [_, _, ...final path] when path.isNotEmpty)
        path.join('\t'),
  ];
}

/// [path] as a pattern of git's that matches it alone: its wildcards and
/// backslashes escaped.
String _literally(String path) =>
    path.replaceAllMapped(RegExp(r'[\\*?\[\]]'), (found) => '\\${found[0]}');

/// The paths [git]'s index holds unmerged, each once, in its order.
Future<List<String>> _unmerged(PatchGit git) async {
  final listed = await git(['ls-files', '--unmerged', '-z']);
  if (listed.exitCode != 0) return const [];
  final paths = <String>[];
  for (final entry in '${listed.stdout}'.split('\u0000')) {
    final tab = entry.indexOf('\t');
    if (tab < 0) continue;
    final path = entry.substring(tab + 1);
    if (!paths.contains(path)) paths.add(path);
  }
  return paths;
}
