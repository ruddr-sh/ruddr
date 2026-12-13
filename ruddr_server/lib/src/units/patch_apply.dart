import 'dart:io';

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
  const PatchConflict(this.message, {this.files = const []});

  final String message;
  final List<String> files;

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
/// Throws [PatchConflict] when it doesn't apply: the files it conflicts
/// in, else git's words. Its index, and applied to files and index, its
/// files too, are put back as they were before it, so nothing of it stays.
Future<bool> applyPatch(
  PatchGit git,
  String patch, {
  required String index,
  bool cached = false,
}) async {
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
    } on PatchConflict {
      await _back(git, index, before, cached: cached);
      rethrow;
    }
    // The tree the patch gives applied as it stands, its lines where its
    // context first matches, on the index from before it.
    final stood = await git([
      ...exact,
      'apply',
      '--cached',
      patch,
    ], index: before);
    if (stood.exitCode != 0) return true;
    return await _treeOf(git, index: before) != merged;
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
  if (listed.exitCode > 1) throw PatchConflict(_words(listed));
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
  if (tree.exitCode != 0) throw PatchConflict(_words(tree));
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
  if (back.exitCode != 0) throw PatchConflict(_words(back));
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
