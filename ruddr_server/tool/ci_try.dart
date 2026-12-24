// A member's tests on GitHub's machines, before its unit is handed in (S675;
// .github/workflows/try.yml): what each machine runs, and what they came to.
//
//   git log -1 --format=%B | dart run tool/ci_try.dart deal
//   dart run tool/ci_try.dart result <deal's file> <reports' folder>
//
// Run it from ruddr_server. What's asked is the message of the branch's
// last commit ([TryAsked]): its title, a blank line, how many machines it
// may take, and the test files and folders, a line each:
//
//   try: app-implementer 12
//
//   machines 20
//   ruddr_server/test/units/land_pull_test.dart
//   ruddr_flutter/test/shell
//
// `deal` prints on one line what its machines run ([tryDeal]): its `jobs`,
// as the workflow's matrix reads them, and `left`, the test files asked for
// that they leave out, each with why: a folder's that they can't run, and
// any that runs on another system alone (@TestOn), as a Mac's (L563). A file
// no part of the checks runs is dealt too, by its package's (S686). For
// paths they can't run, and for files of other systems alone, it prints
// each with why instead, a line each, and exits 1.
//
// `result` prints what they came to ([tryResult]), as JSON, from the reports
// tool/ci/flakes.sh wrote, each job's in <reports' folder>/<job's folder>.
// <deal's file> holds what `deal` printed.
//
// Both start as `dart tool/ci_try.dart` too, with no `run`, which runs none
// of the server's build hooks first: neither needs them.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'ci_flakes.dart';
import 'ci_part_tests.dart';
import 'ci_touched.dart';

/// The part whose script runs the test files of each package's folder of
/// them that no part of the checks runs, with that part's own setup (S686):
/// most of the server's, which the nightly alone runs (lands-speed/p5 C),
/// and tool/test's, by tool/ci/flakes.sh's own name for them.
const _otherTests = {
  'ruddr_server/test/': 'server',
  'ruddr_flutter/test/': 'app',
  'ruddr_client/test/': 'client',
  'tool/test/': _tool,
};
const _tool = 'tool';

/// The system of the machines a try runs on (.github/workflows/try.yml), as
/// [Platform.operatingSystem] names it.
const _machinesRun = 'linux';

/// What a try asks: at most how many [machines], and its [paths], test files
/// and folders from the repository's root.
typedef TryAsked = ({int machines, List<String> paths});

/// What the commit's message [message] asks ([TryAsked]).
///
/// Throws [FlakesException] for one that names no machines, or no path.
TryAsked tryAskedIn(String message) {
  final lines = [
    for (final line in const LineSplitter().convert(message).skip(1))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  final machines = lines.isEmpty
      ? null
      : int.tryParse(
          RegExp(r'^machines (\d+)$').firstMatch(lines.first)?[1] ?? '',
        );
  if (machines == null || machines < 1 || lines.length < 2) {
    throw FlakesException(
      'its commit\'s message asks for no tests: after its title, `machines '
      '<n>`, then a test file or folder a line',
    );
  }
  return (machines: machines, paths: lines.sublist(1));
}

/// What a try's machines run: its [jobs], and [left], the test files it
/// asked for that they leave out, each with why, in words that follow its
/// name.
typedef TryDeal = ({List<FlakeJob> jobs, Map<String, String> left});

/// How [asked] is dealt in the repository at [root]: jobs, each a machine
/// with one run, its share of its part's files, dealt in turn, as many a
/// machine as a check gives it ([ciJobsFor]), so it ends about when a
/// check's job does. Past [TryAsked.machines], the part with the most takes
/// fewer. A file that no part of the checks runs goes with its package's
/// ([_otherTests]).
///
/// Throws [FlakesException] naming each path asked for that they can't run,
/// with why ([_dealt]), and for more parts than machines;
/// [FileSystemException] when the CI's files can't be read.
TryDeal tryDeal(String root, TryAsked asked) {
  final tests = ciPartTestsIn(root);
  final (:run, :left) = _dealt(root, tests, asked.paths);
  final files = ciFilesByPart(
    root,
    run,
    partOf: (file) => _partOf(tests, file),
  );
  final machines = {
    for (final MapEntry(key: part, value: files) in files.entries)
      part: _machinesOf(root, part, tests[part], files.length),
  };
  if (machines.length > asked.machines) {
    throw FlakesException(
      'its tests are of ${machines.length} parts, a machine each at least, '
      'and it may take ${asked.machines}',
    );
  }
  while (machines.values.fold(0, (sum, each) => sum + each) > asked.machines) {
    final most = machines.values.reduce(max);
    final part = machines.keys.firstWhere((part) => machines[part] == most);
    machines[part] = most - 1;
  }
  final setups = ciSetupsIn(root);
  return (
    jobs: [
      for (final MapEntry(key: part, value: count) in machines.entries)
        for (var place = 1; place <= count; place++)
          (
            part: part,
            place: place,
            from: tests[part]?.first.split('/').first ?? _tool,
            // The project job's setup has the tool's packages.
            needs: setups[part]?.needs ?? '',
            packages: setups[part == _tool ? 'project' : part]?.packages ?? '',
            runs: [
              'files:${[for (var at = place - 1; at < files[part]!.length; at += count) files[part]![at]].join(',')}',
            ],
          ),
    ],
    left: left,
  );
}

/// [deal] on one line, as the workflow takes it: its `jobs`, its matrix's
/// ([flakeMatrix]), and its `left`.
String tryDealLine(TryDeal deal) =>
    '{"jobs":${flakeMatrix(deal.jobs)},"left":${jsonEncode(deal.left)}}';

/// The deal [line], [tryDealLine]'s, gives.
TryDeal tryDealOf(String line) => switch (jsonDecode(line)) {
  {
    'jobs': final List<Object?> jobs,
    'left': final Map<String, Object?> left,
  } =>
    (jobs: flakeJobsOf(jsonEncode(jobs)), left: left.cast()),
  _ => throw FormatException('not what a deal printed', line),
};

/// The part that runs [file], from the repository's root: the one whose
/// [tests] hold it, else its package's ([_otherTests]); null for one in no
/// package's tests.
String? _partOf(Map<String, List<String>> tests, String file) =>
    ciPartRunning(tests, file) ??
    _otherTests.entries
        .where((folder) => file.startsWith(folder.key))
        .firstOrNull
        ?.value;

/// The test files [paths], files and folders from [root], name, that the
/// machines can [run], and those that they leave out, [left], each with why:
/// one of its folders' in no package's tests, or that [_notRunOf] names, and
/// one it names itself that runs on another system alone (L563).
///
/// Throws [FlakesException] naming each of [paths] that they can't, with
/// why: a file that isn't there, that's no test file of a package's, or
/// that they can't run by its tag, and a folder of such alone; or, when
/// nothing is left to run, each file that runs on another system alone.
({List<String> run, Map<String, String> left}) _dealt(
  String root,
  Map<String, List<String>> tests,
  List<String> paths,
) {
  final asked = {
    for (final path in paths)
      if (path.replaceFirst(RegExp(r'/+$'), '') case final named)
        named: Directory('$root/$named').existsSync()
            ? _testsIn(root, named)
            : [named],
  };
  final refused = <String, String>{};
  for (final MapEntry(key: path, value: files) in asked.entries) {
    if (files.isEmpty) {
      refused[path] = 'holds no test file';
    } else if (files.length == 1 && files.single == path) {
      if (!File('$root/$path').existsSync()) {
        refused[path] = 'isn\'t there';
      } else if (!path.endsWith('_test.dart')) {
        refused[path] =
            'isn\'t a test file, as its name doesn\'t end in '
            '_test.dart';
      }
    }
  }
  final found = {
    for (final MapEntry(key: path, value: files) in asked.entries)
      if (!refused.containsKey(path)) ...files,
  };
  final ofNone = {
    for (final file in found)
      if (_partOf(tests, file) == null) file,
  };
  final notRun = <String, _NotRun>{
    for (final file in ofNone)
      file: (
        why: 'is in none of ${_otherTests.keys.join(', ')}',
        another: false,
      ),
    ..._notRunOf(root, found.difference(ofNone)),
  };
  final run = {
    for (final file in found)
      if (!notRun.containsKey(file)) file,
  };
  final refusals = {
    for (final MapEntry(key: path, value: files) in asked.entries)
      if (refused[path] case final why?)
        '$path $why'
      else if (files.every(notRun.containsKey) &&
          (run.isEmpty || files.any((file) => !notRun[file]!.another)))
        for (final file in files) '$file ${notRun[file]!.why}',
  };
  if (refusals.isNotEmpty) throw FlakesException(refusals.join('\n'));
  return (
    run: run.toList(),
    left: {
      for (final MapEntry(key: file, value: (:why, another: _))
          in notRun.entries)
        file: why,
    },
  );
}

/// Why the machines can't run a file, in words that follow its name, and
/// whether that's as it runs on [another] system alone, as
/// tool/test_batches.dart's --not-run says it.
typedef _NotRun = ({String why, bool another});

/// The library annotations that can keep a file's tests from running on a
/// machine, as dart format leaves them, at a line's start.
final _annotated = RegExp(r'^@(\w+\.)?(Tags|TestOn)\(', multiLine: true);

/// Of [files], test files from [root], those whose tests the machines can't
/// run, each with why, as tool/test_batches.dart reads its annotations. It
/// runs apart, for the files that hold one alone, as its analyzer takes some
/// 10 seconds to start.
///
/// Throws [FlakesException] for an annotation it can't read.
Map<String, _NotRun> _notRunOf(String root, Iterable<String> files) {
  final annotated = <String, List<String>>{};
  for (final file in files) {
    if (!_annotated.hasMatch(File('$root/$file').readAsStringSync())) continue;
    final at = file.indexOf('/');
    annotated
        .putIfAbsent(file.substring(0, at), () => [])
        .add(file.substring(at + 1));
  }
  final notRun = <String, _NotRun>{};
  for (final MapEntry(key: package, value: files) in annotated.entries) {
    final read = Process.runSync('dart', [
      '${Directory.current.path}/tool/test_batches.dart',
      '--not-run',
      _machinesRun,
      ...files,
    ], workingDirectory: '$root/$package');
    if (read.exitCode != 0) {
      throw FlakesException('${read.stderr}'.trim());
    }
    for (final line in const LineSplitter().convert('${read.stdout}')) {
      final [file, by, why] = line.split('\t');
      notRun['$package/$file'] = (why: why, another: by == 'system');
    }
  }
  return notRun;
}

/// The test files in [folder], from [root], sorted.
List<String> _testsIn(String root, String folder) => [
  for (final entry in Directory('$root/$folder').listSync(recursive: true))
    if (entry is File && entry.path.endsWith('_test.dart'))
      entry.path.substring(root.length + 1),
]..sort();

/// How many machines [count] files take that [part]'s script runs: as many
/// a machine as a check gives it of its own [tests]; one for tool/test's,
/// which no check runs.
int _machinesOf(String root, String part, List<String>? tests, int count) {
  if (tests == null) return 1;
  final all = [
    for (final each in tests)
      if (each.endsWith('/'))
        ..._testsIn(root, each.substring(0, each.length - 1))
      else
        each,
  ].length;
  return min(count, (count * ciJobsFor([(part, true)])[part]! / all).ceil());
}

/// What the runs of [deal]'s jobs came to, from their reports in [reports],
/// as tool/ci/flakes.sh wrote them, for Ruddr's mail to the member:
///
/// - `passed`: whether each run ended with every test passing;
/// - `tests`: how many ran;
/// - `failed`: each test that failed, its `file` from the repository's
///   root, its `name`, and its own `words`;
/// - `unfinished`: each machine whose run didn't end, as one GitHub lost;
/// - `outside`: each run that failed with no test of it failing, its
///   `machine` and its `why`, as one whose tests didn't compile;
/// - `left`: each test file asked for that the deal left out, with why
///   (S686; L563).
Map<String, Object?> tryResult(TryDeal deal, Directory reports) {
  final jobs = deal.jobs;
  final found = foundIn(jobs, reports);
  final failed = [
    for (final MapEntry(key: test, value: tally) in found.tallies.entries)
      if (tally.first case final first?)
        {'file': test.file, 'name': test.name, 'words': first.words},
  ];
  final unfinished = [
    for (final run in found.runs)
      if (run.exit == null) flakeFolder(run.job),
  ];
  final outside = [
    for (final run in found.outside)
      {
        'machine': flakeFolder(run.job),
        'why': switch (run.exit) {
          _ when stoppedAtLimit(run) => 'stopped after ${run.seconds} s',
          // dart test's exit for a run that left out each of its tests.
          79 => 'it ran none of its tests',
          final exit => 'it ended with exit $exit',
        },
      },
  ];
  return {
    'passed':
        jobs.isNotEmpty &&
        failed.isEmpty &&
        unfinished.isEmpty &&
        outside.isEmpty,
    'tests': found.tallies.values.where((tally) => tally.shown).length,
    'failed': failed,
    'unfinished': unfinished,
    'outside': outside,
    'left': deal.left,
  };
}

Future<void> main(List<String> args) async {
  switch (args) {
    case ['deal']:
      try {
        final message = await stdin.transform(utf8.decoder).join();
        final deal = tryDeal(
          Directory.current.parent.path,
          tryAskedIn(message),
        );
        stdout.writeln(tryDealLine(deal));
      } on FlakesException catch (error) {
        stdout.writeln(error);
        exitCode = 1;
      }
    case ['result', final deal, final reports]:
      stdout.writeln(
        jsonEncode(
          tryResult(
            tryDealOf(File(deal).readAsStringSync()),
            Directory(reports),
          ),
        ),
      );
    default:
      stderr.writeln('usage: ci_try.dart deal | result <deal> <reports>');
      exit(64);
  }
}
