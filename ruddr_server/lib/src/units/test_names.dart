// How a test file is known by its name, wherever the server or a tool of the
// CI's asks (L721). It imports nothing, so that the jobs that deal the checks
// (ci_jobs.dart, ci_deal.dart, try_deal.dart) start in seconds.

/// How a test file's name ends.
const testFileEnding = '_test.dart';

/// Whether [path] is named as a test file is, whatever folder holds it: for
/// paths that are a test part's already, or that a run or a review names.
bool isNamedAsTest(String path) => path.endsWith(testFileEnding);
