import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/message_words.dart' show LineRun, titleRunsOf;
import 'package:ruddr_client/word_edits.dart' show diffOf;

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/code_grammar.dart';
import '../model/count_label.dart';
import '../model/page.dart';
import '../model/review.dart';
import '../model/state.dart' show UnitStatus;
import '../widgets/glide_list.dart' show GlideRows;
import '../widgets/reported.dart';
import '../widgets/wheel_glide.dart' show ScrollSpot;
import 'begun_notes.dart';
import 'kept_boxes.dart';
import 'note_on.dart';
import 'pages_state.dart' show agentPageProvider, pageViewProvider;
import 'review_code.dart' show CodeLines;
import 'review_steps.dart' show reviewWaitsProvider;
import 'review_threads.dart' show ReviewThreadPlace;

// What the window keeps of a review (S115; review.md, *Round 2: Ruddr's
// own*): the review as the server streams it, its changes read by their
// grammars before its page draws it (A129), where you stand in it, and what
// its code shows from there.

/// Review [page] as the server sends it, while something shows it, as its
/// card reads it, with no wait. A review the server refuses fails it, and
/// it stays failed.
final reviewSentProvider = StreamProvider.autoDispose.family<Review, PageId>(
  (ref, page) => ref.watch(backendProvider).watchReview(page),
  retry: (_, _) => null,
);

/// Review [page] as its page draws it, while something shows it: each of its
/// versions as the server sends it ([reviewSentProvider]), its list first, then
/// each file's lines as they come (S224), read by their grammars as Files reads
/// a file's text (A134; review.md, *Code first*): lines short enough to wait
/// for before the version shows, so that their first frame has their colours
/// (A129), the one before standing meanwhile; longer ones' version at once,
/// their lines bare, each file's colours after, as they're ready, read on a
/// thread of their own while the versions after it come
/// ([reviewColoursProvider] counting each time they come). One sent while
/// another is read, and then another, is passed by. Generated code's lines come
/// only as it opens (S160), read then. What you mark reviewed in it stands
/// marked from the frame you mark it ([reviewActs]; A519). A review the server
/// refuses fails it, and it stays failed.
final reviewProvider = StreamProvider.autoDispose.family<Review, PageId>((
  ref,
  page,
) {
  final grammar = ref.watch(changesGrammarProvider);
  // Read again after it failed, it watches anew: the watch that failed
  // ended, and its review stays failed until then (A132).
  if (ref.read(reviewSentProvider(page)) case AsyncError()) {
    ref.invalidate(reviewSentProvider(page));
  }
  final read = StreamController<Review>();
  ref.onDispose(read.close);
  var reading = Future<void>.value();
  Review? latest;
  // While its card open is on screen, a reading of a new version, a commit
  // in any of its folders, waits, and goes in once it isn't (review/p5 D;
  // [reviewHoldProvider]); one of the version shown, as its places or its
  // lines read, goes in.
  final hold = ref.read(reviewHoldProvider(page).notifier);
  // The version shown last, whose files each next one keeps where they're
  // the same, so that what the window holds of a file, as its colours,
  // stands for it (A211); and the review it was made from, as sent.
  Review? shown;
  Review? shownFrom;
  void letIn(Review version, Review sent) {
    if (read.isClosed) return;
    shown = version;
    shownFrom = sent;
    read.add(version);
  }

  void show(Review version, Review sent) {
    if (!read.isClosed && hold._shows(version, sent)) letIn(version, sent);
  }

  hold._letIn = letIn;
  ref.onDispose(() {
    if (identical(hold._letIn, letIn)) hold._stopped();
  });
  ref.listen(reviewSentProvider(page), (_, sent) {
    switch (sent) {
      case AsyncData(:final value):
        latest = value;
        reading = reading.then((_) async {
          if (!identical(latest, value)) return;
          final version = value.keepingFilesOf(shown, sent: shownFrom);
          // Those with lines, or a text, to colour.
          final files = [
            for (final file in version.files)
              if (!file.generated &&
                  (file.linesIn ||
                      version.linesAt(file, CodeSide.head) != null ||
                      version.linesAt(file, CodeSide.base) != null))
                file,
          ];
          if (grammar.readsNow(files, textsOf: version.linesAt)) {
            await grammar.readFiles(files, textsOf: version.linesAt);
            if (identical(latest, value)) show(version, value);
            return;
          }
          // Its lines bare first, as Files shows a long text (A134), and
          // the versions after it as they come, while their colours are
          // read.
          show(version, value);
          for (final read in grammar.readEach(
            files,
            textsOf: version.linesAt,
          )) {
            unawaited(
              read.then((_) {
                if (ref.mounted) {
                  ref.read(reviewColoursProvider(page).notifier).came();
                }
              }),
            );
          }
        });
      // One read again after it failed is on its way, its failure kept
      // meanwhile: only a failure of its own fails it again.
      case AsyncError(isLoading: false, :final error, :final stackTrace):
        latest = null;
        reading = reading.then((_) {
          if (!read.isClosed) read.addError(error, stackTrace);
        });
      default:
    }
  }, fireImmediately: true);
  // What you mark in it lies over the version shown, whichever that is
  // (A519), so that a mark shows in the frame you make it while a new head
  // waits for the card you're in too.
  return listedWithActs(
    ref,
    reviewActs,
    read.stream.map((review) => [review]),
    (review) => review.page,
  ).map((reviews) => reviews.single);
}, retry: (_, _) => null);

/// What stands open in a review, its one card (A213; review.md, *The
/// thread you're in holds still*): a thread's card, or a new note's box.
sealed class ReviewCard {
  const ReviewCard();
}

/// The card of note [note]'s thread, wherever it stands: under its lines,
/// in its file's pile, alone in the code's place, at Conversation's top, or
/// in the phone's sheet. One on a PR's review itself stands at
/// Conversation's top, or, [alone], in the code's place, as its row in
/// Threads opens it, as every thread Threads opens on the review itself
/// (review.md, *Round 5*'s *Threads*): where it stands is the pick's, so
/// every pane of the review draws it there.
final class ReviewThreadCard extends ReviewCard {
  const ReviewThreadCard(this.note, {this.alone = false});

  final String note;
  final bool alone;

  @override
  bool operator ==(Object other) =>
      other is ReviewThreadCard && other.note == note && other.alone == alone;

  @override
  int get hashCode => Object.hash(note, alone);
}

/// The box of a new note while it's written: [on] lines, begun at the head
/// [NoteOn.at] of their file, or, on none, on the review itself (S206). Each
/// is its own, as its Send knows it by, its words in [box], and its note goes
/// on its lines at that head, wherever a commit since moved them.
final class ReviewNoteBox extends ReviewCard {
  ReviewNoteBox(
    this.box, {
    this._on,
    this.again = false,
    this.place = ReviewThreadPlace.lines,
  });

  /// The box of a note you'd begun, on what it keeps beside its words
  /// ([toKept]); null for what this app can't read.
  static ReviewNoteBox? ofBegun(
    BegunNote note, {
    bool again = false,
    ReviewThreadPlace place = ReviewThreadPlace.lines,
  }) => switch (note.on) {
    {'itself': true} => ReviewNoteBox(note.box, again: again, place: place),
    final kept => switch (NoteOn.ofKept(kept)) {
      final on? => ReviewNoteBox(note.box, on: on, again: again, place: place),
      null => null,
    },
  };

  /// What a note on the review itself keeps that it's on, and is known by.
  static const itself = {'itself': true};

  /// What its note is on, for its box to keep.
  Map<String, Object?> toKept() => _on?.toKept() ?? itself;

  /// The box its words are in: its place's own (A704).
  final KeptBox box;

  /// Whether it opened again by itself on what you'd begun, taking no keys
  /// (A533).
  final bool again;

  /// Where it stands: under its lines, or where its row was as you opened it,
  /// in its file's pile or alone (A704).
  final ReviewThreadPlace place;

  /// The lines its note is on, as you read them, and where they stand since
  /// (A639); null on the review itself.
  NoteOn? get on => _on;
  NoteOn? _on;

  CodeLines? get lines => _on?.lines;
  String? get at => _on?.at;

  /// Whether it's on the review itself, on no lines.
  bool get onItself => _on == null;
}

/// Where [lines] of a file that read [from] stand once it reads [to]: moved
/// by what changed above them, or, where they were rewritten, the last of
/// what stands in their place, or the line over it; as they were while
/// either text isn't here.
CodeLines linesMoved(
  CodeLines lines, {
  required List<String>? from,
  required List<String>? to,
}) {
  if (from == null || to == null || identical(from, to)) return lines;
  final diff = diffOf(from, to);
  if (diff == null) return lines;
  final deleted = diff.deleted.toSet();
  final inserted = diff.inserted.toSet();
  // The number now of the last line passed that still stands, and of the
  // first of its own.
  var last = 0;
  int? first;
  for (var at = 0; at < math.min(lines.last, from.length); at++) {
    if (deleted.contains(at)) continue;
    do {
      last++;
    } while (inserted.contains(last - 1));
    if (at + 1 >= lines.first) first ??= last;
  }
  if (first == null) {
    while (inserted.contains(last)) {
      last++;
    }
    last = math.max(1, last);
  }
  return (file: lines.file, first: first ?? last, last: last, side: lines.side);
}

/// How review [page] stands closed (S291; review/p7 A), as its page's
/// thread says ([reviewCloseIn]): merged or closed, or null while it's
/// open, or before its thread comes.
final reviewClosedProvider = Provider.autoDispose.family<ReviewClose?, PageId>(
  (ref, page) => ref.watch(
    pageViewProvider(
      page,
    ).select((view) => reviewCloseIn(view.value?.thread ?? const [])),
  ),
);

/// Review [page] as its pane, its list and its threads draw it: as read
/// ([reviewProvider]), or, once it closed ([reviewClosedProvider]), its
/// threads alone ([Review.closedAs]), whatever it read of its code before,
/// so that nothing asks the server for its code (S291; review/p7 A). Its
/// hold learns from it whether it's closed ([ReviewHold]). While its packages
/// wait for your word ([reviewWaitsProvider]), its code is its grammars'
/// alone, whatever their languages' servers read of it before.
final reviewShownProvider = Provider.autoDispose
    .family<AsyncValue<Review>, PageId>((ref, page) {
      final read = ref.watch(reviewProvider(page));
      final closed = ref.watch(reviewClosedProvider(page));
      ref.read(reviewHoldProvider(page).notifier)._closes(closed != null);
      return switch (closed) {
        null when ref.watch(reviewWaitsProvider(page)) => read.whenData(
          (review) => review.withoutCode,
        ),
        null => read,
        final how => read.whenData((review) => review.closedAs(how)),
      };
    });

/// Review [page] as its pane, its list and its code draw it where you
/// stand (A297; review.md, *A unit scopes the review*): as shown
/// ([reviewShownProvider]), narrowed to the unit you picked while one is
/// ([ReviewPlace.scope], [Review.scopedTo]). What stands for the review
/// elsewhere, as its page's row counts its threads, reads it whole.
final reviewScopedProvider = Provider.autoDispose
    .family<AsyncValue<Review>, PageId>((ref, page) {
      final shown = ref.watch(reviewShownProvider(page));
      final scope = ref.watch(
        reviewPlaceProvider(page).select((place) => place.scope),
      );
      if (scope == null) return shown;
      return shown.whenData((review) => review.scopedTo(scope));
    });

/// GitHub's comments on PR review [PageId]'s lines that are new to you, by
/// their ids ([ReviewGitHub.newSince]; A763; threads.md, *A long thread, at a
/// glance*), which stand whole in their threads: as the server tells what
/// you've seen on any device, until you have the review in front of you
/// ([GitHubNews.looks]). From then on each that was new stays so, though it's
/// seen by then, and each that comes is, until you leave its thread
/// ([GitHubNews.leaves]) or the review.
final gitHubNewsProvider = NotifierProvider.autoDispose
    .family<GitHubNews, Set<int>, PageId>(GitHubNews.new);

class GitHubNews extends Notifier<Set<int>> {
  GitHubNews(this.page);

  final PageId page;

  /// Whether you have the review in front of you, and what was new in the
  /// threads you left since.
  var _looks = false;
  final _left = <int>{};

  @override
  Set<int> build() {
    ref.listen(reviewSentProvider(page), (_, _) {
      final now = _new;
      state = _looks ? {...state, ...now.difference(_left)} : now;
    });
    return _new;
  }

  /// What's new by what the server tells you've seen.
  Set<int> get _new => switch (ref.read(reviewSentProvider(page)).value) {
    final review? =>
      review.github?.newSince(review.state.gitHubSeenAt) ?? const {},
    null => const {},
  };

  /// You have the review in front of you, or [now] no longer: what you saw in
  /// it is new to you no more, once what tells it has built, as the review
  /// leaves.
  void looks(bool now) {
    if (now == _looks) return;
    _looks = now;
    if (now) return;
    scheduleMicrotask(() {
      if (!ref.mounted || _looks) return;
      _left.clear();
      state = _new;
    });
  }

  /// You left GitHub's thread [thread], as it was drawn: none of the comments
  /// it held is new to you. One that came since and waits behind it, as with a
  /// new head (review/p5 D; [reviewHoldProvider]), is still.
  void leaves(ReviewGitHubThread thread) {
    if (!ref.mounted) return;
    final its = {for (final comment in thread.comments) comment.id};
    _left.addAll(its);
    state = state.difference(its);
  }

  @override
  bool updateShouldNotify(Set<int> previous, Set<int> next) =>
      !setEquals(previous, next);
}

/// The card open in review [PageId], one or none (A213; review.md, *The
/// thread you're in holds still*): a thread's, from your pick of it, or a
/// new note's box, from your start of it, until your hand closes it or its
/// note leaves the review. Every pane of the review draws it, given the
/// window, docked or on the phone, and its head holds while it's on screen
/// in one ([reviewHoldProvider]); kept while the window runs, as where you
/// stand is, whatever shows the review or doesn't.
final reviewCardProvider =
    NotifierProvider.family<ReviewCardOpen, ReviewCard?, PageId>(
      ReviewCardOpen.new,
    );

/// Opens and closes review [page]'s one card ([reviewCardProvider]).
class ReviewCardOpen extends Notifier<ReviewCard?> {
  ReviewCardOpen(this.page);

  final PageId page;

  @override
  ReviewCard? build() => null;

  /// Opens [card] in place of the one open, with no moment between them
  /// that lets the head go.
  void open(ReviewCard card) {
    final was = state;
    state = card;
    // What you wrote in one stays where it is, on its row (A704).
    if (was is ReviewNoteBox) leaveNote(ref.read, was.box);
    if (card is ReviewNoteBox) _keepsOn(card);
  }

  /// Opens the note you'd begun again, on what it was on, with none open, as
  /// the review next shows (A533).
  void openBegun() {
    if (begunOpen(ref.read, NotesOn.page(page), taken: state != null)
        case final note?) {
      state = ReviewNoteBox.ofBegun(note, again: true);
    }
  }

  /// [box], begun on lines of a text that hadn't come, notes them as [text]
  /// reads them, now that it's here (A639).
  void reads(ReviewNoteBox box, List<String> text) {
    if (box._on case NoteOn(
      noted: null,
      :final lines,
      :final at,
      :final words,
    )) {
      box._on = NoteOn.of(lines, at: at, text: text, words: words);
      if (state == box) _keepsOn(box);
    }
  }

  /// The new note's box keeps what its note is on, and that it's open.
  void _keepsOn(ReviewNoteBox card) =>
      ref.read(boxBesideProvider.notifier).noteOpens(card.box, card.toKept());

  /// Closes the card open; with [card], only while it's the one open.
  void close([ReviewCard? card]) {
    if (card != null && state != card) return;
    final was = state;
    state = null;
    if (was is ReviewNoteBox) leaveNote(ref.read, was.box);
  }
}

/// What of review [PageId]'s readings waits (A213; review/p5 D, "The
/// thread you're in holds still until you leave it"): while its card open
/// ([reviewCardProvider]) is on screen, a reading of a new version, a
/// commit in any of its folders ([Review.version]), waits, nothing on
/// screen moving; the latest goes in once it isn't, or as you ask
/// ([ReviewHold.letIn]). It holds the version of the one that waits, none
/// while none does, for the review's head to say a commit waits.
final reviewHoldProvider = NotifierProvider.family<ReviewHold, String?, PageId>(
  ReviewHold.new,
);

/// Holds what comes of review [page] while its card open is on screen, and
/// lets it go in once it isn't ([reviewHoldProvider]): the hold is asked of
/// the card and of the panes that draw it as each reading comes and as what
/// waits would go in, never kept apart from them.
class ReviewHold extends Notifier<String?> {
  ReviewHold(this.page);

  final PageId page;

  /// The panes that draw the review now, each asked whether it has the
  /// review's card open on screen ([shownIn]).
  final _panes = <bool Function()>{};

  /// The version the review shows, while its stream runs; null before its
  /// first reading, which goes in whatever holds.
  String? _shown;

  /// The latest reading of another version that came while the review held,
  /// the one to go in, while the review's stream runs, with what the
  /// server sent of it.
  ({Review review, Review sent})? _waiting;

  /// How the review's stream, while it runs, lets what waits in, with
  /// what the server sent of it.
  void Function(Review review, Review sent)? _letIn;

  /// Whether the review is closed, as it's last shown
  /// ([reviewShownProvider]): it shows none of its code, so none of it
  /// holds still (S291; review/p7 A).
  var _closed = false;

  @override
  String? build() {
    ref.listen(reviewCardProvider(page), (_, _) => looksAgain());
    return null;
  }

  /// Whether the card open is on screen, so that a new head waits (A513;
  /// the owner's "if the comment was on screen", review.md, *The thread
  /// you're in holds still*): open under the docked panel's list, behind
  /// Conversation, or in a panel or a chat that isn't shown, it holds
  /// nothing, as no code can move beneath you; never while the review is
  /// closed, as it shows no code to hold still.
  bool get _holds =>
      !_closed &&
      ref.read(reviewCardProvider(page)) != null &&
      _panes.any((showsCard) => showsCard());

  /// Asks a pane that draws the review, by [showsCard], whether it has the
  /// review's card open on screen, from now until the pane goes and calls
  /// what this returns.
  VoidCallback shownIn(bool Function() showsCard) {
    _panes.add(showsCard);
    return () {
      _panes.remove(showsCard);
      looksAgain();
    };
  }

  /// The review closed, or came back (S334): no version of its code stands
  /// shown from then on, so the first reading that comes goes in, whatever
  /// card is open: once it's back, its code comes back as it reads now,
  /// never the version it closed at.
  void _closes(bool closed) {
    if (_closed == closed) return;
    _closed = closed;
    _shown = null;
  }

  /// Whether the review shows [review], read now from [sent]: while nothing
  /// holds, or as one of the version shown, whatever waited cleared; else
  /// it waits, in place of what waited before it.
  bool _shows(Review review, Review sent) {
    final shown = _shown;
    final waits = shown != null && review.version != shown && _holds;
    if (!waits) _shown = review.version;
    _waits(waits ? (review: review, sent: sent) : null);
    return !waits;
  }

  /// What waits goes in once the frame now is drawn, unless the card open
  /// is on screen in it: as a card closes or a pane that drew it goes, and
  /// as a pane shows something else.
  void looksAgain() {
    if (_waiting == null) return;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        if (ref.mounted && !_holds) letIn();
      })
      ..ensureVisualUpdate();
  }

  /// What waits goes in now, whatever card is open: as you ask, by a click
  /// on *A commit waits* (A513), or as nothing holds it ([looksAgain]).
  void letIn() {
    final waiting = _waiting;
    final letIn = _letIn;
    if (waiting == null || letIn == null) return;
    _shown = waiting.review.version;
    _waits(null);
    letIn(waiting.review, waiting.sent);
  }

  /// The review's stream stopped, as nothing shows it, or it's read anew:
  /// what it showed and what waited go with it, and the first reading as it
  /// starts goes in.
  void _stopped() {
    _letIn = null;
    _shown = null;
    _waiting = null;
    scheduleMicrotask(() {
      if (ref.mounted && _waiting == null) _waits(null);
    });
  }

  /// [waiting], a reading and what the server sent of it, waits, or none
  /// does.
  void _waits(({Review review, Review sent})? waiting) {
    _waiting = waiting;
    if (state != waiting?.review.version) state = waiting?.review.version;
  }
}

/// What a review's code reads of its files with their grammars (A129), as
/// [CodeLanguage.grammar] holds it, every line's from one place, its
/// file's at its end (review.md, *Round 5*'s *The code*): each file's whole
/// text at each end once the review holds it ([Review.linesAt]), read as
/// one, so that a fold's lines and Whole file's colour as its changes'
/// do; until then its changes' lines, in runs of lines that follow on,
/// each run read as one. Read before the review that holds them comes
/// ([reviewProvider]), or, generated code's (S160), as it opens, never as
/// it's drawn; a file read before keeps its colours while it's read again
/// whole.
class ChangesGrammar {
  /// Each file as it was last read, and the texts it was read from, none
  /// for an end read from its changes' lines.
  final _files =
      Expando<
        ({List<String>? base, List<String>? head, ReviewFileCode code})
      >();

  /// Each file being read on a thread of its own, until it's read: the texts
  /// it's read from, and what's asked of its grammar.
  final _reading = Expando<_FileReading>();

  /// What reads the files that go next ([next]), in their order.
  var _goes = const <_FileReading>[];

  /// [file]'s lines at each end, as their grammar last read them; none for
  /// a file not read.
  ReviewFileCode of(ReviewFile file) =>
      _files[file]?.code ?? const ReviewFileCode();

  /// [file]'s texts at its ends as [textsOf] has them, none with none.
  static _FileTexts _textsOf(ReviewFile file, FileTextsOf? textsOf) => (
    base: textsOf?.call(file, CodeSide.base),
    head: textsOf?.call(file, CodeSide.head),
  );

  /// Whether [file] is read from [texts], or being read from them.
  bool _readOrReading(ReviewFile file, _FileTexts texts) {
    bool same(_FileTexts? read) =>
        read != null &&
        identical(read.base, texts.base) &&
        identical(read.head, texts.head);
    final read = _files[file];
    return same(read == null ? null : (base: read.base, head: read.head)) ||
        same(_reading[file]?.texts);
  }

  /// Has those of [files] being read go next, in their order: the files you
  /// stop at take their colours before those you passed on the way (A732).
  void next(Iterable<ReviewFile> files) {
    final goes = [for (final file in files) ?_reading[file]];
    if (listEquals(goes, _goes)) return;
    _goes = goes;
    CodeGrammar.shared.goNext([for (final each in goes) ...each.asked]);
  }

  /// Whether [files]' lines not read yet, nor being read, are short enough
  /// to be waited for before they show, as [CodeGrammar.readAllSoon] reads
  /// them, as Files' texts are (A134): no longer than [CodeGrammar.readsNow]
  /// in all, each file's whole texts where [textsOf] has them.
  bool readsNow(Iterable<ReviewFile> files, {FileTextsOf? textsOf}) {
    var unread = 0;
    for (final file in files) {
      final texts = _textsOf(file, textsOf);
      if (_readOrReading(file, texts)) continue;
      for (final (side, text) in [
        (CodeSide.head, texts.head),
        (CodeSide.base, texts.base),
      ]) {
        if (text != null) {
          for (final line in text) {
            unread += line.length + 1;
          }
          continue;
        }
        for (final change in file.changes) {
          for (final line in change.lines) {
            final number = side == CodeSide.head ? line.newLine : line.oldLine;
            if (number != null) unread += line.text.length + 1;
          }
        }
      }
      if (unread > CodeGrammar.readsNow) return false;
    }
    return true;
  }

  /// Reads [files]' lines, as [readEach] does, done once all are read.
  Future<void> readFiles(Iterable<ReviewFile> files, {FileTextsOf? textsOf}) =>
      Future.wait(readEach(files, textsOf: textsOf));

  /// Reads [files]' lines, those not read yet nor being read, each file's
  /// whole texts where [textsOf] has them, else its changes' lines in runs:
  /// all of them on another thread, in their turn, or, short enough in all to
  /// be waited for ([readsNow]), before what isn't ([CodeGrammar.readAllSoon]).
  /// Each file's are held as they're read, which its own read tells. One that
  /// fails leaves its lines as they were, to be read again as they next come.
  List<Future<void>> readEach(
    Iterable<ReviewFile> files, {
    FileTextsOf? textsOf,
  }) {
    final inTurn = !readsNow(files, textsOf: textsOf);
    return [
      for (final file in files)
        if (_textsOf(file, textsOf) case final texts
            when !_readOrReading(file, texts))
          _read(file, texts, inTurn: inTurn),
    ];
  }

  /// Reads [file]'s lines, as [readEach] does.
  Future<void> _read(
    ReviewFile file,
    _FileTexts texts, {
    required bool inTurn,
  }) async {
    final runs = _runsOf(file, texts);
    final reading = _reading[file] = _FileReading(texts, [
      for (final run in runs) (run.text, grammarOf(run.path)),
    ]);
    try {
      final read = await CodeGrammar.shared.readAllSoon(
        reading.asked,
        inTurn: inTurn,
      );
      final code = ReviewFileCode(head: {}, base: {});
      for (final (at, run) in runs.indexed) {
        final into = run.head ? code.head : code.base;
        for (final MapEntry(:key, :value) in read[at].entries) {
          into[run.first + key - 1] = value;
        }
      }
      // One read again from texts that came since keeps what those gave, if
      // they were read first.
      if (_reading[file] != null) {
        _files[file] = (base: texts.base, head: texts.head, code: code);
      }
    } catch (error, stack) {
      reportError(error, stack, "while reading a review's colours");
    } finally {
      if (identical(_reading[file], reading)) _reading[file] = null;
      if (_goes.contains(reading)) _goes = const [];
    }
  }

  /// [file]'s lines at both ends as their grammar reads them, each run as one,
  /// from its first line's number: its whole text where [texts] has it, else
  /// its changes' lines that follow on.
  static List<({bool head, int first, String text, String path})> _runsOf(
    ReviewFile file,
    _FileTexts texts,
  ) {
    final runs = <({bool head, int first, String text, String path})>[];
    for (final (isHead, text, path) in [
      (true, texts.head, file.path),
      (false, texts.base, file.from ?? file.path),
    ]) {
      if (text != null) {
        runs.add((head: isHead, first: 1, text: text.join('\n'), path: path));
        continue;
      }
      final lines = <int, String>{};
      for (final change in file.changes) {
        for (final line in change.lines) {
          if ((isHead ? line.newLine : line.oldLine) case final number?) {
            lines[number] = line.text;
          }
        }
      }
      final numbers = lines.keys.toList()..sort();
      var from = 0;
      while (from < numbers.length) {
        var to = from;
        while (to + 1 < numbers.length && numbers[to + 1] == numbers[to] + 1) {
          to++;
        }
        runs.add((
          head: isHead,
          first: numbers[from],
          text: [
            for (var each = from; each <= to; each++) lines[numbers[each]]!,
          ].join('\n'),
          path: path,
        ));
        from = to + 1;
      }
    }
    return runs;
  }
}

/// A file's texts at its ends, none for one the review doesn't hold.
typedef _FileTexts = ({List<String>? base, List<String>? head});

/// A file being read by its grammars ([ChangesGrammar]): the [texts] it's read
/// from, and each text [asked] of them, with its grammar's name.
class _FileReading {
  _FileReading(this.texts, this.asked);

  final _FileTexts texts;
  final List<(String, String?)> asked;
}

/// A file's text at an end of a review, as its lines, once the review holds
/// it ([Review.linesAt]); none while it doesn't.
typedef FileTextsOf = List<String>? Function(ReviewFile file, CodeSide side);

/// What the window's reviews' changes read by their grammars, for its life.
final changesGrammarProvider = Provider<ChangesGrammar>(
  (_) => ChangesGrammar(),
);

/// How many times review [page]'s lines that showed bare got their
/// colours, read on a thread of their own after them ([reviewProvider]):
/// what its code reads them again on.
final reviewColoursProvider = NotifierProvider.autoDispose
    .family<ReviewColours, int, PageId>((_) => ReviewColours());

/// Counts each time a review's bare lines' colours come
/// ([reviewColoursProvider]).
class ReviewColours extends Notifier<int> {
  @override
  int build() => 0;

  /// Their colours came.
  void came() => state++;
}

/// Review [page]'s folded files whose lines were read (S160, S202), by
/// their one change's id, which keys its content: each read once, as its
/// fold opens in the code, or as a test's lines open over it in Tests
/// (A388), whichever asks first, by its grammar before it shows
/// ([ReviewFolded.read]). Kept while a pane of the review stands, and
/// while the review holds them folded as they were read: what a new head
/// changed, or a closed review no longer holds, no longer stands, and is
/// read anew as it's next asked (review/p7 A).
final reviewFoldedProvider = NotifierProvider.autoDispose
    .family<ReviewFolded, Map<String, ReviewFile>, PageId>(ReviewFolded.new);

/// Reads review [page]'s folded files' lines, each once
/// ([reviewFoldedProvider]).
class ReviewFolded extends Notifier<Map<String, ReviewFile>> {
  ReviewFolded(this.page);

  final PageId page;

  /// Those being read, by their one change's id.
  final _reading = <String, Future<ReviewFile?>>{};

  /// How many times each file it held stopped standing, by its one
  /// change's id: a read of it begun before keeps nothing.
  final _dropped = <String, int>{};

  @override
  Map<String, ReviewFile> build() {
    ref.listen(reviewScopedProvider(page), (_, now) {
      if (now.value case final review?) _standing(foldedIdsOf(review));
    });
    return const {};
  }

  /// Keeps of what it holds, and of what it reads, the files [ids] name,
  /// those the review holds folded.
  void _standing(Set<String> ids) {
    final gone = {...state.keys, ..._reading.keys}.difference(ids);
    if (gone.isEmpty) return;
    for (final id in gone) {
      _dropped[id] = (_dropped[id] ?? 0) + 1;
    }
    _reading.removeWhere((id, _) => gone.contains(id));
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (!gone.contains(key)) key: value,
    };
  }

  /// Folded [file] with its lines, once they were read; none before.
  ReviewFile? of(ReviewFile file) => switch (file.changes.firstOrNull?.id) {
    final id? => state[id],
    null => null,
  };

  /// Folded [file] with its lines: its one change's read from the server,
  /// the review holding none of them (the one read of a file's changes,
  /// S224), and by its grammar, when they're short enough to read at once
  /// (A129), before it gives them, else after them, as a file's that shows
  /// ([reviewProvider]), their colours told as they come
  /// ([reviewColoursProvider]). Those read before at once; those being read
  /// the same read. None when its folder moved as they were read, its new
  /// head coming. A read that fails fails each that asked for it, and is
  /// read again as it's next asked.
  Future<ReviewFile?> read(ReviewFile file) {
    final id = file.changes.firstOrNull?.id;
    if (id == null) return Future.value();
    if (state[id] case final read?) return Future.value(read);
    if (_reading[id] case final reading?) return reading;
    // Let go once done, unless another read took its place as what it
    // held stopped standing: a block, as the future it removes is this
    // one, which it would otherwise wait on.
    late final Future<ReviewFile?> reading;
    reading = _read(file, id).whenComplete(() {
      if (identical(_reading[id], reading)) _reading.remove(id);
    });
    return _reading[id] = reading;
  }

  Future<ReviewFile?> _read(ReviewFile file, String id) async {
    // Taken before the server answers: the review may be gone by then.
    final backend = ref.read(backendProvider);
    final grammar = ref.read(changesGrammarProvider);
    final dropped = _dropped[id];
    final changes = await backend.reviewChanges(page, file.path);
    if (!ref.mounted || changes == null) return null;
    final opened = file.withChanges(changes.changes);
    if (grammar.readsNow([opened])) {
      await grammar.readFiles([opened]);
    } else {
      unawaited(
        grammar.readFiles([opened]).then((_) {
          if (ref.mounted) {
            ref.read(reviewColoursProvider(page).notifier).came();
          }
        }),
      );
    }
    if (!ref.mounted) return null;
    // What a new head changed, or a close took, as it was read no longer
    // stands.
    final review = ref.read(reviewScopedProvider(page)).value;
    if (dropped != _dropped[id] ||
        review == null ||
        !foldedIdsOf(review).contains(id)) {
      return null;
    }
    state = {...state, id: opened};
    return opened;
  }
}

/// The lines of a file at an end read from the server by their numbers,
/// as the review didn't hold its text yet (S117), at the head they were
/// read at, with their tokens as its language's server read them, and
/// where the file ends, once a read came short of it.
typedef HeldLines = ({
  String head,
  Map<int, String> lines,
  CodeTokens tokens,
  int? end,
});

/// Review [page]'s lines read by their numbers ([HeldLines]), by their
/// file's path and end: those a fold of the code opens, those around a
/// test's changes that Tests opens (A388), and those Whole file shows, read
/// once whichever asks first ([ReviewLinesHeld.read]). Kept while a pane of
/// the review stands, as its folds are, until the review closes: a closed
/// review keeps no code, and Reopen reads it live (review/p7 A).
final reviewLinesHeldProvider = NotifierProvider.autoDispose
    .family<ReviewLinesHeld, Map<(String, CodeSide), HeldLines>, PageId>(
      ReviewLinesHeld.new,
    );

/// Reads review [page]'s lines by their numbers ([reviewLinesHeldProvider]).
class ReviewLinesHeld extends Notifier<Map<(String, CodeSide), HeldLines>> {
  ReviewLinesHeld(this.page);

  final PageId page;

  /// The reads on their way, by their file's path and end.
  final _reading = <(String, CodeSide), List<_LinesReading>>{};

  /// How many times the review closed: a read begun before keeps nothing.
  var _closed = 0;

  @override
  Map<(String, CodeSide), HeldLines> build() {
    ref.listen(reviewScopedProvider(page), (_, now) {
      if (now.value?.closed == null) return;
      _closed++;
      _reading.clear();
      if (state.isNotEmpty) state = const {};
    });
    return const {};
  }

  /// Whether the lines read of the file at [path], at [side], hold its
  /// lines [first] to [last] at its [head].
  bool holds(String path, CodeSide side, String head, int first, int last) {
    final held = state[(path, side)];
    if (held == null || held.head != head) return false;
    for (var number = first; number <= last; number++) {
      if (!held.lines.containsKey(number)) return false;
    }
    return true;
  }

  /// Reads lines [first] to [last] of the file at [path], at [side], with
  /// their tokens as its language's server read them, and holds them with
  /// those read before at the same head, while [lands] says it's still
  /// asked for; a read that comes short of [last] tells where the file
  /// ends. Those it holds at the file's head now, [atHead], at either end
  /// of them, it doesn't read again, and none when it holds them all; those
  /// on their way there it waits for first. What it holds of that file at
  /// that end once read; none for a read no longer asked for, or begun
  /// before the review closed.
  Future<HeldLines?> read(
    String path,
    CodeSide side,
    int first,
    int last, {
    String? atHead,
    bool Function()? lands,
  }) async {
    final at = (path, side);
    final closed = _closed;
    // Those on their way at that head first, then what they didn't bring.
    while (atHead != null) {
      final before = [
        for (final reading in _reading[at] ?? const <_LinesReading>[])
          if (reading.head == atHead &&
              reading.first <= last &&
              first <= reading.last)
            reading.done.future,
      ];
      if (before.isEmpty) break;
      await Future.wait(before);
      if (!ref.mounted || closed != _closed) return null;
    }
    if (state[at] case final held? when held.head == atHead) {
      while (first <= last && held.lines.containsKey(first)) {
        first++;
      }
      while (last >= first && held.lines.containsKey(last)) {
        last--;
      }
      if (first > last) return held;
    }
    final reading = _LinesReading(atHead, first, last);
    if (atHead != null) (_reading[at] ??= []).add(reading);
    try {
      final read = await ref
          .read(backendProvider)
          .reviewLines(page, path, side, first, last);
      if (!ref.mounted || closed != _closed || !(lands?.call() ?? true)) {
        return null;
      }
      final held = state[at];
      final same = held != null && held.head == read.head;
      final count = read.lines.length;
      final now = (
        head: read.head,
        lines: {
          if (same) ...held.lines,
          for (final (index, text) in read.lines.indexed)
            read.first + index: text,
        },
        tokens: {if (same) ...held.tokens, ...read.tokens},
        end: read.first + count - 1 < last
            ? read.first + count - 1
            : (same ? held.end : null),
      );
      state = {...state, at: now};
      return now;
    } finally {
      _reading[at]?.remove(reading);
      reading.done.complete();
    }
  }
}

/// A read of [ReviewLinesHeld] on its way: lines [first] to [last] at
/// [head], done once what it read is held, or it failed.
final class _LinesReading {
  _LinesReading(this.head, this.first, this.last);

  final String? head;
  final int first;
  final int last;
  final done = Completer<void>();
}

/// The one change's id of each file [review] holds folded (S160, S202),
/// which keys its content.
Set<String> foldedIdsOf(Review review) => {
  for (final file in review.files)
    if (file.folded) ?file.changes.firstOrNull?.id,
};

/// The list's keys (review.md, *The list*; design page 155): a team's units
/// (S131; round 3), its files, its threads, its commits, and a pull request's
/// checks. Each page of the review stands under its key, one of its rows: a key
/// changes the list, and a row the right side. Chains wait (the owner,
/// 2026-11-15).
enum ReviewKey {
  units('Units'),
  files('Files'),
  threads('Threads'),
  commits('Commits'),
  checks('Checks');

  const ReviewKey(this.label);

  final String label;
}

/// The keys [review]'s list has: a team's, Units first (round 3, A team's,
/// by unit); then Files, Threads and Commits (round 4's *The list*), and Checks
/// while it [checks], as a pull request with some does (review-list/p1 A); one
/// closed, Threads alone (S291; review/p7 A).
List<ReviewKey> reviewKeysOf(Review review, {required bool checks}) =>
    review.closed != null
    ? const [ReviewKey.threads]
    : [
        if (review.ofTeam) ReviewKey.units,
        ReviewKey.files,
        ReviewKey.threads,
        ReviewKey.commits,
        if (checks) ReviewKey.checks,
      ];

/// What a review's code shows: a file's changes, a commit's changes alone,
/// the changes since your review, or every change, each a lens but the
/// file; or History in its place (A135).
@immutable
sealed class ReviewShows {
  const ReviewShows();
}

/// A file's changes, at its [path].
final class ReviewFileShows extends ReviewShows {
  const ReviewFileShows(this.path);

  final String path;

  @override
  bool operator ==(Object other) =>
      other is ReviewFileShows && other.path == path;

  @override
  int get hashCode => Object.hash(ReviewFileShows, path);
}

/// A commit's changes alone, from History or its line in the chat: a
/// lens, its lines alone bright, the commit read in each snapshot as it
/// stands there, what isn't committed through each edit saved.
final class ReviewCommitShows extends ReviewShows {
  const ReviewCommitShows(this.commit);

  /// The commit's id ([ReviewCommit.id]), from History, or its sha, from
  /// its line in the chat ([Review.commitOf]).
  final String commit;

  @override
  bool operator ==(Object other) =>
      other is ReviewCommitShows && other.commit == commit;

  @override
  int get hashCode => Object.hash(ReviewCommitShows, commit);
}

/// A unit's patch in a team's review (S131), from the Units key or its
/// card in the state strip: its files, each whole.
final class ReviewUnitShows extends ReviewShows {
  const ReviewUnitShows(this.unit);

  /// The unit's key ([ReviewUnit.key]).
  final String unit;

  @override
  bool operator ==(Object other) =>
      other is ReviewUnitShows && other.unit == unit;

  @override
  int get hashCode => Object.hash(ReviewUnitShows, unit);
}

/// Since your review, on the bar: the changes of the commits since you
/// last looked, their lines alone bright.
final class ReviewSinceShows extends ReviewShows {
  const ReviewSinceShows();

  @override
  bool operator ==(Object other) => other is ReviewSinceShows;

  @override
  int get hashCode => (ReviewSinceShows).hashCode;
}

/// Landed since main, on a team's review's bar (S131; round 3): what
/// landed on its coordinator's branch beyond its default branch, for a look
/// before the pull request, its lines alone bright.
final class ReviewLandedShows extends ReviewShows {
  const ReviewLandedShows();

  @override
  bool operator ==(Object other) => other is ReviewLandedShows;

  @override
  int get hashCode => (ReviewLandedShows).hashCode;
}

/// All changes, under the Commits key (page 4's `.pmenu`, `index.html:509`):
/// every change of the review, all of them bright, as a lens over every
/// file.
final class ReviewAllShows extends ReviewShows {
  const ReviewAllShows();

  @override
  bool operator ==(Object other) => other is ReviewAllShows;

  @override
  int get hashCode => (ReviewAllShows).hashCode;
}

/// History in the code's place (round 4's *Commits*; A154): the review's
/// commits on one line, newest first, the one [commit] names open in place, by
/// its id ([ReviewCommit.id]), the newest for none.
final class ReviewHistoryShows extends ReviewShows {
  const ReviewHistoryShows({this.commit});

  final String? commit;

  @override
  bool operator ==(Object other) =>
      other is ReviewHistoryShows && other.commit == commit;

  @override
  int get hashCode => Object.hash(ReviewHistoryShows, commit);
}

/// A PR's Conversation in the code's place (S258; review.md, *The list*:
/// "Conversation is the PR's own, as GitHub keeps it"): its description,
/// its people's comments and reviews, and its pushes, your review at its
/// foot.
final class ReviewConversationShows extends ReviewShows {
  const ReviewConversationShows();

  @override
  bool operator ==(Object other) => other is ReviewConversationShows;

  @override
  int get hashCode => (ReviewConversationShows).hashCode;
}

/// The review's Tests in the code's place (S518, A364; review.md, *Tests
/// as sentences*): its tests read as the sentences they assert, file by
/// file.
final class ReviewTestsShows extends ReviewShows {
  const ReviewTestsShows();

  @override
  bool operator ==(Object other) => other is ReviewTestsShows;

  @override
  int get hashCode => (ReviewTestsShows).hashCode;
}

/// The log of a pull request's check in the code's place (A750; github.md, *Pull
/// requests, Collaborators*), the [check] you picked in the list's Checks, by its
/// row's id; or, for none, the first that failed once they're read, as a door
/// that leads to them opens, and what the review opens on where none did.
final class ReviewChecksShows extends ReviewShows {
  const ReviewChecksShows({this.check});

  final String? check;

  @override
  bool operator ==(Object other) =>
      other is ReviewChecksShows && other.check == check;

  @override
  int get hashCode => Object.hash(ReviewChecksShows, check);
}

/// Whether [shows] is a lens on the bar, Since your review or Landed since
/// main, which Escape and ‹ turn off first, back to what it took the place
/// of.
bool onTheBar(ReviewShows? shows) =>
    shows is ReviewSinceShows || shows is ReviewLandedShows;

/// Where you stand in a review: the list's key, the review's own until you
/// pick one ([keyedIn]), what the code shows, null for nothing picked yet
/// (docked, the list alone), what a lens on the bar took the place of, the
/// change in front of you, how many times you went to one, each going
/// there again, the view's one count ([view]), whether you asked for
/// what waits on you ([waiting]), and the unit a team's review is narrowed
/// to ([scope]).
@immutable
class ReviewPlace {
  const ReviewPlace({
    this.key,
    this.shows,
    this.before,
    this.at,
    this.goes = 0,
    this.view = 0,
    this.waiting = false,
    this.scope,
    this.left,
  });

  final ReviewKey? key;
  final ReviewShows? shows;

  /// What the code showed as you left it with nothing picked
  /// ([ReviewPlaceNotifier.stayAt]), [shows] staying none: the review opens
  /// on it again while it has it, else on what it opens on ([shownOf]; A636).
  final ReviewShows? left;
  final ReviewShows? before;
  final String? at;
  final int goes;

  /// How many times what the review shows changed: each change of it goes
  /// through [ReviewPlaceNotifier]'s one setter, which bumps it, a peek's
  /// too. What waits to apply to the view, a fold being read or the lines
  /// the code goes on to, applies only while the count it started under
  /// is still this (A136, the owner's ruling on round 3).
  final int view;

  /// Whether you asked for what waits on you as you opened the review
  /// (A230), which its pane takes once it has read the review and its
  /// threads: the first thread that waits on you, as its file's row under
  /// Waiting on you opens it (A215). Any other pick of where you stand
  /// takes its place.
  final bool waiting;

  /// The unit you picked in a team's review, by its key ([ReviewUnit.key]),
  /// which the review is narrowed to (A297; review.md, *A unit scopes the
  /// review*), its code, its counts, Files, Threads and Commits holding its
  /// own alone ([Review.scopedTo]) until you clear it; null for the whole
  /// review. What the code shows leaves it as it is.
  final String? scope;

  ReviewPlace _with({
    ReviewKey? key,
    required ReviewShows? shows,
    ReviewShows? before,
    String? at,
    bool goes = false,
  }) => ReviewPlace(
    key: key ?? this.key,
    shows: shows,
    before: before,
    at: at,
    goes: goes ? this.goes + 1 : this.goes,
    view: view,
    scope: scope,
    left: left,
  );

  /// It narrowed to unit [scope], or, with none, whole.
  ReviewPlace _scopedTo(String? scope) => ReviewPlace(
    key: key,
    shows: shows,
    before: before,
    at: at,
    goes: goes,
    view: view,
    waiting: waiting,
    scope: scope,
    left: left,
  );

  @override
  bool operator ==(Object other) =>
      other is ReviewPlace &&
      other.key == key &&
      other.shows == shows &&
      other.before == before &&
      other.at == at &&
      other.goes == goes &&
      other.view == view &&
      other.waiting == waiting &&
      other.scope == scope &&
      other.left == left;

  @override
  int get hashCode =>
      Object.hash(key, shows, before, at, goes, view, waiting, scope, left);

  /// The key [review]'s list stands on: the one you picked, else a team's
  /// Units (S131), a pull request's Threads, whose first row is the
  /// Conversation it opens on (L565), or its Files once something opened one of
  /// them, and another's Files; one closed, Threads, its one key
  /// ([reviewKeysOf]). Checks, once a pull request's are read, only while there
  /// are some, or you [ask] about one: with none it stands as with no pick, until
  /// the first comes.
  ReviewKey keyedIn(Review review, {bool ask = false}) => review.closed != null
      ? ReviewKey.threads
      : switch (key) {
          final key?
              when key != ReviewKey.checks ||
                  review.ofPull && (ask || review.checks?.checks != 0) =>
            key,
          _ when review.ofTeam => ReviewKey.units,
          _ when review.ofPull && (shows ?? left) is! ReviewFileShows =>
            ReviewKey.threads,
          _ => ReviewKey.files,
        };
}

/// Where you stood in each review a window opens with, by its page, which
/// `main` sets from what started the app: as Reopen handed it over from
/// the window it replaced (A251), or none.
final startReviewPlacesProvider = Provider<Map<PageId, ReviewPlace>>(
  (ref) => const {},
);

/// Where you stand in review [page], kept while the window runs: where you
/// stood in it as Reopen handed it over, until you stand elsewhere.
final reviewPlaceProvider =
    NotifierProvider.family<ReviewPlaceNotifier, ReviewPlace, PageId>(
      ReviewPlaceNotifier.new,
    );

class ReviewPlaceNotifier extends Notifier<ReviewPlace> {
  ReviewPlaceNotifier(this.page);

  final PageId page;

  @override
  ReviewPlace build() =>
      ref.read(startReviewPlacesProvider)[page] ?? const ReviewPlace();

  /// The one setter of where you stand: [place] in its place, and the
  /// view's count bumped ([ReviewPlace.view]). Every change of what the
  /// review shows goes through it.
  void _set(ReviewPlace place) => state = ReviewPlace(
    key: place.key,
    shows: place.shows,
    before: place.before,
    at: place.at,
    goes: place.goes,
    view: state.view + 1,
    waiting: place.waiting,
    scope: place.scope,
    left: place.left,
  );

  /// Asks for what waits on you (A230), as a review that waits on you
  /// opens from what says it waits: its pane opens the first thread that
  /// does once it has read the review and its threads, where you stand
  /// staying until then.
  void showWaiting() => _set(_asking(state, waiting: true));

  /// The pane took what [showWaiting] asked for.
  void tookWaiting() {
    if (state.waiting) _set(_asking(state, waiting: false));
  }

  /// [place], asking for what waits on you or not, as [waiting] says.
  static ReviewPlace _asking(ReviewPlace place, {required bool waiting}) =>
      ReviewPlace(
        key: place.key,
        shows: place.shows,
        before: place.before,
        at: place.at,
        goes: place.goes,
        waiting: waiting,
        scope: place.scope,
        left: place.left,
      );

  /// The definition's peek opened over the code, closed, or followed a
  /// name or went back in it: what the review shows changed, where you
  /// stand staying.
  void peekChanged() => _set(state);

  /// Turns the list to [key], what the code shows staying.
  void pick(ReviewKey key) => _set(
    ReviewPlace(
      key: key,
      shows: state.shows,
      before: state.before,
      at: state.at,
      goes: state.goes,
      scope: state.scope,
      left: state.left,
    ),
  );

  /// Shows the file at [path], from its start.
  void showFile(String path) =>
      _set(state._with(shows: ReviewFileShows(path), goes: true));

  /// Shows commit [commit]'s changes alone, by its id ([ReviewCommit.id])
  /// or its sha, the list on its commits.
  void showCommit(String commit) => _set(
    state._with(
      key: ReviewKey.commits,
      shows: ReviewCommitShows(commit),
      goes: true,
    ),
  );

  /// Shows every change of the review, All changes, the list on its
  /// commits.
  void showAll() => _set(
    state._with(
      key: ReviewKey.commits,
      shows: const ReviewAllShows(),
      goes: true,
    ),
  );

  /// Shows History in the code's place, the list on its commits, commit
  /// [commit] open in place, by its id ([ReviewCommit.id]), the newest for
  /// none (A154).
  void showHistory({String? commit}) => _set(
    state._with(
      key: ReviewKey.commits,
      shows: ReviewHistoryShows(commit: commit),
      goes: true,
    ),
  );

  /// Shows a PR's Conversation in the code's place (S258), the list on its
  /// threads, where its row is.
  void showConversation() => _set(
    state._with(
      key: ReviewKey.threads,
      shows: const ReviewConversationShows(),
      goes: true,
    ),
  );

  /// Shows [check]'s log in the code's place (A750), the list on a PR's checks;
  /// with none, the first that failed ([ReviewChecksShows]).
  void showChecks({String? check}) => _set(
    state._with(
      key: ReviewKey.checks,
      shows: ReviewChecksShows(check: check),
      goes: true,
    ),
  );

  /// Shows the review's Tests in the code's place (A364), the list on its
  /// files, where their row is.
  void showTests() => _set(
    state._with(
      key: ReviewKey.files,
      shows: const ReviewTestsShows(),
      goes: true,
    ),
  );

  /// Shows unit [unit]'s patch, its files each whole, the list on its
  /// units (S131), the review narrowed to it (A297), as its row and its
  /// card in the state strip pick it.
  void showUnit(String unit) {
    _closeCardOutside(unit);
    _set(
      state
          ._with(key: ReviewKey.units, shows: ReviewUnitShows(unit), goes: true)
          ._scopedTo(unit),
    );
  }

  /// Narrows the review to unit [unit] (A297), as its folder in the path
  /// picks it: what the code shows stays, the file you read among it.
  void scopeTo(String unit) {
    _closeCardOutside(unit);
    _set(state._scopedTo(unit));
  }

  /// Closes the card open, a thread's or a new note's box, as you narrow
  /// the review to [unit], unless it's on [unit]'s lines, under its
  /// folder: the scope holds its own alone (A297), and narrowing past a
  /// card's file leaves it, as another file does (review.md, *The thread
  /// you're in holds still until you leave it*, review/p5 D), so its hold
  /// lets a commit waiting go in. A box on the review itself stays.
  void _closeCardOutside(String unit) {
    final String? path;
    switch (ref.read(reviewCardProvider(page))) {
      case ReviewThreadCard(:final note):
        path = ref
            .read(pageViewProvider(page))
            .value
            ?.notes
            .where((each) => each.id == note)
            .firstOrNull
            ?.path;
      case ReviewNoteBox(:final lines?):
        path = lines.file;
      case ReviewNoteBox() || null:
        return;
    }
    if (path == null || !path.startsWith('$unit/')) {
      ref.read(reviewCardProvider(page).notifier).close();
    }
  }

  /// Brings the team's review back whole (A297), as the unit's chip's ×
  /// and Escape do: what the code shows stays.
  void unscope() => _set(state._scopedTo(null));

  /// Since your review: makes the changes since your review the lens, or,
  /// on it, turns it off, back to what it took the place of.
  void since() => _lens(const ReviewSinceShows());

  /// Since your review, as History's radio and Review what's new pick it
  /// (A154): makes the changes since your review the lens, and never turns
  /// it off.
  void showSince() {
    if (state.shows is! ReviewSinceShows) since();
  }

  /// Landed since main (S131): makes what landed the lens, or, on it, turns
  /// it off, back to what it took the place of.
  void landed() => _lens(const ReviewLandedShows());

  /// Makes [lens], one on the bar, what the code shows, in place of what
  /// shows, or of what the other lens on the bar took the place of; on it,
  /// turns it off, back to that.
  void _lens(ReviewShows lens) => _set(
    state.shows == lens
        ? state._with(shows: state.before, goes: true)
        : state._with(
            shows: lens,
            before: onTheBar(state.shows) ? state.before : state.shows,
            goes: true,
          ),
  );

  /// Stays at [shows], what the code showed as you left the review with
  /// nothing picked (L627): the review's first file then, wherever another
  /// stands first since, while the review has it. It's no pick of yours
  /// ([ReviewPlace.left]).
  void stayAt(ReviewShows shows) {
    if (!ref.mounted || state.shows != null || state.left == shows) return;
    _set(
      ReviewPlace(
        key: state.key,
        before: state.before,
        at: state.at,
        goes: state.goes,
        waiting: state.waiting,
        scope: state.scope,
        left: shows,
      ),
    );
  }

  /// Goes up a level: from a lens on the bar back to what it took the place
  /// of, else to the list alone.
  void back() => _set(
    onTheBar(state.shows)
        ? state._with(shows: state.before, goes: true)
        : state._with(shows: null),
  );

  /// Goes back to [place], where you stood before, as Back from the code does to
  /// what Post's sheet stood over (A725).
  void backTo(ReviewPlace place) => _set(
    ReviewPlace(
      key: place.key,
      shows: place.shows,
      before: place.before,
      at: place.at,
      goes: state.goes + (place.shows == null ? 0 : 1),
      scope: place.scope,
      left: place.left,
    ),
  );

  /// Puts change [change] in front of you, the code going to it.
  void go(String change) => _set(
    state._with(
      shows: state.shows,
      before: state.before,
      at: change,
      goes: true,
    ),
  );

  /// Puts change [change] in front of you where the code is, as a click on
  /// it does.
  void stand(String change) {
    if (state.at == change) return;
    _set(state._with(shows: state.shows, before: state.before, at: change));
  }
}

/// What a review's list holds open and folded: Reviewed, Generated and
/// Resolved, each folded until a click opens it, and the tree's folders a
/// click folded, by their folder's key and their path in it.
@immutable
class ReviewListFolds {
  const ReviewListFolds({
    this.reviewed = false,
    this.generated = false,
    this.resolved = false,
    this.folders = const {},
  });

  final bool reviewed;
  final bool generated;
  final bool resolved;
  final Set<(String?, String)> folders;

  @override
  bool operator ==(Object other) =>
      other is ReviewListFolds &&
      other.reviewed == reviewed &&
      other.generated == generated &&
      other.resolved == resolved &&
      setEquals(other.folders, folders);

  @override
  int get hashCode => Object.hash(
    reviewed,
    generated,
    resolved,
    Object.hashAllUnordered(folders),
  );
}

/// What review [page]'s list holds open and folded, kept while the window
/// runs, as where you stand is ([reviewPlaceProvider]): the list, as it
/// gives the code its place docked, or folds beside it, comes back as it
/// stood, a thread opened from it changing what's picked and nothing else
/// (review.md, *Round 5*'s *Threads*).
final reviewListFoldsProvider =
    NotifierProvider.family<ReviewListFoldsNotifier, ReviewListFolds, PageId>(
      ReviewListFoldsNotifier.new,
    );

class ReviewListFoldsNotifier extends Notifier<ReviewListFolds> {
  ReviewListFoldsNotifier(this.page);

  final PageId page;

  @override
  ReviewListFolds build() => const ReviewListFolds();

  /// Opens Reviewed, or folds it.
  void turnReviewed() => state = ReviewListFolds(
    reviewed: !state.reviewed,
    generated: state.generated,
    resolved: state.resolved,
    folders: state.folders,
  );

  /// Opens Generated, or folds it.
  void turnGenerated() => state = ReviewListFolds(
    reviewed: state.reviewed,
    generated: !state.generated,
    resolved: state.resolved,
    folders: state.folders,
  );

  /// Opens Resolved, or folds it.
  void turnResolved() => state = ReviewListFolds(
    reviewed: state.reviewed,
    generated: state.generated,
    resolved: !state.resolved,
    folders: state.folders,
  );

  /// Folds the tree's folder at [path] in the folder keyed [folder], or
  /// opens it again.
  void turnFolder(String? folder, String path) => state = ReviewListFolds(
    reviewed: state.reviewed,
    generated: state.generated,
    resolved: state.resolved,
    folders: state.folders.contains((folder, path))
        ? ({...state.folders}..remove((folder, path)))
        : {...state.folders, (folder, path)},
  );
}

/// Where review [page]'s list stands under each of its keys, kept as its folds
/// are ([reviewListFoldsProvider]): a key you come back to stands where you
/// left it, and so does the list as it comes back (review.md, *The list's
/// head stays too*).
final reviewListPlacesProvider = Provider.family<ReviewListPlaces, PageId>(
  (ref, page) => ReviewListPlaces(),
);

/// A review's list's places, one for each key and for each unit it's
/// narrowed to ([Review.scope]): where it's scrolled to, and its rows.
class ReviewListPlaces {
  final _places = <(ReviewKey, String?), ({ScrollSpot spot, GlideRows rows})>{};

  ({ScrollSpot spot, GlideRows rows}) of(ReviewKey key, String? scope) =>
      _places[(key, scope)] ??= (spot: ScrollSpot(), rows: GlideRows());

  /// Where what the phone's Find found for [words] stands (A658), in place of
  /// what it found for the words before, which goes: from its top, then where
  /// you left it as you come back from what it opened.
  ScrollSpot foundFor(String words) {
    if (_found case (words: final of, :final spot) when of == words) {
      return spot;
    }
    return (_found = (words: words, spot: ScrollSpot())).spot;
  }

  ({String words, ScrollSpot spot})? _found;
}

/// [shows] in [review], a file by its name there now, as a commit may have
/// renamed it since it was picked, or since you left the review on it.
ReviewShows showsNow(Review review, ReviewShows shows) => switch (shows) {
  ReviewFileShows(:final path) => switch (review.fileNow(path)) {
    final file? => ReviewFileShows(file.path),
    null => shows,
  },
  _ => shows,
};

/// Whether [review] still has what [shows] shows: its file, by any name it
/// goes by now, or a team's unit.
bool _has(Review review, ReviewShows shows) => switch (shows) {
  ReviewFileShows(:final path) => review.fileNow(path) != null,
  ReviewUnitShows(:final unit) => review.unitOf(unit) != null,
  _ => true,
};

/// What review [review]'s code shows from [place]: what you picked
/// ([showsNow]), else, [whole] as on the desktop, what it showed as you left
/// it, while it has it, else a PR's Conversation, where you start on
/// someone's PR (github-prs/p3 A), the first unit of a team's on its Units
/// (S131), else the first file of the list, as its groups order them; null
/// for nothing, as on the phone, whose list comes first, Conversation its
/// first row on a PR's (design page 116). Generated code never opens by
/// itself (S160): a unit of it alone, or its file, is passed by, and a
/// review of nothing else opens on its list. One closed shows no code,
/// whatever was picked before it closed: its threads stand in the code's
/// place (S291; review/p7 A).
ReviewShows? shownOf(Review review, ReviewPlace place, {required bool whole}) {
  if (review.closed != null) return null;
  switch (place.shows) {
    // On the phone a door to its checks leads to their list.
    case ReviewChecksShows(check: null) when !whole:
      return null;
    case final shows?:
      return showsNow(review, shows);
    case null when !whole:
      return null;
    case null:
  }
  if (place.left case final left? when _has(review, left)) {
    return showsNow(review, left);
  }
  if (review.ofPull) return const ReviewConversationShows();
  if (place.keyedIn(review) == ReviewKey.units) {
    if (unitsInListOrder(
          review,
        ).where((unit) => !unitGeneratedOf(review, unit)).firstOrNull
        case final unit?) {
      return ReviewUnitShows(unit.key);
    }
  }
  return switch (filesInListOrder(
    review,
  ).where((file) => !file.generated).firstOrNull) {
    final file? => ReviewFileShows(file.path),
    null => null,
  };
}

/// Where unit [unit] of a team's review stands, its row's group (S131), as
/// its files' rows stand, generated code's left out (S160): Waiting on you
/// while one of them does, Reviewed once each is, else To review. One of
/// generated code alone stands Generated until each of its changes is
/// marked: you never looked at it.
ReviewGroup unitGroupOf(Review review, ReviewUnit unit) {
  final rows = review.state.files;
  final files = [
    for (final file in review.files)
      if (file.folderKey == unit.key) file,
  ];
  final of = [
    for (final file in files)
      if (!file.generated) rows.rowOf(file.path)?.group ?? ReviewGroup.toReview,
  ];
  if (of.isEmpty && files.isNotEmpty) {
    final marked = review.state.marked;
    return files.every(
          (file) => file.changes.every((change) => marked.contains(change.id)),
        )
        ? ReviewGroup.reviewed
        : ReviewGroup.generated;
  }
  if (of.contains(ReviewGroup.waitingOnYou)) return ReviewGroup.waitingOnYou;
  if (of.isNotEmpty && of.every((group) => group == ReviewGroup.reviewed)) {
    return ReviewGroup.reviewed;
  }
  return ReviewGroup.toReview;
}

/// [review]'s units in its list's order: Waiting on you, To review,
/// Reviewed, then Generated, each in the order they were added.
List<ReviewUnit> unitsInListOrder(Review review) => [
  for (final group in ReviewGroup.values)
    for (final unit in review.units)
      if (unitGroupOf(review, unit) == group) unit,
];

/// How many of [review]'s files unit [unit]'s patch holds, generated code
/// left out (S160).
int unitFilesOf(Review review, ReviewUnit unit) => review.files
    .where((file) => file.folderKey == unit.key && !file.generated)
    .length;

/// Whether unit [unit]'s patch holds generated code alone (S160).
bool unitGeneratedOf(Review review, ReviewUnit unit) {
  final files = review.files.where((file) => file.folderKey == unit.key);
  return files.isNotEmpty && files.every((file) => file.generated);
}

/// The changes of unit [unit]'s patch in [review] that marking it reviewed
/// marks, whole, and taking its marks back takes back, from its row as from
/// the code's head over it (A504): those that count there ([countedOf]), or,
/// in one of generated code alone, every one, which takes it out of
/// Generated ([unitGroupOf]).
List<String> unitChangesOf(Review review, ReviewUnit unit) {
  final shows = ReviewUnitShows(unit.key);
  final sections = sectionsOf(review, shows);
  final counted = countedOf(sections, shows);
  return [
    for (final section in counted.isEmpty ? sections : counted)
      for (final change in section.changes) change.id,
  ];
}

/// Where [unit] stands, as its row's second line says it (round 3's
/// `.ct-r .sub`): in review, done for a light unit, which no reviewer
/// reviews, passed, fixing its round's findings, working, parked or held,
/// with the round whose patch the review reads but while it is worked on, and,
/// passed to go in with others, what with (S1031).
String unitStandsOf(ReviewUnit unit) => switch (unit.status) {
  UnitStatus.review when unit.reviewer == null => 'done, round ${unit.round}',
  UnitStatus.review => 'in review, round ${unit.round}',
  UnitStatus.passed when unit.goesInWith != null =>
    'passed · goes in with ${unit.goesInWith}',
  UnitStatus.passed => 'passed, round ${unit.round}',
  UnitStatus.fixing => "fixing round ${unit.round}'s findings",
  UnitStatus.working => 'working',
  UnitStatus.parked => 'parked, round ${unit.round}',
  UnitStatus.held => 'held, round ${unit.round}',
  UnitStatus.queued => 'up next',
  UnitStatus.landed => 'landed',
  UnitStatus.dropped => 'dropped',
  UnitStatus.other => 'round ${unit.round}',
};

/// A unit's row's second line (round 3's `.ct-r .sub`): its member, where
/// it stands, then, in Waiting on you, that your note was answered, else
/// how many files its patch holds, so far while it's worked on, generated
/// code's left out; one of generated code alone says so in its count's
/// place (S160).
String unitLineOf(Review review, ReviewUnit unit) {
  final files = unitFilesOf(review, unit);
  return [
    unit.member,
    unitStandsOf(unit),
    if (unitGroupOf(review, unit) == ReviewGroup.waitingOnYou)
      'your note answered'
    else if (unitGeneratedOf(review, unit))
      'generated'
    else if (unit.status == UnitStatus.working)
      '${countLabel(files, 'file')} so far'
    else
      countLabel(files, 'file'),
  ].join(' · ');
}

/// [review]'s files in its list's order: Waiting on you, To review,
/// Reviewed, then Generated (S160), each in the review's order.
List<ReviewFile> filesInListOrder(Review review) {
  final rows = review.state.files;
  final groups = <ReviewGroup, List<ReviewFile>>{};
  for (final file in review.files) {
    final group = rows.rowOf(file.path)?.group ?? ReviewGroup.toReview;
    (groups[group] ??= []).add(file);
  }
  return [for (final group in ReviewGroup.values) ...?groups[group]];
}

/// Where [review] stands as its list's progress counts it (page 4's
/// `.rsum`): how many of its changes are left to mark, of how many it
/// holds, generated code's left out (S160), All changes' count.
({int left, int all}) progressOf(Review review) {
  final marked = review.state.marked;
  var all = 0;
  var left = 0;
  for (final file in review.files) {
    if (file.generated) continue;
    for (final change in file.changes) {
      all++;
      if (!marked.contains(change.id)) left++;
    }
  }
  return (left: left, all: all);
}

/// How many changes Since your review holds (A154; round 4's 47 on its
/// chip, its radio and Review what's new), as All changes counts its own:
/// those of the files that aren't generated code, [count] null while the
/// lenses of the commits since aren't all read (S224), its place empty
/// until it fades in there; null while no commit came since your review,
/// when none of them stands. One that came with generated code alone
/// counts none, and they stand all the same.
({int? count})? sinceCountOf(Review review) {
  if (review.state.since.isEmpty) return null;
  final read = review.state.since.every(
    (key) => review.commitOf(key)?.changes != null,
  );
  if (!read) return (count: null);
  return (
    count: [
      for (final section in countedOf(
        sectionsOf(review, const ReviewSinceShows()),
        const ReviewSinceShows(),
      ))
        ...section.changes,
    ].length,
  );
}

/// The commits since your review in [review], whose lenses Since your
/// review counts ([sinceCountOf]), asked where its count shows (S224).
List<ReviewCommit> sinceCommitsOf(Review review) => [
  for (final key in review.state.since) ?review.commitOf(key),
];

/// [review]'s commits as History lists them (A135's answer 1): newest
/// first, what isn't committed yet left out, as git's history has none of
/// it.
List<ReviewCommit> historyOf(Review review) {
  final commits = [
    for (final commit in review.commits)
      if (!commit.uncommitted) commit,
  ];
  // Stable, so that commits of one moment keep the review's order.
  final indexed = commits.indexed.toList()
    ..sort((a, b) {
      final by = b.$2.at.compareTo(a.$2.at);
      return by != 0 ? by : b.$1.compareTo(a.$1);
    });
  return [for (final (_, commit) in indexed) commit];
}

/// A file's part of what the code shows: its changes there, each whole,
/// and, a unit's file in a team's review (S131), the round whose patch it
/// is.
@immutable
class ReviewSection {
  const ReviewSection(this.file, this.changes, {this.round});

  final ReviewFile file;
  final List<ReviewChange> changes;
  final int? round;
}

/// What [review]'s code shows for [shows], by file in the code's order
/// ([filesInCode]): a file's every change; a commit's, the changes it wrote
/// lines in; a unit's, its files' every change (S131); Since your review's,
/// those of the commits since; Landed since main's, those that landed (S131).
List<ReviewSection> sectionsOf(Review review, ReviewShows shows) {
  // A unit's file's, the round of its patch the review reads.
  ReviewSection sectionOf(ReviewFile file, List<ReviewChange> changes) =>
      ReviewSection(
        file,
        changes,
        round: review.ofTeam ? review.unitOf(file.folderKey)?.round : null,
      );
  bool Function(ReviewFile, ReviewChange) takes;
  switch (shows) {
    case ReviewFileShows(:final path):
      return switch (review.fileAt(path)) {
        final file? => [sectionOf(file, file.changes)],
        null => const [],
      };
    // A commit's lens, once read (S224).
    case ReviewCommitShows(:final commit):
      final changes = {...?review.commitOf(commit)?.changes};
      takes = (_, change) => changes.contains(change.id);
    case ReviewUnitShows(:final unit):
      takes = (file, _) => file.folderKey == unit;
    case ReviewSinceShows():
      // The changes the commits since your review wrote lines in, by their
      // lenses as they're read (S224), each by its key, as a commit two
      // folders hold is since your review in the one whose state says so.
      final changes = {
        for (final key in review.state.since) ...?review.commitOf(key)?.changes,
      };
      takes = (_, change) => changes.contains(change.id);
    case ReviewLandedShows():
      // What landed is its coordinator's folder's, keyed empty.
      takes = (file, _) => review.ofTeam && file.folderKey.isEmpty;
    case ReviewAllShows():
      takes = (_, _) => true;
    // History lists the commits in the code's place, with no code, as
    // Conversation, Checks and Tests stand there.
    case ReviewHistoryShows() ||
        ReviewConversationShows() ||
        ReviewChecksShows() ||
        ReviewTestsShows():
      return const [];
  }
  return [
    for (final file in filesInCode(review))
      if ([
            for (final change in file.changes)
              if (takes(file, change)) change,
          ]
          case final changes when changes.isNotEmpty)
        sectionOf(file, changes),
  ];
}

/// [review]'s files as its code shows them, in its order, generated code's
/// after the others' (S160).
List<ReviewFile> filesInCode(Review review) => [
  for (final generated in [false, true])
    for (final file in review.files)
      if (file.generated == generated) file,
];

/// The sections of [sections], what the code shows for [shows], whose
/// changes count, as what's left, where you are and Space's next do
/// (S160): a file's own, generated or not; in a lens over several files,
/// those of the files that aren't generated code.
List<ReviewSection> countedOf(
  List<ReviewSection> sections,
  ReviewShows? shows,
) => shows is ReviewFileShows
    ? sections
    : [
        for (final section in sections)
          if (!section.file.generated) section,
      ];

/// The commits whose lines a lens keeps bright, the others' faded, by
/// their keys ([ReviewCommit.key]), a line's in its file's folder
/// ([ReviewFile.commitKey]): a commit's own, those since your review, or
/// those that landed; null for a file's, a unit's or All changes', all
/// bright.
Set<String>? brightOf(Review review, ReviewShows shows) => switch (shows) {
  ReviewFileShows() ||
  ReviewUnitShows() ||
  ReviewAllShows() ||
  ReviewHistoryShows() ||
  ReviewConversationShows() ||
  ReviewChecksShows() ||
  ReviewTestsShows() => null,
  ReviewCommitShows(:final commit) => {review.commitOf(commit)?.key ?? commit},
  ReviewSinceShows() => {...review.state.since},
  ReviewLandedShows() => {for (final commit in review.landed) commit.key},
};

/// Where you are among the changes left of [sections] (page 4, rule 6):
/// the change in front of you, [at] while it is one of them, else the
/// first left after it, else the first left; its place among them, from 1,
/// and how many are left, the same change in several places counted once
/// ([stopsIn]). None in front once none is left.
({ReviewChange? at, int place, int left}) standingIn(
  List<ReviewSection> sections,
  Set<String> marked,
  String? at,
) {
  final all = [for (final section in sections) ...section.changes];
  final stops = stopsIn(sections, marked);
  if (stops.isEmpty) return (at: null, place: 0, left: 0);
  final from = all.indexWhere((change) => change.id == at);
  final ReviewChange front = from < 0
      ? stops.first
      : all
                .skip(from)
                .where((change) => !marked.contains(change.id))
                .firstOrNull ??
            stops.first;
  return (at: front, place: _stopOf(stops, front) + 1, left: stops.length);
}

/// In how many places of [review] each same change stands (S201;
/// [ReviewChange.same]), by its key, as each of its places says.
Map<String, int> sameCountsOf(Review review) {
  final counts = <String, int>{};
  for (final file in review.files) {
    for (final change in file.changes) {
      if (change.same case final same?) counts[same] = (counts[same] ?? 0) + 1;
    }
  }
  return counts;
}

/// The changes left of [sections], each once, as what's left counts them
/// (S201; review.md, Round 4): the same change in several places
/// ([ReviewChange.same]) by its first place left alone.
List<ReviewChange> stopsIn(List<ReviewSection> sections, Set<String> marked) {
  final seen = <String>{};
  return [
    for (final section in sections)
      for (final change in section.changes)
        if (!marked.contains(change.id) &&
            (change.same == null || seen.add(change.same!)))
          change,
  ];
}

/// Where [change] is among [stops]: its own place, or its same change's
/// first place.
int _stopOf(List<ReviewChange> stops, ReviewChange change) => stops.indexWhere(
  (stop) =>
      stop.id == change.id || (change.same != null && stop.same == change.same),
);

/// The change left [by] places from [at] among the changes left of
/// [sections], each once ([stopsIn]), round from the last to the first;
/// null for none left.
ReviewChange? stepIn(
  List<ReviewSection> sections,
  Set<String> marked,
  String? at,
  int by,
) {
  final standing = standingIn(sections, marked, at);
  final front = standing.at;
  if (front == null) return null;
  final stops = stopsIn(sections, marked);
  return stops[(_stopOf(stops, front) + by) % stops.length];
}

/// The file after [path] in [review]'s order with a change left once
/// [marked] are, round from the last to the first, generated code passed
/// by (S160); null for none.
ReviewFile? nextFileLeft(Review review, String path, Set<String> marked) {
  final files = _filesThrough(review, path);
  final from = files.indexWhere((file) => file.path == path);
  for (var step = 1; step <= files.length; step++) {
    final file = files[(from + step) % files.length];
    if (file.path == path) continue;
    if (file.changes.any((change) => !marked.contains(change.id))) {
      return file;
    }
  }
  return null;
}

/// The files of [review] you go through from its file at [path], in its
/// order: generated code's but its own passed by (S160).
List<ReviewFile> _filesThrough(Review review, String path) => [
  for (final file in review.files)
    if (!file.generated || file.path == path) file,
];

/// Every file of [review] with its changes, as the phone's pill goes through
/// them from the one its code shows alone, at [path] (review-phone/p1 A): in
/// the order [nextFileLeft] does.
List<ReviewSection> sectionsThrough(Review review, String path) => [
  for (final file in _filesThrough(review, path))
    ReviewSection(file, file.changes),
];

/// Where you are among the changes left of every file of [review], its code
/// showing the one at [path] alone (review-phone/p1 A): in front of you, the
/// one [standingIn] that file, and once none of its is left, the next file's
/// first ([nextFileLeft]).
({ReviewChange? at, int place, int left}) standingThrough(
  Review review,
  String path,
  Set<String> marked,
  String? at,
) {
  final sections = sectionsThrough(review, path);
  final own = standingIn(
    [
      for (final section in sections)
        if (section.file.path == path) section,
    ],
    marked,
    at,
  ).at;
  final front =
      own ??
      nextFileLeft(
        review,
        path,
        marked,
      )?.changes.where((change) => !marked.contains(change.id)).firstOrNull;
  return standingIn(sections, marked, front?.id);
}

/// What [review] is called on its bar, its card and its row: a chat's
/// work's, Its work (round 3 of design page 4); a PR's title, else its
/// branch.
String reviewTitleOf(ReviewHead review) =>
    review.ofWork ? 'Its work' : review.title ?? review.branch;

/// [reviewTitleOf] [review] as its bar draws it: a PR's title as GitHub
/// reads it, its code apart ([titleRunsOf]).
List<LineRun> reviewTitleRunsOf(ReviewHead review) => switch (review) {
  ReviewHead(ofWork: false, :final title?) => titleRunsOf(title),
  _ => [LineRun(reviewTitleOf(review))],
};

/// What follows its title given the window: a chat's work's folders and
/// files, as `2 folders · 4 files`; a team's units and files, as
/// `4 units in flight · 61 files` (S131), generated code's files left out
/// (S160), and one narrowed to a unit its name and files, as
/// `A225 · 18 files` (A297); else its head and how many commits, as
/// `74271bd · 15 commits`, or its head alone where it counts none, as one a
/// server before S1022 emptied as it closed does.
String reviewHeadOf(ReviewHead review) {
  // One narrowed to a unit (A297; page 72's #unit-c): its name and files.
  if (review case Review(scope: final unit?)) {
    return '${review.unitOf(unit)?.name ?? unit} · '
        '${countLabel(review.fileCount, 'file')}';
  }
  if (review.ofTeam) {
    return '${countLabel(review.unitCount, 'unit')} in flight · '
        '${countLabel(review.fileCount, 'file')}';
  }
  if (review.ofWork) {
    return '${foldersLabel(review.folderCount)} · '
        '${countLabel(review.fileCount, 'file')}';
  }
  return [
    shortSha(review.head),
    if (review.commitCount > 0) countLabel(review.commitCount, 'commit'),
  ].join(' · ');
}

/// [reviewHeadOf] [review] as its bar says it: a local branch's with how
/// many of its commits GitHub lacks, as `74271bd · 5 commits · 2 not on
/// GitHub` (S793); a chat's work says it of each folder, at its head
/// ([ReviewFolderHead]).
String reviewDetailOf(Review review) => [
  reviewHeadOf(review),
  if (review.scope == null && !review.ofTeam && !review.ofWork)
    ?notOnGitHubLabel(review.state.notOnGitHub.length),
].join(' · ');

/// What the phone's bar says of [review] after its project, whole: how it
/// closed (S291), or, of a local branch with commits GitHub lacks, what the
/// desktop's says of them ([reviewDetailOf]; S793), as `5 commits · 2 not on
/// GitHub`; null for neither.
String? reviewKeptOf(Review review) => switch (review.closed) {
  final closed? => closed.name,
  null when review.scope == null && !review.ofTeam && !review.ofWork =>
    switch (notOnGitHubLabel(review.state.notOnGitHub.length)) {
      final lacked? => '${countLabel(review.commitCount, 'commit')} · $lacked',
      null => null,
    },
  null => null,
};

/// What a commit no branch on GitHub holds says (S793; review.md, *Commits
/// as they land*).
const notOnGitHub = 'not on GitHub';

/// [count] commits that GitHub lacks, as the commits' count says them after
/// it: `2 not on GitHub`; null for none.
String? notOnGitHubLabel(int count) =>
    count == 0 ? null : '$count $notOnGitHub';

/// The number of the PR at [url], its page on GitHub, as 212 for
/// `https://github.com/acme/rocket-sled/pull/212`; none for another.
int? pullNumberOf(String? url) =>
    switch (RegExp(r'/pull/(\d+)').firstMatch(url ?? '')) {
      final match? => int.tryParse(match[1]!),
      null => null,
    };

/// The number of the pull request the review on [topic] is of, as its server
/// names its page, `pr-harbor-dev-harbor-5602`; null for any other.
int? pullOfTopic(String? topic) => topic == null || !topic.startsWith('pr-')
    ? null
    : int.tryParse(topic.substring(topic.lastIndexOf('-') + 1));

/// The number of the pull request review [page] is of, as the review says it,
/// or, until it's in, its page; null for a review of none.
final reviewPullNumberProvider = Provider.autoDispose.family<int?, PageId>(
  (ref, page) =>
      pullNumberOf(
        ref.watch(
          reviewShownProvider(page).select((review) => review.value?.url),
        ),
      ) ??
      pullOfTopic(
        ref.watch(agentPageProvider(page).select((row) => row?.topic)),
      ),
);

/// The people of a PR's Conversation (S258), by their GitHub logins, in
/// the order they first spoke: its description's author, then those who
/// commented or reviewed.
List<String> talkersOf(ReviewGitHub? github) => [
  ...{
    for (final item in github?.talk ?? const <ReviewTalk>[])
      if (item.kind != ReviewTalkKind.push &&
          item.kind != ReviewTalkKind.forcePush)
        ?item.who,
  },
];

/// [names] as a sentence says them: `a`, `a and b`, `a, b and c`.
String namesLabel(List<String> names) => switch (names) {
  [] => '',
  [final one] => one,
  [...final rest, final last] => '${rest.join(', ')} and $last',
};

/// What a chat's work says of a file or a folder holding changes not
/// committed yet (S130).
const notCommitted = 'not committed';

/// [count] folders, as a chat's work says them: `1 folder`, `2 folders`.
String foldersLabel(int count) => countLabel(count, 'folder');
