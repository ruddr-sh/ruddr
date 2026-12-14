import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart'
    show Offset, Scrollable, ScrollableState, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart'
    show CodeSide, Review, ReviewFolder, ReviewSource;
import 'package:ruddr_flutter/src/shell/code_layout.dart' show CodeThreadBox;
import 'package:ruddr_flutter/src/shell/decision_thread.dart' show CardOn;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard, NoteFold;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewLineRow, ReviewPeekLine;
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart' show composerField;
import '../support/go_to.dart';
import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show midMotion, motionLimit, settle;
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_details.dart' show flashesAsFramesPass, flashesOnce;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/threads.dart' show iconNamed;
import 'review_notes_test.dart' show standsBetween;

// A review's threads on lines a later commit moved past (A196; review.md,
// *A GitHub thread*: "A file's outdated threads pile at the margin's
// foot"; round 2's pin 5): one whose lines moved stands under them where
// they are now, as the server carries it (S284); one whose lines changed
// piles at its file's foot, quoting them as they were; one whose file
// left the head, or whose lines left the review, opens under its row in
// Threads, quoting them too.

/// The picker's lines 41, 42 and 44 at the review's head, and its last,
/// 45.
const line41 = '  void pick(Model model) {';
const line42 = '    if (model == state) return;';
const line44 = '    _keep(model);';
Finder get line45 => codeLine('  }').last;

/// Whether [card] stands right under the line reading [text], its row the
/// next under it, as a card standing open may take the lines after it past
/// the code's view (review-threads/p1 A).
bool standsRightUnder(WidgetTester tester, Finder card, String text) =>
    tester
        .getTopLeft(
          find.ancestor(of: card, matching: find.byType(CodeThreadBox)),
        )
        .dy ==
    tester.getRect(codeLine(text)).bottom;

/// Takes the review's code to its top, and waits out what that moves.
Future<void> takeCodeToTop(WidgetTester tester) async {
  codeScrollOf(tester).jumpTo(0);
  await tester.pump();
  await letPageSettle(tester);
}

/// A window 480 tall, too short to show the picker's top and its foot at
/// once.
const short = Size(1280, 480);

/// Your note's thread in the code, folded and open, and the pile of the
/// picker's outdated threads at its foot.
Finder get folded => inReviewCode(find.byType(NoteFold));
Finder get card => inReviewCode(find.byType(NoteCard));

/// Whether you're in the thread whose card [card] finds, as its ring says
/// (review-threads/p1 A: every thread not resolved stands open, the one
/// you're in in its ring).
bool inIt(WidgetTester tester) => tester.widget<NoteCard>(card).focused;
Finder get pile =>
    inReviewCode(find.text('1 outdated, its lines since changed'));

/// The lines [card] quotes, each its number and its text, one a line.
String quotedIn(WidgetTester tester, Finder card) => [
  for (final line in tester.widgetList<ReviewPeekLine>(
    find.descendant(of: card, matching: find.byType(ReviewPeekLine)),
  ))
    '${line.number} ${line.text}',
].join('\n');

/// Clicks Threads in the review's list, and waits out what it moves.
Future<void> showThreads(WidgetTester tester) async {
  await tester.tap(threadsKey);
  await letPageSettle(tester);
}

/// Clicks Threads in the review's list, then the row whose lines and file
/// read [named], and waits out what each moves.
Future<void> clickRowInThreads(WidgetTester tester, String named) async {
  await showThreads(tester);
  await tester.tap(inReviewList(findWords(named)));
  await letPageSettle(tester);
  // The code goes on to its thread once it stands open.
  await settle(tester);
}

/// Takes the review's list, [list], to its foot, past the rows it builds
/// as it goes, and waits out what that moves.
Future<void> takeListToItsFoot(WidgetTester tester, Finder list) async {
  final position = tester.state<ScrollableState>(list).position;
  for (var n = 0; n < 4; n++) {
    position.jumpTo(position.maxScrollExtent);
    await tester.pump();
  }
  await settle(tester);
}

/// Whether the card open in the review's list stands under the row whose
/// lines and file read [named], and the lines it quotes ([quotedIn]).
({bool under, String quoted}) cardUnderRow(WidgetTester tester, String named) {
  final inList = inReviewList(find.byType(NoteCard));
  return (
    under:
        tester.getTopLeft(inList).dy >=
        tester.getRect(inReviewList(findWords(named))).bottom,
    quoted: quotedIn(tester, inList),
  );
}

void main() {
  group(
    "Given the review given the window, a file of sixty lines before the picker, and your note on the picker's line 40 as its first commit left it, which the second pushed down to 41,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
          files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
        ),
      );

      testWidgets('when Threads is clicked in its list, '
          'then its row names line 41 of picker.dart.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await showThreads(tester);

        expect(inReviewList(findWords('Line 41  picker.dart')), findsOneWidget);
      });

      testWidgets(
        'when Threads and its row are clicked in its list, '
        "then its card opens between line 41 and line 42, in the code's view.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Line 41  picker.dart');

          expect(
            (
              between: standsBetween(
                tester,
                card,
                above: line41,
                below: line42,
              ),
              inView: tester.getRect(reviewCode).overlaps(tester.getRect(card)),
            ),
            (between: true, inView: true),
          );
        },
      );

      // motion.md, *The review*: going to a change pulses it, as a GitHub
      // thread's jump does (review/p4 A; L315).
      testWidgets(
        'when Threads and its row are clicked in its list, and the frames pass as the code goes there, '
        'then line 41 flashes once as the code lands and settles to no flash.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await showThreads(tester);

          await tester.tap(inReviewList(findWords('Line 41  picker.dart')));
          final flashes = await flashesAsFramesPass(
            tester,
            line41,
            frames: 24,
            step: Motion.full.short ~/ 4,
          );

          expect(
            (once: flashesOnce(flashes), last: flashes.last),
            (once: true, last: 0.0),
          );
        },
      );
    },
  );

  // The thread you're in holds still until you leave it (review/p5 D):
  // each opens its thread from its row in Threads in a short window, then
  // tells an agent's third commit, which waits while it's in it, and goes
  // in once a click, a fold or another file takes it out.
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

      /// The third commit, which pushes your note's lines down to 44.
      Review pushedTo44() => ReviewPage.atThird(
        files: [ReviewPage.helpersFile, ...ReviewPage.reviewOf().files],
        places: {'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head)},
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, "
        'then nothing moves: its card stands between line 41 and line 42, the code where it stood.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          final stood = codeScrollOf(tester).pixels;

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
              code: codeScrollOf(tester).pixels,
            ),
            (between: true, code: stood),
          );
        },
      );

      testWidgets("when an agent's third commit pushes its lines down to 44, "
          "then the review's head says a commit waits.", (tester) async {
        await startWithReview(tester, backend, size: short);
        await openReviewExpanded(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');

        backend.tellReview(pushedTo44());
        await settle(tester);

        expect(find.textContaining('a commit waits'), findsOneWidget);
      });

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and line 42 is then clicked in the code, outside its card, "
        'then its card stands right under line 44, you out of its thread.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          backend.tellReview(pushedTo44());
          await settle(tester);

          // At its words' start, beside the pill over the code's foot.
          await tester.tapAt(
            tester.getTopLeft(codeLine(line42)) + const Offset(150, 8),
          );
          await settle(tester);

          expect(
            (inIt: inIt(tester), under: standsRightUnder(tester, card, line44)),
            (inIt: false, under: true),
          );
        },
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and its card's head is then clicked, folding it, "
        'then its card stands right under line 44, you out of its thread.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          backend.tellReview(pushedTo44());
          await settle(tester);

          await tester.tap(
            find.descendant(of: card, matching: find.byType(CardOn)),
          );
          await letPageSettle(tester);

          expect(
            (inIt: inIt(tester), under: standsRightUnder(tester, card, line44)),
            (inIt: false, under: true),
          );
        },
      );

      testWidgets(
        "when its card's head is clicked, folding it, and an agent's third commit then pushes its lines down to 44, "
        'then its card stands under line 44, you out of its thread.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          await tester.tap(
            find.descendant(of: card, matching: find.byType(CardOn)),
          );
          await letPageSettle(tester);

          backend.tellReview(pushedTo44());
          await settle(tester);

          expect(
            (
              inIt: inIt(tester),
              under:
                  tester.getRect(codeLine(line44)).bottom <=
                  tester.getTopLeft(card).dy,
            ),
            (inIt: false, under: true),
          );
        },
      );

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and helpers.dart is then gone to with the keys alone, Ctrl K, helpers and Enter, "
        "then the review's head no longer says a commit waits.",
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          backend.tellReview(pushedTo44());
          await settle(tester);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'helpers');
          await pressKey(tester, LogicalKeyboardKey.enter);
          await letPageSettle(tester);

          expect(find.textContaining('a commit waits'), findsNothing);
        },
      );
    },
  );

  testWidgets(
    "Given the picker's work in two folders, the one its chat started in and picker-tests, your note on the picker's line 41, and its thread open from its row in Threads, "
    'when an agent commits in picker-tests alone, '
    "then the review's head says a commit waits.",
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

      expect(find.textContaining('a commit waits'), findsOneWidget);
    },
  );

  group(
    "Given the review docked beside Design pages, your note on the picker's line 41, and its thread open from its row in Threads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.movedNote,
          path: '${ReviewPage.picker}:41',
        ),
      );

      /// Your thread's card naming its lines on the picker's [line].
      Finder cardOn(int line) => find.descendant(
        of: card,
        matching: find.textContaining(
          'On “picker.dart $line”',
          findRichText: true,
        ),
      );

      testWidgets("when an agent's third commit pushes its lines down to 44, "
          "then the review's bar says a commit waits.", (tester) async {
        await startWithReview(tester, backend);
        await openReviewDocked(tester);
        await showReviewList(tester);
        await clickRowInThreads(tester, 'Line 41  picker.dart');

        backend.tellReview(
          ReviewPage.atThird(
            places: {
              'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head),
            },
          ),
        );
        await settle(tester);

        expect(find.text('A commit waits'), findsOneWidget);
      });

      testWidgets(
        "when an agent's third commit pushes its lines down to 44, and the chat's composer is then clicked, "
        'then its card still names its lines on picker.dart 41.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewDocked(tester);
          await showReviewList(tester);
          await clickRowInThreads(tester, 'Line 41  picker.dart');
          backend.tellReview(
            ReviewPage.atThird(
              places: {
                'n1': (path: '${ReviewPage.picker}:44', side: CodeSide.head),
              },
            ),
          );
          await settle(tester);

          await tester.tap(composerField.hitTestable());
          await letPageSettle(tester);

          expect(cardOn(41), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given the review given a window 480 tall, your note on the picker's line 40 as its first commit left it, its place not read yet, and its thread open from its row in Threads, "
    "when the server's read of its place lands, at the same head, on line 41, "
    'then its card stands between line 41 and line 42.',
    (tester) async {
      final files = ReviewPage.reviewOf().files;
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([ReviewPage.movedNote]),
        review: ReviewPage.reviewOf(files: files),
      );
      await startWithReview(tester, backend, size: short);
      await openReviewExpanded(tester);
      await clickRowInThreads(tester, 'Line 40  picker.dart');

      backend.tellReview(
        ReviewPage.reviewOf(
          files: files,
          state: ReviewPage.stateOf(
            places: {
              'n1': (path: '${ReviewPage.picker}:41', side: CodeSide.head),
            },
          ),
        ),
      );
      await settle(tester);

      expect(standsBetween(tester, card, above: line41, below: line42), isTrue);
    },
  );

  group(
    "Given the review given a window 480 tall, your note on the picker's line 12 as its first commit wrote it, which the second changed since, and its thread open from its row in Threads,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.changedNote,
          files: ReviewPage.reviewOf().files,
        ),
      );

      testWidgets(
        "when its pile is clicked, folding it, and an agent's third commit then adds a comment to the picker's test, "
        'then its pile stays folded, none of its threads drawn.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 12  picker.dart');
          await tester.tap(pile);
          await letPageSettle(tester);

          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewPage.reviewOf().files.first,
                ReviewPage.testsCommented,
              ],
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          );
          await settle(tester);

          expect(
            (
              pile: pile.evaluate().length,
              threads: folded.evaluate().length + card.evaluate().length,
            ),
            (pile: 1, threads: 0),
          );
        },
      );

      testWidgets(
        "when an agent's third commit renames the picker to the settings' picker, "
        "then its card stands open in the picker's pile, a commit waiting.",
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 12  picker.dart');

          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewPage.pickerRenamed,
                ...ReviewPage.reviewOf().files.skip(1),
              ],
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          );
          await settle(tester);

          expect(
            (
              inPile: tester.getTopLeft(card).dy >= tester.getRect(pile).bottom,
              settings: inReview(
                find.text('settings_picker.dart'),
              ).evaluate().length,
              waits: find.textContaining('a commit waits').evaluate().length,
            ),
            (inPile: true, settings: 0, waits: 1),
          );
        },
      );

      testWidgets(
        "when an agent's third commit renames the picker to the settings' picker, its card's head is then clicked, folding it, and the code taken to its foot, "
        "then its pile stands folded under the settings' picker, no card drawn.",
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 12  picker.dart');
          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewPage.pickerRenamed,
                ...ReviewPage.reviewOf().files.skip(1),
              ],
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          );
          await settle(tester);

          await tester.tap(
            find.descendant(of: card, matching: find.byType(CardOn)),
          );
          await settle(tester);
          await takeCodeToFoot(tester);

          // Under its last line: its head stands over the view at its foot,
          // the fold above its first change standing under the head (A273).
          final settingsFoot = inReviewCode(
            find.byWidgetPredicate(
              (widget) =>
                  widget is ReviewLineRow &&
                  widget.row.file.path == ReviewPage.pickerRenamed.path &&
                  widget.row.line.newLine == 45,
            ),
          );
          expect(
            (
              under:
                  tester.getTopLeft(pile).dy >=
                  tester.getRect(settingsFoot).bottom,
              cards: card.evaluate().length,
            ),
            (under: true, cards: 0),
          );
        },
      );

      testWidgets(
        "when an agent's third commit renames the picker to the settings' picker, the panel is then closed, and the review opened again, "
        "then the settings' picker's foot holds its pile, folded.",
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 12  picker.dart');
          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewPage.pickerRenamed,
                ...ReviewPage.reviewOf().files.skip(1),
              ],
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          );
          await settle(tester);

          await tester.tap(iconNamed('Close the panel'));
          await letPageSettle(tester);
          await openReviewExpanded(tester);
          await settle(tester);

          final settings = inReview(find.text('settings_picker.dart')).first;
          expect(
            (
              under:
                  tester.getTopLeft(pile).dy >= tester.getRect(settings).bottom,
              cards: card.evaluate().length,
            ),
            (under: true, cards: 0),
          );
        },
      );

      testWidgets(
        "when its card's head is clicked, folding it, Files is clicked in its list, and an agent's third commit then removes the picker, "
        'then its list stays on Files.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 12  picker.dart');
          await tester.tap(
            find.descendant(of: card, matching: find.byType(CardOn)),
          );
          await letPageSettle(tester);
          await tester.tap(inReviewList(find.text('Files')));
          await letPageSettle(tester);

          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewPage.pickerRemoved,
                ...ReviewPage.reviewOf().files.skip(1),
              ],
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          );
          await settle(tester);

          expect(inReviewList(findWords('Line 12  picker.dart')), findsNothing);
        },
      );

      testWidgets(
        "when its card's head is clicked, folding it, an agent's third commit then removes the picker, and its row is clicked again in Threads, "
        'then its card stands open under its row in Threads, quoting its line 12 as the first commit wrote it.',
        (tester) async {
          await startWithReview(tester, backend, size: short);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 12  picker.dart');
          await tester.tap(
            find.descendant(of: card, matching: find.byType(CardOn)),
          );
          await letPageSettle(tester);
          backend.tellReview(
            ReviewPage.atThird(
              files: [
                ReviewPage.pickerRemoved,
                ...ReviewPage.reviewOf().files.skip(1),
              ],
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          );
          await settle(tester);

          await clickRowInThreads(tester, 'Line 12  picker.dart');

          expect(cardUnderRow(tester, 'Line 12  picker.dart'), (
            under: true,
            quoted: '12     final chosen = ref.watch(chosenProvider);',
          ));
        },
      );
    },
  );

  testWidgets(
    "Given the review given a window 480 tall, twelve threads on the picker's test before your note on the picker's line 12 as its first commit wrote it, which the second changed since, and its thread open from its row in Threads, "
    "when its card's head is clicked, folding it, an agent's third commit then removes the picker, its row is clicked again in Threads, and the list taken to its foot, then to show half its card under its row, and its row clicked, "
    'then its card stands whole in the list, under its row.',
    (tester) async {
      final note = ReviewPage.changedNote;
      final backend = ReviewPage.backend(
        view: ReviewPage.viewOf([
          for (var number = 1; number <= 12; number++)
            PageEntry(
              kind: PageEntryKind.note,
              at: note.at.add(Duration(minutes: number - 13)),
              id: 'n${number + 1}',
              note: 'n${number + 1}',
              words: 'Check test case $number',
              path: '${ReviewPage.pickerTest}:8',
              text: '    final picker = createPicker();',
              address: ReviewPage.second,
            ),
          note,
        ]),
        review: ReviewPage.reviewOf(
          state: ReviewPage.stateOf(
            places: {'n1': (path: null, side: CodeSide.head)},
          ),
        ),
      );
      final row = inReviewList(findWords('Line 12  picker.dart'));
      final listScroll = inReviewList(find.byType(Scrollable)).first;
      await startWithReview(tester, backend, size: short);
      await openReviewExpanded(tester);
      await showThreads(tester);
      await takeListToItsFoot(tester, listScroll);
      await tester.tap(row);
      await letPageSettle(tester);
      await tester.tap(
        find.descendant(of: card, matching: find.byType(CardOn)),
      );
      await letPageSettle(tester);
      backend.tellReview(
        ReviewPage.atThird(
          files: [
            ReviewPage.pickerRemoved,
            ...ReviewPage.reviewOf().files.skip(1),
          ],
          places: {'n1': (path: null, side: CodeSide.head)},
        ),
      );
      await settle(tester);

      await takeListToItsFoot(tester, listScroll);
      await tester.tap(row);
      await letPageSettle(tester);
      await takeListToItsFoot(tester, listScroll);
      final position = tester.state<ScrollableState>(listScroll).position;
      position.jumpTo(
        position.pixels -
            tester.getSize(inReviewList(find.byType(NoteCard))).height / 2,
      );
      await tester.pump();
      await tester.tap(row);
      await letPageSettle(tester);

      final inList = inReviewList(find.byType(NoteCard));
      expect(
        (
          whole:
              tester.getRect(reviewList).top <= tester.getTopLeft(inList).dy &&
              tester.getBottomLeft(inList).dy <=
                  tester.getRect(reviewList).bottom,
          under: tester.getTopLeft(inList).dy >= tester.getRect(row).bottom,
        ),
        (whole: true, under: true),
      );
    },
  );

  group(
    "Given the review given the window, and your note on the picker's line 12 as its first commit wrote it, which the second changed since,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.placedBackend(ReviewPage.changedNote));

      testWidgets(
        'when it opens, '
        "then the picker's foot holds its pile under line 45, folded, with no thread drawn.",
        (tester) async {
          await startWithReview(tester, backend);

          await openReviewExpanded(tester);

          expect(
            (
              under:
                  tester.getTopLeft(pile).dy >= tester.getRect(line45).bottom,
              threads: folded.evaluate().length + card.evaluate().length,
            ),
            (under: true, threads: 0),
          );
        },
      );

      testWidgets(
        'when Threads is clicked in its list, '
        'then its row names line 12 of picker.dart, then outdated, whole within the list.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await showThreads(tester);

          final marker = inReviewList(find.text(' · outdated'));
          expect(
            (
              named: inReviewList(
                findWords('Line 12  picker.dart'),
              ).evaluate().length,
              after:
                  tester.getTopLeft(marker).dx >=
                  tester
                      .getTopRight(
                        inReviewList(findWords('Line 12  picker.dart')),
                      )
                      .dx,
              whole:
                  tester.getTopRight(marker).dx <=
                  tester.getTopRight(reviewList).dx,
            ),
            (named: 1, after: true, whole: true),
          );
        },
      );

      testWidgets(
        'when Threads and its row are clicked in its list, '
        'then its card opens under the pile, quoting its line 12 as the first commit wrote it.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Line 12  picker.dart');

          expect(
            (
              under: tester.getTopLeft(card).dy >= tester.getRect(pile).bottom,
              quoted: quotedIn(tester, card),
            ),
            (
              under: true,
              quoted: '12     final chosen = ref.watch(chosenProvider);',
            ),
          );
        },
      );

      testWidgets('when its pile is clicked, '
          'then its thread stands open under it, you out of it.', (
        tester,
      ) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        await tester.tap(pile);
        await letPageSettle(tester);

        expect(
          (
            inIt: inIt(tester),
            under: tester.getTopLeft(card).dy >= tester.getRect(pile).bottom,
          ),
          (inIt: false, under: true),
        );
      });

      testWidgets('when a screen reader taps its pile, '
          'then its thread stands open under it.', (tester) async {
        final semantics = tester.ensureSemantics();
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);

        tester.semantics.tap(
          find.semantics.byLabel('1 outdated, its lines since changed'),
        );
        await letPageSettle(tester);
        semantics.dispose();

        expect(card, findsOneWidget);
      });

      testWidgets(
        'when its pile is clicked and half a change of state passes, '
        'then its thread stands partly grown under it, the code below gliding down.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          double grown() => tester
              .getSize(
                find.ancestor(of: card, matching: find.byType(CodeThreadBox)),
              )
              .height;

          await tester.tap(pile);
          await tester.pump();
          await tester.pump(midMotion);
          final growing = grown();
          await tester.pump(motionLimit);

          expect(growing, inExclusiveRange(0, grown()));
        },
      );

      testWidgets(
        "when Threads and its row are clicked in its list, its pile clicked, and the picker's test marked reviewed, "
        'then its pile stays folded, none of its threads drawn.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await clickRowInThreads(tester, 'Line 12  picker.dart');
          await tester.tap(pile);
          await letPageSettle(tester);

          await backend.markReview(ReviewPage.id, ['c3'], true);
          await letPageSettle(tester);

          expect(
            (
              pile: pile.evaluate().length,
              threads: folded.evaluate().length + card.evaluate().length,
            ),
            (pile: 1, threads: 0),
          );
        },
      );

      testWidgets('when its pile is clicked twice, '
          'then its thread folds back into it, none drawn.', (tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        await tester.tap(pile);
        await letPageSettle(tester);

        await tester.tap(pile);
        await letPageSettle(tester);

        expect(folded, findsNothing);
      });

      testWidgets(
        'when line 41 is clicked, Ctrl K pressed and picker typed, '
        'then Go to lists your note under Threads by line 12 of picker.dart, outdated.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          await tester.tap(codeLine(line41));
          await letPageSettle(tester);

          await pressCtrlK(tester);
          await typeInGoTo(tester, 'picker');

          expect(
            goToShown(tester),
            contains(
              'Line 12 · [picker].dart · outdated | Why chosen and not picked?',
            ),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, the long list after the picker, the server holding the long list's lines, and your note on its line 40 as the first commit wrote it, which the second changed since,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([LongReview.changedNote]),
          review: ReviewPage.reviewOf(
            files: [...ReviewPage.reviewOf().files, LongReview.listFile],
            state: ReviewPage.stateOf(
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          ),
        )..sendsStaged = true,
      );

      testWidgets(
        'when Threads and its row are clicked in its list, and the server sends the lines, '
        "then the code stands on its card, open under the long list's pile.",
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);
          // Made in the test's own time, so that its sending runs in it.
          final held = Completer<void>();
          addTearDown(() {
            if (!held.isCompleted) held.complete();
          });
          backend.reviewChangesWait.add(held.future);
          await clickRowInThreads(tester, 'Line 40  long_list.dart');

          held.complete();
          await settle(tester);

          expect(
            (
              inView: tester.getRect(reviewCode).overlaps(tester.getRect(card)),
              under: tester.getTopLeft(card).dy >= tester.getRect(pile).bottom,
            ),
            (inView: true, under: true),
          );
        },
      );
    },
  );

  group(
    "Given the review given the window, and your note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.placedBackend(ReviewPage.goneNote));

      testWidgets(
        'when Threads and its row are clicked in its list, '
        'then its card opens under its row in the list, quoting its lines 5 and 6 as the first commit wrote them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Lines 5–6  model_list.dart');

          expect(cardUnderRow(tester, 'Lines 5–6  model_list.dart'), (
            under: true,
            quoted:
                '5   final List<Model> models;\n'
                '6   final Model? picked;',
          ));
        },
      );
    },
  );

  group(
    "Given PR #212's review given the window, and your note on lines 5 to 6 of the model list, a file the first commit added and the second took out of the review,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.goneNote]),
          review: ReviewPage.reviewOf(
            source: ReviewSource.pr,
            url: PullReview.url,
            title: PullReview.title,
            github: PullReview.githubOf(),
            state: ReviewPage.stateOf(
              places: {'n1': (path: null, side: CodeSide.head)},
            ),
          ),
        ),
      );

      testWidgets(
        'when Threads and its row are clicked in its list, '
        'then its card opens under its row in the list, quoting its lines 5 and 6 as the first commit wrote them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Lines 5–6  model_list.dart');

          expect(cardUnderRow(tester, 'Lines 5–6  model_list.dart'), (
            under: true,
            quoted:
                '5   final List<Model> models;\n'
                '6   final Model? picked;',
          ));
        },
      );
    },
  );

  group(
    'Given the review given the window, and your note on lines 5 to 6 of the model list, a file the first commit added and the second removed, the review listing its removal,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.goneNote,
          files: [...ReviewPage.reviewOf().files, ReviewPage.modelListRemoved],
        ),
      );

      testWidgets(
        'when Threads and its row are clicked in its list, '
        'then its card opens under its row in the list, quoting its lines 5 and 6 as the first commit wrote them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Lines 5–6  model_list.dart');

          expect(cardUnderRow(tester, 'Lines 5–6  model_list.dart'), (
            under: true,
            quoted:
                '5   final List<Model> models;\n'
                '6   final Model? picked;',
          ));
        },
      );
    },
  );

  group(
    'Given the review given the window, and your note on lines 5 to 6 of the model list, a file the first commit added and the second made binary,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.goneNote,
          files: [...ReviewPage.reviewOf().files, ReviewPage.modelListBinary],
        ),
      );

      testWidgets(
        'when Threads and its row are clicked in its list, '
        'then its card opens under its row in the list, quoting its lines 5 and 6 as the first commit wrote them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Lines 5–6  model_list.dart');

          expect(cardUnderRow(tester, 'Lines 5–6  model_list.dart'), (
            under: true,
            quoted:
                '5   final List<Model> models;\n'
                '6   final Model? picked;',
          ));
        },
      );
    },
  );

  group(
    'Given the review given the window, and your note on lines 5 to 6 of the model list, which the server places there at the head, its file the second commit took back out of the review,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.placedBackend(
          ReviewPage.goneNote,
          path: '${ReviewPage.modelList}:5-6',
        ),
      );

      testWidgets(
        'when Threads and its row are clicked in its list, '
        'then its card opens under its row in the list, quoting its lines 5 and 6 as the first commit wrote them.',
        (tester) async {
          await startWithReview(tester, backend);
          await openReviewExpanded(tester);

          await clickRowInThreads(tester, 'Lines 5–6  model_list.dart');

          expect(cardUnderRow(tester, 'Lines 5–6  model_list.dart'), (
            under: true,
            quoted:
                '5   final List<Model> models;\n'
                '6   final Model? picked;',
          ));
        },
      );
    },
  );
}
