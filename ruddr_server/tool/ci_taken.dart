// Whether each of the repository's test files runs somewhere (S842;
// docs/features/lands.md, The checks on GitHub), by the runs' own scripts
// and the files' own annotations: in a land's check, in the night on GitHub's
// machines or here, or in a release's rehearsal, on its Mac and its Windows.
// 34 had run nowhere, 17 of them the app against a real server: a tag its
// package skips that no run asked for, and folders no script listed.
//
// `ci_parts.dart reads <part>`, each part's check, says what [ciNotRun] finds
// in the part's package, so a land with a test nothing would run goes back,
// told what to do.
//
//   dart run tool/ci_taken.dart macos
//
// prints the test files that run on that system alone, a line each, from the
// repository's root, as tool/ci/system_tests.sh runs them there.
import 'dart:io';

import 'package:ruddr_server/src/units/ci_jobs.dart';
import 'package:ruddr_server/src/units/test_file_tags.dart';
import 'package:ruddr_server/src/units/try_deal.dart' show hcTests;

import 'github_night.dart' show nightFilesIn, othersAtNight, serverTagsHere;

/// The system of the machines of a land's check and of a night's tests, as
/// [Platform.operatingSystem] names it, and the others the app runs on.
const _system = 'linux';
const _otherSystems = ['macos', 'windows'];

/// The workflow whose rehearsal runs the test files of a system alone, by
/// tool/ci/system_tests.sh.
const _rehearsal = '.github/workflows/release.yml';

/// The tag of a test that a person starts, whose file says in its first lines
/// who and when (ruddr_flutter/dart_test.yaml).
const _byHand = 'hand';

/// Each of [files], the repository at [root]'s, from it, that's a test file
/// with tests nothing runs, a line each, as `<file> <why, and what to do>`.
///
/// - One that runs on another system alone, by its `@TestOn`, runs when the
///   rehearsal runs that system's.
/// - Its tests of a tag that its package's dart_test.yaml skips, or of
///   `here`, which the check on GitHub leaves out, run when a run takes that
///   tag: the check's hc job ([hcTests]), or the night ([othersAtNight]).
/// - Its others run in its part's check, when the part's script lists it
///   ([ciPartTestsIn]), or in the night, which runs all of the server's
///   ([nightFilesIn]).
/// - One tagged `hand` is a person's to run.
///
/// Tests skipped for anything but a tag, as for want of a --dart-define,
/// aren't seen.
///
/// Throws [TestBatchesException] for an annotation dart test couldn't read
/// either, and [FileSystemException] when a script can't be read.
List<String> ciNotRun(String root, Iterable<String> files) {
  final parts = ciPartTestsIn(root);
  final hasNight = File('$root/tool/ci/nightly.sh').existsSync();
  final others = hasNight ? othersAtNight(root) : const {};
  // Read only for a file no part runs: it takes seconds. Each from
  // ruddr_server, the other packages' by their tags, below.
  late final atNight = switch (hasNight ? nightFilesIn(root) : null) {
    (:final away, :final here) => {
      for (final file in [...away, ...here]) 'ruddr_server/$file',
    },
    null => const <String>{},
  };
  final rehearsed = _rehearsedIn(root);
  final apart = <String, Set<String>>{};

  /// What to do for a file of [package]'s that no run takes.
  String listIt(String package) => switch ([
    for (final MapEntry(key: part, value: tests) in parts.entries)
      if (tests.first.startsWith('$package/')) part,
  ]) {
    [] => 'no part runs $package\'s tests: give it one (tool/ci/parts.txt)',
    final own =>
      'add it, or its folder, to `tests=` of '
          '${own.map((part) => 'tool/ci/$part.sh').join(' or ')}',
  };

  String? whyNot(String file) {
    final package = file.substring(0, file.indexOf('/'));
    final path = file.substring(package.length + 1);
    final text = File('$root/$file').readAsStringSync();
    if (_runsOn(path, text, _system) == false) {
      return _otherSystems.any(
            (system) =>
                rehearsed.contains(system) &&
                _runsOn(path, text, system) != false,
          )
          ? null
          : 'nothing runs it: its @TestOn names a system that no run of ours '
                'is on: have $_rehearsal run `tool/ci/system_tests.sh '
                '<system>` on one';
    }
    final skipped = apart.putIfAbsent(
      package,
      () => {
        ...skippedTags('$root/$package').keys,
        ...serverTagsHere,
        _byHand,
      },
    );
    final tags = {
      for (final tag in skipped)
        // Parsed only when it holds the tag's name at all.
        if (text.contains(tag) && holdsTagged(path, text, tag)) tag,
    };
    final taken = {
      _byHand,
      if (package == hcTests.package) ...[hcTests.tag, ...serverTagsHere],
      ...?others[package]?.away,
      ...?others[package]?.here,
    };
    if (tags.difference(taken) case final left when left.isNotEmpty) {
      return 'nothing runs its tests tagged ${left.join(' and ')}: add the '
          'tag to `${package}_away=` of tool/ci/nightly.sh, for the night on '
          'GitHub, or to `${package}_here=`, for the night on this machine';
    }
    final whole =
        tags.isNotEmpty && libraryTagsOf(path, text).any(tags.contains);
    return whole || ciPartRunning(parts, file) != null || atNight.contains(file)
        ? null
        : 'nothing runs it: ${listIt(package)}; or give it a tag the night '
              'runs (tool/ci/nightly.sh), or `$_byHand`, saying in its first '
              'lines who runs it and when';
  }

  return [
    for (final file in _testsIn(files))
      if (whyNot(file) case final why?) '$file $why',
  ];
}

/// Each of [files], the repository at [root]'s, from it, that's a test file
/// whose tests run on [system] and not on Linux, by its `@TestOn`, sorted.
///
/// Throws [TestBatchesException] for a `@TestOn` dart test couldn't read.
List<String> ciTestsOnlyOn(
  String root,
  Iterable<String> files,
  String system,
) => [
  for (final file in _testsIn(files))
    if (File('$root/$file').readAsStringSync() case final text
        when _runsOn(file, text, _system) == false &&
            _runsOn(file, text, system) == true)
      file,
];

List<String> _testsIn(Iterable<String> files) => [
  for (final file in files)
    if (file.endsWith('_test.dart')) file,
]..sort();

/// Whether the test file at [path], which holds [text], runs on [system], by
/// its library's `@TestOn`; null for one with none, which runs on any.
bool? _runsOn(String path, String text, String system) =>
    // Parsed only when it holds the annotation's name at all.
    text.contains('TestOn')
    ? testOnOf(path, text)?.evaluate(vmOn(system))
    : null;

/// The systems whose own tests the rehearsal of the repository at [root]
/// runs, by its workflow's lines; none without it.
Set<String> _rehearsedIn(String root) {
  final workflow = File('$root/$_rehearsal');
  return {
    if (workflow.existsSync())
      for (final line in RegExp(
        r'^ *run: tool/ci/system_tests\.sh (\w+)$',
        multiLine: true,
      ).allMatches(workflow.readAsStringSync()))
        line[1]!,
  };
}

/// The files of the repository at [root] that git tracks or would add,
/// each from the root: its own, never what it ignores, such as a package's
/// `.dart_tool`.
///
/// Throws [FileSystemException] when git can't list them.
Set<String> repositoryFiles(String root) {
  final listed = Process.runSync('git', [
    '-C',
    root,
    'ls-files',
    '-z',
    '--cached',
    '--others',
    '--exclude-standard',
  ]);
  if (listed.exitCode != 0) {
    throw FileSystemException('git lists no files: ${listed.stderr}', root);
  }
  return {
    for (final file in (listed.stdout as String).split('\x00'))
      if (file.isNotEmpty && File('$root/$file').existsSync()) file,
  };
}

void main(List<String> args) {
  if (args case [final system]) {
    final root = Directory.current.parent.path;
    ciTestsOnlyOn(root, repositoryFiles(root), system).forEach(stdout.writeln);
    return;
  }
  stderr.writeln('usage: ci_taken.dart <system>');
  exit(64);
}
