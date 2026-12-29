// What a night's run on GitHub found (S635, S651): the artifact `finding`,
// which the script that started the run reads in the morning
// (github_night.dart). finding.json holds an entry for each thing checked,
// passed or not:
//
//   [{"name": "test/chats/a_test.dart",
//     "failures": [{"name": "a rest", "words": "Expected: …"}],
//     "again": []}]
//
// `failures` are what failed of it, none when it passed, each with what it
// said; `again`, for one that failed and ran once more by itself, what
// failed of it then, so none for a flake. A thing with no entry wasn't
// checked. finding.md says the same to a person.
//
// tool/ci/rehearsal.sh writes a release's rehearsal's (S651). This tool
// writes the server's tests', in night.yml's last job, from ruddr_server:
//
//   dart run tool/ci_finding.dart failed <reports>...
//   dart run tool/ci_finding.dart write <folder> <again> <reports>...
//
// `failed` prints each test file with a failing test in the json reports of
// the jobs' runs, a path a line, for nightly.sh to run by itself. `write`
// writes the finding into <folder> from those reports and from <again>,
// the report of those files' runs by themselves. A report that isn't
// there, as a lost machine's, says nothing.
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/units/tests_report.dart';

import 'ci_reports.dart';

/// Something that failed: its [name], as a test's, and its [words].
typedef Failure = ({String name, String words});

/// What was found of one thing checked, by its [name], as a test file's:
/// its [failures], none when it passed, and, when it ran again by itself,
/// its failures [again].
typedef Finding = ({
  String name,
  List<Failure> failures,
  List<Failure>? again,
});

/// Whether [finding]'s thing failed, then passed by itself.
bool isFlake(Finding finding) =>
    finding.failures.isNotEmpty && (finding.again?.isEmpty ?? false);

/// Whether [finding]'s thing passed, at once or by itself.
bool passed(Finding finding) => finding.failures.isEmpty || isFlake(finding);

/// The findings [json], a finding.json's text, holds.
///
/// Throws [FormatException] for a text that holds none.
List<Finding> findingsOf(String json) {
  List<Failure> failures(List<Object?> each) => [
    for (final failure in each)
      if (failure case {'name': final String name, 'words': final String words})
        (name: name, words: words)
      else
        throw FormatException('a failure with no name and words', failure),
  ];
  return switch (jsonDecode(json)) {
    final List<Object?> entries => [
      for (final entry in entries)
        if (entry case {
          'name': final String name,
          'failures': final List<Object?> failed,
        })
          (
            name: name,
            failures: failures(failed),
            again: switch (entry['again']) {
              final List<Object?> again => failures(again),
              _ => null,
            },
          )
        else
          throw FormatException('an entry with no name and failures', entry),
    ],
    final other => throw FormatException('no list of entries', other),
  };
}

/// [findings] as a finding.json holds them.
String findingJson(List<Finding> findings) {
  List<Object?> failures(List<Failure> each) => [
    for (final (:name, :words) in each) {'name': name, 'words': words},
  ];
  return jsonEncode([
    for (final (name: name, failures: failed, :again) in findings)
      {
        'name': name,
        'failures': failures(failed),
        if (again != null) 'again': failures(again),
      },
  ]);
}

/// What the server's tests' json [reports] found of each of their files,
/// sorted by path, their failures run again by themselves in the report
/// [again]. A file passed only when a report shows it passing whole, as a
/// land's check reads one (_reportPassedWhole, tests_report.dart); one
/// that neither did nor holds a failing test, as one its machine was lost
/// in, has no finding.
Future<List<Finding>> findingsIn(List<File> reports, File again) async {
  final failed = _failuresIn(reports);
  final whole = await _passedWhole(reports);
  final failedAgain = _failuresIn([again]);
  final wholeAgain = await _passedWhole([again]);
  return [
    for (final file in {...whole, ...failed.keys}.toList()..sort())
      (
        name: file,
        failures: failed[file] ?? const [],
        again: !failed.containsKey(file)
            ? null
            : failedAgain[file] ??
                  (wholeAgain.contains(file) ? const [] : null),
      ),
  ];
}

/// The test files with a failing test in [reports], sorted by path, another
/// package's by its own from ruddr_server (S842); not a batch that didn't
/// load, which is no file to run by itself.
List<String> filesFailedIn(List<File> reports) => [
  for (final file in _failuresIn(reports).keys)
    if (file.startsWith('test/') || file.startsWith('../')) file,
]..sort();

/// The tests that failed in [reports], by their files, each file's in
/// their order; one that never ended among them, as a hang its run was
/// ended in.
Map<String, List<Failure>> _failuresIn(List<File> reports) {
  final failed = <String, List<Failure>>{};
  for (final report in reports) {
    if (!report.existsSync()) continue;
    for (final test in testsReported(report, package: 'ruddr_server')) {
      final words =
          test.failure ??
          (test.ended ? null : 'It never ended: its run was ended first.');
      if (words == null) continue;
      failed.putIfAbsent(test.file, () => []).add((
        name: test.name,
        words: words,
      ));
    }
  }
  return failed;
}

/// The files [reports] show passing whole, as tests_report.dart's shell
/// reads them.
Future<Set<String>> _passedWhole(List<File> reports) async {
  final read = await Process.run('bash', [
    '-c',
    '$testsReportShell\n_reportPassedWhole "\$@"',
    'ci_finding',
    Directory.current.path,
    for (final report in reports) report.path,
  ]);
  if (read.exitCode != 0) {
    throw StateError('the reports couldn\'t be read: ${read.stderr}');
  }
  return {...LineSplitter.split('${read.stdout}')};
}

/// [findings] for a person, in Markdown: how many files passed, then what
/// failed, and what passed by itself, each with its first words.
String findingText(List<Finding> findings) {
  final broken = findings.where((each) => !passed(each));
  final flakes = findings.where(isFlake);
  String files(int count) => '$count ${count == 1 ? 'file' : 'files'}';
  List<String> told(String title, Iterable<Finding> each) => [
    if (each.isNotEmpty) ...['', '## $title'],
    for (final finding in each) ...[
      '',
      '**`${finding.name}`**',
      for (final (:name, :words) in finding.failures) ...[
        '',
        '- `${name.replaceAll('`', "'")}`',
        '',
        '  ~~~',
        for (final line in LineSplitter.split(words)) '  $line',
        '  ~~~',
      ],
    ],
  ];
  return [
    '# ${broken.isEmpty ? 'Nothing failed' : '${files(broken.length)} failed'}'
        '${flakes.isEmpty ? '' : ', and ${files(flakes.length)} passed only alone'}',
    '',
    '${files(findings.where(passed).length)} of the ${findings.length} that ran passed.',
    ...told('Failed', broken),
    ...told('Failed, then passed alone', flakes),
    '',
  ].join('\n');
}

Future<void> main(List<String> args) async {
  switch (args) {
    case ['failed', ...final reports]:
      filesFailedIn([...reports.map(File.new)]).forEach(stdout.writeln);
    case ['write', final folder, final again, ...final reports]:
      final findings = await findingsIn([
        ...reports.map(File.new),
      ], File(again));
      await Directory(folder).create(recursive: true);
      await File('$folder/finding.json').writeAsString(findingJson(findings));
      await File('$folder/finding.md').writeAsString(findingText(findings));
    default:
      stderr.writeln(
        'usage: ci_finding.dart failed <reports>... | '
        'write <folder> <again> <reports>...',
      );
      exit(64);
  }
}
