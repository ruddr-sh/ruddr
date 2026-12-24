// How a member's try is dealt over GitHub's machines (S675, S733): what each
// machine runs, for the test files and folders it asks for. The server deals
// one as it's asked (dealt_here.dart; tries.dart), and sends the deal with its
// commit; the workflow's first job deals one that came with none, as from a
// server before S733 (tool/ci_try.dart). It imports nothing of the server's
// but how the checks deal, so that job starts in seconds.
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'ci_deal.dart';
import 'ci_jobs.dart';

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

/// The server's tests that start hc's core, by the [tag] they're given, on a
/// machine of their own (S704), as the check's job of that name runs them:
/// by its script, tool/ci/hc.sh, which leaves those tagged [but] to the
/// night, and with its setup. Their files' other tests run in their part.
const hcTests = (part: 'hc', package: 'ruddr_server', tag: 'hc', but: 'suite');

/// The system of the machines a try runs on (.github/workflows/try.yml), as
/// [Platform.operatingSystem] names it.
const tryMachinesRun = 'linux';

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
/// ([_otherTests]), and those with tests that start hc's core go to a
/// machine of theirs too ([hcTests]). [read] reads what the files say of
/// where they run; [held], the files of the tree that's asked for, when
/// [root] is a folder that may hold others too, as one git isn't told of.
///
/// Throws [FlakesException] naming each path that's a slip, or each file when
/// they can run none, with why ([_dealt]), and for more parts than machines;
/// [FileSystemException] when the CI's files can't be read.
TryDeal tryDeal(
  String root,
  TryAsked asked, {
  required TestFilesRead read,
  Set<String>? held,
}) {
  final tests = ciPartTestsIn(root);
  bool holds(String file) => held?.contains(file) ?? true;
  final (:run, :hc, :left) = _dealt(root, tests, asked.paths, read, holds);
  final files = {
    ...ciFilesByPart(root, run, partOf: (file) => _partOf(tests, file)),
    ...ciFilesByPart(root, hc, partOf: (_) => hcTests.part),
  };
  final machines = {
    for (final MapEntry(key: part, value: files) in files.entries)
      part: _machinesOf(root, part, tests[part], files.length, holds),
  };
  if (machines.length > asked.machines) {
    throw FlakesException(
      'its tests are of ${machines.length} parts, ${machines.keys.join(', ')}, '
      'a machine each at least, and it may take ${asked.machines}',
    );
  }
  final setups = ciSetupsIn(root);
  return (
    jobs: _spread(
      files,
      machines,
      asked.machines,
      (part) => (
        from: part == hcTests.part
            ? hcTests.package
            : tests[part]?.first.split('/').first ?? _tool,
        // The project job's setup has the tool's packages.
        needs: setups[part]?.needs ?? '',
        packages: setups[part == _tool ? 'project' : part]?.packages ?? '',
      ),
    ),
    left: left,
  );
}

/// [deal] over [machines] at most, one for each of its parts at least: the
/// same files, the part with the most machines giving the first.
TryDeal tryDealOver(TryDeal deal, int machines) {
  final jobs = <String, List<FlakeJob>>{};
  for (final job in deal.jobs) {
    jobs.putIfAbsent(job.part, () => []).add(job);
  }
  return (
    jobs: _spread(
      {
        for (final MapEntry(key: part, value: jobs) in jobs.entries)
          part: [for (final job in jobs) ...tryFilesOf(job)],
      },
      {
        for (final MapEntry(key: part, value: jobs) in jobs.entries)
          part: jobs.length,
      },
      max(machines, jobs.length),
      (part) {
        final (:from, :needs, :packages, part: _, place: _, runs: _) =
            jobs[part]!.first;
        return (from: from, needs: needs, packages: packages);
      },
    ),
    left: deal.left,
  );
}

/// The files [job], a machine of a try's, runs, each from its package's
/// folder.
List<String> tryFilesOf(FlakeJob job) => [
  for (final run in job.runs) ...run.substring(_files.length).split(','),
];

/// How a machine's run names its files, as tool/ci/flakes.sh reads it.
const _files = 'files:';

/// Each part's [files], dealt in turn over as many machines as [machines]
/// gives it, [most] between them, each set up as [setup] says.
List<FlakeJob> _spread(
  Map<String, List<String>> files,
  Map<String, int> machines,
  int most,
  ({String from, String needs, String packages}) Function(String part) setup,
) {
  final counts = {...machines};
  while (counts.values.fold(0, (sum, each) => sum + each) > most) {
    final largest = counts.values.reduce(max);
    final part = counts.keys.firstWhere((part) => counts[part] == largest);
    counts[part] = largest - 1;
  }
  return [
    for (final MapEntry(key: part, value: count) in counts.entries)
      if (setup(part) case (:final from, :final needs, :final packages))
        for (var place = 1; place <= count; place++)
          (
            part: part,
            place: place,
            from: from,
            needs: needs,
            packages: packages,
            runs: [
              '$_files${[for (var at = place - 1; at < files[part]!.length; at += count) files[part]![at]].join(',')}',
            ],
          ),
  ];
}

/// [deal] on one line, as the workflow takes it: its `jobs`, its matrix's
/// ([flakeMatrix]), and its `left`.
String tryDealLine(TryDeal deal) =>
    '{"jobs":${flakeMatrix(deal.jobs)},"left":${jsonEncode(deal.left)}}';

/// The message of the commit that sends [deal] with a try, [name], for a
/// workflow that takes it from there ([takesDeal]): the deal's own JSON, the
/// try's name on its first line, which GitHub shows as the commit's title.
///
/// Null for a deal too long for that: GitHub cuts the message of a push's
/// event at 65,536 characters, and the workflow couldn't read it then (tried
/// with 107,020). A try of the whole app's tests is some 58,000.
String? tryDealMessage(String name, TryDeal deal) {
  final message =
      '{"try": ${jsonEncode(name)},\n\n${tryDealLine(deal).substring(1)}';
  return utf8.encode(message).length < 65536 ? message : null;
}

/// Whether [workflow], a workflow's text, deals a try by this repository's
/// own tool, so the server can deal it as well.
bool dealsHere(String workflow) => workflow.contains('tool/ci_try.dart');

/// Whether [workflow], a workflow's text, takes a try's deal from its
/// commit's message ([tryDealMessage]); one from before S733 deals in a job
/// of its own, from what the message asks ([tryAskedIn]).
bool takesDeal(String workflow) =>
    dealsHere(workflow) &&
    workflow.contains('fromJSON(') &&
    workflow.contains('github.event.head_commit.message');

/// The deal [line] gives: [tryDealLine]'s, or a commit's message that holds
/// one ([tryDealMessage]).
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
/// machines can run: those their part's can [run], and those with tests that
/// start [hc]'s core ([hcTests]), a file with others too in both; and those that
/// they can't and leave out, [left], each with why, however it was asked for
/// (L575): one in no package's tests, or that [_readOf] names.
///
/// Throws [FlakesException] naming each of [paths] that's a slip, with why: a
/// file that isn't there or is no test file, and a folder that holds none;
/// and, when nothing is left to run, each file they can't run too.
({List<String> run, List<String> hc, Map<String, String> left}) _dealt(
  String root,
  Map<String, List<String>> tests,
  List<String> paths,
  TestFilesRead read,
  bool Function(String file) holds,
) {
  final asked = {
    for (final path in paths)
      if (path.replaceFirst(RegExp(r'/+$'), '') case final named)
        named: Directory('$root/$named').existsSync()
            ? ciTestsUnder(root, named).where(holds).toList()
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
  final (:notRun, :hc) = _readOf(
    root,
    found.difference(ofNone),
    read,
  );
  final run = [
    for (final file in found.difference(ofNone))
      if (!notRun.containsKey(file)) file,
  ];
  final left = {
    for (final file in ofNone)
      file: 'is in none of ${_otherTests.keys.join(', ')}',
    for (final MapEntry(key: file, value: why) in notRun.entries)
      if (!hc.contains(file)) file: why,
  };
  final refusals = {
    for (final MapEntry(key: path, value: files) in asked.entries)
      if (refused[path] case final why?)
        '$path $why'
      else if (run.isEmpty && hc.isEmpty)
        for (final file in files) '$file ${left[file]}',
  };
  if (refusals.isNotEmpty) throw FlakesException(refusals.join('\n'));
  return (run: run, hc: hc, left: left);
}

/// The library annotations that can keep a file's tests from running on a
/// machine, as dart format leaves them, at a line's start.
final _annotated = RegExp(r'^@(\w+\.)?(Tags|TestOn)\(', multiLine: true);

/// The tag of [hcTests] as a string, which a file gives its tests it by.
final _hcNamed = RegExp('[\'"]${hcTests.tag}[\'"]');

/// Which of [files], test files from [package]'s folder in the repository at
/// [root], a machine of [tryMachinesRun] runs no test of, [notRun], each with
/// why, in words that follow its name; and those with tests that [hcTests]'
/// own script runs, [hc] (test_file_tags.dart's testFilesNotRun and
/// testFilesApart).
///
/// Throws an exception, in words, for an annotation it can't read.
typedef TestFilesRead =
    ({Map<String, String> notRun, List<String> hc}) Function(
      String root,
      String package,
      List<String> files,
    );

/// Of [files], test files from [root], those whose tests their part's
/// machines can't run, [notRun], each with why, in words that follow its
/// name, and the server's with tests that start [hc]'s core ([hcTests]), as
/// [read] reads those that may hold one alone.
({Map<String, String> notRun, List<String> hc}) _readOf(
  String root,
  Iterable<String> files,
  TestFilesRead read,
) {
  final annotated = <String, List<String>>{};
  for (final file in files) {
    final text = File('$root/$file').readAsStringSync();
    final at = file.indexOf('/');
    if (!_annotated.hasMatch(text) &&
        !(file.startsWith('${hcTests.package}/') && _hcNamed.hasMatch(text))) {
      continue;
    }
    annotated
        .putIfAbsent(file.substring(0, at), () => [])
        .add(file.substring(at + 1));
  }
  final notRun = <String, String>{};
  final hc = <String>[];
  for (final MapEntry(key: package, value: files) in annotated.entries) {
    final found = read(root, package, files);
    found.notRun.forEach((file, why) => notRun['$package/$file'] = why);
    hc.addAll([for (final file in found.hc) '$package/$file']);
  }
  return (notRun: notRun, hc: hc);
}

/// How many machines [count] files take that [part]'s script runs: as many
/// a machine as a check gives it of its own [tests]; one for tool/test's,
/// which no check runs, and for hc's, as a check's one job runs all of them.
int _machinesOf(
  String root,
  String part,
  List<String>? tests,
  int count,
  bool Function(String file) holds,
) {
  if (tests == null) return 1;
  final all = ciPartFilesIn(root, part).where(holds).length;
  final machines = ciJobsFor(root, [(part, true)])[part]!;
  return min(count, (count * machines / all).ceil());
}
