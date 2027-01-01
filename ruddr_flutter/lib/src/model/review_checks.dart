import 'package:flutter/foundation.dart';

import 'time_order.dart';

// A PR's checks (S698; github.md, *Pull requests, Collaborators*): what the
// lane counts of them on its rows, and each of them in its review.

/// How many checks a PR's last commit has, as its lane's row and its review
/// both say them (`checksOf`), so that the two never disagree.
abstract interface class CheckCounts {
  /// How many ran or run, none for none.
  int get checks;

  /// How many of them still run, none once all are done.
  int get runningChecks;
  int get failedChecks;

  /// How many were cancelled before they ended (S897), apart from those that
  /// failed.
  int get cancelledChecks;

  /// The first that failed, else the first cancelled, by its name; null while
  /// none did.
  String? get failingCheck;
}

/// A PR's checks by their counts alone, as its review's card in the chat and its
/// row in Work are told them (S1022), with none of the checks themselves.
@immutable
class PullChecks implements CheckCounts {
  const PullChecks({
    required this.checks,
    this.runningChecks = 0,
    this.failedChecks = 0,
    this.cancelledChecks = 0,
    this.failingCheck,
  });

  @override
  final int checks;
  @override
  final int runningChecks;
  @override
  final int failedChecks;
  @override
  final int cancelledChecks;
  @override
  final String? failingCheck;

  @override
  bool operator ==(Object other) =>
      other is PullChecks &&
      other.checks == checks &&
      other.runningChecks == runningChecks &&
      other.failedChecks == failedChecks &&
      other.cancelledChecks == cancelledChecks &&
      other.failingCheck == failingCheck;

  @override
  int get hashCode => Object.hash(
    checks,
    runningChecks,
    failedChecks,
    cancelledChecks,
    failingCheck,
  );
}

/// Whether any of a PR's checks failed or was cancelled, which GitHub counts
/// together as not successful (S897).
extension CheckCountsEnd on CheckCounts {
  bool get notSuccessful => failedChecks > 0 || cancelledChecks > 0;
}

/// How a check of a PR stands (S698).
enum ReviewChecksState {
  /// It failed, timed out or never started, as the lane counts one failed.
  failed,

  /// It was cancelled before it ended (S897).
  cancelled,

  /// It runs, or waits its turn.
  running,
  passed,
  skipped,

  /// It ended and is none of those, as one GitHub calls neutral.
  neutral,
}

/// One check of a PR's last commit (S698).
@immutable
class ReviewChecksRow {
  const ReviewChecksRow({
    required this.id,
    required this.name,
    required this.state,
    this.startedAt,
    this.endedAt,
    this.url,
    this.step,
    this.waits,
  });

  /// Its key among its commit's checks: one that runs again comes under a
  /// new one, and the one before it goes.
  final String id;

  /// As GitHub names it.
  final String name;
  final ReviewChecksState state;

  /// When it began; none while it waits its turn, and for one GitHub keeps
  /// no start of.
  final DateTime? startedAt;

  /// When it ended; none while it runs.
  final DateTime? endedAt;

  /// Its page, on GitHub or where it links to; none for one that links
  /// nowhere.
  final String? url;

  /// The step it failed at, by its name, which comes after its failure;
  /// none for any other.
  final String? step;

  /// Whether one that runs waits its turn for a machine; null for one that ended,
  /// for one GitHub says nothing more of, and from a server before S1038.
  final bool? waits;

  /// Whether it waits its turn, as its server says, or, where it doesn't, as a run
  /// that never began: a commit's status goes until it ends.
  bool get waiting =>
      state == ReviewChecksState.running &&
      (waits ?? (startedAt == null && number != null));

  /// Whether it failed, or was cancelled.
  bool get notSuccessful =>
      state == ReviewChecksState.failed || state == ReviewChecksState.cancelled;

  /// The number GitHub gave it as it was made, higher than those before it; null for
  /// a commit's status, which has none.
  int? get number => switch (id.split('/')) {
    ['run', final number] => int.tryParse(number),
    _ => null,
  };

  /// How long it took, once it ended; null for one GitHub keeps no times of, and
  /// for a skipped one, which took none.
  Duration? get took => switch ((startedAt, endedAt)) {
    (final began?, final ended?)
        when state != ReviewChecksState.running &&
            state != ReviewChecksState.skipped &&
            !ended.isBefore(began) =>
      ended.difference(began),
    _ => null,
  };

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is ReviewChecksRow &&
          other.id == id &&
          other.name == name &&
          other.state == state &&
          other.startedAt == startedAt &&
          other.endedAt == endedAt &&
          other.url == url &&
          other.step == step &&
          other.waits == waits;

  @override
  int get hashCode =>
      Object.hash(id, name, state, startedAt, endedAt, url, step, waits);
}

/// The checks of a PR's last commit (S698), as the server last read them.
@immutable
class ReviewChecks implements CheckCounts {
  const ReviewChecks({
    required this.head,
    required this.checks,
    this.runningChecks = 0,
    this.failedChecks = 0,
    this.cancelledChecks = 0,
    this.failingCheck,
    this.rows = const [],
  });

  /// The commit they're of: the one before the review's head for as long as
  /// a new commit's take to be read.
  final String head;

  @override
  final int checks;
  @override
  final int runningChecks;
  @override
  final int failedChecks;
  @override
  final int cancelledChecks;
  @override
  final String? failingCheck;

  /// Each of them, in no order of its own ([standing], and by job in
  /// `check_jobs.dart`).
  final List<ReviewChecksRow> rows;

  /// Those that stand as [state], in the order the review lists them: what
  /// failed or was cancelled by when it ended, the soonest first, as the lane
  /// names the first; what runs by when it began, those waiting their turn last; any
  /// other by its name.
  List<ReviewChecksRow> standing(ReviewChecksState state) =>
      [
        for (final row in rows)
          if (row.state == state) row,
      ]..sort((a, b) {
        final by = switch (state) {
          ReviewChecksState.failed ||
          ReviewChecksState.cancelled => soonerFirst(a.endedAt, b.endedAt),
          ReviewChecksState.running => soonerFirst(a.startedAt, b.startedAt),
          _ => 0,
        };
        return by != 0 ? by : a.name.compareTo(b.name);
      });

  /// It as [move] leaves it: each row it moved, whole, in place of the one
  /// before it, a new one after them, and those gone left out. A move of
  /// another commit's leaves it as it is.
  ReviewChecks moved(ReviewChecksMove move) {
    if (move.head != head) return this;
    final moved = {for (final row in move.moved) row.id: row};
    return ReviewChecks(
      head: head,
      checks: move.checks,
      runningChecks: move.runningChecks,
      failedChecks: move.failedChecks,
      cancelledChecks: move.cancelledChecks,
      failingCheck: move.failingCheck,
      rows: List.unmodifiable([
        for (final row in rows)
          if (!move.gone.contains(row.id)) moved.remove(row.id) ?? row,
        ...moved.values,
      ]),
    );
  }

  @override
  bool operator ==(Object other) =>
      other is ReviewChecks &&
      other.head == head &&
      other.checks == checks &&
      other.runningChecks == runningChecks &&
      other.failedChecks == failedChecks &&
      other.cancelledChecks == cancelledChecks &&
      other.failingCheck == failingCheck &&
      listEquals(other.rows, rows);

  @override
  int get hashCode => Object.hash(
    head,
    checks,
    runningChecks,
    failedChecks,
    cancelledChecks,
    failingCheck,
    Object.hashAll(rows),
  );
}

/// What moved of a PR's checks since they were last told (S698), as a PR
/// can have hundreds: [moved] whole, the ids of those [gone], and the counts
/// as they are now.
@immutable
class ReviewChecksMove implements CheckCounts {
  const ReviewChecksMove({
    required this.head,
    required this.checks,
    this.runningChecks = 0,
    this.failedChecks = 0,
    this.cancelledChecks = 0,
    this.failingCheck,
    this.moved = const [],
    this.gone = const [],
  });

  final String head;
  @override
  final int checks;
  @override
  final int runningChecks;
  @override
  final int failedChecks;
  @override
  final int cancelledChecks;
  @override
  final String? failingCheck;
  final List<ReviewChecksRow> moved;
  final List<String> gone;
}
