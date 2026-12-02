import 'dart:io';

import 'word_list.dart';

/// Runs git with the arguments it's given where a unit's patch applies:
/// its caller's folder, index and objects.
typedef PatchGit = Future<ProcessResult> Function(List<String> args);

/// Why a unit's patch didn't apply (S298): the files it conflicts in, as
/// `a conflict in notes.txt`, else git's words.
final class PatchConflict implements Exception {
  const PatchConflict(this.message);

  final String message;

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
/// Throws [PatchConflict] when it doesn't apply: the files it conflicts
/// in, else git's words. Its index, and applied to files and index, its
/// files too, are put back as they were before it, so nothing of it stays.
Future<bool> applyPatch(
  PatchGit git,
  String patch, {
  bool cached = false,
}) async {
  final into = cached ? '--cached' : '--index';
  final before = await _treeOf(git);
  // The tree the patch gives applied as it stands, its lines where its
  // context first matches, then put back, for the merge to apply it.
  final stood = await git(['apply', into, patch]);
  final direct = stood.exitCode == 0 ? await _treeOf(git) : null;
  if (direct != null) await _back(git, before, cached: cached);
  final merged = await git(['apply', into, '--3way', patch]);
  if (merged.exitCode == 0) return direct != await _treeOf(git);
  final conflicts = await _unmerged(git);
  await _back(git, before, cached: cached);
  throw PatchConflict(switch (conflicts) {
    [] => _words(merged),
    [final only] => 'a conflict in $only',
    _ => 'conflicts in ${wordList(conflicts)}',
  });
}

/// The tree [git]'s index holds now, written.
///
/// Throws [PatchConflict] with git's words when it can't be written.
Future<String> _treeOf(PatchGit git) async {
  final tree = await git(['write-tree']);
  if (tree.exitCode != 0) throw PatchConflict(_words(tree));
  return '${tree.stdout}'.trim();
}

/// Puts [git]'s index back to [tree], and with no [cached], its files
/// too, a file the patch added gone.
///
/// Throws [PatchConflict] with git's words when it can't.
Future<void> _back(PatchGit git, String tree, {required bool cached}) async {
  final back = await git([
    'read-tree',
    if (!cached) '-u',
    '--reset',
    tree,
  ]);
  if (back.exitCode != 0) throw PatchConflict(_words(back));
}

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
