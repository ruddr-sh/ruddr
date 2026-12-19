import 'dart:async';

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText, Offset;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart'
    show PageEntry, PageEntryKind;
import 'package:ruddr_flutter/src/model/review.dart'
    show CodeSide, Review, ReviewFile, ReviewFileStatus, ReviewFolder;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/page_pane.dart'
    show NewNoteCard, NoteCard;
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewCode;

import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/focus.dart' show chatRowOf;
import '../support/go_to.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show settle;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/pull_reviews.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/threads.dart' show iconNamed;
import 'review_itself_test.dart' show cardAlone, itselfLine, itselfRow;
import 'review_notes_test.dart' show ctrlClick, standsBetween;
import 'review_outdated_test.dart'
    show
        card,
        clickRowInThreads,
        inIt,
        line41,
        line42,
        line44,
        pile,
        short,
        showThreads,
        standsRightUnder;

// A review's one card (A213; review.md, *The thread you're in holds
// still*): a thread's, or a new note's box, open wherever it stands, from
// your pick until your hand closes it or its note leaves the review. While
// it's open, an agent's new head waits, whatever else you do: the panel's
// tabs, Expand and Collapse, another chat, the list's tabs and Conversation
// leave it as it is. A click in the code outside it, leaving its file, the
// list picked, Escape or the review's ✕ close it, and what waited goes in.
// Every thread not resolved stands open all the while (review-threads/p1
// A): the card open is the thread you're in, in its ring, and closing it
// leaves the thread standing as the rest do.

/// The third commit, which pushes your note's lines on the picker down to
/// 44.
Review pushedTo44() => ReviewPage.atThird(
  files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
  places: {'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head)},
);

/// The review's head saying a commit waits: in its line given the window,
/// on its bar docked.
Finder get commitWaits => find.textContaining(RegExp('[Aa] commit waits'));

/// Your thread's card, standing open under line 44 as every thread not
/// resolved does (review-threads/p1 A), you out of it: right under line
/// 44, out of its ring.
bool standsUnder44(WidgetTester tester) =>
    !inIt(tester) && standsRightUnder(tester, card, line44);

/// A new note's box in the review's code.
Finder get boxInCode => inReviewCode(find.byType(NewNoteCard));

/// Clicks the head of the card open in the code, folding it, and waits out
/// what that moves.
Future<void> foldCard(WidgetTester tester) async {
  await tester.tap(find.descendant(of: card, matching: find.byType(CardOn)));
  await settle(tester);
}

/// A point in the code's place under the card standing alone there, clear
/// of it: a click outside the card.
Offset underCardAlone(WidgetTester tester) => Offset(
  tester.getCenter(cardAlone).dx,
  (tester.getRect(cardAlone).bottom + tester.getRect(threadAlone).bottom) / 2,
);

void main() {
  readsSemantics();

  group(
    "Given the review given a window 480 tall, your note on the picker's line 40 as its first commit left it, which the second pushed down to 41, and its thread open from its row in Threads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
          files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
        ),
      );

      testWidgets(
        "when Files is clicked in its list, and an agent's third commit then pushes its lines down to 44, "
        'then its card stands between line 41 and line 42, a commit waiting.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          backend.tellReview(pushedTo44());
          await settle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when Collapse is clicked, and an agent's third commit pushes its lines down to 44 as the review docks, "
        'then its card stands between line 41 and line 42, a commit waiting.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');

          await tester.tap(iconNamed('Collapse'));
          await tester.pump();
          backend.tellReview(pushedTo44());
          await settle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and Escape is then pressed, "
        'then its card stands under line 44, you out of its thread.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          backend.tellReview(pushedTo44());
          await settle(tester);

          await pressKey(tester, LogicalKeyboardKey.escape);
          await settle(tester);

          expect(standsUnder44(tester), isTrue);
        },
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, a force-push then takes the branch back to its second commit, and its card's head is clicked, folding it, "
        'then its card stands between line 41 and line 42, you out of its thread, no commit waiting.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          backend.tellReview(pushedTo44());
          await settle(tester);
          backend.tellReview(
            ReviewPage.reviewOf(
              files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
              state: ReviewPage.stateOf(
                places: {
                  'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head),
                },
              ),
            ),
          );
          await settle(tester);

          await foldCard(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              inIt: inIt(tester),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, inIt: false, waits: 0),
          );
        },
      );

      testWidgets(
        "when the panel is closed, an agent's third commit then pushes its lines down to 44, and the review is opened again, "
        'then its card stands under line 44, you out of its thread.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');

          await tester.tap(iconNamed('Close the panel'));
          await letPageSettle(tester);
          backend.tellReview(pushedTo44());
          await settle(tester);
          await openReviewExpanded(tester);
          await settle(tester);

          expect(standsUnder44(tester), isTrue);
        },
      );

      testWidgets('when Files and then helpers.dart are clicked in its list, '
          "then the code shows helpers.dart's first line.", (tester) async {
        await startWithReview(tester, backend, size: short);
        await openReviewExpanded(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');

        await tester.tap(inReviewList(find.text('Files')));
        await letPageSettle(tester);
        await tester.tap(inReviewList(find.text('helpers.dart')));
        await settle(tester);

        expect(
          tester
              .getRect(reviewCode)
              .contains(tester.getCenter(codeLine('line1'))),
          isTrue,
        );
      });

      testWidgets(
        "when Files and then helpers.dart are clicked in its list, and an agent's third commit then pushes its lines down to 44, "
        'then no card is drawn, and no commit waits.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('helpers.dart')));
          await settle(tester);
          backend.tellReview(pushedTo44());
          await settle(tester);

          expect(
            (
              cards: inReview(find.byType(NoteCard)).evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (cards: 0, waits: 0),
          );
        },
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and line 42 is then clicked with Ctrl held, "
        'then a new note opens on it, you out of its thread, which stands open, a commit still waiting.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          backend.tellReview(pushedTo44());
          await settle(tester);

          // At its words' start, beside the pill over the code's foot.
          await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
          await tester.tapAt(
            tester.getTopLeft(codeLine(line42)) + const Offset(150, 8),
          );
          await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
          await settle(tester);

          expect(
            (
              box: boxInCode.evaluate().length,
              inIt: inIt(tester),
              waits: commitWaits.evaluate().length,
            ),
            (box: 1, inIt: false, waits: 1),
          );
        },
      );

      testWidgets(
        "when an agent's third commit removes the picker alone, "
        'then its card stands between line 41 and line 42, a commit waiting.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');

          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewPage.helpersFile,
                ReviewPage.pickerRemoved,
                ...ReviewPage.reviewOf().files.skip(1),
              ],
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          );
          await settle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when Files and then helpers.dart are clicked in its list, the pointer leaving its card for helpers.dart's row as the picker's code fades out, "
        'then the code fading out and the code coming in each scroll and list rows of their own.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          final mouse = await tester.createGesture(
            kind: PointerDeviceKind.mouse,
          );
          addTearDown(mouse.removePointer);
          await mouse.addPointer(location: tester.getCenter(card));
          await tester.pump();
          await tester.tap(inReviewList(find.text('helpers.dart')));
          await tester.pump();
          await mouse.moveTo(
            tester.getCenter(inReviewList(find.text('helpers.dart'))),
          );
          await tester.pump();

          final views = tester.widgetList<ReviewCode>(find.byType(ReviewCode));
          expect(
            (
              views: views.length,
              lists: {for (final view in views) view.list}.length,
              scrolls: {for (final view in views) view.scroll}.length,
            ),
            (views: 2, lists: 2, scrolls: 2),
          );
        },
      );

      testWidgets(
        "when your note is deleted, and an agent's third commit then pushes its lines down to 44, "
        'then no card is drawn, and no commit waits.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');

          await backend.deletePageNote(ReviewPage.id, 'n1');
          await settle(tester);
          backend.tellReview(pushedTo44());
          await settle(tester);

          expect(
            (
              cards: inReview(find.byType(NoteCard)).evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (cards: 0, waits: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review given a window 480 tall, and your note on the picker's line 40 as its first commit left it, its place at the head not yet read, "
    "when its row is clicked in Threads, and the review's places then read it outdated at the same head, "
    "then its card stands open under the picker's pile of outdated threads.",
    (tester) async {
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.movedNote]),
      );
      await startWithReview(tester, backend, size: short);
      await openReviewExpanded(tester);

      await clickRowInThreads(tester, 'Line 40  picker.dart');
      backend.tellReview(
        ReviewPage.reviewOf(
          state: ReviewPage.stateOf(
            places: {'n1': (path: null, side: CodeSide.head)},
          ),
        ),
      );
      await settle(tester);

      expect(
        (
          cards: card.evaluate().length,
          piles: pile.evaluate().length,
          underPile:
              card.evaluate().length == 1 &&
              pile.evaluate().length == 1 &&
              tester.getBottomLeft(pile).dy <= tester.getTopLeft(card).dy,
        ),
        (cards: 1, piles: 1, underPile: true),
      );
    },
  );

  group(
    "Given the review given a window 480 tall, the picker's sixty lines all new, and your note on its line 5 as its first commit left it, its place at the head not yet read,",
    () {
      late FakeBackend backend;

      /// The picker, its sixty lines all new.
      final files = [ReviewPage.sixtyLines(ReviewPage.picker)];

      /// Your note's place at the head, fifty lines further down.
      final on55 = {
        'n1': (path: '${ReviewPage.picker}:55', side: CodeSide.head),
      };

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime.utc(2026, 11, 6, 13, 50),
              id: 'n1',
              note: 'n1',
              words: 'Can we remove this line?',
              path: '${ReviewPage.picker}:5',
              text: 'line55',
              address: ReviewPage.first,
            ),
          ]),
          review: ReviewPage.reviewOf(files: files),
        ),
      );

      testWidgets(
        "when its row is clicked in Threads, and the review's places then read it on line 55 at the same head, "
        "then its card stands where it stood in the code's view, under line 55.",
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Line 5  picker.dart');
          final stood = tester.getTopLeft(card).dy;
          backend.tellReview(
            ReviewPage.reviewOf(
              files: files,
              state: ReviewPage.stateOf(places: on55),
            ),
          );
          await settle(tester);

          expect(
            (
              moved: tester.getTopLeft(card).dy - stood,
              under55:
                  tester.getRect(codeLine('line55')).bottom <=
                  tester.getTopLeft(card).dy,
            ),
            (moved: 0, under55: true),
          );
        },
      );

      testWidgets(
        "when its row is clicked in Threads, the review's places then read it on line 55 at the same head, and an agent's third commit comes, "
        "then its card can be read in the code's view, a commit waiting.",
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Line 5  picker.dart');
          backend.tellReview(
            ReviewPage.reviewOf(
              files: files,
              state: ReviewPage.stateOf(places: on55),
            ),
          );
          await settle(tester);
          backend.tellReview(ReviewPage.atThird(files: files, places: on55));
          await settle(tester);

          expect(
            (
              readable: card.hitTestable().evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (readable: 1, waits: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review given a window 480 tall, the picker renamed settings_picker.dart in it, helpers.dart shown, and your note on the picker's line 40 as its first commit left it, its place at the head not yet read, "
    "when its row is clicked in Threads, and the review's places then read it on settings_picker.dart's line 41 at the same head, "
    "then its card stands open in the code, between line 41 and line 42.",
    (tester) async {
      final files = [
        ReviewPage.helpersFile,
        ReviewPage.pickerRenamed,
        ...ReviewPage.reviewOf().files.skip(1),
      ];
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.movedNote]),
        review: ReviewPage.reviewOf(files: files),
      );
      await startWithReview(tester, backend, size: short);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Files')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('helpers.dart')));
      await letPageSettle(tester);

      await clickRowInThreads(tester, 'Line 40  picker.dart');
      backend.tellReview(
        ReviewPage.reviewOf(
          files: files,
          state: ReviewPage.stateOf(
            places: {
              'n1': (
                path: '${ReviewPage.pickerRenamed.path}:41',
                side: CodeSide.head,
              ),
            },
          ),
        ),
      );
      await settle(tester);

      expect(standsBetween(tester, card, above: line41, below: line42), isTrue);
    },
  );

  testWidgets(
    "Given the review sent in stages and given a window 480 tall, helpers.dart shown, the picker renamed settings_picker.dart in it, its sixty lines new, and your note on the picker's line 5 as its first commit left it, its place at the head not yet read, "
    "when its row is clicked in Threads, the server then holding a file's lines as it shows, the review's places read it on settings_picker.dart's line 55 at the same head, Escape is pressed before those lines come, and they then come, "
    'then no card is drawn, and the code stands as Escape left it.',
    (tester) async {
      const settings = 'ruddr_flutter/lib/src/shell/settings_picker.dart';
      final files = [
        ReviewPage.helpersFile,
        ReviewFile(
          path: settings,
          from: ReviewPage.picker,
          status: ReviewFileStatus.renamed,
          changes: ReviewPage.sixtyLines(settings).changes,
        ),
      ];
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([
          PageEntry(
            kind: PageEntryKind.note,
            at: DateTime.utc(2026, 11, 6, 13, 50),
            id: 'n1',
            note: 'n1',
            words: 'Can we remove this line?',
            path: '${ReviewPage.picker}:5',
            text: 'line5',
            address: ReviewPage.first,
          ),
        ]),
        review: ReviewPage.reviewOf(files: files),
      )..sendsStaged = true;
      await startWithReview(tester, backend, size: short);
      await openReviewExpanded(tester);
      await tester.tap(inReviewList(find.text('Files')));
      await letPageSettle(tester);
      await tester.tap(inReviewList(find.text('helpers.dart')));
      await letPageSettle(tester);

      await clickRowInThreads(tester, 'Line 5  picker.dart');
      final lines = Completer<void>();
      addTearDown(() => lines.isCompleted ? null : lines.complete());
      backend.reviewChangesWait.add(lines.future);
      backend.tellReview(
        ReviewPage.reviewOf(
          files: files,
          state: ReviewPage.stateOf(
            places: {'n1': (path: '$settings:55', side: CodeSide.head)},
          ),
        ),
      );
      await letPageSettle(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await letPageSettle(tester);
      final left = codeScrollOf(tester).pixels;
      lines.complete();
      await settle(tester);

      expect(
        (cards: card.evaluate().length, at: codeScrollOf(tester).pixels),
        (cards: 0, at: left),
      );
    },
  );

  group(
    "Given the review given a window 480 tall, your note on the picker's line 41 and your note on the review itself, the first's thread open from its row in Threads, and an agent's third commit pushing its lines down to 44 waiting,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([
            ReviewPage.movedNote,
            ReviewPage.itselfNote,
          ]),
          review: ReviewPage.reviewOf(
            files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
            state: ReviewPage.stateOf(
              places: {
                'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head),
              },
            ),
          ),
        ),
      );

      /// Opens the first's thread from its row in Threads, and has the
      /// agent's third commit come, waiting.
      Future<void> openAndPush(WidgetTester tester) async {
        await startWithReview(tester, backend, size: short);
        await openReviewExpanded(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');
        backend.tellReview(pushedTo44());
        await settle(tester);
      }

      testWidgets(
        "when the review's row is clicked in Threads, "
        "then its card stands alone in the code's place, a commit still waiting.",
        (tester) async {
          await openAndPush(tester);

          await tester.tap(itselfRow);
          await settle(tester);

          expect(
            (
              alone: cardAlone.evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (alone: 1, waits: 1),
          );
        },
      );

      testWidgets(
        "when the first's card's head is clicked, folding it, and the review's row in Threads before the frame after, "
        "then the review's card stands alone in the code's place, a commit still waiting.",
        (tester) async {
          await openAndPush(tester);

          await tester.tap(
            find.descendant(of: card, matching: find.byType(CardOn)),
          );
          await tester.tap(itselfRow);
          await settle(tester);

          expect(
            (
              alone: cardAlone.evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (alone: 1, waits: 1),
          );
        },
      );
    },
  );

  group(
    'Given the review docked beside Design pages, your note on the picker\'s line 41, and its thread open from its row in Threads,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
        ),
      );

      /// Opens the review docked, its list shown, and the thread from its
      /// row in Threads.
      Future<void> openDocked(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await showReviewList(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');
      }

      /// The third commit, which pushes your note's lines down to 44.
      Review pushed() => ReviewPage.atThird(
        places: {'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head)},
      );

      testWidgets(
        "when Expand is clicked, and an agent's third commit pushes its lines down to 44 as the review takes the window, "
        'then its card stands between line 41 and line 42, a commit waiting.',
        (tester) async {
          await openDocked(tester);

          await tester.tap(iconNamed('Expand'));
          await tester.pump();
          backend.tellReview(pushed());
          await settle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when the chat's Decisions is clicked, an agent's third commit pushes its lines down to 44 while they show, and the review is then opened again in their place, "
        'then its card stands between line 41 and line 42, a commit waiting.',
        (tester) async {
          await openDocked(tester);

          await tester.tap(doorTo(PanelKind.decisions));
          await letPageSettle(tester);
          backend.tellReview(pushed());
          await settle(tester);
          await openReviewDocked(tester);
          await settle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when the chat Brief is clicked in the list of chats, an agent's third commit pushes its lines down to 44 while it shows, and Design pages is clicked again, "
        'then its card stands between line 41 and line 42, a commit waiting.',
        (tester) async {
          await openDocked(tester);

          await tester.tap(chatRowOf(DecisionsPage.brief.name));
          await letPageSettle(tester);
          backend.tellReview(pushed());
          await settle(tester);
          await tester.tap(chatRowOf(DecisionsPage.designPages.name));
          await settle(tester);

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when the chat Brief is clicked in the list of chats, your note is deleted on another device while it shows, Design pages is clicked again, and an agent's third commit then pushes its lines down to 44, "
        'then no card is drawn, and no commit waits.',
        (tester) async {
          await openDocked(tester);

          await tester.tap(chatRowOf(DecisionsPage.brief.name));
          await letPageSettle(tester);
          await backend.deletePageNote(ReviewPage.id, 'n1');
          await settle(tester);
          await tester.tap(chatRowOf(DecisionsPage.designPages.name));
          await settle(tester);
          backend.tellReview(pushed());
          await settle(tester);

          expect(
            (
              cards: inReview(find.byType(NoteCard)).evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (cards: 0, waits: 0),
          );
        },
      );
    },
  );

  group(
    'Given the review given the window, and line 42 clicked with Ctrl held, a new note\'s box open on it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets("when an agent's third commit comes, "
          'then its box stands open, a commit waiting.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await ctrlClick(tester, line42);

        backend.tellReview(ReviewPage.atThird());
        await settle(tester);

        expect(
          (
            box: boxInCode.evaluate().length,
            waits: commitWaits.evaluate().length,
          ),
          (box: 1, waits: 1),
        );
      });

      testWidgets(
        "when an agent's third commit comes, and Escape is then pressed in its box, "
        'then no box stands open, and no commit waits.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClick(tester, line42);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await settle(tester);

          expect(
            (
              box: boxInCode.evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (box: 0, waits: 0),
          );
        },
      );

      testWidgets(
        "when an agent's third commit comes, and Why here? is then sent from its box, "
        "then the saved note's card stands open between line 42 and line 43, a commit still waiting.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClick(tester, line42);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          await tester.enterText(
            inReview(find.byType(EditableText)),
            'Why here?',
          );
          await tester.pump();
          await tester.tap(inReview(find.bySemanticsLabel('Send')));
          await settle(tester);

          expect(
            (
              box: boxInCode.evaluate().length,
              between: standsBetween(
                tester,
                card,
                above: line42,
                below: '    state = model;',
              ),
              waits: commitWaits.evaluate().length,
            ),
            (box: 0, between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when an agent's third commit comes, and Why here? is then sent from its box, the review's notes bringing it only after the server answered, "
        "then the saved note's card stands open between line 42 and line 43, a commit still waiting.",
        (tester) async {
          final heard = Completer<void>();
          backend.notesHeardAfter = heard.future;
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClick(tester, line42);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          await tester.enterText(
            inReview(find.byType(EditableText)),
            'Why here?',
          );
          await tester.pump();
          await tester.tap(inReview(find.bySemanticsLabel('Send')));
          await settle(tester);
          heard.complete();
          await settle(tester);

          expect(
            (
              box: boxInCode.evaluate().length,
              between: standsBetween(
                tester,
                card,
                above: line42,
                below: '    state = model;',
              ),
              waits: commitWaits.evaluate().length,
            ),
            (box: 0, between: true, waits: 1),
          );
        },
      );

      testWidgets(
        "when Why here? is sent from its box, and line 44 is clicked in the code, outside it, once the server answered but before the review's notes bring the note, "
        "then the saved note's thread stands open, you out of it.",
        (tester) async {
          final heard = Completer<void>();
          backend.notesHeardAfter = heard.future;
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClick(tester, line42);

          await tester.enterText(
            inReview(find.byType(EditableText)),
            'Why here?',
          );
          await tester.pump();
          await tester.tap(inReview(find.bySemanticsLabel('Send')));
          await settle(tester);
          await tester.tap(codeLine(line44));
          await letPageSettle(tester);
          heard.complete();
          await settle(tester);

          expect(
            (cards: card.evaluate().length, inIt: inIt(tester)),
            (cards: 1, inIt: false),
          );
        },
      );

      testWidgets(
        'when Why here? is sent from its box, and line 44 is clicked in the code, outside it, before the server takes the note, '
        "then the saved note's thread stands open, you out of it.",
        (tester) async {
          final takes = Completer<void>();
          backend.notedAfter = takes.future;
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await ctrlClick(tester, line42);

          await tester.enterText(
            inReview(find.byType(EditableText)),
            'Why here?',
          );
          await tester.pump();
          await tester.tap(inReview(find.bySemanticsLabel('Send')));
          await tester.pump();
          await tester.tap(codeLine(line44));
          await letPageSettle(tester);
          takes.complete();
          await settle(tester);

          expect(
            (cards: card.evaluate().length, inIt: inIt(tester)),
            (cards: 1, inIt: false),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, your note on the review itself, and its card open alone in the code's place,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.itselfNote]),
        ),
      );

      /// Opens the review given the window, and the note's card from its
      /// row in Threads.
      Future<void> openAlone(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await showThreads(tester);
        await tester.tap(itselfRow);
        await settle(tester);
      }

      testWidgets("when an agent's third commit comes, "
          "then its card stands alone in the code's place, a commit waiting.", (
        tester,
      ) async {
        await openAlone(tester);

        backend.tellReview(ReviewPage.atThird());
        await settle(tester);

        expect(
          (
            alone: cardAlone.evaluate().length,
            waits: commitWaits.evaluate().length,
          ),
          (alone: 1, waits: 1),
        );
      });

      testWidgets(
        "when an agent's third commit comes, its card's words are clicked, and the code's place is then clicked under its card, "
        'then no card stands alone, and no commit waits.',
        (tester) async {
          await openAlone(tester);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          await tester.tap(
            find.descendant(
              of: cardAlone,
              matching: find.text(
                ReviewPage.itselfNote.words!,
                findRichText: true,
              ),
            ),
          );
          await settle(tester);
          await tester.tapAt(underCardAlone(tester));
          await settle(tester);

          expect(
            (
              alone: cardAlone.evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (alone: 0, waits: 0),
          );
        },
      );

      testWidgets(
        "when an agent's third commit comes, and the code's place is then clicked under its card, "
        'then no card stands alone, and no commit waits.',
        (tester) async {
          await openAlone(tester);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);

          await tester.tapAt(underCardAlone(tester));
          await settle(tester);

          expect(
            (
              alone: cardAlone.evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (alone: 0, waits: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the review with your note on the review itself, its line in the chat, "
    "when its note's line is clicked in the chat, and an agent's third commit then comes, "
    "then its card stands alone in the code's place, a commit waiting.",
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf([ReviewPage.itselfNote]),
        lines: [ReviewPage.itselfLine],
      );
      await startWithReview(tester, backend);

      await tester.tap(itselfLine);
      await settle(tester);
      backend.tellReview(ReviewPage.atThird());
      await settle(tester);

      expect(
        (
          alone: cardAlone.evaluate().length,
          waits: commitWaits.evaluate().length,
        ),
        (alone: 1, waits: 1),
      );
    },
  );

  testWidgets(
    "Given the review with your note on the review itself deleted, its line still in the chat, "
    "when its note's line is clicked in the chat, and an agent's third commit then comes, "
    'then no card is drawn, and no commit waits.',
    (tester) async {
      final backend = ReviewPage.backend(
        row: ReviewPage.row.copyWith(sentUpTo: 9),
        view: ReviewPage.viewOf(),
        lines: [ReviewPage.itselfLine],
      );
      await startWithReview(tester, backend);

      await tester.tap(itselfLine);
      await settle(tester);
      backend.tellReview(ReviewPage.atThird());
      await settle(tester);

      expect(
        (
          cards: inReview(find.byType(NoteCard)).evaluate().length,
          waits: commitWaits.evaluate().length,
        ),
        (cards: 0, waits: 0),
      );
    },
  );

  testWidgets(
    "Given the review given the window, and your note on lines 42 to 43, "
    "when Ctrl K is pressed, return before typed, Enter pressed, and an agent's third commit then comes, "
    'then its card stands open between line 43 and line 44, a commit waiting.',
    (tester) async {
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.note]),
      );
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);

      await pressCtrlK(tester);
      await typeInGoTo(tester, 'return before');
      await pressKey(tester, LogicalKeyboardKey.enter);
      await letPageSettle(tester);
      backend.tellReview(ReviewPage.atThird());
      await settle(tester);

      expect(
        (
          between: standsBetween(
            tester,
            card,
            above: '    state = model;',
            below: line44,
          ),
          waits: commitWaits.evaluate().length,
        ),
        (between: true, waits: 1),
      );
    },
  );

  group(
    "Given the PR's review given the window, no thread on GitHub, and your note on lines 42 to 43 open from its row in Threads,",
    () {
      final noThreads = PullReview.githubOf(threads: const []);
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
          review: PullReview.reviewOf(github: noThreads),
        ),
      );

      testWidgets(
        "when Conversation is clicked in its list, an agent pushes a third commit to the PR as it shows, and Threads and the note's row are clicked again, "
        'then its card stands between line 43 and line 44, a commit waiting.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Lines 42–43  picker.dart');

          await tester.tap(conversationRow);
          await tester.pump();
          backend.tellReview(PullReview.atThird(github: noThreads));
          await settle(tester);
          await clickRowInThreads(tester, 'Lines 42–43  picker.dart');

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: '    state = model;',
                below: line44,
              ),
              waits: commitWaits.evaluate().length,
            ),
            (between: true, waits: 1),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the PR's review given the window, with your note on it, its card open alone in the code's place from its row in Threads, "
    'when an agent pushes a third commit to the PR, '
    "then its card stands alone in the code's place, a commit waiting (review-r5's Threads).",
    (tester) async {
      final backend = PullReview.backend(thread: [ReviewPage.itselfNote]);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await showThreads(tester);
      await tester.tap(itselfRow);
      await settle(tester);

      backend.tellReview(PullReview.atThird());
      await settle(tester);

      expect(
        (
          alone: cardAlone.evaluate().length,
          waits: commitWaits.evaluate().length,
        ),
        (alone: 1, waits: 1),
      );
    },
  );

  testWidgets(
    "Given the PR's review given the window, with your note on it, its card open alone in the code's place from its row in Threads, "
    'when an agent pushes a third commit to the PR, and Conversation is then clicked in its list, '
    "then its card stands open at Conversation's top, none alone, a commit still waiting (review/p5 D).",
    (tester) async {
      final backend = PullReview.backend(thread: [ReviewPage.itselfNote]);
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await showThreads(tester);
      await tester.tap(itselfRow);
      await settle(tester);

      backend.tellReview(PullReview.atThird());
      await settle(tester);
      await openConversation(tester);

      expect(
        (
          conversation: inConversation(find.byType(NoteCard)).evaluate().length,
          alone: cardAlone.evaluate().length,
          waits: commitWaits.evaluate().length,
        ),
        (conversation: 1, alone: 0, waits: 1),
      );
    },
  );

  group(
    "Given the PR's review given the window, with your note on it, its card open at Conversation's top from a click into it there,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PullReview.backend(thread: [ReviewPage.itselfNote]),
      );

      /// Opens the review given the window, its Conversation, and the
      /// note's card by a click into its words at Conversation's top.
      Future<void> openAtConversation(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await openConversation(tester);
        await tester.tap(
          inConversation(
            find.text(
              'Should the list split from the picker?',
              findRichText: true,
            ),
          ),
        );
        await settle(tester);
      }

      testWidgets(
        'when an agent pushes a third commit to the PR, '
        "then its card stands open at Conversation's top, a commit waiting.",
        (tester) async {
          await openAtConversation(tester);

          backend.tellReview(PullReview.atThird());
          await settle(tester);

          expect(
            (
              card: inConversation(find.byType(NoteCard)).evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (card: 1, waits: 1),
          );
        },
      );

      testWidgets(
        "when an agent pushes a third commit to the PR, and Files and the picker's row are then clicked in its list, "
        'then no card is drawn, and no commit waits.',
        (tester) async {
          await openAtConversation(tester);
          backend.tellReview(PullReview.atThird());
          await settle(tester);

          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('picker.dart')));
          await settle(tester);

          expect(
            (
              cards: inReview(find.byType(NoteCard)).evaluate().length,
              waits: commitWaits.evaluate().length,
            ),
            (cards: 0, waits: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the picker's work in two folders, the one its chat started in and picker-tests, your note on the picker's line 41, and its thread open from its row in Threads, "
    "when an agent commits helpers.dart in picker-tests alone, and its card's head is then clicked, folding it, "
    "then the review's head, which said a commit waits, says its 3 files.",
    (tester) async {
      ReviewFolder folder(String key, String name, String head) => ReviewFolder(
        key: key,
        name: name,
        branch: name,
        base: ReviewPage.base,
        head: head,
        started: key.isEmpty,
      );
      final backend = ReviewPage.placedBackend(
        ReviewPage.movedNote,
        path: '${ReviewPage.picker}:41',
        folders: [
          folder('', 'picker', ReviewPage.second),
          folder('../picker-tests', 'picker-tests', ReviewPage.second),
        ],
      );
      await startWithReview(tester, backend, size: short);
      await openReviewExpanded(tester);
      await clickRowInThreads(tester, 'Line 41  picker.dart');

      backend.tellReview(
        ReviewPage.reviewOf(
          files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
          folders: [
            folder('', 'picker', ReviewPage.second),
            folder('../picker-tests', 'picker-tests', ReviewPage.third),
          ],
          state: ReviewPage.stateOf(
            places: {
              'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head),
            },
          ),
        ),
      );
      await settle(tester);
      final waited = find
          .text('2 folders · 2 files · a commit waits')
          .evaluate()
          .length;
      await foldCard(tester);

      expect(
        (
          waited: waited,
          shown: find.text('2 folders · 3 files').evaluate().length,
        ),
        (waited: 1, shown: 1),
      );
    },
  );
}
