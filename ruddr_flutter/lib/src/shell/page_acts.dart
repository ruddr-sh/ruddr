import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat_model.dart';
import '../model/count_label.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart' show Project;
import '../model/pull_request.dart';
import '../model/pull_standing.dart';
import '../model/review.dart';
import '../model/review_tests.dart';
import '../widgets/reported.dart';
import 'chat_models.dart';
import 'decisions_state.dart' show decisionViewProvider;
import 'menu_toast.dart';
import 'note_edits.dart';
import 'notes_state.dart' show noteToastProvider;
import 'pages_state.dart';
import 'review_state.dart' show reviewProvider;
import 'sent_once.dart' show sendOnce;
import 'time.dart';

// What you press on a page or in a review shows in the frame you press it
// (A519; motion.md: "Motion never delays an action"): what you mark
// reviewed, Send notes, its notes turned to At once or back, a waiting note
// deleted, and an answer made the draft or a draft deleted; and Ignore on a
// pull request's row,
// or Bring back (A663); and what you do to a pull request on GitHub, or to a
// thread of its there (A787). Each is an act of yours ([Acts]): drawn as done
// until the server tells it so, taken back with the server's words where it
// refuses.

/// [page]'s review as your mark on [changes] makes it, by their ids, or with
/// [marked] false taken back ([Review.marking]). The review brings it once
/// each it still holds stands so.
Touch<Review> markingChanges(
  PageId page,
  List<String> changes, {
  required bool marked,
}) => Touch(
  reviewActs,
  page,
  makes: (held) => held.marksStand(changes, marked: marked)
      ? held
      : held.marking(changes, marked: marked),
  shows: (held) => held.marksStand(changes, marked: marked),
);

/// [page]'s review as your mark on commit [commit] makes it, by its key, or
/// with [marked] false taken back ([Review.markingCommit]).
Touch<Review> markingCommit(
  PageId page,
  String commit, {
  required bool marked,
}) => Touch(
  reviewActs,
  page,
  makes: (held) => held.commitMarkStands(commit, marked: marked)
      ? held
      : held.markingCommit(commit, marked: marked),
  shows: (held) => held.commitMarkStands(commit, marked: marked),
);

/// [page]'s review as your mark on [calls] of its test file [file] makes
/// it, by their keys, or with [marked] false taken back
/// ([ReviewTestFile.markedThrough]).
Touch<Review> markingTests(
  PageId page,
  ReviewTestFile file,
  List<String> calls, {
  required bool marked,
}) => Touch(
  reviewActs,
  page,
  makes: (held) =>
      switch (file.markedThrough(calls, held.state, marked: marked)) {
        (:final changes, :final parts) => held.marking(
          changes,
          marked: marked,
          parts: parts,
        ),
        null => held,
      },
  shows: (held) => file.marksStand(calls, held.state, marked: marked),
);

/// What ✓ on a GitHub thread says it does, where GitHub lets you resolve it
/// there, and on one you had resolved here alone; what it says it did; and what
/// opens it there again (page 156).
const resolveOnGitHubLabel = 'Resolve on GitHub';
const resolveOnGitHubTooLabel = 'Resolve on GitHub too';
const resolvedOnGitHub = 'Resolved on GitHub';
const openOnGitHubLabel = 'Open again on GitHub';

/// What ✓ says it does on one GitHub doesn't let you resolve.
const resolveHereLabel = 'Resolve here';

/// Pull request [number] of the repository whose acts [on] holds
/// ([pullActsProvider]) as Ignore makes it, its pin gone, or, with [ignored]
/// false, as Bring back does ([PullRequest.ignoring]).
Touch<PullRequest> ignoringPull(
  ActsOn<PullRequest> on,
  int number, {
  required bool ignored,
}) => Touch(
  on,
  number,
  makes: (row) => row.ignoring(ignored),
  shows: (row) => row.ignored == ignored,
);

/// [row], a page's, as its notes up to number [upTo] sent make it, as the
/// server will (S81): none of them waits, each queued until its agent is
/// given it; and with [notes], turned that way.
AgentPage _sentTo(AgentPage row, int upTo, {PageNotes? notes}) =>
    row.copyWith(sentUpTo: math.max(row.sentUpTo, upTo), notes: notes);

/// Whether [row]'s notes up to number [upTo] went, and go [notes]' way, when
/// given.
bool _wentTo(AgentPage row, int upTo, {PageNotes? notes}) =>
    math.max(row.sentUpTo, row.watchedUpTo) >= upTo &&
    (notes == null || row.notes == notes);

/// [page]'s row as Send notes makes it, its notes up to number [upTo] sent,
/// or as a turn of its [notes] does; in [on], the pages' list or the
/// issues'.
Touch<AgentPage> sendingPage(
  PageId page,
  int upTo, {
  PageNotes? notes,
  required ActsOn<AgentPage> on,
}) => Touch(
  on,
  page,
  makes: (row) => _sentTo(row, upTo, notes: notes),
  shows: (row) => _wentTo(row, upTo, notes: notes),
);

/// [page] as [sendingPage] makes it, where a chat's model holds it, which
/// its card, its pane and its lists read.
Touch<ChatPageState> sendingHeldPage(
  PageId page,
  int upTo, {
  PageNotes? notes,
}) => Touch(
  chatPageActs,
  page,
  makes: (held) => held.copyWith(page: _sentTo(held.page, upTo, notes: notes)),
  shows: (held) => _wentTo(held.page, upTo, notes: notes),
);

/// [decision], a page's question, as Send notes makes it, its notes and its
/// answer up to number [upTo] sent, as the server will (S81, S136): open, it
/// waits on its agent; in [on], the decisions' list or the chats' models.
Touch<Decision> sendingQuestion(
  DecisionId decision,
  int upTo, {
  required ActsOn<Decision> on,
}) => Touch(
  on,
  decision,
  makes: (held) => held.copyWith(
    sentUpTo: math.max(held.sentUpTo, upTo),
    waitsOn: held.open ? () => WaitsOn.agent : null,
    waitsSince: held.open ? () => null : null,
  ),
  shows: (held) => math.max(held.sentUpTo, held.watchedUpTo) >= upTo,
);

/// [view], a page's, as your delete of its note or write [note] makes it
/// [at], as the server will (S81): out of its thread, a note's writes with
/// it.
AgentPageView _withoutNote(
  AgentPageView view,
  String note, {
  required DateTime at,
}) => view.gained(PageEntry(kind: PageEntryKind.delete, at: at, deletes: note));

bool _holds(AgentPageView view, String note) =>
    view.thread.any((entry) => entry.id == note);

/// [page]'s view as your delete of its waiting note or write [note] makes
/// it.
Touch<AgentPageView> deletingNote(
  PageId page,
  String note, {
  required DateTime at,
}) => Touch(
  pageViewActs,
  page,
  makes: (view) => _withoutNote(view, note, at: at),
  shows: (view) => !_holds(view, note),
);

/// [page] as [deletingNote] makes it, where a chat's model holds it, whose
/// card counts what waits.
Touch<ChatPageState> deletingHeldNote(
  PageId page,
  String note, {
  required DateTime at,
}) => Touch(
  chatPageActs,
  page,
  makes: (held) => switch (held.view) {
    final view? => held.copyWith(view: _withoutNote(view, note, at: at)),
    null => held,
  },
  shows: (held) => switch (held.view) {
    final view? => !_holds(view, note),
    null => true,
  },
);

/// [decision]'s view as your delete of its waiting note or answer [note]
/// makes it, in [on], its own view or the one its chat's model holds.
Touch<DecisionViewOf> deletingDecisionNote(
  DecisionId decision,
  String note, {
  required DateTime at,
  required ActsOn<DecisionViewOf> on,
}) => Touch(
  on,
  decision,
  makes: (held) => (
    id: held.id,
    view: held.view.gained(
      DecisionEntry(kind: DecisionEntryKind.delete, at: at, deletes: note),
    ),
  ),
  shows: (held) => !held.view.thread.any((entry) => entry.id == note),
);

/// [decision] as your answer to it that waits, deleted, leaves it, as the
/// server will (S136): waiting on you again, since when it did before, which
/// the server then says (A626), in [on], the decisions' list or the chats'
/// models.
Touch<Decision> takingAnswerBack(
  DecisionId decision, {
  required ActsOn<Decision> on,
}) => Touch(
  on,
  decision,
  makes: (held) => !held.open
      ? held
      : held.copyWith(
          waitsOn: () => WaitsOn.you,
          answered: () => null,
          waitsSince: () => null,
        ),
  shows: (held) => !held.open || held.answered == null,
);

/// [page]'s view as Make it the draft on its agent's answer [answer] in the
/// thread of note [note] makes it [at], as the server will (S304): its
/// words the thread's draft for GitHub, your word there (A717), the agent
/// still its author. Its agent's own draft of the same words, the one that
/// stood as you pressed, [before], isn't it yet.
Touch<AgentPageView> makingDraft(
  PageId page,
  String note,
  PageEntry answer, {
  required DateTime at,
  String? before,
}) {
  bool stands(AgentPageView view) =>
      switch (reviewDraftsOf(view.thread)[note]) {
        final draft? =>
          draft.words == answer.words &&
              (draft.id != before || (draft.yourWord ?? draft.byYou)),
        null => false,
      };
  return Touch(
    pageViewActs,
    page,
    makes: (view) => stands(view)
        ? view
        : view.gained(
            PageEntry(
              kind: PageEntryKind.draft,
              at: at,
              note: note,
              words: answer.words,
              yourWord: true,
            ),
          ),
    shows: (view) => stands(view) || !_holds(view, note),
  );
}

/// [page]'s view as your Delete of [draft], for GitHub, in its note's thread
/// makes it [at], as the server will (S258): no draft there, your word its
/// last (A717). The server's view brings it once [draft] stands there no
/// more, whatever took its place.
Touch<AgentPageView> discardingDraft(
  PageId page,
  PageEntry draft, {
  required DateTime at,
}) => Touch(
  pageViewActs,
  page,
  makes: (view) => _draftStands(view, draft)
      ? view.gained(
          PageEntry(kind: PageEntryKind.discard, at: at, note: draft.note),
        )
      : view,
  shows: (view) => !_draftStands(view, draft),
);

/// Whether [draft] is the one that stands in its note's thread in [view].
bool _draftStands(AgentPageView view, PageEntry draft) =>
    switch (reviewDraftsOf(view.thread)[draft.note]) {
      final standing? => standing.id == draft.id,
      null => false,
    };

/// [page]'s view as Post review on [sheet] makes it [at], as the server will
/// (S258; A724): each draft the sheet sends, on lines or in GitHub's threads,
/// is a comment of yours there, in the words the sheet holds, on its way
/// ([noteOnItsWay]) until the server tells what GitHub made of it. The sheet
/// names each, so that it's so though the page's thread hasn't told that draft
/// yet, or isn't read. Your summary's is the server's to say: it stands on the
/// sheet meanwhile.
Touch<AgentPageView> postingDrafts(
  PageId page,
  ReviewPostSheet sheet, {
  required DateTime at,
}) {
  final goes = [
    for (final comment in sheet.going)
      (note: comment.note, draft: comment.draft, words: comment.body),
    for (final reply in sheet.replies)
      (note: reply.note, draft: reply.draft, words: reply.body),
  ];
  final posts = [
    for (final (:note, :draft, :words) in goes)
      if (note != null && draft != null)
        PageEntry(
          kind: PageEntryKind.posted,
          at: at,
          id: goingNoteId(draft),
          note: note,
          sent: draft,
          words: words,
        ),
  ];
  bool went(AgentPageView view, PageEntry post) => view.thread.any(
    (entry) => entry.kind == PageEntryKind.posted && entry.sent == post.sent,
  );
  return Touch(
    pageViewActs,
    page,
    makes: (view) => view.gainedAll([
      for (final post in posts)
        if (!went(view, post)) ...[
          // A draft the thread hasn't told yet goes in the place of the one
          // before it.
          if (!view.thread.any((entry) => entry.id == post.sent))
            PageEntry(
              kind: PageEntryKind.draft,
              at: at,
              id: post.sent,
              note: post.note,
              words: post.words,
              byYou: true,
            ),
          post,
        ],
    ]),
    shows: (view) =>
        posts.every((post) => went(view, post) || !_holds(view, post.note!)),
  );
}

/// Whether what you pressed on [on], a page or a question of its, is on its way
/// to the server, which can still refuse it: what it makes of it can go back.
bool pressGoing(WidgetRef ref, Object? on) => ref.watch(
  actsProvider.select(
    (acts) => acts.any(
      (act) => !act.answered && act.touches.any((touch) => touch.key == on),
    ),
  ),
);

/// The other way of [notes], which a page's switch turns them to.
PageNotes turnedNotes(PageNotes notes) => switch (notes) {
  PageNotes.together => PageNotes.atOnce,
  PageNotes.atOnce => PageNotes.together,
};

/// What Send notes says, on its button and where the server refuses it.
const sendNotesLabel = 'Send notes';

/// What Make it the draft says, on an agent's answer and where the server
/// refuses it.
const makeDraftLabel = 'Make it the draft';

/// What a pull request's row's Ignore says, and its Bring back once it's
/// ignored, in its hover, in the phone's menu and where the server refuses
/// it (A663).
const ignoreLabel = 'Ignore';
const bringBackLabel = 'Bring back';

/// What you press on a page, in a review or on a pull request's row
/// ([PageActions]).
final pageActionsProvider = Provider<PageActions>(PageActions.new);

/// What you press on a page, in a review or on a pull request's row, each
/// an act of yours, shown from the frame you press it (A519). What one makes
/// is the same however often it goes, so an answer lost on the way goes
/// again once the server is reached ([sendOnce]); and one page's go one
/// after another, in the order you pressed them, so that the last one
/// stands. One the server refuses is taken back, and the toast says what you
/// pressed, over the server's own words.
class PageActions {
  PageActions(this._ref);

  final Ref _ref;

  /// The last act on each page on its way, on a question of none or on a
  /// pull request, which the next one waits for.
  final _going = <Object?, Future<void>>{};

  /// The pull request Ignore's toast names, by its repository's acts and its
  /// number, and which toast it is ([MenuToastSaid.shown]).
  ({(ActsOn<PullRequest>, int) pull, int shown})? _ignoredSaid;

  /// Marks [changes] of review [page] reviewed, by their ids, or takes
  /// their marks back: one change, a unit's or a folder's.
  void mark(PageId page, List<String> changes, {required bool marked}) => _act(
    page,
    [markingChanges(page, changes, marked: marked)],
    (backend) => backend.markReview(page, changes, marked),
    pressed: _markPressed(nounOf(changes.length, 'change'), marked: marked),
    doing: "while marking a review's changes",
  );

  /// Marks each change of the file at [path] in review [page], or takes
  /// their marks back.
  void markFile(PageId page, String path, {required bool marked}) => _act(
    page,
    [
      if (_reviewOf(page)?.fileAt(path) case final file?)
        markingChanges(page, [
          for (final change in file.changes) change.id,
        ], marked: marked),
    ],
    (backend) => backend.markReviewFile(page, path, marked),
    pressed: _markPressed('file', marked: marked),
    doing: "while marking a review's file",
  );

  /// Marks each change commit [commit] of review [page] wrote lines in, by
  /// its key, or takes their marks back.
  void markCommit(PageId page, String commit, {required bool marked}) => _act(
    page,
    [markingCommit(page, commit, marked: marked)],
    (backend) => backend.markReviewCommit(page, commit, marked),
    pressed: _markPressed('commit', marked: marked),
    doing: "while marking a review's commit",
  );

  /// Marks [calls] of review [page]'s test file [file], by their keys, each
  /// with every call it holds, or takes their marks back.
  void markTests(
    PageId page,
    ReviewTestFile file,
    List<String> calls, {
    required bool marked,
  }) => _act(
    page,
    [markingTests(page, file, calls, marked: marked)],
    (backend) => backend.markReviewTests(page, file.path, calls, marked),
    pressed: _markPressed(nounOf(calls.length, 'test'), marked: marked),
    doing: "while marking a review's tests",
  );

  /// Send notes on [page] (S81): what waits of your notes on it and on its
  /// questions reads as sent, and the button goes, from the frame you press
  /// it. Pressed again before the server answers, there's nothing to send. A
  /// note you're editing goes as you've edited it ([NoteEdits.keepOpen]): with
  /// an edit the server doesn't keep, none goes.
  void sendNotes(PageId page) {
    final touches = _sendingOn(page);
    if (touches.isEmpty && _isGoing(page)) return;
    final edits = _editsOn(page);
    _act(
      page,
      [...edits.touches, ...touches],
      (backend) async {
        if (edits.kept case final kept?) await kept;
        await backend.sendPageNotes(page);
      },
      pressed: sendNotesLabel,
      doing: "while sending a page's notes",
    );
  }

  /// Turns [page]'s notes [notes]' way, as its switch does (S81): to at
  /// once, what waits goes, as with [sendNotes].
  void turnNotes(PageId page, PageNotes notes) {
    final touches = _sendingOn(page, notes: notes);
    final edits = _editsOn(page);
    _act(
      page,
      [...edits.touches, ...touches],
      (backend) async {
        if (edits.kept case final kept?) await kept;
        await backend.setPageNotes(page, notes);
      },
      pressed: switch (notes) {
        PageNotes.together => 'Notes together',
        PageNotes.atOnce => 'Notes at once',
      },
      doing: "while turning a page's notes",
    );
  }

  /// Keeps what you're editing of your notes that wait on [page], for what
  /// gives them to an agent otherwise than [sendNotes], as Ask an agent on a
  /// review does; it fails as [NoteEdits.keepOpen] says.
  Future<void>? keepEdits(PageId page) => _editsOn(page).kept;

  /// What you're editing of your notes that wait on [page] and on its
  /// questions, on its way.
  OpenEdits _editsOn(PageId page) {
    final row = _ref.read(agentPageProvider(page));
    return _ref.read(noteEditsProvider).keepOpen([
      if (row != null)
        for (final each in _ref.read(pageToSendProvider(page)))
          ?waitingNoteOf(row, each),
    ]);
  }

  /// Your notes and writes that wait on [page], and on each of its questions
  /// that has any, your answers too ([pageToSendProvider]).
  ({List<PageEntry> notes, List<(Decision, List<DecisionEntry>)> questions})
  _waitingOn(PageId page) {
    final notes = <PageEntry>[];
    final questions = <DecisionId, (Decision, List<DecisionEntry>)>{};
    for (final each in _ref.read(pageToSendProvider(page))) {
      switch (each) {
        case NoteToSend(:final entry):
          notes.add(entry);
        case QuestionToSend(:final question, :final entry):
          (questions[question.id] ??= (question, [])).$2.add(entry);
      }
    }
    return (notes: notes, questions: [...questions.values]);
  }

  /// Deletes your note or write [note] on [page] as it waits for Send notes
  /// (S81).
  void deleteNote(PageId page, String note) {
    final at = _now();
    _act(
      page,
      [
        deletingNote(page, note, at: at),
        if (_holding(page)) deletingHeldNote(page, note, at: at),
      ],
      (backend) => backend.deletePageNote(page, note),
      pressed: _deletePressed,
      doing: 'while deleting a note',
      stands: () => switch (_ref.read(pageViewProvider(page)).value) {
        final view? => _holds(view, note),
        null => true,
      },
    );
  }

  /// Deletes your [entry], a note or an answer, on [decision], a question of
  /// [page], as it waits with the page's notes (S81, S136): an answer
  /// deleted leaves the decision waiting on you again.
  void deleteDecisionNote(PageId? page, DecisionId decision, String entry) {
    final at = _now();
    final held = _ref
        .read(chatModelsProvider)
        .values
        .map((model) => model.decisions[decision])
        .nonNulls
        .firstOrNull;
    final view = _ref.read(decisionViewProvider(decision)).value ?? held?.view;
    final answer =
        view?.thread.any(
          (each) => each.id == entry && each.kind == DecisionEntryKind.answer,
        ) ??
        false;
    _act(
      page ?? decision,
      [
        deletingDecisionNote(decision, entry, at: at, on: decisionViewActs),
        if (answer) takingAnswerBack(decision, on: decisionActs),
        if (held != null) ...[
          deletingDecisionNote(
            decision,
            entry,
            at: at,
            on: chatDecisionViewActs,
          ),
          if (answer) takingAnswerBack(decision, on: chatDecisionActs),
        ],
      ],
      (backend) => backend.deleteDecisionNote(decision, entry),
      pressed: _deletePressed,
      doing: 'while deleting a note',
      stands: () => switch (_ref.read(decisionViewProvider(decision)).value) {
        final view? => view.thread.any((each) => each.id == entry),
        null => true,
      },
    );
  }

  /// Make it the draft on its agent's [answer] in the thread of note [note]
  /// on [page] (S304). Its thread says On its way once it has been past
  /// [Acts.wait].
  void makeDraft(PageId page, String note, PageEntry answer) => _act(
    page,
    [
      makingDraft(
        page,
        note,
        answer,
        at: _now(),
        before: switch (_ref.read(pageViewProvider(page)).value) {
          final view? => reviewDraftsOf(view.thread)[note]?.id,
          null => null,
        },
      ),
    ],
    (backend) => backend.makeItTheDraft(page, answer.id!),
    pressed: makeDraftLabel,
    doing: 'while making an answer the draft',
    what: note,
  );

  /// Delete on [draft], for GitHub, in the thread of its note on [page]
  /// (S258): it goes, and its thread is answered, from the frame you press it
  /// (A717). Its thread says On its way as [makeDraft]'s does. Once the server
  /// took it, the toast says [said], with Undo ([NoteToast.unpostedDeleted];
  /// A670).
  void discardDraft(PageId page, PageEntry draft, {required String said}) {
    final toast = _ref.read(noteToastProvider.notifier);
    _act(
      page,
      [discardingDraft(page, draft, at: _now())],
      (backend) async => toast.unpostedDeleted(
        await backend.dropDraft(page, draft.note!),
        said: said,
        line: draft.words ?? '',
      ),
      pressed: _deletePressed,
      doing: 'while deleting a draft',
      what: draft.note,
      stands: () => switch (_ref.read(pageViewProvider(page)).value) {
        final view? => _draftStands(view, draft),
        null => true,
      },
    );
  }

  /// Ignore on pull request [number] of the repository [project] reads (A663;
  /// github.md, *Ignore puts aside a PR you don't follow*): its row goes to
  /// the fold at its lane's foot from the frame you press it, its pin with it,
  /// and the toast says so, with Bring back.
  void ignorePull(Project project, int number) {
    final toast = _ref.read(menuToastProvider.notifier)
      ..show(
        'Ignored #$number',
        line: "It's at the foot of the list.",
        action: (
          label: bringBackLabel,
          onTap: () => bringPullBack(project, number),
        ),
      );
    _ignoredSaid = (pull: (_pullActsOf(project), number), shown: toast.showing);
    _ignore(project, number, ignored: true, pressed: ignoreLabel);
  }

  /// Bring back on pull request [number] of the repository [project] reads,
  /// ignored: it takes its place in its lane from the frame you press it, and
  /// Ignore's toast goes, if it still names it.
  void bringPullBack(Project project, int number) {
    if (_ignoredSaid case (
      :final pull,
      :final shown,
    ) when pull == (_pullActsOf(project), number)) {
      _ref.read(menuToastProvider.notifier).gone(shown);
      _ignoredSaid = null;
    }
    _ignore(project, number, ignored: false, pressed: bringBackLabel);
  }

  // ---- What you do to a pull request on GitHub (A787; review.md, *A pull
  // request's own actions stand where each shows*), wherever it's offered.

  /// How the pull request [on] says stands on GitHub, as [makes] makes it, in
  /// its review or on its row, until the server tells one that [shows], or,
  /// once it answered, one that [reads] otherwise than it did then.
  Touch<Object> _pullStands(
    PullPlace on, {
    required PullStanding Function(PullStanding standing) makes,
    required bool Function(PullStanding standing) shows,
    required Object? Function(PullStanding standing) reads,
  }) {
    // One that isn't read stands as it does.
    bool shown(PullStanding? standing) => standing == null || shows(standing);
    Object? read(PullStanding? standing) =>
        standing == null ? null : reads(standing);
    switch (on) {
      case PullOfReview(:final page):
        return Touch<Review>(
          reviewActs,
          page,
          makes: (review) => switch (review.pullStanding) {
            final standing? => review.withPullStanding(makes(standing)),
            null => review,
          },
          shows: (review) => shown(review.pullStanding),
          reads: (review) => read(review.pullStanding),
        );
      case PullOfProject(:final project, :final number):
        final gitHub = _ref.read(projectGitHubProvider(project));
        return Touch<PullRequest>(
          _ref.read(pullActsProvider((project, gitHub))),
          number,
          makes: (row) => switch (row.standing) {
            final standing? => row.standingAs(makes(standing)),
            null => row,
          },
          shows: (row) => shown(row.standing),
          reads: (row) => read(row.standing),
        );
    }
  }

  /// [act] on pull request [number], which [on] says, from its state's menu:
  /// its draft made ready, turned back into one, or opened again. It stands so
  /// from the frame you press it, and as it stood once GitHub refuses it, the
  /// toast saying why in GitHub's words. Its close asks first, and goes from
  /// its own card.
  void movePull(
    PullPlace on,
    PullAct act, {
    required int number,
    required String pressed,
  }) => _act(
    on,
    [
      _pullStands(
        on,
        makes: (standing) => standing.after(act),
        shows: (standing) => standing.standsBy(act),
        reads: (standing) => standing.state,
      ),
    ],
    (backend) => backend.movePull(on, act),
    pressed: '$pressed #$number',
    doing: 'while changing how a pull request stands',
  );

  /// Takes back the ask for [reviewer]'s review of the pull request [on] says:
  /// it's gone from the frame you press ✕, and back once GitHub refuses it.
  void takeAskBack(PullPlace on, PullReviewer reviewer) => _act(
    on,
    [
      _pullStands(
        on,
        makes: (standing) =>
            standing.withoutAsk(reviewer.name, team: reviewer.team),
        shows: (standing) => !standing.reviewers.any(
          (each) =>
              each.asked && each.isCalled(reviewer.name, team: reviewer.team),
        ),
        reads: (standing) => standing.reviewers
            .where((each) => each.isCalled(reviewer.name, team: reviewer.team))
            .firstOrNull,
      ),
    ],
    (backend) => backend.takeAskBack(on, reviewer.name, team: reviewer.team),
    pressed: "Take back ${reviewer.name}'s review",
    doing: 'while taking back an ask for a review',
  );

  /// ✓ on GitHub's thread [thread], by its first comment's id, in PR review
  /// [page] (page 156, rule 5): it's resolved on GitHub, and your talk in it
  /// here with it, from the frame you press it, and the toast says so, with
  /// Undo, which opens both again. With [onGitHubAlone], for one you had
  /// resolved here before, your talk stands resolved here through both.
  void resolveOnGitHub(PageId page, int thread, {bool onGitHubAlone = false}) {
    final toast = _ref.read(menuToastProvider.notifier);
    _moveOnGitHub(
      page,
      thread,
      resolved: true,
      onGitHubAlone: onGitHubAlone,
      pressed: onGitHubAlone ? resolveOnGitHubTooLabel : resolveOnGitHubLabel,
    );
    toast.show(
      resolvedOnGitHub,
      action: (
        label: 'Undo',
        onTap: () => _moveOnGitHub(
          page,
          thread,
          resolved: false,
          onGitHubAlone: onGitHubAlone,
          pressed: openOnGitHubLabel,
        ),
      ),
    );
  }

  /// Opens GitHub's thread [thread] of PR review [page] again there, and your
  /// talk in it here with it.
  void openOnGitHub(PageId page, int thread) => _moveOnGitHub(
    page,
    thread,
    resolved: false,
    onGitHubAlone: false,
    pressed: openOnGitHubLabel,
  );

  void _moveOnGitHub(
    PageId page,
    int thread, {
    required bool resolved,
    required bool onGitHubAlone,
    required String pressed,
  }) {
    // Your talk in it, which goes with it.
    final note = switch (_ref.read(pageViewProvider(page)).value) {
      final view? when !onGitHubAlone => notesInGitHub(view.notes)[thread],
      _ => null,
    };
    _act(
      (page, thread),
      [
        Touch<Review>(
          reviewActs,
          page,
          makes: (review) => switch (review.github) {
            final github? => switch (github.threadOf(thread)) {
              final on? => review.withGitHub(
                github.withThread(
                  on.standingResolved(resolved, by: github.login),
                ),
              ),
              null => review,
            },
            null => review,
          },
          shows: (review) =>
              (review.github?.threadOf(thread)?.resolved ?? resolved) ==
              resolved,
        ),
        if (note != null)
          resolved
              ? resolvingNote(page, note.id, at: _now())
              : writingIn(page, note.id),
      ],
      (backend) => backend.resolveOnGitHub(
        page,
        thread,
        resolved: resolved,
        onGitHubAlone: onGitHubAlone,
      ),
      pressed: pressed,
      doing: 'while moving a thread on GitHub',
      what: thread,
    );
  }

  void _ignore(
    Project project,
    int number, {
    required bool ignored,
    required String pressed,
  }) {
    final on = _pullActsOf(project);
    _act(
      (on, number),
      [ignoringPull(on, number, ignored: ignored)],
      (backend) =>
          backend.ignorePullRequest(project.id, number, ignored: ignored),
      pressed: '$pressed #$number',
      doing: 'while ignoring a pull request',
    );
  }

  ActsOn<PullRequest> _pullActsOf(Project project) =>
      _ref.read(pullActsProvider((project.id, project.gitHub)));

  /// What Send notes on [page], or a turn of its notes [notes]' way, makes
  /// of its row and of its questions, wherever the window holds them: each
  /// of your notes, writes and answers that waits, sent. None for a review
  /// no chat holds, whose notes wait for the chat it's given to (S567), but
  /// for the turn itself.
  List<Touch<Object>> _sendingOn(PageId page, {PageNotes? notes}) {
    final row = _ref.read(agentPageProvider(page));
    if (row == null) return const [];
    final sends = row.chat != null && row.notes == PageNotes.together;
    var upTo = 0;
    final questions = <(DecisionId, int)>[];
    if (sends) {
      final waiting = _waitingOn(page);
      for (final entry in waiting.notes) {
        upTo = math.max(upTo, entryNumberOf(entry.id));
      }
      for (final (question, entries) in waiting.questions) {
        final last = entries.fold(
          0,
          (last, entry) => math.max(last, entryNumberOf(entry.id)),
        );
        if (last > 0) questions.add((question.id, last));
      }
    }
    final models = _ref.read(chatModelsProvider).values;
    return [
      if (upTo > 0 || notes != null) ...[
        // An issue's is in a list of its own, or this window's alone until
        // the server lists it there.
        if (row.kind == PageKind.issue)
          sendingPage(page, upTo, notes: notes, on: issuePageActs)
        else if (_ref
                .read(agentPagesProvider)
                .value
                ?.any((each) => each.id == page) ??
            false)
          sendingPage(page, upTo, notes: notes, on: pageActs),
        if (_holding(page)) sendingHeldPage(page, upTo, notes: notes),
      ],
      for (final (question, last) in questions) ...[
        sendingQuestion(question, last, on: decisionActs),
        if (models.any((model) => model.decisions.containsKey(question)))
          sendingQuestion(question, last, on: chatDecisionActs),
      ],
    ];
  }

  /// Your act on [on], a page, a question of none or a pull request, as
  /// [touches] make it, in the frame you press it, given to the server with
  /// [call] once the one before it there was answered. One the server
  /// refuses is taken back, and the toast says [pressed], over the server's
  /// words, while what you pressed [stands] undone, as nothing does whose
  /// first answer was lost. It says it's on its way once it waits for the
  /// server. Every failure goes to the error log, as [doing].
  void _act(
    Object? on,
    List<Touch<Object>> touches,
    Future<void> Function(Backend backend) call, {
    required String pressed,
    required String doing,
    Object? what,
    bool Function()? stands,
  }) {
    final backend = _ref.read(backendProvider);
    Future<void> send(void Function() waits) {
      Future<void> goes() =>
          sendOnce(backend.reach, () => call(backend), waits: waits);
      final before = _going[on];
      final sent = before == null ? goes() : before.then((_) => goes());
      final turn = _going[on] = sent.then<void>((_) {}, onError: (Object _) {});
      unawaited(
        turn.whenComplete(() {
          if (identical(_going[on], turn)) _going.remove(on);
        }),
      );
      return sent;
    }

    unawaited(
      _ref
          .read(actsProvider.notifier)
          .actThatWaits<void>(touches, send, what: what)
          .then(
            (_) {},
            onError: (Object error, StackTrace stack) {
              if (!_ref.mounted) return;
              if (error is Refused && (stands?.call() ?? true)) {
                _ref
                    .read(menuToastProvider.notifier)
                    .show(pressed, line: error.reason);
              }
              reportError(error, stack, doing);
            },
          ),
    );
  }

  /// Whether an act on [on] is on its way.
  bool _isGoing(Object? on) => _going.containsKey(on);

  static const _deletePressed = 'Delete';

  static String _markPressed(String what, {required bool marked}) =>
      'Mark $what ${marked ? 'reviewed' : 'not reviewed'}';

  DateTime _now() => _ref.read(clockProvider).now();

  Review? _reviewOf(PageId page) => _ref.read(reviewProvider(page)).value;

  /// Whether a chat's model holds [page].
  bool _holding(PageId page) => _ref
      .read(chatModelsProvider)
      .values
      .any((model) => model.pages.containsKey(page));
}
