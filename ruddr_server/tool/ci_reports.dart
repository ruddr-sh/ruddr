// What the tests on GitHub's machines say, read from their json reports
// (dart test's and flutter test's `--file-reporter json:<path>`): each test
// a report tells of, for the hunt for flaky tests (L525; ci_flakes.dart)
// and for the night's run (S635; ci_finding.dart).
import 'dart:convert';
import 'dart:io';

/// A test as a report tells of it: its [file], from the folder its tests
/// ran from, a batch's by its own file, which its name starts with
/// (test_batches.dart); and its [name] in it.
final class ReportedTest {
  ReportedTest._(this.file, this.name);

  final String file;
  final String name;
  final _printed = <String>[];

  /// What it said as it failed: its first error's words; null for one that
  /// didn't fail.
  String? failure;

  /// Whether it ended, else its run was ended first, as for a hang.
  bool ended = false;

  /// Whether it was skipped, and whether the report hides it while it
  /// passes, as a file's loading or a group's setUpAll.
  bool skipped = false;
  bool hidden = false;

  /// Takes [words], an error's. Flutter's framework prints a widget test's
  /// exception, and its error says only that it's above: that one's words
  /// are the printed ones, from under their heading to their first blank
  /// line, before the stack.
  void _fails(String words) {
    if (failure != null) return;
    failure = words;
    if (!words.startsWith('Test failed. See exception logs above.')) return;
    final lines = const LineSplitter().convert(_printed.join('\n'));
    final heading = lines.indexWhere(
      (line) => line.contains('╡ EXCEPTION CAUGHT BY'),
    );
    if (heading < 0) return;
    failure = lines
        .skip(heading + 1)
        .takeWhile((line) => line.trim().isNotEmpty)
        .join('\n');
  }
}

/// The tests [report] tells of, in the order they started, run from the
/// folder [package]. It holds one dart test's or flutter test's json
/// events, or several's, one after another, each from its start, as
/// units.sh writes them. A line cut short, as its run was ended, says
/// nothing.
List<ReportedTest> testsReported(File report, {required String package}) {
  final tests = <ReportedTest>[];
  final suites = <int, String>{};
  final started = <int, ReportedTest>{};
  for (final line in const LineSplitter().convert(
    utf8.decode(report.readAsBytesSync(), allowMalformed: true),
  )) {
    final Object? event;
    try {
      event = jsonDecode(line);
    } on FormatException {
      continue;
    }
    switch (event) {
      case {'type': 'start'}:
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
        final test = _testOf(package, suites[suite] ?? '', name);
        started[id] = test;
        tests.add(test);
      case {
        'type': 'print',
        'testID': final int id,
        'message': final String message,
      }:
        started[id]?._printed.add(message);
      case {
        'type': 'error',
        'testID': final int id,
        'error': final String error,
      }:
        // One that comes once its test ended fails it still.
        started[id]?._fails(error);
      case {
        'type': 'testDone',
        'testID': final int id,
        'result': final String result,
      }:
        final test = started[id];
        if (test == null) continue;
        test
          ..ended = true
          ..skipped = event['skipped'] == true
          ..hidden = event['hidden'] == true;
        if (result != 'success') test.failure ??= result;
    }
  }
  return tests;
}

/// The test a report names [name], of the suite at [path], run from the
/// folder [package].
ReportedTest _testOf(String package, String path, String name) {
  final from = path.lastIndexOf('/$package/');
  final file = from < 0 ? path : path.substring(from + package.length + 2);
  if (file.contains('.dart_tool/test_batches/')) {
    final batched = RegExp(
      r'^(\S+_test\.dart) (.*)$',
      dotAll: true,
    ).firstMatch(name);
    if (batched != null) return ReportedTest._(batched[1]!, batched[2]!);
  }
  return ReportedTest._(file, name.replaceAll(path, file));
}
