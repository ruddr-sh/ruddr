// The hunt for flaky tests on GitHub's machines (L525;
// .github/workflows/flakes.yml): what each machine runs, and the table of
// what they found.
//
//   dart run tool/ci_flakes.dart deal <times> alone|batch [<file>...]
//   dart run tool/ci_flakes.dart table <deal's file> <reports' folder>
//
// Run it from ruddr_server. `deal` prints the hunt's jobs on one line, as
// the workflow's matrix reads them ([flakeJobs]): every part's tests
// <times> times over, or the files given, each from the repository's root,
// <times> times, alone or in a batch. For a times that's no number of 1 or
// more, and for a file no part's tests hold, it prints why instead, for the
// hunt's summary, and exits 1.
//
// `table` prints, in Markdown, what the runs those jobs made found
// ([flakesTable]), from the reports tool/ci/flakes.sh wrote, each job's
// in <reports' folder>/<job's folder>.
//
// It imports nothing of the server's beyond the paths' reading, so it
// starts in seconds (ci_touched.dart).
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:yaml/yaml.dart';

import 'ci_part_tests.dart';
import 'ci_touched.dart';

/// The workflow whose jobs the hunt's machines are set up as.
const ciWorkflow = '.github/workflows/ci.yml';

/// What the hunt can't deal, in words for whoever started it.
final class FlakesException implements Exception {
  FlakesException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The company a hunt's files run in: each alone, or together in one run,
/// as a land runs its failing files again (tool/ci/flakes.sh).
enum FlakeCompany { alone, batch }

/// One machine of the hunt: its [part], its [place] among its part's, from
/// 1, the package's folder the part's tests run [from], what its setup
/// takes, as the part's job in [ciWorkflow] gives it ([needs] and
/// [packages]), and its [runs], in order, each a word of
/// tool/ci/flakes.sh's.
typedef FlakeJob = ({
  String part,
  int place,
  String from,
  String needs,
  String packages,
  List<String> runs,
});

/// A [job]'s folder in the hunt's reports, and its artifact's name.
String flakeFolder(FlakeJob job) => '${job.part}-${job.place}';

/// The hunt's jobs in the repository at [root], at most [ciMachines]
/// (L525).
///
/// With no [files], every part's tests, [times] times over. Each part has
/// as many machines as the CI gives its tests when a change touches every
/// part ([ciJobsFor]), and the app's the ones of the jobs that run no tests
/// too. A first round deals a part's files to a job for each of its
/// machines, as the CI does, and each round after to one job more, so other
/// files run beside each file; the jobs go to the machines in turn. A part
/// of one job, as the client's, runs whole each round.
///
/// With [files], each from [root], those [times] times, in [company], over
/// as many machines as they have runs, the parts they're of sharing
/// [ciMachines] evenly.
///
/// Throws [FlakesException] for a [times] under 1 and for a file no part
/// runs, and [FileSystemException] when the CI's files can't be read.
List<FlakeJob> flakeJobs(
  String root, {
  required int times,
  List<String> files = const [],
  FlakeCompany company = FlakeCompany.alone,
}) {
  if (times < 1) {
    throw FlakesException('$times times over: give 1 or more');
  }
  final tests = ciPartTestsIn(root);
  final runs = files.isEmpty
      ? _everyPart(root, tests.keys, times)
      : _filesRuns(root, tests, files, times, company);
  final setups = ciSetupsIn(root);
  return [
    for (final MapEntry(key: part, value: (:machines, :runs)) in runs.entries)
      for (var place = 1; place <= machines; place++)
        (
          part: part,
          place: place,
          from: tests[part]!.first.split('/').first,
          needs: setups[part]?.needs ?? '',
          packages: setups[part]?.packages ?? '',
          runs: [
            for (var at = place - 1; at < runs.length; at += machines) runs[at],
          ],
        ),
  ];
}

/// Each part's machines and its runs, in order.
typedef _Runs = Map<String, ({int machines, List<String> runs})>;

/// The runs of [parts]' tests whole, [times] times over ([flakeJobs]).
_Runs _everyPart(String root, Iterable<String> parts, int times) {
  final deal = ciJobsFor([
    for (final (name, _) in ciPartsIn(root)) (name, true),
  ]);
  final rest = ciJobs.singleWhere((job) => job.machines == null).name;
  final others = [
    for (final part in parts)
      if (part != rest) deal[part]!,
  ].fold(0, (sum, machines) => sum + machines);
  return {
    for (final part in parts)
      if (part == rest ? ciMachines - others : deal[part]! case final machines)
        part: (
          machines: machines,
          runs: [
            for (var round = 0; round < times; round++)
              if (machines == 1 ? 1 : machines + round case final jobs)
                for (var job = 1; job <= jobs; job++) '$job/$jobs',
          ],
        ),
  };
}

/// The runs of [files], each of the part whose [tests] hold it, [times]
/// times, in [company] ([flakeJobs]).
_Runs _filesRuns(
  String root,
  Map<String, List<String>> tests,
  List<String> files,
  int times,
  FlakeCompany company,
) {
  final ofPart = ciFilesByPart(root, tests, files);
  List<String> runsOf(List<String> files) => [
    for (var time = 0; time < times; time++)
      ...switch (company) {
        FlakeCompany.alone => [for (final file in files) 'alone:$file'],
        FlakeCompany.batch => ['batch:${files.join(',')}'],
      },
  ];
  final share = ciMachines ~/ ofPart.length;
  return {
    for (final MapEntry(key: part, value: files) in ofPart.entries)
      if (runsOf(files) case final runs)
        part: (machines: min(share, runs.length), runs: runs),
  };
}

/// [files], each from [root], by the part whose [tests] hold it
/// ([ciPartTestsIn]), each from its part's package's folder.
///
/// Throws [FlakesException] for one that's no test file of a part's.
Map<String, List<String>> ciFilesByPart(
  String root,
  Map<String, List<String>> tests,
  Iterable<String> files,
) {
  final ofPart = <String, List<String>>{};
  for (final file in {...files}) {
    final part = tests.entries
        .where(
          (part) => part.value.any(
            (each) => each.endsWith('/') ? file.startsWith(each) : file == each,
          ),
        )
        .firstOrNull
        ?.key;
    if (part == null ||
        !file.endsWith('_test.dart') ||
        !File('$root/$file').existsSync()) {
      throw FlakesException(
        'no part runs $file: give a test file of a part\'s from the '
        'repository\'s root, as ruddr_server/test/chats/a_test.dart',
      );
    }
    ofPart
        .putIfAbsent(part, () => [])
        .add(file.substring(file.indexOf('/') + 1));
  }
  return ofPart;
}

/// What each job of [ciWorkflow] in the repository at [root] gives its
/// setup, by the job's name, so the hunt's machines are the check's.
Map<String, ({String needs, String packages})> ciSetupsIn(String root) {
  final workflow =
      loadYaml(File('$root/$ciWorkflow').readAsStringSync()) as YamlMap;
  return {
    for (final MapEntry(:key, :value) in (workflow['jobs'] as YamlMap).entries)
      for (final step in value['steps'] as YamlList)
        if (step case {
          'uses': './.github/actions/setup',
          'with': final YamlMap given,
        })
          '$key': (
            needs: '${given['needs'] ?? ''}',
            packages: '${given['packages'] ?? ''}',
          ),
  };
}

/// [jobs] as the workflow's matrix takes them, on one line: each its
/// [FlakeJob]'s fields, its runs apart by a space, with its folder.
String flakeMatrix(List<FlakeJob> jobs) => jsonEncode([
  for (final job in jobs)
    {
      'name': '${job.part} ${job.place}',
      'folder': flakeFolder(job),
      'part': job.part,
      'from': job.from,
      'needs': job.needs,
      'packages': job.packages,
      'runs': job.runs.join(' '),
    },
]);

/// The jobs [matrix], [flakeMatrix]'s, gives.
List<FlakeJob> flakeJobsOf(String matrix) => [
  for (final job in jsonDecode(matrix) as List<Object?>)
    if (job case {
      'folder': final String folder,
      'part': final String part,
      'from': final String from,
      'needs': final String needs,
      'packages': final String packages,
      'runs': final String runs,
    })
      (
        part: part,
        place: int.parse(folder.substring(part.length + 1)),
        from: from,
        needs: needs,
        packages: packages,
        runs: runs.split(' '),
      ),
];

/// One run of the hunt: [job]'s [at]th, from 1, [run] as
/// tool/ci/flakes.sh takes it; its [exit] and its [seconds], null for one
/// that didn't end, as one a cancelled hunt cut short or never started.
typedef FlakeRun = ({
  FlakeJob job,
  int at,
  String run,
  int? exit,
  int? seconds,
});

/// How many times one test ran and failed, and its first failure: its
/// words, and the run it came in.
final class RanTally {
  int ran = 0;
  int failed = 0;

  /// Whether it's a test of its own, not what a report hides while it
  /// passes, as a file's loading or a group's setUpAll.
  bool shown = false;
  ({String words, FlakeRun run})? first;

  void failedIn(FlakeRun run, String words) {
    failed++;
    shown = true;
    first ??= (words: words, run: run);
  }
}

/// A test, by its file, from the repository's root, and its name.
typedef RanTest = ({String file, String name});

/// What the runs of [jobs] found, in Markdown, from their reports in
/// [reports], as tool/ci/flakes.sh wrote them (L525): a table of the tests
/// that failed at least once and passed at least once, each with how often
/// and its first failure; apart, one of those that failed every time they
/// ran, which are broken rather than flaky; and the runs that failed with
/// no test of theirs failing, as one whose tests didn't compile. It says
/// first how much ran, as a hunt that gave way to a check is cut short.
///
/// A test that never ended fails there when its run ended, as one stopped
/// for a hang; in a run the hunt itself was cut short in, it counts for
/// nothing.
String flakesTable(List<FlakeJob> jobs, Directory reports) {
  final (:runs, :tallies, :outside) = foundIn(jobs, reports);
  final failing =
      [
        for (final MapEntry(key: test, value: tally) in tallies.entries)
          if (tally.failed > 0) (test, tally),
      ]..sort((a, b) {
        final byShare = (b.$2.failed / b.$2.ran).compareTo(
          a.$2.failed / a.$2.ran,
        );
        return byShare != 0 ? byShare : '${a.$1}'.compareTo('${b.$1}');
      });
  final flaky = [
    for (final each in failing)
      if (each.$2.failed < each.$2.ran) each,
  ];
  final broken = [
    for (final each in failing)
      if (each.$2.failed == each.$2.ran) each,
  ];
  final tests = tallies.values.where((tally) => tally.shown).length;
  final ended = runs.where((run) => run.exit != null).length;
  return [
    '# ${_count(flaky.length, 'flaky test')}',
    '',
    '${_count(tests, 'test')} ran, in $ended of '
        '${_count(runs.length, 'run')}.',
    if (ended < runs.length) ...[
      '',
      'The other ${_count(runs.length - ended, 'run')} didn\'t end: the hunt '
          'gave way to a unit\'s check, or a machine was lost: '
          '${_cutShort(runs)}.',
    ],
    if (flaky.isNotEmpty) ...['', ..._rows(flaky)],
    if (broken.isNotEmpty) ...[
      '',
      '## ${_count(broken.length, 'broken test')}',
      '',
      'Failed every time they ran, so they aren\'t flaky.',
      '',
      ..._rows(broken),
    ],
    if (outside.isNotEmpty) ...[
      '',
      '## ${_count(outside.length, 'run')} that failed with no test failing',
      '',
      for (final run in outside)
        '- ${_where(run)}: exit ${run.exit} after ${run.seconds} s'
            '${stoppedAtLimit(run) ? ', stopped as it went on too long' : ''}',
    ],
    '',
  ].join('\n');
}

/// What the runs of [jobs] found, from their reports in [reports], as
/// tool/ci/flakes.sh wrote them: the runs, the first of each machine, then
/// the second, with how each ended; each test they ran, with how often; and
/// the runs that failed with no test of theirs failing.
({
  List<FlakeRun> runs,
  Map<RanTest, RanTally> tallies,
  List<FlakeRun> outside,
})
foundIn(List<FlakeJob> jobs, Directory reports) {
  final most = [for (final job in jobs) job.runs.length].fold(0, max);
  final runs = [
    for (var at = 1; at <= most; at++)
      for (final job in jobs)
        if (at <= job.runs.length) _runIn(reports, job, at, job.runs[at - 1]),
  ];
  final tallies = <RanTest, RanTally>{};
  final outside = <FlakeRun>[];
  for (final run in runs) {
    final report = File(
      '${reports.path}/${flakeFolder(run.job)}/${run.at}.json',
    );
    final failed = report.existsSync() && _read(report, run, tallies);
    if (run.exit case final exit? when exit != 0 && !failed) outside.add(run);
  }
  return (runs: runs, tallies: tallies, outside: outside);
}

/// The [at]th run of [job], [run], with how it ended, from [reports].
FlakeRun _runIn(Directory reports, FlakeJob job, int at, String run) {
  final ended = File('${reports.path}/${flakeFolder(job)}/$at.ended');
  final words = ended.existsSync()
      ? ended.readAsStringSync().trim().split(' ')
      : const <String>[];
  return (
    job: job,
    at: at,
    run: run,
    exit: words.length == 2 ? int.tryParse(words[0]) : null,
    seconds: words.length == 2 ? int.tryParse(words[1]) : null,
  );
}

/// Whether [run] was ended at its limit: timeout's exits for it.
bool stoppedAtLimit(FlakeRun run) => run.exit == 124 || run.exit == 137;

/// Adds to [tallies] each test [report], [run]'s, tells of, but those it
/// skipped; returns whether one failed. It holds one dart test's or
/// flutter test's json events, or several's, one after another, each from
/// its start, as units.sh writes them.
bool _read(File report, FlakeRun run, Map<RanTest, RanTally> tallies) {
  var anyFailed = false;
  final suites = <int, String>{};
  final started = <int, _Started>{};
  void failed(_Started test, String words) {
    anyFailed = true;
    test.counted = true;
    tallies[test.test]!.failedIn(run, words);
  }

  // Counts the tests that never ended, in a run that did.
  void ended() {
    if (run.exit == null) return;
    for (final test in started.values) {
      if (test.done) continue;
      tallies.putIfAbsent(test.test, RanTally.new).ran++;
      failed(
        test,
        test.error ??
            'never ended: its run ${stoppedAtLimit(run) ? 'was stopped after ${run.seconds} s' : 'ended with exit ${run.exit}'}',
      );
    }
  }

  for (final line in const LineSplitter().convert(
    utf8.decode(report.readAsBytesSync(), allowMalformed: true),
  )) {
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      // A line cut short as its run was ended.
      continue;
    }
    switch (event) {
      case {'type': 'start'}:
        ended();
        suites.clear();
        started.clear();
      case {
        'type': 'suite',
        'suite': {'id': final int id, 'path': final String path},
      }:
        suites[id] = path;
      case {
        'type': 'testStart',
        'test': {
          'id': final int id,
          'name': final String name,
          'suiteID': final int suite,
        },
      }:
        started[id] = _Started(
          _testOf(run.job.from, suites[suite] ?? '', name),
        );
      case {
        'type': 'print',
        'testID': final int id,
        'message': final String message,
      }:
        started[id]?.printed.add(message);
      case {
        'type': 'error',
        'testID': final int id,
        'error': final String error,
      }:
        final test = started[id];
        test?.failed(error);
        // One that comes once its test ended fails it still.
        if (test != null && test.done && !test.counted) {
          failed(test, test.error!);
        }
      case {
        'type': 'testDone',
        'testID': final int id,
        'result': final String result,
      }:
        final test = started[id];
        if (test == null) continue;
        test.done = true;
        if (event['skipped'] == true) continue;
        final tally = tallies.putIfAbsent(test.test, RanTally.new)..ran += 1;
        if (event['hidden'] != true) tally.shown = true;
        if (result != 'success') failed(test, test.error ?? result);
    }
  }
  ended();
  return anyFailed;
}

/// A test a report tells of: what it printed, its first error, whether it's
/// [done], and whether its failure is [counted].
final class _Started {
  _Started(this.test);

  final RanTest test;
  final printed = <String>[];
  String? error;
  bool done = false;
  bool counted = false;

  /// Takes [words], an error's. Flutter's framework prints a widget test's
  /// exception, and its error says only that it's above: that one's words
  /// are the printed ones, from under their heading to their first blank
  /// line, before the stack.
  void failed(String words) {
    if (error != null) return;
    error = words;
    if (!words.startsWith('Test failed. See exception logs above.')) return;
    final lines = const LineSplitter().convert(printed.join('\n'));
    final heading = lines.indexWhere(
      (line) => line.contains('╡ EXCEPTION CAUGHT BY'),
    );
    if (heading < 0) return;
    error = lines
        .skip(heading + 1)
        .takeWhile((line) => line.trim().isNotEmpty)
        .join('\n');
  }
}

/// The test a report names [name], of the suite at [path], run from the
/// folder [package]: its file from the repository's root, a batch's test
/// by its own file, which its name starts with (test_batches.dart).
RanTest _testOf(String package, String path, String name) {
  final from = path.lastIndexOf('/$package/');
  final file = from < 0 ? path : path.substring(from + package.length + 2);
  if (file.contains('.dart_tool/test_batches/')) {
    final batched = RegExp(
      r'^(\S+_test\.dart) (.*)$',
      dotAll: true,
    ).firstMatch(name);
    if (batched != null) {
      return (file: '$package/${batched[1]}', name: batched[2]!);
    }
  }
  return (file: '$package/$file', name: name.replaceAll(path, file));
}

/// The table's lines for [tests], each with its tally.
List<String> _rows(List<(RanTest, RanTally)> tests) => [
  '| Test | Failed | Its first failure |',
  '|---|---|---|',
  for (final (test, tally) in tests)
    '| ${_code(test.file)}<br>${_code(test.name)} '
        '| ${tally.failed} of ${tally.ran} '
        '| ${_where(tally.first!.run)}<br>${_code(tally.first!.words)} |',
];

/// Where [run] ran, and what to give tool/ci/flakes.sh to run it again.
String _where(FlakeRun run) =>
    '${run.job.part} ${run.job.place}, run ${run.at}: '
    '${_code('${run.job.part} ${run.run}')}';

/// The jobs of [runs] with some that didn't end, each with how many.
String _cutShort(List<FlakeRun> runs) {
  final missing = <String, int>{};
  for (final run in runs) {
    if (run.exit != null) continue;
    final job = '${run.job.part} ${run.job.place}';
    missing[job] = (missing[job] ?? 0) + 1;
  }
  return [
    for (final MapEntry(key: job, value: count) in missing.entries)
      '$job, $count',
  ].join('; ');
}

/// How many of a failure's lines a row shows, and of a line's letters: the
/// job's log holds the rest.
const _rowLines = 12;
const _rowLetters = 300;

/// [words] in a table's cell: each line as code, so nothing in it is read
/// as Markdown but a bar, which ends a cell in code too.
String _code(String words) {
  final lines = [
    for (final line in const LineSplitter().convert(words))
      if (line.trim().isNotEmpty) line.trimRight(),
  ];
  String cell(String line) {
    final kept = line.length > _rowLetters
        ? '${line.substring(0, _rowLetters)}…'
        : line;
    return '`${kept.replaceAll('`', "'").replaceAll('|', r'\|')}`';
  }

  return [
    ...lines.take(_rowLines).map(cell),
    if (lines.length > _rowLines) '…',
  ].join('<br>');
}

/// [count] of [what], as `1 test` and `2 tests`; `no tests` for none.
String _count(int count, String what) =>
    '${count == 0 ? 'No' : count} $what${count == 1 ? '' : 's'}';

void main(List<String> args) {
  final root = Directory.current.parent.path;
  switch (args) {
    case [
      'deal',
      final times,
      final company && ('alone' || 'batch'),
      ...final files,
    ]:
      try {
        final jobs = flakeJobs(
          root,
          times:
              int.tryParse(times) ??
              (throw FlakesException('$times times over: give a number')),
          files: files,
          company: FlakeCompany.values.byName(company),
        );
        stdout.writeln(flakeMatrix(jobs));
      } on FlakesException catch (error) {
        stdout.writeln('Nothing ran: $error.');
        exitCode = 1;
      }
    case ['table', final deal, final reports]:
      stdout.write(
        flakesTable(
          flakeJobsOf(File(deal).readAsStringSync()),
          Directory(reports),
        ),
      );
    default:
      stderr.writeln(
        'usage: ci_flakes.dart deal <times> alone|batch [<file>...] | '
        'table <deal> <reports>',
      );
      exit(64);
  }
}
