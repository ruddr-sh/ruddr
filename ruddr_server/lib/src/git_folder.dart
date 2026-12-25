import 'dart:io';

/// The git folder of the worktree whose top folder is [folder], read from
/// its `.git` with no git run: the `.git` folder itself in a main
/// worktree, or for a linked one the folder its `.git` file names on its
/// first line, `gitdir: <path>`, a relative path read from [folder]. Null
/// for a `.git` file that names none, or one that can't be read. Disk's
/// HEAD reads (DiskService) and a land's and a review's index (S312;
/// [indexFileOf]) find it here.
String? gitFolderOf(String folder) {
  final dotGit = '$folder/.git';
  if (!FileSystemEntity.isFileSync(dotGit)) return dotGit;
  final String line;
  try {
    line = File(dotGit).readAsLinesSync().firstOrNull ?? '';
  } on FileSystemException {
    return null;
  }
  const named = 'gitdir: ';
  if (!line.startsWith(named)) return null;
  final gitdir = line.substring(named.length).trim();
  return gitdir.startsWith('/') ? gitdir : '$folder/$gitdir';
}

/// The common git folder of the repository [folder] is in, which its
/// worktrees share and which names it, by its real path, as git's
/// `rev-parse --git-common-dir` finds it, read with no git run (S703): from
/// the nearest folder up from [folder] that has a `.git` ([gitFolderOf]) or
/// is a git folder itself, as a bare repository's or the common one, whose
/// `commondir` file names it when it's a linked worktree's. Null for a
/// folder in no repository, or one that's gone.
String? commonGitFolderOf(String folder) {
  bool there(String path) =>
      FileSystemEntity.typeSync(path) != FileSystemEntityType.notFound;
  try {
    var at = Directory(folder).resolveSymbolicLinksSync();
    while (true) {
      final git = there('$at/.git')
          ? gitFolderOf(at)
          : there('$at/HEAD') && there('$at/objects') && there('$at/refs')
          ? at
          : null;
      if (git != null) {
        final file = File('$git/commondir');
        final named = file.existsSync() ? file.readAsStringSync().trim() : '';
        return Directory(
          named.startsWith('/') ? named : '$git/$named',
        ).resolveSymbolicLinksSync();
      }
      final parent = Directory(at).parent.path;
      if (parent == at) return null;
      at = parent;
    }
  } on FileSystemException {
    return null;
  }
}

/// The index file of the worktree whose top folder is [tree], as git's
/// `rev-parse --git-path index` names it there, read with no git run
/// (S312): the one [environment]'s `GIT_INDEX_FILE` names, a relative one
/// read from [tree], as git there reads it; else `index` in its git folder
/// ([gitFolderOf]). Null when [tree] has no `.git`, or one that names no
/// git folder, for its caller to ask git why.
String? indexFileOf(String tree, {Map<String, String>? environment}) {
  if (environment?['GIT_INDEX_FILE'] case final index?) {
    return index.startsWith('/') ? index : '$tree/$index';
  }
  final dotGit = '$tree/.git';
  if (FileSystemEntity.typeSync(dotGit) == FileSystemEntityType.notFound) {
    return null;
  }
  return switch (gitFolderOf(tree)) {
    final folder? => '$folder/index',
    null => null,
  };
}

/// The tree of the files the worktree whose top folder is [folder] holds
/// (S130), as git's `add` with [taking], `-A` for every file it doesn't
/// ignore, or `-u` for those its index knows alone (S679), with the files
/// [also] names from its top, would commit them, by a copy of its index,
/// [index], made at [copy], which it leaves: nothing of the folder's is
/// written but objects. [run] runs git in [folder] on that copy, and [must]
/// too, throwing for one that fails.
///
/// A folder with no index, or, for `-A`, one git can't take as a copy, is
/// read from the tree of [head], its commit.
Future<String> treeOfFolder({
  required String index,
  required File copy,
  required String head,
  required String taking,
  required Future<ProcessResult> Function(List<String> args) run,
  required Future<String> Function(List<String> args) must,
  List<String> also = const [],
}) async {
  // The folder's index, as git keeps what it read of each file: only the
  // files changed since are read again.
  if (await File(index).exists()) {
    await File(index).copy(copy.path);
    // As old as the folder's own: git reads anew a file whose stat it took
    // in the instant it wrote that one, which may have changed unseen (racy
    // git); a copy written now would take it as it was.
    await copy.setLastModified(await File(index).lastModified());
  } else {
    await must(['read-tree', head]);
  }
  final add = ['add', taking, '--', ':/'];
  if (taking != '-A') {
    await must(add);
  } else if ((await run(add)).exitCode != 0) {
    // An index git can't take as a copy: the head's.
    await must(['read-tree', head]);
    await must(add);
  }
  if (also.isNotEmpty) {
    await must(['--literal-pathspecs', 'add', '--', ...also]);
  }
  return (await must(['write-tree'])).trim();
}
