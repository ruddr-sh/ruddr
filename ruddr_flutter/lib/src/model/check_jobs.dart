import 'dart:math' as math;

import 'package:flutter/foundation.dart';

import 'check_kinds.dart' show checkNameOf, sortedByNumbers;
import 'review_checks.dart';

// A PR's checks by job, as its review lists them (A814; github.md, *The Checks list
// says how far they are, then each job*; design page 163), and about how long is
// left of them.

/// A job of a PR's checks, by what stands before a check's parentheses
/// ([checkNameOf]): its [runs], by their names, their numbers as numbers, so that
/// one keeps its place as it ends and as it's asked again.
@immutable
class CheckJob {
  CheckJob(this.name, Iterable<ReviewChecksRow> runs)
    : runs = List.unmodifiable(
        // Two of one name stand as they were made.
        sortedByNumbers(
          _sorted([
            ...runs,
          ], (a, b) => (a.number ?? 0).compareTo(b.number ?? 0)),
          (run) => run.name,
        ),
      );

  final String name;
  final List<ReviewChecksRow> runs;

  /// Its runs by their ids.
  late final Map<String, ReviewChecksRow> byId = {
    for (final run in runs) run.id: run,
  };

  /// What a run's name tells it from the job's others by, [checkNameOf]'s `which`:
  /// its [start], and from the word on where it isn't as another's that begins as it
  /// does, its [end], which is what stays of one too long for its row.
  ({String start, String end}) namedApart(ReviewChecksRow run) =>
      _apart[run.id] ??= _namedApart(run);
  final _apart = <String, ({String start, String end})>{};

  /// The names of all its [runs], a line each, which is what [namedApart] goes by.
  late final names = runs.map((run) => run.name).join('\n');

  ({String start, String end}) _namedApart(ReviewChecksRow run) {
    final name = _whichOf(run);
    final first = name.split(' ').first;
    var same = name.length;
    for (final other in runs) {
      if (other.id == run.id) continue;
      final its = _whichOf(other);
      if (its.split(' ').first != first) continue;
      var at = 0;
      while (at < same && at < its.length && name[at] == its[at]) {
        at++;
      }
      same = at;
    }
    if (same == name.length) return (start: name, end: '');
    final word = name.lastIndexOf(' ', same - 1) + 1;
    return (start: name.substring(0, word), end: name.substring(word));
  }

  static String _whichOf(ReviewChecksRow run) =>
      checkNameOf(run.name).which ?? run.name;

  /// Whether it's a check alone, which has no other run.
  bool get alone => runs.length == 1;

  /// Up to how many runs a job lists, with no square for each.
  static const _fewest = 5;

  /// Whether it has a square for each of its runs.
  bool get squared => runs.length > _fewest;

  int standing(ReviewChecksState state) =>
      runs.where((run) => run.state == state).length;

  int get running => standing(ReviewChecksState.running);
  int get done => runs.length - running;

  /// Whether one of them failed, or was cancelled.
  bool get notSuccessful => runs.any((run) => run.notSuccessful);

  /// The lowest of its runs' numbers, by which it was made before another; null
  /// where none has one, as a commit's status.
  int? get first {
    int? first;
    for (final run in runs) {
      if (run.number case final number?) {
        first = first == null ? number : math.min(first, number);
      }
    }
    return first;
  }

  /// Every run of it, as it's listed open: what failed, then what was cancelled,
  /// each the soonest first; what goes, the longest first; what waits its turn;
  /// then those that ended, the slowest first, and last what took no time, as a
  /// skipped one.
  List<ReviewChecksRow> get listed => [
    ..._unsuccessful,
    ..._going,
    for (final run in runs)
      if (run.waiting) run,
    ..._sorted([
      for (final run in runs)
        if (run.state != ReviewChecksState.running && !run.notSuccessful) run,
    ], (a, b) => (b.took ?? _none).compareTo(a.took ?? _none)),
  ];

  /// What it lists under its squares until it's opened: what failed or was
  /// cancelled, then what goes, the longest first, each five at most, else four.
  /// One that waits its turn isn't among them.
  ({List<ReviewChecksRow> failed, List<ReviewChecksRow> going}) get told {
    List<ReviewChecksRow> few(List<ReviewChecksRow> of) =>
        of.length > _fewest ? of.sublist(0, _fewest - 1) : of;
    return (failed: few(_unsuccessful), going: few(_going));
  }

  List<ReviewChecksRow> get _unsuccessful => [
    ..._by(ReviewChecksState.failed, (run) => run.endedAt),
    ..._by(ReviewChecksState.cancelled, (run) => run.endedAt),
  ];

  List<ReviewChecksRow> get _going => [
    for (final run in _by(ReviewChecksState.running, (run) => run.startedAt))
      if (!run.waiting) run,
  ];

  /// Those that stand as [state], by when [at] says, the soonest first, one it says
  /// nothing of last.
  List<ReviewChecksRow> _by(
    ReviewChecksState state,
    DateTime? Function(ReviewChecksRow run) at,
  ) => _sorted(
    [
      for (final run in runs)
        if (run.state == state) run,
    ],
    (a, b) => switch ((at(a), at(b))) {
      (final a?, final b?) => a.compareTo(b),
      (null, null) => 0,
      (null, _) => 1,
      (_, null) => -1,
    },
  );

  static const _none = Duration(microseconds: -1);

  /// [runs] by [by], those equal in the order they stood.
  static List<ReviewChecksRow> _sorted(
    List<ReviewChecksRow> runs,
    int Function(ReviewChecksRow a, ReviewChecksRow b) by,
  ) {
    mergeSort(runs, compare: by);
    return runs;
  }

  /// The middle time of those of it that ran to an end, what one of them usually
  /// takes; null while none has.
  Duration? get usual {
    final times = [
      for (final run in runs)
        if (run.state != ReviewChecksState.cancelled) ?run.took,
    ]..sort();
    if (times.isEmpty) return null;
    final middle = times.length ~/ 2;
    return times.length.isOdd
        ? times[middle]
        : (times[middle - 1] + times[middle]) ~/ 2;
  }

  /// About how long is left at [now] of the last of it to end, by what one of them
  /// usually takes; null where none has ended to go by, and none left once they all
  /// have.
  Duration? leftAt(DateTime now) {
    if (running == 0) return Duration.zero;
    final usual = this.usual;
    if (usual == null) return null;
    var most = Duration.zero;
    for (final run in runs) {
      if (run.state != ReviewChecksState.running) continue;
      final left = switch (run.startedAt) {
        final began? when !run.waiting => usual - now.difference(began),
        _ => usual,
      };
      if (left > most) most = left;
    }
    return most;
  }

  @override
  bool operator ==(Object other) =>
      other is CheckJob && other.name == name && listEquals(other.runs, runs);

  @override
  int get hashCode => Object.hash(name, Object.hashAll(runs));
}

/// The jobs of [checks], those with a failure first, then those that run, then the
/// rest, each other's equal as they were made, by the lowest number among its runs
/// ([CheckJob.first]), so that one asked again whole was made last; those with none
/// last, by their names. They're made once for the [checks] they're of, which each of
/// what shows them asks for.
List<CheckJob> checkJobsOf(ReviewChecks checks) =>
    _jobs[checks] ??= List.unmodifiable(_jobsOf(checks));

final _jobs = Expando<List<CheckJob>>();

List<CheckJob> _jobsOf(ReviewChecks checks) {
  final runs = <String, List<ReviewChecksRow>>{};
  for (final row in checks.rows) {
    (runs[checkNameOf(row.name).kind] ??= []).add(row);
  }
  final jobs = [
    for (final job in sortedByNumbers([
      for (final MapEntry(:key, :value) in runs.entries) CheckJob(key, value),
    ], (job) => job.name))
      (job: job, first: job.first),
  ];
  int stands(CheckJob job) => job.notSuccessful
      ? 0
      : job.running > 0
      ? 1
      : 2;
  mergeSort(
    jobs,
    compare: (a, b) {
      final order = stands(a.job).compareTo(stands(b.job));
      if (order != 0) return order;
      return switch ((a.first, b.first)) {
        (final a?, final b?) => a.compareTo(b),
        (null, null) => 0,
        (null, _) => 1,
        (_, null) => -1,
      };
    },
  );
  return [for (final (:job, first: _) in jobs) job];
}

/// When the first of [checks] began, and the last of them ended, once they all have.
({DateTime? began, DateTime? ended}) checksSpanOf(ReviewChecks checks) {
  DateTime? began;
  DateTime? ended;
  for (final ReviewChecksRow(:startedAt, :endedAt) in checks.rows) {
    if (startedAt != null && (began == null || startedAt.isBefore(began))) {
      began = startedAt;
    }
    if (endedAt != null && (ended == null || endedAt.isAfter(ended))) {
      ended = endedAt;
    }
  }
  return (began: began, ended: checks.runningChecks > 0 ? null : ended);
}

/// About how long is left at [now] of [jobs]: the longest of what still runs or
/// waits, each by the runs of its own job that ended ([CheckJob.leftAt]); null while
/// one of them has none to go by.
Duration? checksLeftAt(List<CheckJob> jobs, DateTime now) {
  var most = Duration.zero;
  for (final job in jobs) {
    final left = job.leftAt(now);
    if (left == null) return null;
    if (left > most) most = left;
  }
  return most;
}
