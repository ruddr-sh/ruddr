import 'dart:io';

import 'package:test/test.dart';

import '../../../tool/live/night.dart';
import 'failing_line.dart';

/// Meets [agent]'s installed version as the night does, as the test that calls
/// it: it passes with nothing new to meet, or once the version is met. One that
/// couldn't start is skipped with why, which the night's mail says
/// (tool/ci/nightly.sh). One that differs fails, each difference a failing test
/// by its own words, as the mail names those. What a version changed that fails
/// nothing is printed, which its json report keeps and the mail carries too
/// (S917).
Future<void> tonight(String agent) async {
  final nights = NightRuns.here();
  addTearDown(nights.close);
  final end = await nights.meet(agent);
  for (final what in end.changed) {
    // By print, as a json report keeps nothing written to stdout itself.
    // ignore: avoid_print
    print(changedLine(what));
  }
  switch (end) {
    case NothingNew(:final why):
      stdout.writeln('nothing new to meet: $why');
    case Met(:final version):
      stdout.writeln('met $version');
    case NotRun(:final why):
      markTestSkipped(why);
    case Differs(:final differs):
      differs.indexed.map(failingLine).forEach(stdout.writeln);
      fail('the live run failed:\n${differs.join('\n')}');
  }
}

/// The line that says a version changed [what], as nightly.sh reads it in the
/// test's json report.
String changedLine(String what) => 'changed: $what';
