import 'package:flutter/animation.dart' show kAlwaysDismissedAnimation;
import 'package:flutter/foundation.dart';

import '../model/page.dart';
import '../model/review.dart';
import 'list_groups.dart' show Standing;
import 'pages_state.dart' show noteStandingOf;
import 'review_code.dart'
    show
        CodeLines,
        CodeRow,
        CodeThread,
        codeLinesOf,
        opensUnderItsRow,
        outdatedFileOf,
        pathAt,
        quotesItsLines,
        withThreads;

// A review's threads as the review shows them (A197; review.md, *A GitHub
// thread*): your notes, each by its number, and a PR's threads of GitHub's,
// each with your note in it once your first words there began one.

/// The key GitHub's thread [id], by its first comment's id, goes by among a
/// review's threads, where your notes go by their numbers: `gh501`.
String gitHubThreadKey(int id) => 'gh$id';

/// Whether [key] is GitHub's thread's ([gitHubThreadKey]), not your note's
/// number, `n4`.
bool isGitHubThreadKey(String key) => key.startsWith('gh');

/// One of a review's threads (A197): one of your notes, or one of GitHub's
/// on a PR's lines, with [note], your note in it, once your first words
/// there began it. Each goes by its [key]: your note in GitHub's thread by
/// that thread's, even while the review hasn't read GitHub's thread, as
/// before GitHub's part comes or once reading it failed, when it stands as
/// a note of yours.
@immutable
class ReviewThread {
  const ReviewThread.ofNote(PageNote this.note) : github = null;

  const ReviewThread.ofGitHub(ReviewGitHubThread this.github, {this.note});

  /// Your note: the thread itself, or your words in GitHub's.
  final PageNote? note;

  /// GitHub's thread, for one of GitHub's.
  final ReviewGitHubThread? github;

  /// What it goes by: GitHub's thread's key, else its note's number.
  String get key => switch ((github, note)) {
    (final github?, _) => gitHubThreadKey(github.id),
    (null, PageNote(first: PageEntry(github: final id?))) => gitHubThreadKey(
      id,
    ),
    (null, final note) => note!.id,
  };

  @override
  bool operator ==(Object other) =>
      other is ReviewThread && other.note == note && other.github == github;

  @override
  int get hashCode => Object.hash(note, github);
}

/// [review]'s threads (A197): each of your [notes] but those in GitHub's
/// threads the review read, in their order, then GitHub's threads of a
/// PR's, in GitHub's order, each with your note in it. Your note in one
/// the review hasn't read stands as a note of yours, so that none goes
/// while GitHub's part is on its way or couldn't be read.
List<ReviewThread> reviewThreadsOf(Review? review, List<PageNote> notes) {
  final github = review?.github?.threads ?? const <ReviewGitHubThread>[];
  final read = {for (final thread in github) thread.id};
  final inGitHub = <int?, PageNote>{
    for (final note in notes) note.first.github: note,
  };
  return [
    for (final note in notes)
      if (!read.contains(note.first.github)) ReviewThread.ofNote(note),
    for (final thread in github)
      ReviewThread.ofGitHub(thread, note: inGitHub[thread.id]),
  ];
}

/// The thread of [threads] that [key] names: by its key, or by the number
/// of your note in it, as a chat's line names GitHub's thread by it.
ReviewThread? reviewThreadNamed(List<ReviewThread> threads, String? key) {
  if (key == null) return null;
  for (final thread in threads) {
    if (thread.key == key || thread.note?.id == key) return thread;
  }
  return null;
}

/// The lines GitHub's [thread] stands on at the PR's head; none for one
/// outdated, or on the whole file.
CodeLines? _gitHubLinesOf(ReviewGitHubThread thread) {
  final line = thread.line;
  if (thread.outdated || line == null) return null;
  return (
    file: thread.path,
    first: thread.startLine ?? line,
    last: line,
    side: thread.side,
  );
}

/// The lines [thread] is on now, at an end of [review]: your note's as
/// placed ([codeLinesOf]); GitHub's where GitHub places it at the head;
/// none for one outdated, on no lines or on the whole file.
CodeLines? reviewThreadLinesOf(ReviewThread thread, Review? review) =>
    switch (thread) {
      ReviewThread(github: final github?) => _gitHubLinesOf(github),
      ReviewThread(:final note?) => codeLinesOf(note, review),
      _ => null,
    };

/// Whether [thread] is outdated: your note's as the server read it (S284),
/// GitHub's as GitHub does, its lines changed since.
bool reviewThreadOutdated(ReviewThread thread, Review? review) =>
    switch (thread) {
      ReviewThread(github: final github?) => github.outdated,
      ReviewThread(:final note?) => review?.state.outdated(note.id) ?? false,
      _ => false,
    };

/// The file of [review] whose foot [thread] piles at (A196; review.md, *A
/// GitHub thread*): your note's outdated ([outdatedFileOf]); GitHub's
/// outdated, or on the whole file, its own while the head holds its text.
/// None for one on lines, or whose file left the head or the review.
ReviewFile? reviewThreadPileOf(ReviewThread thread, Review? review) {
  if (review == null) return null;
  final github = thread.github;
  if (github == null) {
    final note = thread.note;
    return note == null ? null : outdatedFileOf(note, review);
  }
  if (_gitHubLinesOf(github) != null) return null;
  return review.files
      .where(
        (each) =>
            (each.path == github.path || each.from == github.path) &&
            each.status != ReviewFileStatus.removed &&
            !each.binary,
      )
      .firstOrNull;
}

/// Whether [thread] waits on you as its file's row in the review's list
/// does (A215; review.md, *Its list*): your note in it holds an answer of
/// its agent's you haven't read, its agent's word its last, open or
/// resolved, as the server puts the file under Waiting on you. A finding,
/// the reviewer's, never does, nor GitHub's thread by its comments alone.
bool reviewThreadWaitsOnYou(ReviewThread thread) {
  final note = thread.note;
  return note != null && !note.finding && note.unread && _agentSaidLast(note);
}

/// Whether [note]'s agent said the last word in its thread, as the server
/// counts it for Waiting on you: your note and your writes are yours, its
/// replies, its drafts for GitHub (S258) and its own note (S333) its
/// agent's, and your edit of a draft is no word of either.
bool _agentSaidLast(PageNote note) {
  var agents = false;
  for (final entry in note.thread) {
    switch (entry.kind) {
      case PageEntryKind.note || PageEntryKind.write:
        agents = false;
      case PageEntryKind.reply || PageEntryKind.agentNote:
        agents = true;
      case PageEntryKind.draft when !entry.byYou:
        agents = true;
      default:
        break;
    }
  }
  return agents;
}

/// Each of [review]'s files' threads that wait on you
/// ([reviewThreadWaitsOnYou]), of [threads], in their order, by the file's
/// path (A215): a file holds each whose note was written on it, by what
/// it's called at either end, as the server puts the file under Waiting on
/// you.
Map<String, List<ReviewThread>> waitingOnYouIn(
  Review review,
  List<ReviewThread> threads,
) {
  final waiting = <String, List<ReviewThread>>{};
  for (final thread in threads) {
    if (!reviewThreadWaitsOnYou(thread)) continue;
    final written = reviewLinesOf(thread.note!.path)?.file;
    if (written == null) continue;
    for (final file in review.files) {
      if (file.path == written || file.from == written) {
        (waiting[file.path] ??= []).add(thread);
      }
    }
  }
  return waiting;
}

/// The first of [waiting], [file]'s threads that wait on you
/// ([waitingOnYouIn]), which its row under Waiting on you opens (A215):
/// of those on its lines, the first the code places among [rows], the
/// code's rows of the file as it shows it whole, as [withThreads] places
/// its threads; else the first of its pile; else the first of the rest, as
/// one whose file a later commit removed, which opens under its row in
/// Threads. Null while two or more stand on its lines and the code doesn't
/// show it, [rows] null: which of them is first is the code's to say.
ReviewThread? firstWaitingOf(
  ReviewFile file,
  List<ReviewThread> waiting,
  Review review, {
  List<CodeRow>? rows,
}) {
  final onLines = <String, ({ReviewThread thread, CodeLines lines})>{};
  final piled = <ReviewThread>[];
  final rest = <ReviewThread>[];
  for (final thread in waiting) {
    final pile = reviewThreadPileOf(thread, review);
    final lines = pile == null ? reviewThreadLinesOf(thread, review) : null;
    if (pile == file) {
      piled.add(thread);
    } else if (lines != null && pathAt(file, lines.side) == lines.file) {
      onLines[thread.key] = (thread: thread, lines: lines);
    } else {
      rest.add(thread);
    }
  }
  if (onLines.length > 1) {
    if (rows == null) return null;
    final placed = withThreads(
      [
        for (final row in rows)
          if (row is! CodeThread) row,
      ],
      [
        for (final MapEntry(:key, value: (:lines, thread: _))
            in onLines.entries)
          (note: key, lines: lines, growth: kAlwaysDismissedAnimation),
      ],
    );
    for (final row in placed) {
      if (row case CodeThread(:final note?) when onLines.containsKey(note)) {
        return onLines[note]!.thread;
      }
    }
  }
  return onLines.values.firstOrNull?.thread ??
      piled.firstOrNull ??
      rest.firstOrNull;
}

/// Whether [thread] opens under its row in Threads (A196): your note's as
/// [opensUnderItsRow] has it; GitHub's with no file to pile at, or whose
/// lines are in no file of the review.
bool reviewThreadOpensUnderItsRow(ReviewThread thread, Review? review) {
  final github = thread.github;
  if (github == null) {
    final note = thread.note;
    return note != null && opensUnderItsRow(note, review);
  }
  if (review == null) return false;
  return switch (_gitHubLinesOf(github)) {
    (:final file, :final side, first: _, last: _) => !review.files.any(
      (each) => pathAt(each, side) == file,
    ),
    null => reviewThreadPileOf(thread, review) == null,
  };
}

/// What [thread]'s card quotes of its lines as they were written (A196;
/// A223; review.md: an outdated thread shows its lines as they were), from
/// the number its first had then: your note's while [quotesItsLines] has
/// it; GitHub's, outdated or opening under its row in Threads
/// ([reviewThreadOpensUnderItsRow]), as the server read them at the commit
/// its first comment was written on (S323). None for one whose lines the
/// review's code still shows, one on the whole file, or GitHub's from a
/// server before S323, which sends no text.
({int first, String text})? reviewThreadQuoteOf(
  ReviewThread thread,
  Review? review,
) {
  final github = thread.github;
  if (github == null) {
    final note = thread.note;
    if (note == null || !quotesItsLines(note, review)) return null;
    return (first: reviewLinesOf(note.path)?.first ?? 1, text: note.text);
  }
  final text = github.text;
  if (text == null ||
      review == null ||
      !(github.outdated || reviewThreadOpensUnderItsRow(thread, review))) {
    return null;
  }
  return (first: reviewThreadWrittenOf(thread)?.first ?? 1, text: text);
}

/// The lines [thread] names as written: your note's path's, GitHub's at the
/// commit its first comment was written on; none for one on no lines.
CodeLines? reviewThreadWrittenOf(ReviewThread thread) {
  final github = thread.github;
  if (github != null) {
    final line = github.originalLine ?? github.line;
    if (line == null) return null;
    return (
      file: github.path,
      first: github.originalStartLine ?? github.startLine ?? line,
      last: line,
      side: github.side,
    );
  }
  return switch (reviewLinesOf(thread.note?.path ?? '')) {
    (:final file, :final first, :final last) => (
      file: file,
      first: first,
      last: last,
      side: CodeSide.head,
    ),
    null => null,
  };
}

/// The last word of GitHub's [thread] (review/A197's ruling; A205's), of
/// its comments and its note's entries together: a comment's author, you
/// by [of]'s login; your words, the agent's replies, and a draft for
/// GitHub, yours or the agent's. The entry it is while it is one of its
/// note's, none for a comment; null for no word at all.
({DateTime at, bool yours, PageEntry? entry})? lastWordIn(
  ReviewThread thread,
  ReviewGitHub? of,
) {
  ({DateTime at, bool yours, PageEntry? entry})? last;
  void heard(DateTime at, bool yours, [PageEntry? entry]) {
    if (last == null || !at.isBefore(last!.at)) {
      last = (at: at, yours: yours, entry: entry);
    }
  }

  for (final comment in thread.github?.comments ?? const []) {
    heard(comment.at, of?.isYou(comment.who) ?? false);
  }
  for (final entry in thread.note?.thread ?? const <PageEntry>[]) {
    switch (entry.kind) {
      case PageEntryKind.note || PageEntryKind.write:
        heard(entry.at, true, entry);
      case PageEntryKind.reply:
        heard(entry.at, false, entry);
      case PageEntryKind.draft:
        heard(entry.at, entry.byYou, entry);
      default:
        break;
    }
  }
  return last;
}

/// Whether [thread]'s folded row says Draft (A205's ruling): its note's
/// draft for GitHub ([reviewDraftsOf]) is its last word ([lastWordIn]), of
/// GitHub's comments, [of] telling yours, and its note's entries. A write
/// of yours after it, or a comment, has the row stand as they say.
bool reviewThreadDrafted(ReviewThread thread, ReviewGitHub? of) {
  final note = thread.note;
  if (thread.github == null || note == null) return false;
  final draft = reviewDraftsOf(note.thread)[note.id];
  return draft != null && lastWordIn(thread, of)?.entry?.id == draft.id;
}

/// Whether [thread] is open: your note's while it is; GitHub's until
/// GitHub resolves it, or your Resolve here, which holds until a comment
/// on GitHub comes after it (A197's ruling).
bool reviewThreadOpen(ReviewThread thread) {
  final github = thread.github;
  final note = thread.note;
  if (github == null) return note?.open ?? false;
  if (github.resolved) return false;
  if (note == null || note.open) return true;
  final resolved = note.thread
      .where((entry) => entry.kind == PageEntryKind.resolve)
      .lastOrNull
      ?.at;
  return resolved != null &&
      github.comments.any((comment) => comment.at.isAfter(resolved));
}

/// Where [thread] stands in Threads (A197's ruling): your note's as
/// [noteStandingOf] has it; GitHub's resolved, here or on GitHub, settled;
/// else by its last word, of GitHub's comments and its note's entries
/// together: waiting on you while someone else's is last, else answered,
/// your words last answered even while they wait for Send notes, which
/// counts them (small/p1 A; A205). [of] tells your comments on GitHub from
/// others'.
Standing reviewThreadStandingOf(ReviewThread thread, ReviewGitHub? of) {
  final note = thread.note;
  if (thread.github == null) {
    return note == null ? Standing.settled : noteStandingOf(note);
  }
  if (!reviewThreadOpen(thread)) return Standing.settled;
  final last = lastWordIn(thread, of);
  return last == null || !last.yours ? Standing.waiting : Standing.answered;
}

/// A thread as Threads holds it: its [thread], its [lines] at an end of the
/// review, none for one on the review itself, one [outdated], or GitHub's
/// on the whole file, and whether it opens [under] its row
/// ([reviewThreadOpensUnderItsRow]).
typedef ReviewThreadHeld = ({
  ReviewThread thread,
  CodeLines? lines,
  bool outdated,
  bool under,
});

/// [review]'s [threads] as its list's Threads holds them (round 4's
/// *Threads*): each on its lines, outdated, on the review itself, or
/// GitHub's, with the lines it's on, whether it's outdated and whether it
/// opens under its row, by where it stands, by its last word for GitHub's
/// (A197), in their order; a closed one's every thread,
/// your review's summary's too, as its threads are all it keeps, its
/// drafts in them (S291; review/p7 A).
Map<Standing, List<ReviewThreadHeld>> reviewThreadsHeld(
  Review review,
  List<ReviewThread> threads,
) {
  final standing = <Standing, List<ReviewThreadHeld>>{};
  for (final thread in threads) {
    final lines = reviewThreadLinesOf(thread, review);
    final outdated = reviewThreadOutdated(thread, review);
    final itself = switch (thread) {
      ReviewThread(github: null, :final note?) => onReviewItself(note.path),
      _ => false,
    };
    if (review.closed != null ||
        lines != null ||
        outdated ||
        itself ||
        thread.github != null) {
      (standing[reviewThreadStandingOf(thread, review.github)] ??= []).add((
        thread: thread,
        lines: lines,
        outdated: outdated,
        under: reviewThreadOpensUnderItsRow(thread, review),
      ));
    }
  }
  return standing;
}
