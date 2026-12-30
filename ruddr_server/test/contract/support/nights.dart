import 'dart:io';

import 'package:test/test.dart';

import '../../../tool/live/night.dart';
import 'failing_line.dart';

/// Meets [agent]'s installed version as the night does, as the test that calls
/// it: it passes with nothing new to meet, or once the version is met. One that
/// couldn't start is skipped with why, which the night's mail says
/// (tool/ci/nightly.sh). One that differs fails, each difference a failing test
/// by its own words, as the mail names those.
Future<void> tonight(String agent) async {
  final nights = NightRuns.here();
  addTearDown(nights.close);
  switch (await nights.meet(agent)) {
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
