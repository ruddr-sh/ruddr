import 'dart:math' as math;

import 'package:flutter/animation.dart' show Animation;

import '../model/check_log.dart';
import '../model/review.dart';

import 'check_log_state.dart';
import 'review_code.dart';

// A check's log as the code's rows (A750; design page 149): each step a row of
// its own, its lines under it while it stands open, and among them each group
// GitHub folds.

/// What opens in a log, by its key: a step's lines, by its number; a group's, by
/// the number of the line it's named on; and the steps after the one the check
/// ended at.
sealed class LogFold {
  const LogFold();
}

final class LogStep extends LogFold {
  const LogStep(this.number);

  final int number;

  @override
  bool operator ==(Object other) => other is LogStep && other.number == number;

  @override
  int get hashCode => Object.hash(LogStep, number);
}

final class LogGroup extends LogFold {
  const LogGroup(this.line);

  final int line;

  @override
  bool operator ==(Object other) => other is LogGroup && other.line == line;

  @override
  int get hashCode => Object.hash(LogGroup, line);
}

final class LogAfter extends LogFold {
  const LogAfter();
}

/// The lines from [first] that are no step's ([LogPart]).
final class LogBetween extends LogFold {
  const LogBetween(this.first);

  final int first;

  @override
  bool operator ==(Object other) => other is LogBetween && other.first == first;

  @override
  int get hashCode => Object.hash(LogBetween, first);
}

/// What else stands among a log's rows: the room over and under a step's lines,
/// where a group ends, that its first lines weren't kept, and that its lines are
/// still to come.
enum LogRow { top, foot, ends, missing, comes }

/// How tall a log's own rows stand: a step's, and a line.
typedef LogSizes = ({double step, double line});

/// The rows of a log and what they still wait for: [awaited], the first line not
/// read of each group whose end isn't known.
typedef LogRows = ({List<CodeRow> rows, List<int> awaited});

/// The room over a step's lines, and under them.
const logTop = 6.0;
const logFoot = 8.0;

/// A part of a log, in its order: a [step], with its lines from [first] to [last],
/// none for one that GitHub marks none of; or lines that are no step's, as what's
/// written after the error a step failed with, up to where the next step begins.
typedef LogPart = ({CheckStep? step, int? first, int? last});

/// [part], by what opens it.
LogFold foldOf(LogPart part) => switch (part) {
  (:final step?, first: _, last: _) => LogStep(step.number),
  (step: _, :final first, last: _) => LogBetween(first!),
};

/// The parts of [read]'s log: each step, and the lines it holds that are none's,
/// so that every line of it stands in one.
List<LogPart> logPartsOf(CheckRead read) {
  final CheckLog(state: state, firstLine: begins, lastLine: ends) = read.log;
  // The first line that no part has yet; none before the log is there.
  var next = state == CheckLogState.kept ? begins : null;
  final parts = <LogPart>[];
  void between(int? to) {
    if ((next, to) case (final from?, final to?) when from <= to) {
      parts.add((step: null, first: from, last: to));
    }
  }

  for (final step in read.steps) {
    if (step case CheckStep(:final firstLine?, :final lastLine?)) {
      between(firstLine - 1);
      if (next != null) next = math.max(next, lastLine + 1);
    }
    parts.add((step: step, first: step.firstLine, last: step.lastLine));
  }
  between(ends);
  return parts;
}

/// The part of [read]'s log that holds line [number]; null for none.
LogPart? partAt(CheckRead read, int number) => logPartsOf(read)
    .where(
      (part) => switch (part) {
        (step: _, :final first?, :final last?) =>
          first <= number && number <= last,
        _ => false,
      },
    )
    .firstOrNull;

/// The steps after the one [read]'s check ended at, which one line holds where
/// there are more than one; none for a check that ended at none.
List<CheckStep> stepsAfter(CheckRead read) {
  final ended = read.ended;
  if (ended == null) return const [];
  final after = read.steps.sublist(read.steps.indexOf(ended) + 1);
  return after.length > 1 ? after : const [];
}

/// Whether [part] of [read]'s log stands under the line of those steps: one of
/// them, or lines after the first of them.
bool standsAfter(CheckRead read, LogPart part) {
  final first = stepsAfter(read).firstOrNull;
  if (first == null) return false;
  final parts = logPartsOf(read);
  return parts.indexOf(part) >=
      parts.indexWhere((each) => identical(each.step, first));
}

/// The rows of [book]'s check as they stand while what [opens] says stands open,
/// each opening or folding as its [growth] goes. With [folds], the steps after
/// the one it ended at stand on one line. A group that holds one of [found]
/// stands open, whatever [opens] says of it.
LogRows logRowsOf(
  CheckLogBook book, {
  required bool Function(LogFold fold) opens,
  required Animation<double>? Function(LogFold fold) growth,
  required LogSizes sizes,
  required bool folds,
  required CodeLine Function(int number) lineOf,
  Set<int> found = const {},
}) {
  const file = CheckLogBook.file;
  final read = book.read;
  if (read == null) return (rows: const [], awaited: const []);
  final rows = <CodeRow>[];
  final awaited = <int>[];

  void linesOf(int first, int last, int depth) {
    var number = first;
    while (number <= last) {
      switch (book.lineAt(number)?.mark) {
        case CheckLineMark.group:
          var end = number;
          var holdsFound = false;
          var known = false;
          while (end < last && !known) {
            final next = book.lineAt(end + 1);
            if (next == null) {
              awaited.add(end + 1);
              break;
            }
            if (next.mark == CheckLineMark.group) break;
            end++;
            holdsFound = holdsFound || found.contains(end);
            known = next.mark == CheckLineMark.groupEnd;
          }
          final fold = LogGroup(number);
          rows.add(
            CodeAside(
              file,
              fold,
              height: sizes.line,
              growth: growth(fold),
              depth: depth,
            ),
          );
          if (holdsFound || opens(fold)) {
            for (var at = number + 1; at <= end; at++) {
              if (_drawn(book.lineAt(at)?.mark)) rows.add(lineOf(at));
            }
          }
          rows.add(
            CodeAside(file, (LogRow.ends, number), height: 0, depth: depth),
          );
          number = end + 1;
        case final mark:
          if (_drawn(mark)) rows.add(lineOf(number));
          number++;
      }
    }
  }

  void partOf(LogPart part, int depth) {
    final fold = foldOf(part);
    final open = opens(fold);
    rows.add(
      CodeAside(
        file,
        fold,
        height: sizes.step,
        growth: growth(fold),
        depth: depth,
        keeps: open && depth == 0,
      ),
    );
    if (!open) return;
    if (part case (step: _, :final first?, :final last?)) {
      rows.add(
        CodeAside(file, (LogRow.top, fold), height: logTop, depth: depth + 1),
      );
      linesOf(first, last, depth + 1);
      rows.add(
        CodeAside(file, (LogRow.foot, fold), height: logFoot, depth: depth + 1),
      );
    }
  }

  if (read.log case CheckLog(
    state: CheckLogState.kept,
    :final missingBytes,
  ) when missingBytes > 0) {
    rows.add(CodeAside(file, LogRow.missing, height: sizes.step));
  }
  final parts = logPartsOf(read);
  final after = folds
      ? [
          for (final part in parts)
            if (standsAfter(read, part)) part,
        ]
      : const <LogPart>[];
  for (final part in parts.take(parts.length - after.length)) {
    partOf(part, 0);
  }
  if (after.isNotEmpty) {
    const fold = LogAfter();
    final moves = growth(fold);
    rows.add(CodeAside(file, fold, height: sizes.step, growth: moves));
    if (opens(fold)) {
      for (final part in after) {
        // Under its line while they open from it, each one's own after.
        partOf(part, moves == null ? 0 : 1);
      }
    }
  }
  if (read.log.state == CheckLogState.coming) {
    rows.add(CodeAside(file, LogRow.comes, height: sizes.step));
  }
  return (rows: rows, awaited: awaited);
}

/// Whether a line GitHub marks so is drawn: not where a group or an action ends,
/// which says nothing.
bool _drawn(CheckLineMark? mark) =>
    mark != CheckLineMark.groupEnd && mark != CheckLineMark.actionEnd;

/// Line [number] of [book]'s log as the code draws it: blank, with its number,
/// until it's read.
CodeLine logLineOf(CheckLogBook book, int number) {
  final line = book.lineAt(number);
  return CodeLine(
    CheckLogBook.file,
    null,
    ReviewLine(
      // Numbered at both ends, as a file's own lines are: what finds a line's
      // row by its name asks for both ([CodeLayout.indexOf]).
      kind: ReviewLineKind.context,
      oldLine: number,
      newLine: number,
      text: line?.text ?? '',
    ),
    first: false,
    failed: line?.mark == CheckLineMark.error,
  );
}

/// How many of [steps] are over, whichever way.
int stepsDone(List<CheckStep> steps) =>
    steps.where((step) => step.state != ReviewChecksState.running).length;
