// The tests each of the CI's parts runs (S466), as its script in tool/ci
// lists them: what ci_parts.dart reads their reads by, and the hunt for
// flaky tests deals its runs from (L525; ci_flakes.dart). It imports
// nothing beyond dart:io, so the hunt starts in seconds where
// ci_parts.dart, with the analyzer and the land system, takes a minute and
// a half.
import 'dart:io';

/// The tests each part runs, by its name, each a folder with its `/` or a
/// file, from the repository at [root]'s root, a folder's tests its
/// `_test.dart` files (S466): as the part's own script, `tool/ci/<part>.sh`,
/// lists them in its two labelled lines, `package=` its package's folder
/// and `tests="…"` the folders and files in it that it runs, their one
/// list. A script with no such lines, as the generated and wire parts',
/// runs no tests.
///
/// Throws [FileSystemException] for a script's test path its package
/// doesn't hold, as its job fails then.
Map<String, List<String>> ciPartTestsIn(String root) {
  final scripts = [
    for (final entry in Directory('$root/tool/ci').listSync())
      if (entry is File && entry.path.endsWith('.sh')) entry,
  ]..sort((a, b) => a.path.compareTo(b.path));
  return {
    for (final script in scripts)
      if (_listedIn(script.readAsStringSync()) case (
        final package,
        final listed,
      ))
        script.uri.pathSegments.last.replaceAll('.sh', ''): [
          for (final each in listed)
            if (Directory('$root/$package/$each').existsSync())
              '$package/$each/'
            else if (File('$root/$package/$each').existsSync())
              '$package/$each'
            else
              throw FileSystemException(
                'it runs $each, which $package doesn\'t hold',
                script.path,
              ),
        ],
  };
}

/// The test files [part] runs in the repository at [root], from its root,
/// sorted ([ciPartTestsIn]); none for a part that runs no tests.
///
/// Throws [FileSystemException] as [ciPartTestsIn] does.
List<String> ciPartFilesIn(String root, String part) => [
  for (final each in ciPartTestsIn(root)[part] ?? const <String>[])
    if (each.endsWith('/'))
      ...ciTestsUnder(root, each.substring(0, each.length - 1))
    else
      each,
]..sort();

/// The test files in [folder], from [root], sorted.
List<String> ciTestsUnder(String root, String folder) => [
  for (final entry in Directory('$root/$folder').listSync(recursive: true))
    if (entry is File && entry.path.endsWith('_test.dart'))
      entry.path.substring(root.length + 1),
]..sort();

/// The part whose [tests] ([ciPartTestsIn]) hold [file], from the
/// repository's root; null for a file no part runs.
String? ciPartRunning(Map<String, List<String>> tests, String file) => tests
    .entries
    .where(
      (part) => part.value.any(
        (each) => each.endsWith('/') ? file.startsWith(each) : file == each,
      ),
    )
    .firstOrNull
    ?.key;

/// A part's script's labelled lines ([ciPartTestsIn]): its package's
/// folder and the tests in it that it runs, each a word; null for a script
/// with no such lines.
(String, List<String>)? _listedIn(String script) {
  final package = RegExp(r'^package=(\S+)$', multiLine: true);
  final tests = RegExp(r'^tests="([^"]*)"$', multiLine: true);
  final named = package.firstMatch(script)?[1];
  final listed = tests.firstMatch(script)?[1];
  if (named == null || listed == null) return null;
  return (
    named,
    [
      for (final word in listed.split(RegExp(r'\s+')))
        if (word.isNotEmpty) word,
    ],
  );
}
