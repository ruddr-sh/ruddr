import 'package:flutter/animation.dart' show kAlwaysDismissedAnimation;
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../model/code_grammar.dart' show grammarOf;
import '../model/files.dart' show lineTextOf;
import '../model/page.dart';
import '../model/review.dart';
import '../model/state.dart' show UnitStatus;
import 'list_groups.dart' show Standing;
import 'pages_state.dart' show noteStandingOf, pageViewProvider;
import 'review_code.dart'
    show
        CodeLines,
        CodeRow,
        CodeThread,
        codeLinesOf,
        numberAt,
        opensAlone,
        outdatedFileOf,
        pathAt,
        pathsIn,
        quotesItsLines,
        withThreads;
import 'review_state.dart'
    show
        filesInCode,
        reviewPlaceProvider,
        reviewScopedProvider,
        reviewShownProvider;

// A review's threads as the review shows them (A197; review.md, *A GitHub
// thread*): your notes, each by its number, and a PR's threads of GitHub's,
// each with your note in it once your first words there began one.

/// The key GitHub's thread [id], by its first comment's id, goes by among a
/// review's threads, where your notes go by their numbers: `gh501`.
String gitHubThreadKey(int id) => 'gh$id';

/// Whether [key] is GitHub's thread's ([gitHubThreadKey]), not your note's
/// number, `n4`.
bool isGitHubThreadKey(String key) => key.startsWith('gh');

/// GitHub's thread your [note] is in, by its first comment's id
/// ([gitHubThreadIn]); none for none.
int? gitHubThreadOf(PageNote note) => gitHubThreadIn(note.first, note.thread);

/// One of a review's threads (A197): one of your notes, or one of GitHub's
/// on a PR's lines, with [note], your note in it, once your first words
/// there began it, or your comment on its lines made it. Each goes by its
/// [key], the same from when it begins, whatever comes of it on GitHub: your
/// note by its number, though its comment is posted and its thread is
/// GitHub's since (A724); and GitHub's own by its first comment, your note in
/// it too, even while the review hasn't read GitHub's thread, as before
/// GitHub's part comes or once reading it failed, when it stands as a note of
/// yours.
@immutable
class ReviewThread {
  const ReviewThread.ofNote(PageNote this.note, {this.beside = false})
    : github = null;

  const ReviewThread.ofGitHub(ReviewGitHubThread this.github, {this.note})
    : beside = false;

  /// Your note: the thread itself, or your words in GitHub's.
  final PageNote? note;

  /// GitHub's thread, for one of GitHub's.
  final ReviewGitHubThread? github;

  /// Whether another note of yours stands in the thread of GitHub's this one
  /// began in ([notesInGitHub]), so that it goes by its own number: no two
  /// threads share a key.
  final bool beside;

  /// What it goes by: GitHub's thread's key, for one that was GitHub's as it
  /// began, else its note's number.
  String get key => switch ((github, note)) {
    (_, final note?) when beside || note.first.github == null => note.id,
    (_, PageNote(first: PageEntry(github: final id?))) => gitHubThreadKey(id),
    (final github?, _) => gitHubThreadKey(github.id),
    _ => '',
  };

  /// Every name it's asked for by ([reviewThreadNamed]).
  Iterable<String> get names => [
    key,
    ?note?.id,
    if (github case final github?) gitHubThreadKey(github.id),
  ];

  /// Whether it's GitHub's, or can stand there: a note on a review's lines, or
  /// one in a thread of GitHub's that the review hasn't read. In a PR's review,
  /// it stands as two cards then, GitHub's and your talk's with the agent
  /// (A786). Never a note on the review itself, nor its summary's, whose thread
  /// is that note's alone, nor a finding, which is its reviewer's.
  bool get onGitHub => switch (note) {
    _ when github != null => true,
    final note? when note.finding => false,
    final note? => switch (reviewDraftKindOf(note.first, note.thread)) {
      ReviewDraftKind.line || ReviewDraftKind.reply => true,
      ReviewDraftKind.summary || null => false,
    },
    null => false,
  };

  /// Its kind, whose colour its card's edge and its lines' ring wear
  /// (review.md, *Round 6*'s *A note's card*; review-r6/p3 A): a comment,
  /// GitHub's thread or your words in one, a note whose draft Post review
  /// sent, whether GitHub's comment is known yet or not (A724), or your
  /// comment on lines, which S516's Start a review and Add single comment
  /// begin as a note of no words for its agent, holding your draft; else a
  /// note.
  ReviewBox get kind => switch ((github, note)) {
    (_?, _) => ReviewBox.comment,
    (null, final note?)
        when note.first.github != null ||
            note.thread.any((entry) => entry.kind == PageEntryKind.posted) =>
      ReviewBox.comment,
    (
      null,
      PageNote(first: PageEntry(:final words, :final images, asksDraft: false)),
    )
        when (words ?? '').isEmpty && images.isEmpty =>
      ReviewBox.comment,
    _ => ReviewBox.note,
  };

  @override
  bool operator ==(Object other) =>
      other is ReviewThread &&
      other.note == note &&
      other.github == github &&
      other.beside == beside;

  @override
  int get hashCode => Object.hash(note, github, beside);
}

/// [review]'s threads (A197): each of your [notes] but those in GitHub's
/// threads the review read, in their order, then GitHub's threads of a
/// PR's, in GitHub's order, each with your note in it ([notesInGitHub]); any
/// other that names one stands beside it, by itself. Your note in one the
/// review hasn't read stands as a note of yours, so that none goes while
/// GitHub's part is on its way or couldn't be read. A team's review
/// narrowed to a unit holds those on that unit's lines alone (A297;
/// [Review.holdsNoteOn]).
List<ReviewThread> reviewThreadsOf(Review? review, List<PageNote> notes) {
  final github = review?.github?.threads ?? const <ReviewGitHubThread>[];
  final inGitHub = notesInGitHub(notes);
  final joined = Set<PageNote>.identity()
    ..addAll([for (final thread in github) ?inGitHub[thread.id]]);
  final standing = Set<PageNote>.identity()..addAll(inGitHub.values);
  return [
    for (final note in notes)
      if (!joined.contains(note) && (review?.holdsNoteOn(note.path) ?? true))
        ReviewThread.ofNote(
          note,
          beside: note.first.github != null && !standing.contains(note),
        ),
    for (final thread in github)
      ReviewThread.ofGitHub(thread, note: inGitHub[thread.id]),
  ];
}

/// The thread of [threads] that [key] names: by its key, by the number of
/// your note in it, as a chat's line names GitHub's thread by it, or by
/// GitHub's thread it is ([gitHubThreadKey]), as Conversation does one that
/// your comment made.
ReviewThread? reviewThreadNamed(List<ReviewThread> threads, String? key) {
  if (key == null) return null;
  for (final thread in threads) {
    if (thread.names.contains(key)) return thread;
  }
  return null;
}

/// The lines GitHub's [thread] stands on at an end of the PR; none for one
/// outdated, or on the whole file. GitHub calls its file by its name at the
/// head on either side, and [review] calls the base's lines by the file's name
/// there ([pathAt]; A730).
CodeLines? _gitHubLinesOf(ReviewGitHubThread thread, Review? review) {
  final line = thread.line;
  if (thread.outdated || line == null) return null;
  return (
    file: switch (review?.fileAt(thread.path)) {
      final file? => pathAt(file, thread.side),
      null => thread.path,
    },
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
      ReviewThread(github: final github?) => _gitHubLinesOf(github, review),
      ReviewThread(:final note?) => codeLinesOf(note, review),
      _ => null,
    };

/// The lines a suggestion in [thread] would change (review.md, *Round 6*'s
/// *A note's card*): its lines on the new side as [review]'s head reads
/// them, else as they were written, and their file's grammar; an outdated
/// GitHub thread's, on no lines now, as GitHub gave its original ones;
/// none for a thread on removed lines, the whole file or none, or before
/// their text came.
({String text, String? grammar})? suggestedLinesOf(
  ReviewThread thread,
  Review? review,
) {
  final lines = reviewThreadLinesOf(thread, review);
  if (lines == null) {
    return switch (thread.github) {
      ReviewGitHubThread(side: CodeSide.head, :final text?, :final path) => (
        text: text,
        grammar: grammarOf(path),
      ),
      _ => null,
    };
  }
  if (lines.side != CodeSide.head) return null;
  final text =
      (review == null
          ? null
          : headLinesOf(review, lines.file, lines.first, lines.last)) ??
      switch (thread) {
        ReviewThread(github: final github?) => github.text,
        ReviewThread(:final note?) when note.text.isNotEmpty => note.text,
        _ => null,
      };
  if (text == null) return null;
  return (text: text, grammar: grammarOf(lines.file));
}

/// [path]'s lines [first] to [last] at [review]'s head, one to a line:
/// from its file's whole text once it came (S172), else from its changes'
/// lines, which its code shows; none while they hold one of them neither.
String? headLinesOf(Review review, String path, int first, int last) =>
    reviewTextOf(review, (
      file: path,
      first: first,
      last: last,
      side: CodeSide.head,
    ));

/// The text of [lines] as [review] has them at their end, one to a line
/// ([fileTextOf]).
String? reviewTextOf(Review review, CodeLines lines) {
  final file = review.files
      .where((each) => pathAt(each, lines.side) == lines.file)
      .firstOrNull;
  return file == null
      ? null
      : fileTextOf(file, lines, review.linesAt(file, lines.side));
}

/// The text of [lines] of [file], one to a line: from the [whole] file's at
/// their end once it came (S172), else from its changes' lines, which its
/// code shows; none while they hold one of them neither.
String? fileTextOf(ReviewFile file, CodeLines lines, List<String>? whole) {
  final (file: _, :first, :last, :side) = lines;
  if (first < 1 || last < first) return null;
  if (whole != null) {
    return last <= whole.length
        ? whole.sublist(first - 1, last).join('\n')
        : null;
  }
  final shown = <int, String>{
    for (final change in file.changes)
      for (final line in change.lines)
        ?numberAt(line, side): lineTextOf(line.text),
  };
  final read = [for (var at = first; at <= last; at++) shown[at]];
  return read.contains(null) ? null : read.join('\n');
}

/// What every list of a review's threads says of one whose lines changed
/// since [commit], the one it was written on (A500).
String changedSinceWords(String commit) => 'changed since ${shortSha(commit)}';

/// It for [thread], by the commit its first comment, or your note, was
/// written on.
String threadChangedSince(ReviewThread thread) =>
    changedSinceWords(thread.github?.commit ?? thread.note?.address ?? '');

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
  if (_gitHubLinesOf(github, review) != null) return null;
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
  return note != null && !note.finding && note.unread && note.agentsLast;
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
/// one whose file a later commit removed, which opens alone in the code's
/// place. Null while two or more stand on its lines and the code doesn't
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
          (
            note: key,
            lines: lines,
            growth: kAlwaysDismissedAnimation,
            kept: true,
          ),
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

/// Whether [thread] opens alone in the code's place, its lines as written
/// (review.md, *Round 5*'s *Threads*): your note's as [opensAlone] has it;
/// GitHub's with no file to pile at, or whose lines are in no file of the
/// review.
bool reviewThreadOpensAlone(ReviewThread thread, Review? review) {
  final github = thread.github;
  if (github == null) {
    final note = thread.note;
    return note != null && opensAlone(note, review);
  }
  if (review == null) return false;
  return switch (_gitHubLinesOf(github, review)) {
    (:final file, :final side, first: _, last: _) => !review.files.any(
      (each) => pathAt(each, side) == file,
    ),
    null => reviewThreadPileOf(thread, review) == null,
  };
}

/// What [thread]'s card quotes of its lines as they were written (A196;
/// A223; review.md: an outdated thread shows its lines as they were), from
/// the number its first had then: your note's while [quotesItsLines] has
/// it; GitHub's, outdated or opening alone in the code's place
/// ([reviewThreadOpensAlone]), as the server read them at the commit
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
      !(github.outdated || reviewThreadOpensAlone(thread, review))) {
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
/// GitHub, a word of whoever wrote it last ([PageNote.agentsLast]; A717). A
/// note begun there with no words, as your Resolve and Comment begin one, is
/// none ([PageNote.said]). The entry it is while it is one of its note's,
/// none for a comment; null for no word at all.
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

  final posted = _postedOf(thread.note);
  for (final comment in thread.github?.comments ?? const []) {
    if (posted.contains(comment.id)) continue;
    heard(comment.at, of?.isYou(comment.who) ?? false);
  }
  if (thread.note case PageNote(:final said?, :final agentsLast)) {
    heard(said.at, !agentsLast, said);
  }
  return last;
}

/// The comments on GitHub that Post review made of [note]'s drafts, by their
/// ids. Each is in its note's thread already, as your word when you posted
/// it ([PageEntryKind.posted]), so read back from GitHub it's no new one: it
/// opens no thread you resolved here, and comes after no draft its agent
/// wrote meanwhile (A717).
Set<int> _postedOf(PageNote? note) => {
  for (final entry in note?.thread ?? const <PageEntry>[])
    if (entry.kind == PageEntryKind.posted) ?entry.github,
};

/// Whether [thread]'s folded row says Draft (A205's ruling), GitHub's and your
/// note's on the PR's lines alike (A715): its note's draft for GitHub
/// ([reviewDraftsOf]) is its last word ([lastWordIn]), of GitHub's comments,
/// [of] telling yours, and its note's entries. A write of yours after it, or a
/// comment, has the row stand as they say.
bool reviewThreadDrafted(ReviewThread thread, ReviewGitHub? of) {
  final note = thread.note;
  if (note == null) return false;
  final draft = reviewDraftsOf(note.thread)[note.id];
  return draft != null && lastWordIn(thread, of)?.entry?.id == draft.id;
}

/// Whether [thread] is open: your note's while it is; GitHub's until
/// GitHub resolves it, or your Resolve here, which holds until a comment
/// on GitHub comes after it (A197's ruling), one your Post made aside
/// ([_postedOf]).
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
  if (resolved == null) return false;
  final posted = _postedOf(note);
  return github.comments.any(
    (comment) => !posted.contains(comment.id) && comment.at.isAfter(resolved),
  );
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

/// Where a thread opens, in the code's place, never in the list (review.md,
/// *Round 5*'s *Threads*).
enum ReviewThreadPlace {
  /// On its lines, while the review holds them.
  lines,

  /// Under its file's end, in its pile there, once its lines changed
  /// (A196).
  pile,

  /// Alone, its lines as written: its file left the review, or it's on the
  /// review itself; a closed review's every thread, as it keeps no code
  /// (S291).
  alone,

  /// At Conversation's top: a PR's on the review itself (S258; review.md,
  /// *Note*).
  conversation,
}

/// Where [thread] opens in [review] ([ReviewThreadPlace]), the file it
/// piles at ([reviewThreadPileOf]) being [pile].
ReviewThreadPlace reviewThreadPlaceOf(
  ReviewThread thread,
  Review? review, {
  required ReviewFile? pile,
}) {
  if (review?.closed != null || reviewThreadOpensAlone(thread, review)) {
    return ReviewThreadPlace.alone;
  }
  if (thread case ReviewThread(
    github: null,
    :final note?,
  ) when onReviewItself(note.path)) {
    return ReviewThreadPlace.conversation;
  }
  return pile == null ? ReviewThreadPlace.lines : ReviewThreadPlace.pile;
}

/// A thread as Threads holds it: its [thread], its [lines] at an end of the
/// review, none for one on the review itself, one [outdated], or GitHub's
/// on the whole file, and where it opens, its [place].
typedef ReviewThreadHeld = ({
  ReviewThread thread,
  CodeLines? lines,
  bool outdated,
  ReviewThreadPlace place,
});

/// A review's threads as its list holds them and its code opens them,
/// worked out once for each review and each of its page's views they're
/// of, never for a build or a pick (review.md, *Round 5*'s *Threads*:
/// "Opening a thread changes what's picked and nothing else, at 10 threads
/// or 3,000: nothing is placed again or sorted again"): each in its order
/// ([reviewThreadsOf]), each by its key and by your note's number in it,
/// and each the list's Threads holds by where it stands ([standing]),
/// Resolved's newest first; and those the code holds, on its lines
/// ([onLines]) and in its files' piles ([piled]).
@immutable
final class ThreadsPlaced {
  const ThreadsPlaced._(
    this.all,
    this.standing,
    this.onLines,
    this.piled,
    this._named,
    this._held,
  );

  /// [review]'s threads, of [notes], its page's ([reviewThreadsOf]); its
  /// list's Threads holds each on its lines, outdated, on the review
  /// itself, or GitHub's, with the lines it's on, whether it's outdated and
  /// where it opens, by where it stands, by its last word for GitHub's
  /// (A197), in their order; a closed one's every thread, your review's
  /// summary's too, as its threads are all it keeps, its drafts in them
  /// (S291; review/p7 A).
  factory ThreadsPlaced.of(Review? review, List<PageNote> notes) {
    final all = reviewThreadsOf(review, notes);
    final named = <String, ReviewThread>{};
    final held = <String, ReviewThreadHeld>{};
    final standing = <Standing, List<ReviewThreadHeld>>{};
    final onLines = <ReviewThreadHeld>[];
    final piled = <String, List<ReviewThreadHeld>>{};
    for (final thread in all) {
      for (final name in thread.names) {
        named[name] = thread;
      }
      final lines = reviewThreadLinesOf(thread, review);
      final outdated = reviewThreadOutdated(thread, review);
      final pile = reviewThreadPileOf(thread, review);
      final one = (
        thread: thread,
        lines: lines,
        outdated: outdated,
        place: reviewThreadPlaceOf(thread, review, pile: pile),
      );
      held[thread.key] = one;
      switch (one.place) {
        case ReviewThreadPlace.lines when lines != null:
          onLines.add(one);
        case ReviewThreadPlace.pile:
          (piled[pile!.path] ??= []).add(one);
        default:
          break;
      }
      if (review == null) continue;
      final itself = switch (thread) {
        ReviewThread(github: null, :final note?) => onReviewItself(note.path),
        _ => false,
      };
      if (review.closed != null ||
          lines != null ||
          outdated ||
          itself ||
          thread.github != null) {
        (standing[reviewThreadStandingOf(thread, review.github)] ??= []).add(
          one,
        );
      }
    }
    // Resolved, newest first: the latest word in each, its resolve most
    // often, the latest first (A306's answer 5: "with 2,835 resolved, the
    // latest is what you look for"), sorted here once.
    // Two as late keep the later one in the order first.
    if (standing[Standing.settled] case final settled?) {
      final latest =
          [
            for (final (at, one) in settled.indexed)
              (one: one, at: at, latest: _latestIn(one.thread)),
          ]..sort(
            (a, b) => switch (b.latest.compareTo(a.latest)) {
              0 => b.at.compareTo(a.at),
              final order => order,
            },
          );
      standing[Standing.settled] = [for (final each in latest) each.one];
    }
    return ThreadsPlaced._(all, standing, onLines, piled, named, held);
  }

  /// When the latest word in [thread] came: its note's latest entry, or
  /// GitHub's latest comment, whichever is later.
  static DateTime _latestIn(ReviewThread thread) {
    var latest = DateTime.fromMillisecondsSinceEpoch(0);
    for (final entry in thread.note?.thread ?? const <PageEntry>[]) {
      if (entry.at.isAfter(latest)) latest = entry.at;
    }
    for (final comment in thread.github?.comments ?? const []) {
      if (comment.at.isAfter(latest)) latest = comment.at;
    }
    return latest;
  }

  /// Every thread, in its order ([reviewThreadsOf]).
  final List<ReviewThread> all;

  /// Those the list's Threads holds, by where each stands, in their order,
  /// Resolved's newest first, by the latest word in each.
  final Map<Standing, List<ReviewThreadHeld>> standing;

  /// Those on lines the review holds, which the code shows under them, in
  /// their order ([ReviewThreadPlace.lines]).
  final List<ReviewThreadHeld> onLines;

  /// Those piled at a file's foot, by the file's path, in their order
  /// ([ReviewThreadPlace.pile]).
  final Map<String, List<ReviewThreadHeld>> piled;

  final Map<String, ReviewThread> _named;
  final Map<String, ReviewThreadHeld> _held;

  /// The thread [key] names: by its key, or by the number of your note in
  /// it, as a chat's line names GitHub's thread by it.
  ReviewThread? named(String? key) => key == null ? null : _named[key];

  /// The thread [key] names as the review holds it ([named]): its lines,
  /// whether it's outdated, and where it opens.
  ReviewThreadHeld? heldOf(String? key) => switch (named(key)) {
    final thread? => _held[thread.key],
    null => null,
  };

  /// How many wait on you, as the list's Threads counts them.
  int? get waiting => standing[Standing.waiting]?.length;

  /// How many are open: all the list's Threads holds but Resolved's.
  int get open => [
    for (final MapEntry(key: group, value: held) in standing.entries)
      if (group != Standing.settled) held.length,
  ].fold(0, (all, each) => all + each);

  /// The key of the first thread as the list's Threads holds them, Waiting
  /// on you's first, then Answered's, then Resolved's; none for a review
  /// with none.
  String? get first => [
    for (final group in Standing.values) ...?standing[group],
  ].firstOrNull?.thread.key;
}

/// The threads of [placed], in [review], as its code holds them from its top
/// down: each file's in its order ([filesInCode]), those on its lines by the
/// last of them, which each stands under ([withThreads]), then its pile's;
/// then those in no file, in their own order.
List<ReviewThread> threadsInCode(ThreadsPlaced placed, Review? review) {
  final files = review == null ? const <ReviewFile>[] : filesInCode(review);
  final paths = pathsIn(files);
  final onFiles = <String, List<(ReviewThread, CodeLines)>>{};
  for (final (:thread, :lines, outdated: _, place: _) in placed.onLines) {
    if (lines == null) continue;
    if (paths[(lines.file, lines.side)] case final path?) {
      (onFiles[path] ??= []).add((thread, lines));
    }
  }
  final inFiles = <ReviewThread>[];
  for (final file in files) {
    final onLines = [
      for (final (thread, lines)
          in onFiles[file.path] ?? const <(ReviewThread, CodeLines)>[])
        (thread: thread, foot: _footIn(file, lines)),
    ];
    // Keeps those under one line in their own order.
    mergeSort(
      onLines,
      compare: (a, b) => switch (a.foot.line.compareTo(b.foot.line)) {
        0 => a.foot.removed.compareTo(b.foot.removed),
        final order => order,
      },
    );
    inFiles
      ..addAll([for (final one in onLines) one.thread])
      ..addAll([
        for (final one in placed.piled[file.path] ?? const <ReviewThreadHeld>[])
          one.thread,
      ]);
  }
  final held = {for (final thread in inFiles) thread.key};
  return [
    ...inFiles,
    for (final thread in placed.all)
      if (!held.contains(thread.key)) thread,
  ];
}

/// Where the last of [lines] stands in [file]'s code: on its line at the
/// head, or, one a change removed, under the head's line over it, by its number
/// at the base among those removed there, 0 for one that wasn't. While the
/// change's lines are unread (S224), one at the base stands as far into the
/// change as its number is.
({int line, int removed}) _footIn(ReviewFile file, CodeLines lines) {
  final last = lines.last;
  if (lines.side == CodeSide.head) return (line: last, removed: 0);
  // How far the changes over it moved its line.
  var moved = 0;
  for (final change in file.changes) {
    final oldEnd = change.oldStart + change.oldCount;
    if (last < change.oldStart) break;
    if (last < oldEnd) {
      var over = change.newStart - 1;
      for (final line in change.lines) {
        if (line.oldLine == last) {
          return switch (line.newLine) {
            final at? => (line: at, removed: 0),
            null => (line: over, removed: last),
          };
        }
        over = line.newLine ?? over;
      }
      return (
        line: change.newStart - 1 + last - change.oldStart,
        removed: last,
      );
    }
    moved = change.newEnd - oldEnd;
  }
  return (line: last + moved, removed: 0);
}

/// Review [page]'s threads as its list holds them and its code opens them
/// ([ThreadsPlaced]): worked out again only once the review or its page's
/// view changes, never as one opens.
final reviewThreadsProvider = Provider.autoDispose
    .family<ThreadsPlaced, PageId>(
      (ref, page) => ThreadsPlaced.of(
        ref.watch(reviewShownProvider(page)).value,
        ref.watch(pageViewProvider(page)).value?.notes ?? const [],
      ),
    );

/// Review [page]'s threads as its pane and its list draw them, narrowed to
/// the unit you picked while one is (A297; [reviewScopedProvider]); the
/// whole review's ([reviewThreadsProvider]) while none is. What stands for
/// the review elsewhere, as its page's row counts its threads, reads them
/// whole.
final reviewScopedThreadsProvider = Provider.autoDispose
    .family<ThreadsPlaced, PageId>((ref, page) {
      final scope = ref.watch(
        reviewPlaceProvider(page).select((place) => place.scope),
      );
      if (scope == null) return ref.watch(reviewThreadsProvider(page));
      return ThreadsPlaced.of(
        ref.watch(reviewScopedProvider(page)).value,
        ref.watch(pageViewProvider(page)).value?.notes ?? const [],
      );
    });

/// What stands over [thread]'s card while it stands alone in the code's
/// place, its file no longer in [review] (round 5's `.tplace .gone`): who
/// wrote it and when, [who]: a finding's unit and round, GitHub's author,
/// its agent's own note's writer by its agent's name, [writer] (S333;
/// [threadLabelOf]), else your note; then why its lines stand as written,
/// [why]: its file left the review, when its unit landed for a finding of
/// one that has, or is removed in it, or binary now. A unit that landed
/// leaves its team's Units, its land kept by the commit that landed it
/// ([Review.landOf]). None for one on the review itself, on no file, or one
/// the review still holds lines of.
({String who, String why})? reviewThreadLeftOf(
  ReviewThread thread,
  Review review, {
  required String Function(DateTime at) dayOf,
  String? writer,
}) {
  final written = reviewThreadWrittenOf(thread)?.file ?? thread.github?.path;
  if (written == null) return null;
  final note = thread.note;
  final first = note?.first;
  final unitKey = first?.kind == PageEntryKind.finding
      ? note!.path.split('/').first
      : null;
  final unit = unitKey == null ? null : review.unitOf(unitKey);
  final land = unitKey == null ? null : review.landOf(unitKey);
  final unitName = unit?.name ?? land?.unit;
  final landed = unit?.status == UnitStatus.landed || land != null;
  final who = switch ((thread.github?.comments.firstOrNull, first)) {
    (final comment?, _) => '${comment.who} · ${dayOf(comment.at)}',
    (null, PageEntry(kind: PageEntryKind.finding, :final at, :final round)) =>
      '${[?unitName, if (round != null) 'round $round'].join(', ')}'
          ' · ${dayOf(at)}',
    (null, PageEntry(kind: PageEntryKind.agentNote, :final at)) =>
      "${writer ?? 'Its agent'}'s note · ${dayOf(at)}",
    (null, final first?) => 'Your note · ${dayOf(first.at)}',
    (null, null) => '',
  };
  final file = review.files
      .where((each) => each.path == written || each.from == written)
      .firstOrNull;
  final why = switch (file) {
    ReviewFile(status: ReviewFileStatus.removed) =>
      'This file is removed in the review',
    ReviewFile(binary: true) => 'This file is binary now',
    _ when landed && unitName != null =>
      'This file left the review when $unitName landed',
    _ => 'This file is no longer in the review',
  };
  return (who: '$who.', why: '$why. The lines are shown as they were.');
}
