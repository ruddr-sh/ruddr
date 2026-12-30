/// A job of Actions as an opened check draws it (S970; design page 149): its
/// steps, and the log GitHub gives of all of them in one text, a time at each
/// line, read by GitHub's own marks alone.
library;

import 'dart:math' as math;

import 'package:ruddr_client/find_words.dart';

import '../generated/protocol.dart';
import 'check_end.dart';

/// How a composite action's own step ended, as its `##[end-action …]` says it,
/// after the step's `continue-on-error`: `success` for one whose failure that
/// lets by.
final _concluded = RegExp(r'##\[end-action [^\]]*;conclusion=([a-z]+)');

/// The time GitHub puts before each line, and the space after it. A step that
/// writes several lines at once has one before the first of them alone.
final _written = RegExp(r'^(\d{4}-\d\d-\d\dT\d\d:\d\d:\d\d(?:\.\d+)?Z) ?');

/// GitHub's mark at a line's start, after its time: its runner's, as
/// `##[group]`, or around each step of a composite action,
/// `##[start-action display=…;id=…]` and `##[end-action id=…;…]`; or its
/// actions' toolkit's for a command, `[command]`.
final _marked = RegExp(
  r'^(?:##\[(group|endgroup|error|warning|notice|debug|command)\]'
  r'|##\[(start-action|end-action) ([^\]]*)\]'
  r'|\[(command)\])',
);

/// [line] of a job's log, its time and its mark apart from its words.
ReviewCheckLine logLineOf(String line) {
  final written = _written.firstMatch(line);
  final words = line.substring(
    written?.end ?? 0,
    line.endsWith('\r') ? line.length - 1 : null,
  );
  final marked = _marked.firstMatch(words);
  final mark = marked?[1] ?? marked?[2] ?? marked?[4];
  return ReviewCheckLine(
    at: written == null ? null : DateTime.parse(written[1]!),
    mark: switch (mark) {
      'group' => ReviewCheckMark.group,
      'endgroup' => ReviewCheckMark.groupEnd,
      'error' => ReviewCheckMark.error,
      'warning' => ReviewCheckMark.warning,
      'notice' => ReviewCheckMark.notice,
      'debug' => ReviewCheckMark.debug,
      'command' => ReviewCheckMark.command,
      'start-action' => ReviewCheckMark.action,
      'end-action' => ReviewCheckMark.actionEnd,
      _ => null,
    },
    text: mark == 'start-action'
        ? _displayIn(marked![3]!)
        : words.substring(marked?.end ?? 0),
  );
}

/// The name that [properties], a `start-action`'s, say to show, as GitHub's
/// runner writes one (`ActionCommand.EscapeValue`); empty for none.
String _displayIn(String properties) {
  const name = 'display=';
  final display = properties
      .split(';')
      .where((property) => property.startsWith(name))
      .firstOrNull;
  if (display == null) return '';
  return display
      .substring(name.length)
      .replaceAll('%3B', ';')
      .replaceAll('%0D', '\r')
      .replaceAll('%0A', '\n')
      .replaceAll('%5D', ']')
      .replaceAll('%25', '%');
}

/// The steps of [job], a job of Actions as GitHub gives it
/// (`actions/jobs/{id}`), in their order.
List<ReviewCheckStep> stepsOf(Object? job) => [
  if (job case {'steps': final List<Object?> steps})
    for (final step in steps)
      if (step case {'number': final int number, 'name': final String name})
        ReviewCheckStep(
          number: number,
          name: name,
          state: step['status'] == 'completed'
              ? CheckEnd.of(step['conclusion'])?.stands ??
                    ReviewChecksState.neutral
              : ReviewChecksState.running,
          startedAt: _timeOf(step['started_at']),
          endedAt: _timeOf(step['completed_at']),
        ),
]..sort((a, b) => a.number.compareTo(b.number));

DateTime? _timeOf(Object? at) =>
    at is String ? DateTime.tryParse(at)?.toUtc() : null;

/// Whether [step] ran, as one that was skipped or waits its turn didn't.
bool ranOf(ReviewCheckStep step) =>
    step.startedAt != null && step.state != ReviewChecksState.skipped;

/// The words GitHub names the group with that each step starts with, before
/// what the step runs.
const _run = 'Run ';

/// Which lines of its log each step of a job that ended has, told as the log
/// goes by ([take]), of which it holds nothing but where its steps start and
/// end, however long it is.
///
/// GitHub's marks alone say which step a line is in, as the log names none:
/// - The first step that ran, GitHub's own *Set up job*, starts the log.
/// - Each other starts at its own `##[group]Run …`: the first in the time the
///   step took, after the one before it. A composite action's own steps have
///   groups like it, between a `##[start-action …]` and its end: those are
///   lines of the workflow's step.
/// - A step that ended badly ends at its last `##[error]`, whatever comes next.
///   A composite action ends where the first of its own steps that failed it
///   does, by that one's `##[end-action …]`: what its others wrote after, as a
///   report that's always made, is no part of its end, and an error in one that
///   didn't fail it says nothing. A step GitHub marks no start of is found by its
///   error alone.
/// - A line that no mark places stands with the one before it, as do those of
///   a step with no mark, an action's *Post …*. Those after a step that ended
///   badly, and after the last of its action's, are the next step's that ran
///   with no mark, and no step's where the next has its own.
final class StepPlacer {
  StepPlacer(this._steps)
    : _ran = [
        for (final (at, step) in _steps.indexed)
          if (ranOf(step)) _RunStep(at, step),
      ] {
    _ran.firstOrNull?.start = 1;
  }

  final List<ReviewCheckStep> _steps;

  /// Those that ran, in their order.
  final List<_RunStep> _ran;

  /// Which of [_ran] the lines are in now, and the last whose own mark said so:
  /// one found by its error alone may have its mark still to come, or a step
  /// before it.
  var _now = 0;
  var _marked = 0;

  /// The composite actions' own steps they're in, one in another, each with
  /// which of [_ran] it began in, and how that one had ended before it.
  final _within = <({int now, int? end, bool isEnded})>[];

  /// The longest that's kept of what a step runs, in characters: a script's
  /// first line may be all of it.
  static const _longestRun = 1000;

  /// Takes [line] of the log, as GitHub wrote it, numbered [number], from 1,
  /// after those before it.
  void take(String line, int number) {
    final ReviewCheckLine(:at, :mark, :text) = logLineOf(line);
    if (at == null || _ran.isEmpty) return;
    switch (mark) {
      case ReviewCheckMark.group when _within.isEmpty && text.startsWith(_run):
        _starts(at, number, text.substring(_run.length));
      case ReviewCheckMark.error:
        _errs(at, number);
      case ReviewCheckMark.action:
        final step = _ran[_now];
        _within.add((now: _now, end: step.end, isEnded: step.isEnded));
      case ReviewCheckMark.actionEnd when _within.isNotEmpty:
        _actionEnds(at, number, _concluded.firstMatch(line)?[1]);
      default:
    }
  }

  /// A step that runs [runs] starts [at] a time, at line [number].
  void _starts(DateTime at, int number, String runs) {
    for (var next = _marked + 1; next < _ran.length; next++) {
      final step = _ran[next];
      // An action's *Pre …* names the step it's of, and has no mark.
      if (!_during(at, step.step) ||
          _steps.any((other) => step.step.name == 'Pre ${other.name}')) {
        continue;
      }
      // The error was a step's before it.
      for (var found = next; found <= _now; found++) {
        _ran[found]
          ..start = null
          ..end = null
          ..isEnded = false
          ..through = null;
      }
      step
        ..start = number
        ..runs = runs.length > _longestRun
            ? runs.substring(0, _longestRun)
            : runs;
      _now = _marked = next;
      return;
    }
  }

  void _errs(DateTime at, int number) {
    for (var next = _now; next < _ran.length; next++) {
      final step = _ran[next];
      if (!_endedBadly(step.step) || !_during(at, step.step)) continue;
      if (step.isEnded) return;
      step
        ..start ??= number
        ..end = number;
      _now = next;
      return;
    }
  }

  /// An action's own step ends [at] a time, at line [number], having
  /// [concluded] so, null where its mark doesn't say.
  void _actionEnds(DateTime at, int number, String? concluded) {
    final before = _within.removeLast();
    final step = _ran[_now];
    if (!_during(at, step.step)) return;
    step.through = number;
    switch (concluded) {
      case 'success' || 'skipped':
        // An error in it, or in a step of its own, didn't fail the action.
        final isOfIt = before.now == _now;
        step
          ..end = isOfIt ? before.end : null
          ..isEnded = isOfIt && before.isEnded;
      case 'failure' || 'cancelled'
          when _endedBadly(step.step) && !step.isEnded:
        step
          ..end = number
          ..isEnded = true;
      default:
    }
  }

  /// The job's steps, each with its lines, once all of the log went by, which
  /// ends at line [last], and is kept from line [first] on.
  List<ReviewCheckStep> placed({required int first, required int last}) {
    final lines = <int, (int, int)>{};
    final started = [
      for (final (at, step) in _ran.indexed)
        if (step.start != null) at,
    ];
    for (final (index, at) in started.indexed) {
      final after = index + 1 < started.length
          ? started[index + 1]
          : _ran.length;
      final next = after < _ran.length ? _ran[after].start! - 1 : last;
      final step = _ran[at];
      final end = step.end ?? next;
      lines[step.at] = (step.start!, end);
      final own = math.max(end, step.through ?? end);
      if (own < next && at + 1 < after) {
        lines[_ran[at + 1].at] = (own + 1, next);
      }
    }
    final runs = {for (final step in _ran) step.at: step.runs};
    return [
      for (final (at, step) in _steps.indexed)
        if (lines[at] case (final start, final end) when end >= first)
          step.copyWith(
            runs: runs[at],
            firstLine: start < first ? first : start,
            lastLine: end,
          )
        else
          step.copyWith(runs: runs[at]),
    ];
  }
}

/// A step that ran, as its log goes by ([StepPlacer]).
final class _RunStep {
  _RunStep(this.at, this.step);

  /// Its place among its job's.
  final int at;
  final ReviewCheckStep step;

  /// The line it starts at; null until that went by.
  int? start;

  /// The last line it ended badly at; null for one that didn't, or that has no
  /// error in the log.
  int? end;

  /// Whether [end] is where the step of its action that failed it ends: no error
  /// after that moves it.
  var isEnded = false;

  /// The last line of its action's own steps; null for one of none.
  int? through;

  String? runs;
}

/// Whether [at] is in the time [step] took, which GitHub gives in whole
/// seconds, the last of them its own.
bool _during(DateTime at, ReviewCheckStep step) =>
    !at.isBefore(step.startedAt!) &&
    (step.endedAt == null ||
        at.isBefore(step.endedAt!.add(const Duration(seconds: 1))));

bool _endedBadly(ReviewCheckStep step) =>
    step.state == ReviewChecksState.failed ||
    step.state == ReviewChecksState.cancelled;

/// The step a job that didn't pass ended at: the first of [steps] that failed,
/// else the first cancelled, as a head's first check is told (`checksOf`);
/// null for none.
ReviewCheckStep? endedAtStep(List<ReviewCheckStep> steps) =>
    steps.where((step) => step.state == ReviewChecksState.failed).firstOrNull ??
    steps
        .where((step) => step.state == ReviewChecksState.cancelled)
        .firstOrNull;

/// A line's colours (ANSI), and whatever else a terminal is told in it.
final _colours = RegExp(r'\x1b\[[0-?]*[ -/]*[@-~]');

/// Whether [line] holds [words], as every Find of Ruddr's reads them
/// ([FindWords]), whatever its colours.
bool lineHolds(ReviewCheckLine line, FindWords words) =>
    words.heldBy(line.text.replaceAll(_colours, ''));
