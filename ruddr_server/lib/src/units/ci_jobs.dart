// How many of GitHub's machines each of a pull request's jobs takes (L516),
// and the tests each of the CI's parts runs (S466), as its script in tool/ci
// lists them: what a pull request's first job deals by (tool/ci_touched.dart),
// what a try's files are spread as (try_deal.dart), and what
// tool/ci_parts.dart reads their reads by. Beyond the SDK it imports
// test_names.dart alone, which imports nothing, so that job, which every other
// waits for, starts at once.
import 'dart:io';

import 'test_names.dart';

/// How many of the app's test files a machine runs: the 4 processes
/// tool/ci/app.sh runs on GitHub's public runner, each a batch of the 24
/// files a tester holds at most (its `most`). They share one program, so a
/// machine compiles the app once, however many files it has: the fewer the
/// machines, the less of them goes to compiling (A581).
const ciAppFilesAMachine = 4 * 24;

/// The CI's jobs, by their names in the workflow, each with the parts whose
/// change starts it, and how many machines it takes then (L516); null for
/// the app's tests, whose files say how many ([ciJobsFor]). All of them
/// take fewer than the 60 the organization's plan, GitHub's Team, runs at
/// once (L541, S796), beside the programs job, which starts with the project
/// job and ends in the others' first minutes (S735); the project job and the
/// last, checks, run without them, before the others and after them.
///
/// How many a job takes is said here alone, and read off the lands: each of
/// the server's jobs, hc's and the units' says in its summary, on its run's
/// page on GitHub, how long its machine's slots had nothing to run (S796;
/// tool/ci/seconds.py spent). One that sits idle for a good part of its time
/// is one too many.
const ciJobs = <({String name, List<String> parts, int? machines})>[
  (name: 'analysis', parts: ['app', 'server'], machines: 1),
  (name: 'client', parts: ['client', 'generated', 'wire', 'tool'], machines: 1),
  (name: 'server', parts: ['server'], machines: 4),
  (name: 'hc', parts: ['server'], machines: 1),
  (name: 'units', parts: ['units'], machines: 4),
  (name: 'app', parts: ['app'], machines: null),
];

/// The job of [ciJobs] that runs [part]'s tests, by its name: the one of the
/// part's own name, else the one its change starts, as the tool's, which take a
/// step of the client's job (S842).
String ciJobOf(String part) =>
    ciJobs.where((job) => job.name == part).firstOrNull?.name ??
    ciJobs.firstWhere((job) => job.parts.contains(part)).name;

/// How many machines each of [ciJobs] takes, by its name, in their order,
/// for the parts [touched] gives ([ciPartsTouched]) of [root]'s repository:
/// its own, once one of its parts is touched, else 0. The app's tests take
/// as many as their files need, [ciAppFilesAMachine] each, whatever else is
/// touched (S734, A581).
///
/// Throws [FileSystemException] when the app's tests can't be listed.
Map<String, int> ciJobsFor(String root, List<(String, bool)> touched) {
  final parts = {
    for (final (name, touches) in touched)
      if (touches) name,
  };
  bool started(List<String> each) => each.any(parts.contains);
  int byFiles(String part) =>
      (ciPartFilesIn(root, part).length / ciAppFilesAMachine).ceil();
  return {
    for (final job in ciJobs)
      job.name: !started(job.parts) ? 0 : job.machines ?? byFiles(job.name),
  };
}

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
    if (entry is File && isNamedAsTest(entry.path))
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
