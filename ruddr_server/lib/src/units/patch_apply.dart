import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import 'migration_remake.dart';
import 'word_list.dart';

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
  const PatchConflict(this.message, {this.files = const [], this.output})
    : refused = true;

  /// Git's own failure as it applied a patch (S703), in its words.
  const PatchConflict.ofGit(this.message)
    : files = const [],
      output = null,
      refused = false;

  final String message;
  final List<String> files;

  /// Whether the patch was refused; false when git failed for a reason of
  /// its own, as an index another git holds or a full disk, which says
  /// nothing of the patch (S703).
  final bool refused;

  /// What the tool that couldn't make its migration again printed, whole
  /// (L540; [MigrationRemakeFolder.said]); null when none failed.
  final String? output;

  @override
  String toString() => message;
}

/// Applies [patch] through [git] (S298), to the index alone with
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
/// [index] is the index file [git] applies it to. A copy of it from
/// before the patch, taken as a file, is what the patch applies to as it
/// stands, once it merged, and what one that doesn't apply puts back
/// (S312): no tree written before it, and nothing to read back between
/// the two applies.
///
/// A patch whose one conflict is its Serverpod server package's
/// migration registry (S496) applies as [migrations] says, with
/// [remakes], its repository's folder for them: sorted, without its
/// registry, or its migration made again over the tree it applies to
/// ([MigrationRemake]); one whose migration a
/// person wrote SQL in conflicts, saying so. Its [AppliedPatch.migration]
/// says what was made of it.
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
  PatchGit git,
  String patch, {
  required String index,
  bool cached = false,
  MigrationRemake migrations = MigrationRemake.none,
  MigrationRemakeFolder? remakes,
  List<String> under = const [],
}) async {
  if (await File(patch).length() == 0) {
    return (threeWay: false, migration: null);
  }
  final into = cached ? '--cached' : '--index';
  final exact = await _asWritten(git);
  final scratch = await Directory.systemTemp.createTemp('ruddr-apply.');
  try {
    final before = '${scratch.path}/index';
    await File(index).copy(before);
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
          throw PatchConflict.ofGit(_words(applied));
        }
        throw PatchConflict(
          switch (conflicts) {
            [] => _words(applied),
            [final only] => 'a conflict in $only',
            _ => 'conflicts in ${wordList(conflicts)}',
          },
          files: conflicts.isEmpty
              ? await _refusing(git, exact, patch, before, scratch.path)
              : conflicts,
        );
      }
      merged = await _treeOf(git);
    } on PatchConflict catch (conflict) {
      await _back(git, index, before, cached: cached);
      final migration = switch ((migrations, remakes)) {
        (MigrationRemake.none, _) || (_, null) => null,
        (_, final remakes?) => await _migrationOf(
          git,
          exact,
          patch,
          conflict,
          index: index,
          before: before,
          cached: cached,
          migrations: migrations,
          remakes: remakes,
          under: under,
          scratch: scratch.path,
        ),
      };
      if (migration == null) rethrow;
      return (threeWay: true, migration: migration);
    }
    // The tree the patch gives applied as it stands, its lines where its
    // context first matches, on the index from before it.
    final stood = await git([
      ...exact,
      'apply',
      '--cached',
      patch,
    ], index: before);
    if (stood.exitCode != 0) return (threeWay: true, migration: null);
    return (
      threeWay: await _treeOf(git, index: before) != merged,
      migration: null,
    );
  } finally {
    await scratch.delete(recursive: true);
  }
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
/// and what it made of its migration, when its registry was its one
/// conflict (S496).
typedef AppliedPatch = ({bool threeWay, RemadeMigration? migration});

/// What [applyPatch] makes of [patch]'s migration as [migrations] says
/// (S496), [conflict] its conflict, [git]'s index, the file [index], put
/// back as it was before it, [before] its copy: null for a conflict that
/// isn't its Serverpod server package's registry alone, or a patch that
/// does more under its `migrations/` than add its own migrations, which
/// conflicts as before.
///
/// Throws [PatchConflict] for a migration a person wrote SQL in, as its
/// verdict says, or one that can't be made again here, saying why, its
/// index and files put back.
Future<RemadeMigration?> _migrationOf(
  PatchGit git,
  List<String> exact,
  String patch,
  PatchConflict conflict, {
  required String index,
  required String before,
  required bool cached,
  required MigrationRemake migrations,
  required MigrationRemakeFolder remakes,
  required List<String> under,
  required String scratch,
}) async {
  final registry = switch (conflict.files) {
    [final only]
        when only.endsWith('migrations/${PatchMigration.registryName}') =>
      only,
    _ => null,
  };
  if (registry == null) return null;
  final bytes = await File(patch).readAsBytes();
  final own = PatchMigration.of(
    utf8.decode(bytes, allowMalformed: true),
    registry,
  );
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
  if (follows == null) return null;
  final sha = sha256.convert(bytes).toString();
  final verdict = await remakes.verdictOf(sha);
  if (verdict != null && verdict != MigrationRemakes.generated) {
    throw PatchConflict(_notMadeAgain(verdict, follows), files: [registry]);
  }
  final into = cached ? '--cached' : '--index';
  if (migrations == MigrationRemake.sort) {
    await _applyLeaving(
      git,
      exact,
      patch,
      [_literally(registry)],
      conflict,
      into: into,
      index: index,
      before: before,
      cached: cached,
      scratch: scratch,
    );
    return RemadeMigration(
      replaced: own.versions,
      follows: follows,
      made: false,
    );
  }
  await _applyLeaving(
    git,
    exact,
    patch,
    [
      _literally(registry),
      for (final version in own.versions)
        '${_literally('${own.folder}$version')}/*',
    ],
    conflict,
    into: into,
    index: index,
    before: before,
    cached: cached,
    scratch: scratch,
  );
  final tree = await _treeOf(git);
  return remakes.locked(() async {
    try {
      return await _madeAgain(
        git,
        exact,
        patch,
        conflict,
        own,
        remakes,
        under: under,
        tree: tree,
        sha: sha,
        known: verdict != null,
        follows: follows,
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

/// [own], [patch]'s migrations, made again in [remakes] over [tree], the
/// tree [git]'s index holds now, [patch] applied there without them, and
/// added to that index, and with [cached] false to its files too (S496):
/// the tree checked out in the folder's own, its packages fetched, its
/// migrations judged on their own files unless their verdict is [known],
/// and the project's `create-migration` run there. [before] is the index
/// from before [patch], which its own migrations' files are read on in
/// [scratch]. The migration its first follows is looked for in the
/// patches [under] it too ([MigrationRemakeFolder.predecessorOf]).
///
/// Throws [PatchConflict] for one that isn't the generator's output, or
/// can't be made here, saying why; [RemakeStopped] when the server's stop
/// ended it.
Future<RemadeMigration> _madeAgain(
  PatchGit git,
  List<String> exact,
  String patch,
  PatchConflict conflict,
  PatchMigration own,
  MigrationRemakeFolder remakes, {
  required List<String> under,
  required String tree,
  required String sha,
  required bool known,
  required String follows,
  required String before,
  required bool cached,
  required String scratch,
}) async {
  PatchConflict cannot(String why) => PatchConflict(
    '${conflict.message}, and its migration can\'t be made again here: $why',
    files: conflict.files,
    output: remakes.said,
  );
  final checkout = remakes.tree;
  await Directory(checkout).create(recursive: true);
  final at = ['--work-tree=$checkout'];
  for (final args in [
    [...at, 'read-tree', '-u', '--reset', tree],
    [...at, 'clean', '-fdq'],
  ]) {
    final moved = await git(args, index: remakes.treeIndex);
    if (moved.exitCode != 0) throw cannot(_words(moved));
  }
  if (await remakes.fetch(own.package) case final why?) {
    throw cannot(why);
  }
  if (!known) {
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
    if (written.exitCode != 0) throw cannot(_words(written));
    final predecessor =
        await remakes.predecessorOf(own, under: under) ??
        (throw cannot(
          own.predecessor == null
              ? 'its registry\'s lines name no migration it follows'
              : 'the migration it follows, ${own.predecessor}, isn\'t in '
                    'this tree, in a patch before it or in a land that made '
                    'it again',
        ));
    String? failure;
    final verdict = await remakes.judge(
      own.package,
      versions: own.versions,
      before: predecessor,
      failed: (why) => failure = why,
    );
    if (verdict == null) throw cannot(failure ?? 'it couldn\'t be judged');
    await remakes.keepVerdict(sha, verdict);
    if (verdict != MigrationRemakes.generated) {
      throw PatchConflict(
        _notMadeAgain(verdict, follows),
        files: conflict.files,
      );
    }
  }
  final registry = File('$checkout/${own.registry}');
  final listed = await registry.readAsLines();
  if (await remakes.create(own.package) case final why?) {
    throw cannot(why);
  }
  final made = [
    for (final line in await registry.readAsLines())
      if (!listed.contains(line) && line.trim().isNotEmpty) line.trim(),
  ];
  final paths = [
    own.registry,
    for (final version in made)
      for (final file in await Directory(
        '$checkout/${own.folder}$version',
      ).list(recursive: true).where((entry) => entry is File).toList())
        file.path.substring(checkout.length + 1),
  ];
  for (final path in paths) {
    final hashed = await git(['hash-object', '-w', '--', '$checkout/$path']);
    if (hashed.exitCode != 0) throw cannot(_words(hashed));
    final added = await git([
      'update-index',
      '--add',
      '--cacheinfo',
      '100644,${'${hashed.stdout}'.trim()},$path',
    ]);
    if (added.exitCode != 0) throw cannot(_words(added));
  }
  if (!cached) {
    // Its files' times noted in the index as they're written (`-u`), so a
    // later patch of the same land that changes one of them applies: an
    // entry added by its object alone holds none, and git's apply to the
    // index refuses its file as one that "does not match index" (S620).
    final written = await git(['checkout-index', '-f', '-u', '--', ...paths]);
    if (written.exitCode != 0) throw cannot(_words(written));
  }
  return RemadeMigration(
    replaced: own.versions,
    follows: follows,
    made: true,
    version: made.isEmpty ? null : made.last,
  );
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
  throw itself ? PatchConflict.ofGit(_words(applied)) : conflict;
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
/// (S496): its last line that's no comment; null for none.
Future<String?> _lastIn(PatchGit git, String registry) async {
  final read = await git(['cat-file', 'blob', ':$registry']);
  if (read.exitCode != 0) return null;
  final lines = [
    for (final line in '${read.stdout}'.split('\n'))
      if (line.trim().isNotEmpty && !line.trim().startsWith('#')) line.trim(),
  ];
  return lines.lastOrNull;
}

/// The tree [head] squashed onto [onto] leaves, commits of [git]'s
/// repository (S670), as GitHub squashes a pull request: its changes from
/// where the two meet, merged by git's own line merge ([_asWritten]), as no
/// driver of this machine's runs there; null when they conflict.
///
/// Throws [PatchConflict] with git's words when it can't be read.
Future<String?> squashedTree(PatchGit git, String onto, String head) async {
  final merged = await git([
    ...await _asWritten(git),
    'merge-tree',
    '--write-tree',
    '--no-messages',
    onto,
    head,
  ]);
  // 1 is a merge that conflicts, its tree written with its markers.
  if (merged.exitCode == 1) return null;
  if (merged.exitCode != 0) throw PatchConflict.ofGit(_words(merged));
  return '${merged.stdout}'.split('\n').first.trim();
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
  if (listed.exitCode > 1) throw PatchConflict.ofGit(_words(listed));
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
  if (tree.exitCode != 0) throw PatchConflict.ofGit(_words(tree));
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
  if (back.exitCode != 0) throw PatchConflict.ofGit(_words(back));
}

/// The files of [patch] whose own changes don't apply (S443), for git's
/// words that name no file unmerged, as when a file it changes is gone:
/// each file's changes applied alone, three-way, with [exact] as the
/// patch was ([_asWritten]), on a copy of [before], the index from before
/// it, in [scratch]; a rename's or a copy's both paths, its old one
/// first. Git stops a patch at the first file its index can't take and
/// says so in words alone, so each file is tried by git's own apply,
/// never read from its words.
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

String _words(ProcessResult result) {
  final words = '${result.stderr}'.trim();
  return words.isEmpty ? '${result.stdout}'.trim() : words;
}
