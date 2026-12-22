// Which of a project's parts a change touches (S227), by what it changes
// and by each part's paths: the land system's own reading, which a land
// and the CI's parts (tool/ci_touched.dart) both take. It imports nothing
// of the server's, so a tool that needs no more starts at once (L516).

/// Whether [path], a file from the repository's root, is one of [paths]',
/// a part's (S227): that file, or a file in that folder, a folder with or
/// without its `/`; for `<folder>/**/*<ending>`, a file at any depth under
/// that folder whose name ends with `<ending>` (L477), as the generator's
/// models, `ruddr_server/lib/src/**/*.spy.yaml`; `**/*<ending>` alone, any
/// such file in the repository.
bool partHas(List<String> paths, String path) => paths.any((each) {
  if (partFilesEnding.firstMatch(each) case final named?) {
    final folder = named[1] ?? '';
    final ending = named[2]!;
    return path.length >= folder.length + ending.length &&
        path.startsWith(folder) &&
        path.endsWith(ending);
  }
  final folder = each.endsWith('/') ? each : '$each/';
  return path == each || path.startsWith(folder);
});

/// A part's path that names the files under a folder by how their names
/// end ([partHas]): the folder, with its `/`, if any, then the ending.
final partFilesEnding = RegExp(r'^([^*]*/)?\*\*/\*([^*/]+)$');

/// git's arguments, after `-C <folder>`, that list the files [from] to [to]
/// changes, both sides of a rename, each ended by a NUL ([changedIn]).
List<String> changedArguments(String from, String to) => [
  'diff',
  '--name-only',
  '--no-renames',
  '-z',
  from,
  to,
];

/// The files [listed], what git printed for [changedArguments], names.
List<String> changedIn(String listed) => [
  for (final path in listed.split('\u0000'))
    if (path.isNotEmpty) path,
];
