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
