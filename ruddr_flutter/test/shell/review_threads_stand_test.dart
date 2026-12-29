import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart'
    show EditableText, ScrollPosition, Scrollable, ScrollableState;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart' show CodeSide, Review;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show DraftCommentChip, GitHubThreadCard, NoteCard, NoteFold, PendingReply;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewLineRow;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show Glyph, Glyphs;
import 'package:ruddr_flutter/src/widgets/unread_dot.dart' show UnreadDot;

import '../support/code_cursor.dart' show scrollNotches;
import '../support/motion.dart' show midMotion, motionLimit, settle;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'review_notes_test.dart' show line43, line44, standsBetween;
import 'review_outdated_test.dart'
    show clickRowInThreads, line45, quotedIn, short;

// A review's threads stand open until resolved (review-threads/p1 A;
// review.md, *Threads stand open until resolved*; design page 62's code,
// state a): each not resolved stands open under its lines as a chat's
// thread that waits on you does, your note, the replies between folded
// under N more, the newest and its box; N more opens it whole where it
// stands. One resolved folds to its line, a check and your note's words
// whole, and a click opens it. The thread you're in holds the review's
// head until you leave it, and a reply keeps its dot until it shows in its
// card.

/// The picker's line 11, which your resolved note is on.
const line11 = '    final models = ref.watch(modelsProvider);';

/// Words longer than half a thread's line given the window, shorter than
/// all of it.
const longWords =
    'Does this watch rebuild the picker each time a model is picked, '
    'or only once?';

/// Your note's thread on lines 42 to 43, and on the removed line 12,
/// open in their cards.
Finder get card42 => noteCardOf(ReviewPage.note.id!);
Finder get card12 => noteCardOf(ReviewPage.removedNote.id!);

/// Your resolved note's thread on line 11, on its line; and your note's
/// on lines 42 to 43, once resolved.
Finder get line11Thread => _lineOf(ReviewPage.line11Note);
Finder get line42Thread => _lineOf(ReviewPage.note);
Finder _lineOf(PageEntry note) => inReviewCode(
  find.byWidgetPredicate(
    (widget) => widget is NoteFold && widget.note.id == note.id,
  ),
);

/// What [finder] finds in [card].
Finder inCard(Finder card, Finder finder) =>
    find.descendant(of: card, matching: finder);

/// The code's line reading [text], laid out in its view or just past its
/// foot: line 44 stands under the view's foot once the thread over it
/// opens whole, the fold of the lines above the picker's first change
/// standing over them all (A273).
Finder lineLaidOut(String text) => find.descendant(
  of: reviewCode,
  matching: find.byWidgetPredicate(
    (widget) => widget is ReviewLineRow && widget.row.line.text == text,
    skipOffstage: false,
  ),
  skipOffstage: false,
);

/// The words of each of [entries] that [card] shows, in the order it
/// draws them, top to bottom, one line each.
String wordsIn(WidgetTester tester, Finder card, List<PageEntry> entries) =>
    textsIn(tester, card, [for (final entry in entries) entry.words!]);

/// Each of [texts] that [card] shows, in the order it draws them, top to
/// bottom, one line each.
String textsIn(WidgetTester tester, Finder card, List<String> texts) {
  final shown = [
    for (final text in texts)
      if (inCard(card, find.textContaining(text)) case final found
          when found.evaluate().isNotEmpty)
        (top: tester.getTopLeft(found.first).dy, text: text),
  ]..sort((one, other) => one.top.compareTo(other.top));
  return [for (final each in shown) each.text].join('\n');
}

/// The scroll of the thread's card [card], which holds its entries.
ScrollPosition cardScrollOf(WidgetTester tester, Finder card) => tester
    .state<ScrollableState>(
      find.descendant(of: card, matching: find.byType(Scrollable)).first,
    )
    .position;

/// Takes the scroll of [card] to [at], and waits out what that moves.
Future<void> scrollCardTo(
  WidgetTester tester,
  Finder card,
  double Function(ScrollPosition scroll) at,
) async {
  final scroll = cardScrollOf(tester, card);
  scroll.jumpTo(at(scroll));
  await tester.pump();
  await letPageSettle(tester);
}

/// The words of each of [entries], one line each.
String wordsOf(List<PageEntry> entries) =>
    [for (final entry in entries) entry.words!].join('\n');

/// The notes whose cards stand open in the review's code, in its order.
String openCards(WidgetTester tester) => [
  for (final each in tester.widgetList<NoteCard>(
    inReviewCode(find.byType(NoteCard)),
  ))
    each.note.id,
].join(', ');

/// The notes the window read, by their ids.
String readsOf(FakeBackend backend) =>
    [for (final (_, note) in backend.pageReads) note].join(', ');

/// The review, its notes all sent, with [thread], the replies in the
/// threads of [unread] unread; with [review], that one.
FakeBackend sentBackend(
  List<PageEntry> thread, {
  Set<String> unread = const {},
  Review? review,
}) => ReviewPage.backend(
  row: ReviewPage.row.copyWith(sentUpTo: 9),
  review: review,
  view: AgentPageView(
    page: ReviewPage.id,
    version: 0,
    file: '',
    thread: thread,
    unread: unread,
  ),
);

/// Has [note]'s agent draft [words] for GitHub in its thread, as
/// `ruddr review draft` does, and the server's view mark it as words you
/// haven't read (S258).
void agentDrafts(FakeBackend backend, String note, String words) {
  backend.draftInPageNote(ReviewPage.id, note, words);
  final view = backend.pageViewOf(ReviewPage.id)!;
  backend.tellPage(
    ReviewPage.id,
    AgentPageView(
      page: view.page,
      version: view.version,
      file: view.file,
      thread: view.thread,
      unread: {...view.unread, note},
    ),
  );
}

/// The third commit, after which your note's thread on lines 42 to 43
/// stands on line 44.
Review movedTo44() => ReviewPage.atThird(
  places: {'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head)},
);

/// Your note's thread on lines 42 to 43, its whole exchange.
final exchange = [
  ReviewPage.note,
  ReviewPage.reply,
  ReviewPage.write,
  ReviewPage.answer,
];

void main() {
  readsSemantics();

  group(
    'Given the review given the window, your note on lines 42 to 43 answered twice by its agent, your note on the removed line 12, and your note on line 11, resolved,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend([
          ReviewPage.note,
          ReviewPage.reply,
          ReviewPage.removedNote,
          ReviewPage.line11Note,
          ReviewPage.write,
          ReviewPage.answer,
          ReviewPage.line11Resolved,
        ]),
      );

      testWidgets(
        'when it opens, '
        'then the thread on lines 42 to 43 stands open between line 43 and line 44, your note and its answer shown, 2 more between them, and its box.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card42,
                above: line43,
                below: line44,
              ),
              words: wordsIn(tester, card42, exchange),
              more: inCard(card42, find.text('2 more')).evaluate().length,
              box: inCard(
                card42,
                find.text('Write a note for Design pages'),
              ).evaluate().length,
            ),
            (
              between: true,
              words: wordsOf([ReviewPage.note, ReviewPage.answer]),
              more: 1,
              box: 1,
            ),
          );
        },
      );

      testWidgets(
        'when it opens, '
        'then the thread on line 12 stands open too, your note and its box.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              words: wordsIn(tester, card12, [ReviewPage.removedNote]),
              box: inCard(
                card12,
                find.text('Write a note for Design pages'),
              ).evaluate().length,
            ),
            (words: ReviewPage.removedNote.words!, box: 1),
          );
        },
      );

      testWidgets(
        'when it opens, '
        'then the thread on line 11 stands on its line under it, with a check, your note and Resolved.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              under:
                  tester.getRect(codeLine(line11)).bottom <=
                  tester.getTopLeft(line11Thread).dy,
              check: inCard(
                line11Thread,
                find.byWidgetPredicate(
                  (widget) => widget is Glyph && widget.data == Glyphs.check,
                ),
              ).evaluate().length,
              words: inCard(
                line11Thread,
                find.text(ReviewPage.line11Note.words!),
              ).evaluate().length,
              resolved: inCard(
                line11Thread,
                find.text('Resolved'),
              ).evaluate().length,
            ),
            (under: true, check: 1, words: 1, resolved: 1),
          );
        },
      );

      testWidgets(
        'when 2 more is clicked, '
        'then its thread shows whole in place, between line 43 and line 44.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inCard(card42, find.text('2 more')));
          await letPageSettle(tester);

          expect(
            (
              between:
                  tester.getRect(codeLine(line43)).bottom <=
                      tester.getTopLeft(card42).dy &&
                  tester.getBottomLeft(card42).dy <=
                      tester.getTopLeft(lineLaidOut(line44)).dy,
              words: wordsIn(tester, card42, exchange),
              more: inCard(card42, find.text('2 more')).evaluate().length,
            ),
            (between: true, words: wordsOf(exchange), more: 0),
          );
        },
      );

      testWidgets(
        'when 2 more is clicked, '
        'then line 44 glides down as its thread opens whole, within the motion limit.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final before = tester.getTopLeft(lineLaidOut(line44)).dy;

          await tester.tap(inCard(card42, find.text('2 more')));
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(lineLaidOut(line44)).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(lineLaidOut(line44)).dy;
          await letPageSettle(tester);
          final settled = tester.getTopLeft(lineLaidOut(line44)).dy;

          expect(
            (midway: before < midway && midway < settled, atLimit: atLimit),
            (midway: true, atLimit: settled),
          );
        },
      );

      testWidgets(
        'when 2 more is clicked, and Escape then pressed, '
        'then its thread stands folded under 2 more again, between line 43 and line 44.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inCard(card42, find.text('2 more')));
          await letPageSettle(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card42,
                above: line43,
                below: line44,
              ),
              words: wordsIn(tester, card42, exchange),
              more: inCard(card42, find.text('2 more')).evaluate().length,
            ),
            (
              between: true,
              words: wordsOf([ReviewPage.note, ReviewPage.answer]),
              more: 1,
            ),
          );
        },
      );

      testWidgets(
        'when 2 more is clicked, and Escape then pressed, '
        'then line 44 glides back up as it folds under 2 more, within the motion limit.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inCard(card42, find.text('2 more')));
          await letPageSettle(tester);
          final before = tester.getTopLeft(lineLaidOut(line44)).dy;

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(lineLaidOut(line44)).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(lineLaidOut(line44)).dy;
          await letPageSettle(tester);
          final settled = tester.getTopLeft(lineLaidOut(line44)).dy;

          expect(
            (midway: settled < midway && midway < before, atLimit: atLimit),
            (midway: true, atLimit: settled),
          );
        },
      );

      testWidgets(
        'when its card is clicked and Resolve on it, '
        'then line 44 glides up as it folds to its line, within the motion limit.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inCard(card42, find.text(ReviewPage.answer.words!)));
          await letPageSettle(tester);
          final before = tester.getTopLeft(codeLine(line44)).dy;

          await tester.tap(inCard(card42, find.bySemanticsLabel('Resolve')));
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(codeLine(line44)).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(codeLine(line44)).dy;
          await letPageSettle(tester);
          final settled = tester.getTopLeft(codeLine(line44)).dy;

          expect(
            (
              midway: settled < midway && midway < before,
              atLimit: atLimit,
              line: line42Thread.evaluate().length,
            ),
            (midway: true, atLimit: settled, line: 1),
          );
        },
      );

      testWidgets('when its answer is clicked, '
          'then its thread stands as it stood, folded under 2 more.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final stood = tester.getRect(card42);

        await tester.tap(inCard(card42, find.text(ReviewPage.answer.words!)));
        await letPageSettle(tester);

        expect(
          (
            rect: tester.getRect(card42),
            more: inCard(card42, find.text('2 more')).evaluate().length,
          ),
          (rect: stood, more: 1),
        );
      });

      testWidgets(
        'when the thread on line 11 is clicked, '
        'then its card opens under line 11, with your note, in place of its line.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(line11Thread);
          await letPageSettle(tester);

          final card11 = noteCardOf(ReviewPage.line11Note.id!);
          expect(
            (
              under:
                  tester.getRect(codeLine(line11)).bottom <=
                  tester.getTopLeft(card11).dy,
              words: wordsIn(tester, card11, [ReviewPage.line11Note]),
              line: line11Thread.evaluate().length,
            ),
            (under: true, words: ReviewPage.line11Note.words!, line: 0),
          );
        },
      );

      testWidgets('when the thread on line 11 is clicked, '
          'then its box says that writing there reopens the note (L729).', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(line11Thread);
        await letPageSettle(tester);

        expect(
          inCard(
            noteCardOf(ReviewPage.line11Note.id!),
            find.text('Write to reopen it'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when the thread on line 11 is clicked, and its head then, '
        'then it folds back to its line, the threads not resolved standing open.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(line11Thread);
          await letPageSettle(tester);

          await tester.tap(
            inCard(
              noteCardOf(ReviewPage.line11Note.id!),
              find.textContaining('picker.dart 11'),
            ),
          );
          await letPageSettle(tester);

          expect(
            (line: line11Thread.evaluate().length, cards: openCards(tester)),
            (line: 1, cards: 'n4, n1'),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, and your note on line 11, resolved, its words longer than half its line,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 9),
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: ReviewPage.line11Note.at,
              id: 'n5',
              note: 'n5',
              words: longWords,
              path: ReviewPage.line11Note.path,
              text: ReviewPage.line11Note.text,
              address: ReviewPage.second,
            ),
            ReviewPage.line11Resolved,
          ]),
        ),
      );

      testWidgets('when it opens, '
          'then its line shows your note whole, never cut.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          tester
              .renderObject<RenderParagraph>(
                inCard(line11Thread, find.text(longWords)),
              )
              .didExceedMaxLines,
          isFalse,
        );
      });
    },
  );

  group(
    'Given the review given the window, your note on lines 42 to 43 answered twice by its agent, your note on the removed line 12, and your note on line 11, resolved, its answer clicked,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend([
          ReviewPage.note,
          ReviewPage.reply,
          ReviewPage.removedNote,
          ReviewPage.line11Note,
          ReviewPage.write,
          ReviewPage.answer,
          ReviewPage.line11Resolved,
        ]),
      );

      Future<void> startInIt(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(inCard(card42, find.text(ReviewPage.answer.words!)));
        await letPageSettle(tester);
      }

      testWidgets(
        "when an agent's third commit moves it to line 44, "
        'then its card stands between line 43 and line 44, a commit waiting.',
        (tester) async {
          await startInIt(tester);

          backend.tellReview(movedTo44());
          await settle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card42,
                above: line43,
                below: line44,
              ),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when an agent's third commit moves it to line 44, and Escape is then pressed, "
        'then the commit goes in, its thread standing open between line 44 and line 45, the one on line 12 open too.',
        (tester) async {
          await startInIt(tester);
          backend.tellReview(movedTo44());
          await settle(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            (
              between:
                  tester.getRect(codeLine(line44)).bottom <=
                      tester.getTopLeft(card42).dy &&
                  tester.getBottomLeft(card42).dy <=
                      tester.getTopLeft(line45).dy,
              waits: commitWaits.evaluate().length,
              line12: wordsIn(tester, card12, [ReviewPage.removedNote]),
            ),
            (between: true, waits: 0, line12: ReviewPage.removedNote.words!),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, your note on lines 42 to 43 answered twice by its agent, neither answer read, your note on the removed line 12, and your note on line 11, resolved,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          [
            ReviewPage.note,
            ReviewPage.reply,
            ReviewPage.removedNote,
            ReviewPage.line11Note,
            ReviewPage.answer,
            ReviewPage.line11Resolved,
          ],
          unread: {ReviewPage.note.id!},
        ),
      );

      testWidgets(
        'when it opens, '
        'then its answer shows with its dot, and nothing is read, its first reply folded under 1 more.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              dots: inCard(card42, find.byType(UnreadDot)).evaluate().length,
              reads: readsOf(backend),
            ),
            (dots: 1, reads: ''),
          );
        },
      );

      testWidgets('when 1 more is clicked, '
          'then its replies are read, each keeping its dot in its card.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(inCard(card42, find.text('1 more')));
        await letPageSettle(tester);

        expect(
          (
            dots: inCard(card42, find.byType(UnreadDot)).evaluate().length,
            reads: readsOf(backend),
          ),
          (dots: 2, reads: ReviewPage.note.id!),
        );
      });
    },
  );

  group(
    "Given the review docked beside its chat, and your note on lines 42 to 43 with its agent's reply, unread,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          [ReviewPage.note, ReviewPage.reply],
          unread: {ReviewPage.note.id!},
        ),
      );

      testWidgets(
        'when it opens, '
        'then its reply is read as it shows in its card, keeping its dot there.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewDocked(tester);

          expect(
            (
              dots: inCard(card42, find.byType(UnreadDot)).evaluate().length,
              reads: readsOf(backend),
            ),
            (dots: 1, reads: ReviewPage.note.id!),
          );
        },
      );
    },
  );

  group(
    "Given the review given a window 480 tall, your notes on the picker's lines 13 to 24 and on its line 20, among the lines folded between its changes, each answered by its agent, neither read,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13),
              id: 'n1',
              note: 'n1',
              words: 'Could we keep this together?',
              path: '${ReviewPage.picker}:13-24',
              text: ReviewPage.pickerAtHead.sublist(12, 24).join('\n'),
              address: ReviewPage.second,
            ),
            PageEntry(
              kind: PageEntryKind.reply,
              at: DateTime(2026, 11, 6, 14),
              id: 'n2',
              note: 'n1',
              words: 'Yes, the next patch keeps it together.',
            ),
            ReviewPage.foldedNote,
            PageEntry(
              kind: PageEntryKind.reply,
              at: DateTime(2026, 11, 6, 14, 1),
              id: 'n4',
              note: 'n3',
              words: 'The picker still uses it.',
            ),
          ],
          unread: {'n1', 'n3'},
        ),
      );

      testWidgets(
        'when it opens, '
        "then the first's replies are read, and none of the second's, its card built past the view's foot.",
        (tester) async {
          await startWithReview(tester, backend, size: short);

          await openReviewExpanded(tester);

          // Built under the view's foot, wholly past it since the fold
          // above the picker's first change stands over it (A273).
          final second = find.descendant(
            of: reviewCode,
            matching: find.byWidgetPredicate(
              (widget) => widget is NoteCard && widget.note.id == 'n3',
              skipOffstage: false,
            ),
            skipOffstage: false,
          );
          expect(
            (
              reads: readsOf(backend),
              built: second.evaluate().length,
              past:
                  tester.getTopLeft(second).dy >=
                  tester.getRect(reviewCode).bottom -
                      tester.getSize(second).height / 2,
            ),
            (reads: 'n1', built: 1, past: true),
          );
        },
      );

      testWidgets('when it opens and the code scrolls down to the second, '
          "then the second's replies are read too.", (tester) async {
        await startWithReview(tester, backend, size: short);
        await openReviewExpanded(tester);

        await scrollNotches(tester, tester.getCenter(reviewCode), 10);

        expect(readsOf(backend), 'n1, n3');
      });
    },
  );

  group(
    "Given the review given the window, your note on the picker's line 12 as its first commit wrote it, which the second changed since, its agent's reply, your words and its answer,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend(
          [
            ReviewPage.changedNote,
            ReviewPage.reply,
            ReviewPage.write,
            ReviewPage.answer,
          ],
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          ),
        ),
      );

      testWidgets(
        "when its pile at the picker's foot is clicked, "
        'then its thread stands open in it, its lines as they were, then your note and its answer, 2 more between them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await takeCodeToFoot(tester);

          await tester.tap(
            inReviewCode(
              find.text('1 outdated thread: its lines have changed'),
            ),
          );
          await letPageSettle(tester);

          final card = noteCardOf('n1');
          expect(
            (
              quoted: quotedIn(tester, card).isNotEmpty,
              words: wordsIn(tester, card, [
                ReviewPage.changedNote,
                ReviewPage.reply,
                ReviewPage.write,
                ReviewPage.answer,
              ]),
              more: inCard(card, find.text('2 more')).evaluate().length,
            ),
            (
              quoted: true,
              words: wordsOf([ReviewPage.changedNote, ReviewPage.answer]),
              more: 1,
            ),
          );
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, your question in tvaldez's thread on GitHub on the picker's lines 42 to 43, its agent's answer, and the reply it drafted there,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: 'Why return before keeping it?',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
            PageEntry(
              kind: PageEntryKind.reply,
              at: DateTime(2026, 11, 23, 11, 2),
              id: 'n5',
              note: 'n4',
              words: 'So that a second pick of the same model keeps nothing.',
            ),
            PageEntry(
              kind: PageEntryKind.draft,
              at: DateTime(2026, 11, 23, 11, 4),
              id: 'n6',
              note: 'n4',
              words: 'It returns so that a second pick keeps nothing.',
            ),
          ],
        ),
      );

      testWidgets(
        'when it opens, '
        "then the thread stands open, tvaldez's comment, then the draft, Pending under it, then 1 more, then its agent's answer (gh-reply/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewOnFile(tester, 'picker.dart');

          final card = inReviewCode(find.byType(GitHubThreadCard));
          expect(
            (
              texts: textsIn(tester, card, [
                PullReview.thread.comments.single.body,
                'Why return before keeping it?',
                'So that a second pick of the same model keeps nothing.',
                'It returns so that a second pick keeps nothing.',
              ]),
              more: inCard(card, find.text('1 more')).evaluate().length,
            ),
            (
              texts: [
                PullReview.thread.comments.single.body,
                'It returns so that a second pick keeps nothing.',
                'So that a second pick of the same model keeps nothing.',
              ].join('\n'),
              more: 1,
            ),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, your note on lines 42 to 43 in words longer than its card holds, and its agent's reply, read, its thread opened from its row in Threads, then left with Escape,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = sentBackend([
          PageEntry(
            kind: PageEntryKind.note,
            at: ReviewPage.note.at,
            id: 'n1',
            note: 'n1',
            words: List.filled(
              80,
              'The picker keeps the model you pick until you pick another.',
            ).join(' '),
            path: ReviewPage.note.path,
            text: ReviewPage.note.text,
            address: ReviewPage.note.address,
          ),
          ReviewPage.reply,
          PageEntry(
            kind: PageEntryKind.read,
            at: DateTime(2026, 11, 6, 13, 56),
            note: 'n1',
            upTo: 2,
          ),
        ]),
      );

      Future<void> standOutOfIt(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await clickRowInThreads(tester, 'Lines 42–43  picker.dart');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);
      }

      testWidgets(
        "when its card is scrolled to its start, and its agent's next reply comes, "
        'then none of its thread is read, the reply under what its card shows.',
        (tester) async {
          await standOutOfIt(tester);

          await scrollCardTo(tester, card42, (scroll) => 0);
          backend.replyInPageNote(ReviewPage.id, 'n1', 'Kept once, in v2.');
          await letPageSettle(tester);

          final shows = tester.getRect(
            find
                .descendant(of: card42, matching: find.byType(Scrollable))
                .first,
          );
          expect(
            (
              reads: readsOf(backend),
              under:
                  tester
                      .getTopLeft(
                        inCard(card42, find.text('Kept once, in v2.')),
                      )
                      .dy >=
                  shows.bottom,
            ),
            (reads: '', under: true),
          );
        },
      );

      testWidgets(
        "when its card is scrolled to its start, its agent's next reply comes, and its card is scrolled back to its foot, "
        "then your note's thread is read.",
        (tester) async {
          await standOutOfIt(tester);
          await scrollCardTo(tester, card42, (scroll) => 0);
          backend.replyInPageNote(ReviewPage.id, 'n1', 'Kept once, in v2.');
          await letPageSettle(tester);

          await scrollCardTo(
            tester,
            card42,
            (scroll) => scroll.maxScrollExtent,
          );

          expect(readsOf(backend), ReviewPage.note.id!);
        },
      );
    },
  );

  group(
    "Given the review given the window, and your note on lines 42 to 43 with its agent's reply, read,",
    () {
      late FakeBackend backend;

      setUp(() => backend = sentBackend([ReviewPage.note, ReviewPage.reply]));

      testWidgets('when its box is clicked, and Escape then pressed, '
          'then its box no longer has your cursor, you out of its thread.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(
          inCard(card42, find.text('Write a note for Design pages')),
        );
        await letPageSettle(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          (
            cursor: tester
                .widget<EditableText>(inCard(card42, find.byType(EditableText)))
                .focusNode
                .hasFocus,
            inIt: inThreadOf(tester, ReviewPage.note.id!),
          ),
          (cursor: false, inIt: false),
        );
      });
    },
  );

  group(
    "Given PR #212's review given the window, and your question in tvaldez's thread on GitHub on the picker's lines 42 to 43, in words longer than its card holds,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: List.filled(
                80,
                'Why return before keeping the model you picked?',
              ).join(' '),
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
          ],
        ),
      );

      testWidgets(
        "when its card is scrolled to its foot, and its agent drafts a comment there, which the server marks as words you haven't read, "
        "then none of its thread is read, the draft above what its card shows, under tvaldez's comment (gh-reply/p1 A).",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          final card = inReviewCode(find.byType(GitHubThreadCard));

          await scrollCardTo(tester, card, (scroll) => scroll.maxScrollExtent);
          agentDrafts(
            backend,
            'n4',
            'It returns so that a second pick keeps nothing.',
          );
          await letPageSettle(tester);

          final shows = tester.getRect(
            find.descendant(of: card, matching: find.byType(Scrollable)).first,
          );
          expect(
            (
              reads: readsOf(backend),
              above:
                  tester
                      .getBottomLeft(inCard(card, find.byType(PendingReply)))
                      .dy <=
                  shows.top,
            ),
            (reads: '', above: true),
          );
        },
      );

      testWidgets(
        "when its card is scrolled to its foot, its agent drafts a comment there, which the server marks as words you haven't read, and its card is scrolled back to its start, "
        'then its thread is read (gh-reply/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          final card = inReviewCode(find.byType(GitHubThreadCard));
          await scrollCardTo(tester, card, (scroll) => scroll.maxScrollExtent);
          agentDrafts(
            backend,
            'n4',
            'It returns so that a second pick keeps nothing.',
          );
          await letPageSettle(tester);

          await scrollCardTo(tester, card, (scroll) => 0);

          expect(readsOf(backend), 'n4');
        },
      );

      testWidgets(
        "when its card is scrolled to its foot, its agent drafts a comment there and then another in its place, each marked as words you haven't read, and its card is scrolled back to its start, "
        'then its thread is read (gh-reply/p1 A).',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');
          final card = inReviewCode(find.byType(GitHubThreadCard));
          await scrollCardTo(tester, card, (scroll) => scroll.maxScrollExtent);
          agentDrafts(
            backend,
            'n4',
            'It returns so that a second pick keeps nothing.',
          );
          await letPageSettle(tester);
          agentDrafts(
            backend,
            'n4',
            'It returns so that picking the same model again keeps nothing.',
          );
          await letPageSettle(tester);

          await scrollCardTo(tester, card, (scroll) => 0);

          expect(readsOf(backend), 'n4');
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, your note on the picker's lines 42 to 43, and its agent's reply,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(
          thread: [ReviewPage.note, ReviewPage.reply],
        ),
      );

      testWidgets(
        "when its card's box is clicked, its box empty, and Draft comment in the foot that opens under it, "
        "then its card shows your note, its agent's reply, then that you asked for a draft.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewOnFile(tester, 'picker.dart');

          await tester.tap(inCard(card42, find.byType(EditableText)));
          await letFootOpen(tester);
          await tester.tap(inCard(card42, find.text(DraftCommentChip.label)));
          await letPageSettle(tester);

          expect(
            textsIn(tester, card42, [
              ReviewPage.note.words!,
              ReviewPage.reply.words!,
              'You asked for a draft',
            ]),
            [
              ReviewPage.note.words!,
              ReviewPage.reply.words!,
              'You asked for a draft',
            ].join('\n'),
          );
        },
      );
    },
  );
}
