import 'package:flutter/foundation.dart';

import 'review_checks.dart' show ReviewChecksState;

// What a check of a PR did (A750, S970; design page 149): its steps, its log,
// and how the same check stands on the PR's base.

/// How the check that failed stands on the PR's base, at the newest commit
/// there whose checks ended.
enum CheckOnBase {
  passed,
  failed,

  /// It isn't among that commit's checks.
  notThere,
}

/// How a check's log stands.
enum CheckLogState {
  /// The server holds it.
  kept,

  /// It's on its way: the check still runs, or the server reads it.
  coming,

  /// GitHub deleted it.
  gone,

  /// It has none, as another app's check or one that was skipped.
  none,
}

/// A step of a check's.
@immutable
class CheckStep {
  const CheckStep({
    required this.number,
    required this.name,
    required this.state,
    this.startedAt,
    this.endedAt,
    this.runs,
    this.firstLine,
    this.lastLine,
  });

  /// As GitHub numbers it, which leaves some out.
  final int number;
  final String name;

  /// One that waits its turn runs with no [startedAt].
  final ReviewChecksState state;
  final DateTime? startedAt;
  final DateTime? endedAt;

  /// The command it runs, its first line; null for none.
  final String? runs;

  /// Its lines of the log, by their numbers; null for one GitHub marks none
  /// of, whose lines stand in the step before.
  final int? firstLine;
  final int? lastLine;

  /// Whether it waits for those before it.
  bool get waits => state == ReviewChecksState.running && startedAt == null;

  @override
  bool operator ==(Object other) =>
      other is CheckStep &&
      other.number == number &&
      other.name == name &&
      other.state == state &&
      other.startedAt == startedAt &&
      other.endedAt == endedAt &&
      other.runs == runs &&
      other.firstLine == firstLine &&
      other.lastLine == lastLine;

  @override
  int get hashCode => Object.hash(
    number,
    name,
    state,
    startedAt,
    endedAt,
    runs,
    firstLine,
    lastLine,
  );
}

/// A check's log, but for its lines ([CheckLogLines]).
@immutable
class CheckLog {
  const CheckLog({
    required this.state,
    this.firstLine,
    this.lastLine,
    this.missingBytes = 0,
    this.keptDays,
  });

  final CheckLogState state;

  /// The first and the last of its lines that the server holds.
  final int? firstLine;
  final int? lastLine;

  /// How much of its start the server left out, of a very long one.
  final int missingBytes;

  /// How many days its repository keeps logs, of one [CheckLogState.gone];
  /// null where GitHub doesn't say.
  final int? keptDays;

  @override
  bool operator ==(Object other) =>
      other is CheckLog &&
      other.state == state &&
      other.firstLine == firstLine &&
      other.lastLine == lastLine &&
      other.missingBytes == missingBytes &&
      other.keptDays == keptDays;

  @override
  int get hashCode =>
      Object.hash(state, firstLine, lastLine, missingBytes, keptDays);
}

/// What a check did, as the server last told it.
@immutable
class CheckRead {
  const CheckRead({
    required this.id,
    this.commit,
    this.steps = const [],
    this.log = const CheckLog(state: CheckLogState.none),
    this.summary,
    this.onBase,
  });

  /// Its row's ([ReviewChecksRow.id]).
  final String id;

  /// The commit it ran on, which the files its log names are of, whatever came
  /// since; null for one GitHub doesn't say it of.
  final String? commit;

  /// In their order.
  final List<CheckStep> steps;
  final CheckLog log;

  /// What another app wrote of it, in Markdown; null for none.
  final String? summary;

  /// Null for one that didn't fail, and until it's known.
  final CheckOnBase? onBase;

  /// The step it failed or was cancelled at; null for none.
  CheckStep? get ended =>
      steps
          .where((step) => step.state == ReviewChecksState.failed)
          .firstOrNull ??
      steps
          .where((step) => step.state == ReviewChecksState.cancelled)
          .firstOrNull;

  @override
  bool operator ==(Object other) =>
      other is CheckRead &&
      other.id == id &&
      other.commit == commit &&
      listEquals(other.steps, steps) &&
      other.log == log &&
      other.summary == summary &&
      other.onBase == onBase;

  @override
  int get hashCode =>
      Object.hash(id, commit, Object.hashAll(steps), log, summary, onBase);
}

/// What GitHub marks a line of a log as.
enum CheckLineMark {
  /// The head of lines that fold under it, up to their [groupEnd].
  group,
  groupEnd,

  /// What an action a step runs is called, over its lines, and their end.
  action,
  actionEnd,
  error,
  warning,
  notice,
  debug,
  command,
}

/// A line of a check's log, as GitHub wrote it.
@immutable
class CheckLogLine {
  const CheckLogLine(this.text, {this.mark, this.at});

  /// Its words, a terminal's colours in them (`logTextOf`).
  final String text;
  final CheckLineMark? mark;

  /// When it was written; null for one written with the line before it.
  final DateTime? at;

  @override
  bool operator ==(Object other) =>
      other is CheckLogLine &&
      other.text == text &&
      other.mark == mark &&
      other.at == at;

  @override
  int get hashCode => Object.hash(text, mark, at);
}

/// Lines of a check's log, one after the other from number [first].
typedef CheckLogLines = ({int first, List<CheckLogLine> lines});

/// The numbers of a log's [lines] that hold what Find looks for, in order, and
/// how many hold it in [all].
typedef CheckFound = ({List<int> lines, int all});
