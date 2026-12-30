import 'dart:ui' show SemanticsAction;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard, NoteFold;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewCode;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart' show Palette;

import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show eachFrame, midMotion, motionLimit, settle;
import '../support/calls.dart' show containerOf;
import '../support/pages.dart';
import '../support/review_details.dart' show groundsAsFramesPass;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import 'page_one_margin_test.dart' show groundOf;
import 'review_fold_test.dart' show theFold;
import 'review_notes_test.dart'
    show ctrlClick, line42, line43, line44, newNote, noteBackend, standsBetween;

// A review's threads inline (review.md, *Threads inline*; round 4's p1 B;
// A151): each under the lines it's on, standing open while not resolved
// (review-threads/p1 A, A235), a resolved one folded to its line, which
// you open there, the code below gliding down, its lines ringed, folding
// back on Escape or a click on its head; one whose lines a fold hides,
// under the fold. The list's Threads holds them all by where they stand.

/// The picker's line 13, one its first change put in.
const line13 = '    return ModelList(models, picked: picked);';

/// A window 1600 tall, which shows the picker's lines 13 to 42 at once, the
/// unchanged lines between them open.
const tall = Size(1280, 1600);

/// The thread inline folded, and open, in the review's code.
Finder get folded => inReviewCode(find.byType(NoteFold));
Finder get card => inReviewCode(find.byType(NoteCard));

/// Where [finder] stands in the code.
Rect rectOf(WidgetTester tester, Finder finder) => tester.getRect(finder);

/// Clicks the folded thread, and waits out what it moves.
Future<void> openFolded(WidgetTester tester) async {
  await tester.tap(folded);
  await letPageSettle(tester);
}

/// Your resolve of your note on lines 42 to 43, after its agent's reply.
final _resolved = PageEntry(
  kind: PageEntryKind.resolve,
  at: DateTime(2026, 11, 6, 14, 5),
  note: 'n1',
  upTo: 2,
  byYou: true,
);

void main() {
  readsSemantics();

  group(
    "Given the review given the window, your note on lines 42 to 43 and its agent's reply, resolved,",
    () {
      late FakeBackend backend;

      setUp(() => backend = noteBackend(thread: [ReviewPage.reply, _resolved]));

      testWidgets('when it opens, '
          'then its thread stands folded between line 43 and line 44.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          (
            cards: card.evaluate().length,
            between: standsBetween(
              tester,
              folded,
              above: line43,
              below: line44,
            ),
          ),
          (cards: 0, between: true),
        );
      });

      testWidgets('when its folded line is clicked, '
          'then its card opens between line 43 and line 44.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openFolded(tester);

        expect(
          (
            folded: folded.evaluate().length,
            between: standsBetween(tester, card, above: line43, below: line44),
          ),
          (folded: 0, between: true),
        );
      });

      testWidgets('when its folded line is clicked, '
          'then line 44 moves down past the line it folded to.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final foldedFoot = rectOf(tester, folded).bottom;

        await openFolded(tester);

        expect(rectOf(tester, codeLine(line44)).top, greaterThan(foldedFoot));
      });

      testWidgets(
        'when its folded line is clicked, '
        'then line 44 glides down as its card opens, within the motion limit.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final before = rectOf(tester, codeLine(line44)).top;

          await tester.tap(folded);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = rectOf(tester, codeLine(line44)).top;
          await tester.pump(motionLimit - midMotion);
          final atLimit = rectOf(tester, codeLine(line44)).top;
          await letPageSettle(tester);
          final settled = rectOf(tester, codeLine(line44)).top;

          expect(
            (midway: before < midway && midway < settled, atLimit: atLimit),
            (midway: true, atLimit: settled),
          );
        },
      );

      testWidgets('when its folded line is clicked, '
          'then lines 42 and 43 are ringed.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openFolded(tester);

        expect(ringedLines(tester), [42, 43]);
      });

      testWidgets('when its folded line is clicked, '
          'then the reply shows in its card.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await openFolded(tester);

        expect(
          find.descendant(
            of: card,
            matching: find.textContaining(ReviewPage.reply.words!),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when its card is open and Escape is pressed, '
          'then it folds back between line 43 and line 44.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openFolded(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(
          (
            cards: card.evaluate().length,
            between: standsBetween(
              tester,
              folded,
              above: line43,
              below: line44,
            ),
          ),
          (cards: 0, between: true),
        );
      });

      testWidgets('when its card is open and Escape is pressed, '
          'then line 44 glides back up as it folds, within the motion limit.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openFolded(tester);
        final before = rectOf(tester, codeLine(line44)).top;

        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await tester.pump();
        await tester.pump(midMotion);
        final midway = rectOf(tester, codeLine(line44)).top;
        await tester.pump(motionLimit - midMotion);
        final atLimit = rectOf(tester, codeLine(line44)).top;
        await letPageSettle(tester);
        final settled = rectOf(tester, codeLine(line44)).top;

        expect(
          (midway: settled < midway && midway < before, atLimit: atLimit),
          (midway: true, atLimit: settled),
        );
      });

      testWidgets('when its card is open and its head is clicked, '
          'then it folds back between line 43 and line 44.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openFolded(tester);

        await tester.tap(
          find.descendant(of: card, matching: find.byType(CardOn)),
        );
        await letPageSettle(tester);

        expect(
          (
            cards: card.evaluate().length,
            between: standsBetween(
              tester,
              folded,
              above: line43,
              below: line44,
            ),
          ),
          (cards: 0, between: true),
        );
      });

      testWidgets('when its card is open and its reply is clicked, '
          'then its card stays open.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openFolded(tester);

        await tester.tap(
          find.descendant(
            of: card,
            matching: find.textContaining(ReviewPage.reply.words!),
          ),
        );
        await letPageSettle(tester);

        expect(
          (cards: card.evaluate().length, folded: folded.evaluate().length),
          (cards: 1, folded: 0),
        );
      });

      testWidgets(
        'when its card is open and line 42 is clicked with Ctrl held, '
        'then a new note opens on line 42.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await openFolded(tester);

          await ctrlClick(tester, line42);

          expect(
            find.descendant(
              of: newNote,
              matching: find.text('On “picker.dart 42”'),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given the review given the window, your notes on lines 42 to 43 and on line 44,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 58),
              id: 'n6',
              note: 'n6',
              words: 'Keep it here?',
              path: '${ReviewPage.picker}:44',
              text: line44,
              address: ReviewPage.second,
            ),
          ]),
        ),
      );

      testWidgets(
        "when line 42 to 43's thread is clicked and the pointer rests on line 44's, "
        'then lines 42, 43 and 44 are ringed.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(
            inReviewCode(
              find.bySemanticsLabel(RegExp('^Your note on picker.dart 42–43')),
            ),
          );
          await letPageSettle(tester);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          await mouse.addPointer(location: Offset.zero);
          addTearDown(mouse.removePointer);

          await mouse.moveTo(
            tester.getCenter(
              inReviewCode(
                find.bySemanticsLabel(RegExp('^Your note on picker.dart 44')),
              ),
            ),
          );
          await letPageSettle(tester);

          expect(ringedLines(tester), [42, 43, 44]);
        },
      );
    },
  );

  group(
    'Given the review given the window, your note on lines 42 to 43 reading “Keep **this call**.”,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: ReviewPage.note.at,
              id: 'n1',
              note: 'n1',
              words: 'Keep **this call**.',
              path: ReviewPage.note.path,
              text: ReviewPage.note.text,
              address: ReviewPage.note.address,
            ),
          ]),
        ),
      );

      testWidgets('when Threads is clicked in its list, '
          'then its row reads “Keep this call.”, without its marks.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(threadsKey);
        await letPageSettle(tester);

        expect(inReviewList(find.text('Keep this call.')), findsOneWidget);
      });
    },
  );

  group(
    "Given the review of the long list given the window, and your note on the long list's lines 40 to 110,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = LongReview.backend(
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime(2026, 11, 6, 13, 50),
              id: 'n1',
              note: 'n1',
              words: 'Split the list?',
              path: '${LongReview.longList}:40-110',
              text: [
                for (var n = 40; n <= 110; n++) LongReview.listLine(n),
              ].join('\n'),
              address: ReviewPage.second,
            ),
          ]),
        ),
      );

      testWidgets(
        'when the long list is shown, and Threads and the row of lines 40 to 110 are clicked in its list, '
        "then its card opens inside the code's pane.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('long_list.dart')));
          await letPageSettle(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);

          await tester.tap(
            inReviewList(findWords('Lines 40–110  long_list.dart')),
          );
          await letPageSettle(tester);

          expect(
            tester
                .getRect(reviewCode)
                .contains(tester.getTopLeft(card) + const Offset(1, 1)),
            isTrue,
          );
        },
      );

      testWidgets(
        'when the picker is shown, and Threads and the row of lines 40 to 110 are clicked in its list, '
        "then the long list shows, its card inside the code's pane.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('picker.dart')));
          await letPageSettle(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);

          await tester.tap(
            inReviewList(findWords('Lines 40–110  long_list.dart')),
          );
          await settle(tester);

          expect(
            tester
                .getRect(reviewCode)
                .contains(tester.getTopLeft(card) + const Offset(1, 1)),
            isTrue,
          );
        },
      );

      testWidgets(
        'when the picker is shown, and Threads and the row of lines 40 to 110 are clicked in its list, '
        "then the long list's code jumps short of its card and glides the rest, no further than motion.md's last stretch.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(inReviewList(find.text('picker.dart')));
          await letPageSettle(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);
          final longList = inReview(
            find.byWidgetPredicate(
              (widget) =>
                  widget is ReviewCode &&
                  widget.layout.rows.firstOrNull?.file.path ==
                      LongReview.longList,
            ),
          );
          double scrolled() => longList.evaluate().isEmpty
              ? 0
              : tester.widget<ReviewCode>(longList).scroll.offset;

          await tester.tap(
            inReviewList(findWords('Lines 40–110  long_list.dart')),
          );
          final offsets = await eachFrame(tester, motionLimit, scrolled);
          await settle(tester);
          final rest = scrolled();

          final jumped = offsets.firstWhere((offset) => offset > 0);
          expect(
            (
              jumped: jumped > Motion.landingGlide,
              glided: rest - jumped > 0 && rest - jumped <= Motion.landingGlide,
            ),
            (jumped: true, glided: true),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, your notes on lines 42 to 43 and on the removed line 12,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note, ReviewPage.removedNote]),
        ),
      );

      testWidgets(
        "when line 12's thread is clicked, and line 42 to 43's after it, "
        "then both stand open, you in the second's alone.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          final onLine12 = inReviewCode(
            find.bySemanticsLabel(RegExp('^Your note on picker.dart 12')),
          );
          final onLines42 = inReviewCode(
            find.bySemanticsLabel(RegExp('^Your note on picker.dart 42–43')),
          );
          await tester.tap(onLine12);
          await letPageSettle(tester);

          await tester.tap(onLines42);
          await letPageSettle(tester);

          expect(
            [
              for (final each in tester.widgetList<NoteCard>(card))
                '${each.thread.note?.id}${each.focused ? ' in' : ''}',
            ].join(', '),
            'n4, n1 in',
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, your notes on lines 42 to 43 and on the removed line 12 standing open, neither entered, and your note on line 11 resolved,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.removedNote,
            ReviewPage.line11Note,
            ReviewPage.line11Resolved,
          ]),
        ),
      );

      testWidgets(
        'when it opens, '
        'then the removed line 12 and lines 42 and 43 are ringed, and line 11 is not.',
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(ringedLines(tester), [12, 42, 43]);
        },
      );

      testWidgets('when it opens, '
          "then both standing cards are raised in the theme's shadow.", (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        final shadow = Palette.of(tester.element(noteCardOf('n1'))).shadow2;
        expect(
          [
            groundOf(tester, noteCardOf('n4')).boxShadow,
            groundOf(tester, noteCardOf('n1')).boxShadow,
          ],
          [shadow, shadow],
        );
      });

      testWidgets('when line 42 is clicked, '
          'then you are in its thread.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(codeLine(line42));
        await letPageSettle(tester);

        expect(inThreadOf(tester, 'n1'), isTrue);
      });
    },
  );

  testWidgets(
    'Given the review given the window, your notes on lines 42 to 43 and on line 43 standing open, and the first then resolved on your phone, '
    'when a screen reader presses line 43, '
    "then you are in the thread that still stands, line 43's own (A629).",
    (tester) async {
      final onLine43 = PageEntry(
        kind: PageEntryKind.note,
        at: DateTime(2026, 11, 6, 13, 58),
        id: 'n6',
        note: 'n6',
        words: 'Keep it here?',
        path: '${ReviewPage.picker}:43',
        text: line43,
        address: ReviewPage.second,
      );
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.note, onLine43]),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      backend.tellPage(
        ReviewPage.id,
        ReviewPage.viewOf([ReviewPage.note, onLine43, _resolved]),
      );
      await letPageSettle(tester);
      final before = inThreadOf(tester, 'n6');

      final line = tester.getSemantics(codeLine(line43));
      line.owner!.performAction(line.id, SemanticsAction.tap);
      await letPageSettle(tester);

      expect((before, inThreadOf(tester, 'n6')), (false, true));
    },
  );

  group(
    "Given the review given the window, your note on line 20, among the lines folded between the picker's changes,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.foldedNote]),
        ),
      );

      testWidgets('when it opens, '
          'then its thread stands open under the fold.', (tester) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          rectOf(tester, theFold).bottom <= rectOf(tester, card).top,
          isTrue,
        );
      });
    },
  );

  group(
    "Given the review given the window, its notes all sent, your note on lines 42 to 43 with its agent's reply, your note on the removed line 12 with none, and your note on line 20 resolved,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 9),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.reply,
            ReviewPage.removedNote,
            ReviewPage.foldedNote,
            PageEntry(
              kind: PageEntryKind.resolve,
              at: DateTime(2026, 11, 6, 14, 5),
              note: 'n3',
              upTo: 3,
            ),
          ]),
        ),
      );

      testWidgets('when Threads is clicked in its list, '
          'then it lists line 42 to 43 waiting on you, line 12 answered, '
          'and Resolved folded, newest first.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(threadsKey);
        await letPageSettle(tester);

        expect(reviewListed(tester).skip(4), [
          'WAITING ON YOU',
          '1',
          'Lines 42–43  picker.dart',
          '${ReviewPage.note.words} ${ReviewPage.reply.words}',
          '1 reply',
          'ANSWERED',
          '1',
          'Line 12  picker.dart',
          ReviewPage.removedNote.words,
          'RESOLVED',
          '1',
          'newest first',
        ]);
      });

      testWidgets('when it opens, '
          'then its Threads key counts the one waiting on you.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          tester.widget<Text>(threadsKey).textSpan!.toPlainText(),
          'Threads 1',
        );
      });

      testWidgets(
        'when Threads is clicked in its list and the row of lines 42 to 43 is clicked, '
        'then its card stands between line 43 and line 44, you in its thread.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);

          await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
          await letPageSettle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                noteCardOf('n1'),
                above: line43,
                below: line44,
              ),
              inIt: inThreadOf(tester, 'n1'),
            ),
            (between: true, inIt: true),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window going together, your note on lines 42 to 43 sent, its agent's reply, and your answer to it not sent yet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(sentUpTo: 2),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.reply,
            PageEntry(
              kind: PageEntryKind.write,
              at: DateTime(2026, 11, 6, 14, 1),
              id: 'n5',
              note: 'n1',
              words: 'Then keep it.',
            ),
          ]),
        ),
      );

      testWidgets('when it opens, '
          'then its card says your answer waits, and the bar has Send notes.', (
        tester,
      ) async {
        await startWithReview(tester, backend);

        await openReviewExpanded(tester);

        expect(
          (
            waits: find
                .descendant(
                  of: card,
                  matching: find.text('Waits for Send notes'),
                )
                .evaluate()
                .length,
            send: inReview(find.text('Send notes')).evaluate().length,
          ),
          (waits: 1, send: 1),
        );
      });

      testWidgets(
        'when Threads is clicked in its list, '
        'then its row stands under Answered, none under Waiting on you, as what waits is your Send.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(threadsKey);
          await letPageSettle(tester);

          expect(
            (
              waiting: reviewListed(tester).contains('WAITING ON YOU'),
              answered: reviewListed(
                tester,
              ).skipWhile((each) => each != 'ANSWERED').take(3).join(' / '),
            ),
            (
              waiting: false,
              answered: 'ANSWERED / 1 / Lines 42–43  picker.dart',
            ),
          );
        },
      );

      testWidgets(
        'when Send notes is clicked, '
        "then its card no longer says your answer waits, as a sent thread's doesn't.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await tester.tap(inReview(find.text('Send notes')));
          await letPageSettle(tester);

          expect(
            (
              cards: card.evaluate().length,
              waits: find
                  .descendant(
                    of: card,
                    matching: find.text('Waits for Send notes'),
                  )
                  .evaluate()
                  .length,
            ),
            (cards: 1, waits: 0),
          );
        },
      );

      testWidgets('when Ctrl+Enter is pressed, no box having the cursor, '
          "then the server sends the review's notes.", (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await pressKey(tester, LogicalKeyboardKey.enter, ctrl: true);
        await letPageSettle(tester);

        expect(backend.notesSent, [ReviewPage.id]);
      });
    },
  );

  // Going to a thread, its card open under its lines says where the code is:
  // nothing lights them (review/p4 A; L723).
  group(
    "Given the review given a window 1600 tall, a file of sixty lines before the picker, and your note on the picker's lines 13 to 42, across its two changes,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          PageEntry(
            kind: PageEntryKind.note,
            at: ReviewPage.note.at,
            id: 'n1',
            note: 'n1',
            words: 'Does the pick need the list?',
            path: '${ReviewPage.picker}:13-42',
            text: ReviewPage.note.text,
            address: ReviewPage.second,
          ),
          path: '${ReviewPage.picker}:13-42',
          files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
        ),
      );

      testWidgets(
        'when Threads and its row are clicked in its list, and the frames pass as the code goes there, '
        'then its card stands open under them, and line 13 and line 42 keep their one ground at every frame (L723).',
        (tester) async {
          await startWithReview(tester, backend, size: tall);
          await openReviewExpanded(tester);
          await tester.tap(threadsKey);
          await letPageSettle(tester);

          await tester.tap(inReviewList(findWords('Lines 13–42  picker.dart')));
          final drawn = await groundsAsFramesPass(
            tester,
            [line13, line42],
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            [for (final line in drawn) (card: tester.any(card), drawn: line)],
            [
              (card: true, drawn: (grounds: 1, flash: 0.0)),
              (card: true, drawn: (grounds: 1, flash: 0.0)),
            ],
          );
        },
      );

      testWidgets(
        'when the panel picks your note, and the frames pass as the code goes there, '
        'then its card stands open under them, and line 13 and line 42 keep their one ground at every frame (L723).',
        (tester) async {
          await startWithReview(tester, backend, size: tall);
          await openReviewExpanded(tester);

          containerOf(tester)
              .read(sidePanelProvider.notifier)
              .showOnPage(const PageNoteShows('n1'));
          final drawn = await groundsAsFramesPass(
            tester,
            [line13, line42],
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            [for (final line in drawn) (card: tester.any(card), drawn: line)],
            [
              (card: true, drawn: (grounds: 1, flash: 0.0)),
              (card: true, drawn: (grounds: 1, flash: 0.0)),
            ],
          );
        },
      );
    },
  );
}
