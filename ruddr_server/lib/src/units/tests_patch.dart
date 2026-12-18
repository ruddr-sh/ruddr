import '../reviews/review_diff.dart' show patchedFilesOf;

/// Why a reviewer's tests patch doesn't go with its unit's patch (S513):
/// the file it names, and how.
final class TestsPatchRefused implements Exception {
  const TestsPatchRefused(this.path, {required this.lacks});

  /// The file, from the repository's top.
  final String path;

  /// Whether the tests patch lacks [path], a test file of the unit's
  /// patch; else it changes [path], which isn't a test or a test's
  /// support.
  final bool lacks;

  @override
  String toString() => lacks
      ? 'the tests patch lacks $path'
      : 'the tests patch changes $path, which isn\'t a test';
}

/// Whether [path], from the repository's top, is a test's or a test's
/// support (S513): a file under a `test` or `integration_test` folder.
bool isTestOrSupport(String path) {
  final folders = path.split('/')..removeLast();
  return folders.any(
    (folder) => folder == 'test' || folder == 'integration_test',
  );
}

/// Whether [path] is a test file (S513): a `*_test.dart` under a `test` or
/// `integration_test` folder ([isTestOrSupport]).
bool isTestFile(String path) =>
    path.endsWith('_test.dart') && isTestOrSupport(path);

/// The files [tests], a reviewer's tests patch, changes, from the
/// repository's top, each before and after it, in its order (S513; the
/// reviewer's role, on a shared-state unit): its unit lands with each as
/// [tests] has it ([ReviewWorktrees.withTests]).
///
/// Throws [TestsPatchRefused] for a file of [tests] that isn't a test or
/// a test's support ([isTestOrSupport]), or a test file that [patch], its
/// unit's, changes ([isTestFile]) and [tests] lacks, since it holds every
/// one.
List<String> testedFilesOf(String patch, String tests) {
  final theirs = {
    for (final file in patchedFilesOf(tests)) ...{?file.from, ?file.to},
  };
  for (final path in theirs) {
    if (!isTestOrSupport(path)) throw TestsPatchRefused(path, lacks: false);
  }
  for (final file in patchedFilesOf(patch)) {
    for (final path in {?file.from, ?file.to}) {
      if (isTestFile(path) && !theirs.contains(path)) {
        throw TestsPatchRefused(path, lacks: true);
      }
    }
  }
  return [...theirs];
}
