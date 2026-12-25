import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/highlight.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart' show SheetThread;
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/theme/highlight.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import '../support/builds.dart';
import '../support/buttons.dart' show pressedFace, toggleFaceOf;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/review_details.dart' show flashesOnce, phoneFlashOn;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'package:ruddr_flutter/src/widgets/tip.dart' show Tip;

// A review on the phone (A103; review.md, *Round 2: Ruddr's own*, The
// phone; round 2's pcontents and pthread): a page of its chat, its list in
// its groups, a file's code wrapped under its indent in a 66-point gutter,
// a change's box taking a finger's touch, an accepted change keeping its
// final code on the band (A150), a thread's sheet from its ringed lines, a
// note by a long
// press, Threads and Send notes in the page's sheet, and the system's Back
// stepping down.

/// The picker's lines 10, 11 and 13 at its head, and 42, the first of your
/// note's.
const line10 = '  Widget build(BuildContext context, WidgetRef ref) {';
const line11 = '    final models = ref.watch(modelsProvider);';
const line13 = '    return ModelList(models, picked: picked);';
const line42 = '    if (model == state) return;';

/// The line the picker's first change takes out, its first changed line,
/// where its box stands (round 4's *A check on each change*; A150).
const removed12 = '    return ModelList(models);';

/// The app bar's Threads, its count beside it.
Finder get phoneThreads => inReview(
  find.byWidgetPredicate(
    (widget) =>
        (widget is Tip && widget.tip == 'Threads') ||
        (widget is Text && widget.data == 'Threads'),
  ),
).first;

/// Send notes, first in the list's Threads (A500): the button whose icon is
/// its arrow up.
Finder get listSendNotes => inReviewList(
  find.ancestor(
    of: find.byWidgetPredicate(
      (widget) => widget is Glyph && widget.data == Glyphs.send,
    ),
    matching: find.byType(TouchTarget),
  ),
);

/// What the server was asked to mark, in order.
List<String> marksOf(FakeBackend backend) => [
  for (final mark in backend.reviewMarks)
    [...mark.changes, if (!mark.marked) 'taken back'].join(' '),
];

/// The picker's line 41, the first of its second change, which stands
/// below its first change and the 26 lines folded after it.
const below = 'void pick(Model model) {';

/// Where the line reading [text] stands down the window.
double topOf(WidgetTester tester, String text) =>
    tester.getTopLeft(phoneText(text)).dy;

/// The fold of the 26 lines between the picker's changes.
Finder get betweenFold => inPhoneCode(
  find.byWidgetPredicate(
    (widget) =>
        widget is ReviewFoldRow &&
        widget.fold is CodeFold &&
        (widget.fold as CodeFold).at == CodeFoldAt.between,
  ),
);

/// Its button that opens all of its 26 lines (round 5's `.cf.x`).
Finder get betweenDivider =>
    find.descendant(of: betweenFold, matching: find.text('All 26 lines'));

/// The picker's first change two lines long, two calls the first commit
/// added, before its second change.
const shortChange = ReviewChange(
  id: 'c1',
  newStart: 10,
  newCount: 2,
  commits: [ReviewPage.first],
  lines: [
    ReviewLine(
      kind: ReviewLineKind.added,
      newLine: 10,
      text: 'one();',
      commit: ReviewPage.first,
    ),
    ReviewLine(
      kind: ReviewLineKind.added,
      newLine: 11,
      text: 'two();',
      commit: ReviewPage.first,
    ),
  ],
);

/// Line [number] of a picker long enough to wrap on the phone.
String wrapping(int number) =>
    '    final value$number = combine(firstArgument, secondArgument, thirdArgument);';

/// The picker added whole, its lines reading [texts], and your note on its
/// line [noteOn], in [words].
FakeBackend pickerNotedOn(
  List<String> texts, {
  required int noteOn,
  required String words,
}) => ReviewPage.backend(
  review: ReviewPage.reviewOf(
    files: [
      ReviewFile(
        path: ReviewPage.picker,
        status: ReviewFileStatus.added,
        changes: [
          ReviewChange(
            id: 'c1',
            newStart: 1,
            newCount: texts.length,
            lines: [
              for (final (at, text) in texts.indexed)
                ReviewLine(
                  kind: ReviewLineKind.added,
                  newLine: at + 1,
                  text: text,
                  commit: ReviewPage.second,
                ),
            ],
            commits: const [ReviewPage.second],
          ),
        ],
      ),
    ],
  ),
  view: ReviewPage.viewOf([
    PageEntry(
      kind: PageEntryKind.note,
      at: DateTime(2026, 11, 6, 13, 50),
      id: 'n6',
      note: 'n6',
      words: words,
      path: '${ReviewPage.picker}:$noteOn',
      text: texts[noteOn - 1],
      address: ReviewPage.second,
    ),
  ]),
);

void main() {
  readsSemantics();

  // Changes or Whole file on the phone's head: one button, as Wrap is,
  // Whole file, in the accent's ink while the file shows whole (review.md,
  // *Changes or Whole file*).
  group(
    "Given Design pages open on the phone, the review of its branch in its chat, the picker's code opened, and a server that gives its files' texts by their blobs,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend()..sendsTexts = true);

      testWidgets(
        'when its Whole file toggle is tapped, '
        'then the picker shows whole, no fold standing, and the toggle stands pressed (page 93, rule 24).',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            (
              folds: foldsStanding.evaluate().length,
              face: toggleFaceOf(tester, wholeFileButton),
            ),
            (
              folds: 0,
              face: pressedFace(Palette.of(tester.element(phoneCode))),
            ),
          );
        },
      );

      testWidgets(
        'when its Whole file toggle is tapped twice, '
        'then its folds stand folded again, as many as before, and the toggle drawn as it was.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');
          final folds = foldsStanding.evaluate().length;
          final face = toggleFaceOf(tester, wholeFileButton);
          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);

          expect(
            (
              folds: foldsStanding.evaluate().length,
              face: toggleFaceOf(tester, wholeFileButton),
            ),
            (folds: folds, face: face),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the review of its branch in its chat, its lines wrapping, '
    "when the picker's code opens, "
    'then its Wrap toggle stands pressed, on the raised ground, its icon in ink, never in the accent (page 93, rule 24).',
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());

      await openOnPhone(tester, 'picker.dart');

      expect(
        toggleFaceOf(tester, reviewWrap),
        pressedFace(Palette.of(tester.element(phoneCode))),
      );
    },
  );

  // Whole file keeps your place on the phone as it does on the desktop:
  // the line at the code's top stays where it was as the folds open around
  // it, and as they fold back (A360; page 93, rule 12).
  group(
    "Given Design pages open on the phone, a review of lib/stops.dart in its chat, its 33 changes each adding a line every 30 lines from line 12, "
    "and its code opened, its line 401, its 14th change's first, scrolled to the code's top,",
    () {
      late FakeBackend backend;

      setUp(() => backend = StopsReview.backend());

      testWidgets('when its Whole file toggle is tapped, '
          'then line 401 stands where it stood.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'stops.dart');
        await putAtTopOf(tester, phoneCode, StopsReview.line(401));
        final stood = tester.getTopLeft(phoneLine(StopsReview.line(401))).dy;

        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(phoneLine(StopsReview.line(401))).dy,
          moreOrLessEquals(stood),
        );
      });

      testWidgets('when its Whole file toggle is tapped twice, '
          'then line 401 stands where it stood.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'stops.dart');
        await putAtTopOf(tester, phoneCode, StopsReview.line(401));
        final stood = tester.getTopLeft(phoneLine(StopsReview.line(401))).dy;
        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        await tester.tap(wholeFileButton);
        await letPageSettle(tester);

        expect(
          tester.getTopLeft(phoneLine(StopsReview.line(401))).dy,
          moreOrLessEquals(stood),
        );
      });
    },
  );

  // At the file's top too, the room above its first row counted (A367).
  testWidgets(
    'Given Design pages open on the phone, a review of lib/stops.dart in its chat, and its code opened at its top, the fold holding its first lines first, '
    'when its Whole file toggle is tapped, '
    'then line 1 stands where that fold stood.',
    (tester) async {
      await openReviewOnPhone(tester, StopsReview.backend());
      await openOnPhone(tester, 'stops.dart');
      final stood = tester
          .getTopLeft(foldHolding(tester, 1, code: phoneCode))
          .dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(phoneLine(StopsReview.line(1))).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, a review of lib/stops.dart in its chat, and its code opened whole at its top, line 1 first, '
    'when its Whole file toggle is tapped again, '
    'then the fold holding line 1 stands where line 1 stood.',
    (tester) async {
      await openReviewOnPhone(tester, StopsReview.backend());
      await openOnPhone(tester, 'stops.dart');
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      final stood = tester.getTopLeft(phoneLine(StopsReview.line(1))).dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(foldHolding(tester, 1, code: phoneCode)).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, a review of lib/stops.dart in its chat, and its code opened, scrolled 3 px down, into the room above the fold holding its first lines, '
    'when its Whole file toggle is tapped, '
    'then line 1 stands where that fold stood.',
    (tester) async {
      await openReviewOnPhone(tester, StopsReview.backend());
      await openOnPhone(tester, 'stops.dart');
      codeScrollIn(tester, phoneCode).jumpTo(3);
      await letPageSettle(tester);
      final stood = tester
          .getTopLeft(foldHolding(tester, 1, code: phoneCode))
          .dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(phoneLine(StopsReview.line(1))).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, a review of lib/stops.dart in its chat, and its code opened whole, scrolled 3 px down, into the room above line 1, '
    'when its Whole file toggle is tapped again, '
    'then the fold holding line 1 stands where line 1 stood.',
    (tester) async {
      await openReviewOnPhone(tester, StopsReview.backend());
      await openOnPhone(tester, 'stops.dart');
      await tester.tap(wholeFileButton);
      await letPageSettle(tester);
      codeScrollIn(tester, phoneCode).jumpTo(3);
      await letPageSettle(tester);
      final stood = tester.getTopLeft(phoneLine(StopsReview.line(1))).dy;

      await tester.tap(wholeFileButton);
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(foldHolding(tester, 1, code: phoneCode)).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  group(
    'Given Design pages open on the phone, the review of its branch in its chat, nothing marked yet,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        "when its card's Open review is tapped, "
        'then the review opens full screen on its list: Files and Commits, and the picker and its test in its tree, each with its changes left.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          expect(reviewListed(tester), [
            '3 changes to review',
            'Files',
            'Threads',
            'Commits',
            'In the review',
            '2 files · +7 −1',
            'ruddr_flutter',
            '3',
            'lib/src/shell',
            '2',
            'picker.dart',
            '2',
            'test/shell',
            '1',
            'picker_test.dart',
            '1',
          ]);
        },
      );

      testWidgets(
        "when Open review and the picker's row are tapped, "
        "then its code opens in the list's place, under the picker's name and its 2 changes.",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openOnPhone(tester, 'picker.dart');

          expect(
            (
              code: phoneCode.evaluate().length,
              list: reviewList.evaluate().length,
              head: inReview(
                find.text('picker.dart  2 changes', findRichText: true),
              ).evaluate().length,
            ),
            (code: 1, list: 0, head: 1),
          );
        },
      );

      testWidgets("when Open review and the picker's row are tapped, "
          'then midway its code is fading in over the list fading out.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(inReviewList(find.text('picker.dart')));
        await tester.pump();
        await tester.pump(midMotion);

        expect(opacityOf(tester, reviewList), inExclusiveRange(0, 1));
        expect(opacityOf(tester, phoneCode), inExclusiveRange(0, 1));
      });

      testWidgets("when Open review and the picker's row are tapped, "
          "then within motion.md's limit its code stands alone.", (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(inReviewList(find.text('picker.dart')));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            list: reviewList.evaluate().length,
            code: opacityOf(tester, phoneCode),
          ),
          (list: 0, code: 1.0),
        );
      });

      testWidgets(
        "when Open review and the picker's row are tapped, "
        'then line 13 wraps, its words under its indent as line 11’s stand, past line 10’s.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await openOnPhone(tester, 'picker.dart');

          final starts = [
            for (final line in [line10, line11, line13])
              tester.getTopLeft(phoneText(line.trimLeft())).dx,
          ];
          expect(starts[1], starts[2]);
          expect(starts[0], lessThan(starts[1]));
          expect(
            tester.getSize(phoneLine(line13.trimLeft())).height,
            greaterThan(tester.getSize(phoneLine('_keep(model);')).height),
          );
        },
      );

      testWidgets(
        "when Open review, the picker's row and its first change's box are tapped, "
        'then the server marks the change reviewed.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.tap(phoneBoxOn(removed12.trimLeft()));
          await letPageSettle(tester);

          expect(marksOf(backend), ['c1']);
        },
      );

      testWidgets(
        "when Open review and the picker's row are tapped, and a finger lands 16 points under its first change's box, "
        'then the server marks the change reviewed.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.tapAt(
            tester.getCenter(phoneBoxOn(removed12.trimLeft())) +
                const Offset(0, 16),
          );
          await letPageSettle(tester);

          expect(marksOf(backend), ['c1']);
        },
      );

      testWidgets(
        "when Open review, the picker's row and its first change's box are tapped, "
        'then its removed line folds away and its added lines stay, show diff at the first one\'s end.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.tap(phoneBoxOn(removed12.trimLeft()));
          await letPageSettle(tester);

          expect(
            (
              removed: phoneText(removed12.trimLeft()).evaluate().length,
              added: phoneText(line13.trimLeft()).evaluate().length,
              diff: inPhoneCode(
                find.bySemanticsLabel('show diff'),
              ).evaluate().length,
            ),
            (removed: 0, added: 1, diff: 1),
          );
        },
      );

      testWidgets(
        "when Open review and the picker's row are tapped, and line 42 is long pressed, "
        'then the sheet comes up with a new note on line 42.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.longPress(phoneText(line42.trimLeft()));
          await letPageSettle(tester);

          expect(
            inReviewSheet(find.text('On “picker.dart 42”')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Open review and the picker's row are tapped, line 42 is long pressed, and a note is written on it and sent, "
        'then the server keeps it on line 42 at the review’s head.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.longPress(phoneText(line42.trimLeft()));
          await letPageSettle(tester);
          await tester.enterText(
            inReviewSheet(find.byType(EditableText)),
            'Why here?',
          );
          await tester.pump();
          await tester.tap(inReviewSheet(find.text('Add note')));
          await letPageSettle(tester);

          expect(
            [
              for (final (page, entry) in backend.pageNotes)
                '$page ${entry.path} ${entry.address} ${entry.words}',
            ],
            [
              '${ReviewPage.id} ${ReviewPage.picker}:42 ${ReviewPage.second} Why here?',
            ],
          );
        },
      );

      testWidgets(
        "when Open review and the picker's row are tapped, and Android's Back is pressed, "
        'then the list stands again in the code’s place.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.binding.handlePopRoute();
          await letPageSettle(tester);

          expect(
            (
              list: reviewList.evaluate().length,
              code: phoneCode.evaluate().length,
            ),
            (list: 1, code: 0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the review of its branch in its chat, nothing marked yet, and reduced motion, '
    "when Open review and the picker's row are tapped, "
    'then the next frame shows its code alone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openReviewOnPhone(tester, ReviewPage.backend());

      await tester.tap(inReviewList(find.text('picker.dart')));
      await tester.pump();
      await tester.pump();

      expect(
        (
          list: reviewList.evaluate().length,
          code: opacityOf(tester, phoneCode),
          moving: moving(tester),
        ),
        (list: 0, code: 1.0, moving: false),
      );
    },
  );

  group(
    'Given Design pages open on the phone, your note on the review’s lines 42 to 43 waiting for Send notes,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
        ),
      );

      testWidgets("when Open review and the picker's row are tapped, "
          'then lines 42 and 43 are ringed in the gutter.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await openOnPhone(tester, 'picker.dart');

        expect(
          [
            for (final line in tester.widgetList<ReviewPhoneLine>(
              inPhoneCode(find.byType(ReviewPhoneLine)),
            ))
              if (line.thread != null) line.row.line.number,
          ],
          [42, 43],
        );
      });

      testWidgets(
        "when Open review and the picker's row are tapped, and line 42 is tapped, "
        'then the sheet comes up on your note’s thread, with its words, Resolve and its reply box.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.tap(phoneText(line42.trimLeft()));
          await letPageSettle(tester);

          expect(
            [
              inReviewSheet(find.textContaining(ReviewPage.note.words!)),
              inReviewSheet(find.bySemanticsLabel('Resolve')),
              inReviewSheet(find.byType(EditableText)),
            ].map((each) => each.evaluate().length),
            [1, 1, 1],
          );
        },
      );

      testWidgets(
        "when Open review and the picker's row are tapped, line 42 is tapped, and Android's Back is pressed, "
        "then the sheet goes, and the review's list stands on its Threads, your note among them.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');
          await tester.tap(phoneText(line42.trimLeft()));
          await letPageSettle(tester);

          await tester.binding.handlePopRoute();
          await letPageSettle(tester);

          expect(
            (
              sheet: inReviewSheet(find.byType(Text)).evaluate().length,
              note: inReviewList(
                find.textContaining(ReviewPage.note.words!, findRichText: true),
              ).hitTestable().evaluate().length,
            ),
            (sheet: 0, note: 1),
          );
        },
      );

      testWidgets(
        'when Open review and Threads are tapped, '
        'then its list stands on Threads, Send notes first in it, saying your note waits.',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(phoneThreads);
          await letPageSettle(tester);

          expect(
            [
              find.descendant(of: listSendNotes, matching: find.text('1')),
              find.descendant(
                of: listSendNotes,
                matching: find.text('Send notes'),
              ),
            ].map((each) => each.evaluate().length),
            [1, 1],
          );
        },
      );

      testWidgets('when Open review, Threads and Send notes are tapped, '
          'then the server gives the agent your note.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await tester.tap(phoneThreads);
        await letPageSettle(tester);

        await tester.tap(listSendNotes);
        await letPageSettle(tester);

        expect(backend.notesSent, [ReviewPage.id]);
      });

      testWidgets(
        "when Open review, its list's Threads and your note's row are tapped, "
        'then the sheet comes up on your note’s thread, with its words.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await tester.tap(threadsKey);
          await letPageSettle(tester);

          await tester.tap(inReviewList(findWords('Lines 42–43  picker.dart')));
          await letPageSettle(tester);

          expect(
            (
              threads: [
                for (final each in tester.widgetList<SheetThread>(
                  inReviewSheet(find.byType(SheetThread)),
                ))
                  each.note,
              ].join(', '),
              words: inReviewSheet(
                find.textContaining(ReviewPage.note.words!),
              ).evaluate().length,
            ),
            (threads: 'n1', words: 1),
          );
        },
      );

      testWidgets(
        'when Open review and Threads are tapped, '
        'then the list says your note is on lines 42 to 43 of picker.dart, no sheet over it (A500).',
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(phoneThreads);
          await letPageSettle(tester);

          expect(
            (
              rows: inReviewList(
                findWords('Lines 42–43  picker.dart'),
              ).evaluate().length,
              sheet: inReviewSheet(find.byType(Text)).evaluate().length,
            ),
            (rows: 1, sheet: 0),
          );
        },
      );
    },
  );

  group(
    'Given Design pages open on the phone, the review of its picker in its chat, nothing marked yet, its code open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets("when the first change's box is tapped, "
          'then midway the code below is gliding up toward its rest.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');
        final from = topOf(tester, below);

        await tester.tap(phoneBoxOn(removed12.trimLeft()));
        await tester.pump();
        await tester.pump(midMotion);
        final midway = topOf(tester, below);
        await letPageSettle(tester);
        final to = topOf(tester, below);

        expect(midway, inExclusiveRange(to, from));
      });

      testWidgets("when the first change's box is tapped, "
          "then within motion.md's limit its removed line has folded away.", (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');

        await tester.tap(phoneBoxOn(removed12.trimLeft()));
        await tester.pump();
        await tester.pump();
        await tester.pump(motionLimit);
        final within = topOf(tester, below);
        await letPageSettle(tester);

        expect(within, topOf(tester, below));
      });

      testWidgets(
        "when All 26 lines of the fold between the picker's changes is tapped, "
        'then the code below opens downward from where it stood, never above it.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');
          final from = topOf(tester, below);

          await tester.tap(betweenDivider);
          final tops = <double>[];
          for (var frame = 0; frame < 20; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
            tops.add(topOf(tester, below));
          }

          expect(tops.every((top) => top >= from), isTrue);
          expect(tops.last, greaterThan(from));
        },
      );

      testWidgets(
        "when All 26 lines of the fold between the picker's changes is tapped, "
        'then midway its lines are growing open, short of their height.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');
          final from = topOf(tester, below);

          await tester.tap(betweenDivider);
          await tester.pump();
          await tester.pump(midMotion);
          final midway = topOf(tester, below);
          await letPageSettle(tester);
          final to = topOf(tester, below);

          expect(midway, inExclusiveRange(from, to));
        },
      );

      testWidgets(
        "when All 26 lines of the fold between the picker's changes is tapped, "
        "then within motion.md's limit its lines stand open.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          await tester.tap(betweenDivider);
          await tester.pump();
          await tester.pump();
          await tester.pump(motionLimit);
          final within = topOf(tester, below);
          await letPageSettle(tester);

          expect(within, topOf(tester, below));
        },
      );
    },
  );

  testWidgets(
    "Given the picker's review on the phone with lib/long_picker.dart after it, its two changes 300 lines apart, folded between them, "
    'when long_picker.dart is opened, All 300 lines of its fold tapped and, once its lines come to rest, its code taken to its foot in one jump, '
    "then the fold's last line, line 302, shows there (A296: the phone's code stands as its layout does once its lines come to rest).",
    (tester) async {
      await openReviewOnPhone(tester, LongReview.backend());
      await openOnPhone(tester, 'long_picker.dart');
      await tester.tap(
        inPhoneCode(find.text('All ${LongReview.folded} lines')),
      );
      await letPageSettle(tester);

      codeScrollIn(tester, phoneCode).jumpTo(codeFootIn(tester, phoneCode));
      await letPageSettle(tester);

      expect(
        phoneLine(
          LongReview.pickerLine(LongReview.folded + 2),
        ).evaluate().length,
        1,
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the picker’s first change two lines long, its code open, '
    "when the first change's box is tapped, "
    'then the code below glides up to its rest, never past it.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: [
              const ReviewFile(
                path: ReviewPage.picker,
                changes: [shortChange, ReviewPage.keepChange],
              ),
            ],
          ),
        ),
      );
      await openOnPhone(tester, 'picker.dart');
      final from = topOf(tester, below);

      await tester.tap(phoneBoxOn('one();'));
      final tops = <double>[];
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        tops.add(topOf(tester, below));
      }
      final rest = tops.last;

      expect(tops.every((top) => top >= rest && top <= from), isTrue);
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the review of its picker in its chat, nothing marked yet, its code open, and reduced motion, '
    "when the first change's box is tapped, "
    'then the next frame shows its removed line gone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openReviewOnPhone(tester, ReviewPage.backend());
      await openOnPhone(tester, 'picker.dart');

      await tester.tap(phoneBoxOn(removed12.trimLeft()));
      await tester.pump();
      await tester.pump();

      expect(
        (
          removed: phoneText(removed12.trimLeft()).evaluate().length,
          moving: moving(tester),
        ),
        (removed: 0, moving: false),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the review of its picker in its chat, its first change marked, its code open, '
    'when show diff is tapped, '
    'then its removed line shows again, hide diff at its end.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            state: ReviewPage.stateOf(marked: {'c1'}),
          ),
        ),
      );
      await openOnPhone(tester, 'picker.dart');

      await tester.tap(inPhoneCode(find.bySemanticsLabel('show diff')));
      await letPageSettle(tester);

      expect(
        find
            .descendant(
              of: phoneLine(removed12.trimLeft()),
              matching: find.bySemanticsLabel('hide diff'),
            )
            .evaluate()
            .length,
        1,
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the review of its picker in its chat, its code open, and reduced motion, '
    "when All 26 lines of the fold between the picker's changes is tapped, "
    'then the next frame shows its lines open, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openReviewOnPhone(tester, ReviewPage.backend());
      await openOnPhone(tester, 'picker.dart');

      await tester.tap(betweenDivider);
      await tester.pump();
      await tester.pump();

      expect(
        (
          line15: phoneText(
            ReviewPage.pickerAtHead[14].trimLeft(),
          ).evaluate().length,
          moving: moving(tester),
        ),
        (line15: 1, moving: false),
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the picker 80 lines long with its lines wrapping, and your note on its line 40, '
    'when Open review, Threads and your note’s row are tapped, and the sheet put away by Back, '
    'then line 40 stands in the code’s sight.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        pickerNotedOn(
          [
            for (var number = 1; number <= 80; number++)
              number == 40 ? 'lineForty();' : wrapping(number),
          ],
          noteOn: 40,
          words: 'Why forty?',
        ),
      );

      await tester.tap(phoneThreads);
      await letPageSettle(tester);
      await tester.tap(
        inReviewList(find.textContaining('Why forty?', findRichText: true)),
      );
      await letPageSettle(tester);
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);

      expect(
        tester
            .getRect(phoneCode)
            .contains(tester.getCenter(phoneText('lineForty();'))),
        isTrue,
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the picker 200 lines long, its first 100 short and the rest wrapping, and your note on its line 150, '
    'when Open review, Threads and your note’s row are tapped, and the sheet put away by Back, '
    'then line 150 stands in the code’s sight.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        pickerNotedOn(
          [
            for (var number = 1; number <= 200; number++)
              number == 150
                  ? 'lineOneFifty();'
                  : number <= 100
                  ? 'step$number();'
                  : wrapping(number),
          ],
          noteOn: 150,
          words: 'Why one fifty?',
        ),
      );

      await tester.tap(phoneThreads);
      await letPageSettle(tester);
      await tester.tap(
        inReviewList(find.textContaining('Why one fifty?', findRichText: true)),
      );
      await letPageSettle(tester);
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);

      expect(
        tester
            .getRect(phoneCode)
            .contains(tester.getCenter(phoneText('lineOneFifty();'))),
        isTrue,
      );
    },
  );

  testWidgets(
    'Given Design pages open on the phone, the picker 200 lines long, its first 100 short and the rest wrapping, its code open at its top, and your note on its line 150, '
    'when Threads and your note’s row are tapped, '
    'then the code jumps near line 150 and glides no further than motion.md’s last stretch.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        pickerNotedOn(
          [
            for (var number = 1; number <= 200; number++)
              number == 150
                  ? 'lineOneFifty();'
                  : number <= 100
                  ? 'step$number();'
                  : wrapping(number),
          ],
          noteOn: 150,
          words: 'Why one fifty?',
        ),
      );
      await openOnPhone(tester, 'picker.dart');
      await tester.tap(phoneThreads);
      await letPageSettle(tester);
      double scrolled() =>
          tester.widget<ReviewPhoneCode>(phoneCode).scroll.offset;
      final from = scrolled();

      await tester.tap(
        inReviewList(find.textContaining('Why one fifty?', findRichText: true)),
      );
      final offsets = <double>[];
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
        offsets.add(scrolled());
      }
      final jumped = offsets.firstWhere((offset) => offset != from);
      final glided = offsets.last - jumped;

      expect(glided, greaterThan(0.0));
      expect(glided, lessThanOrEqualTo(Motion.landingGlide));
    },
  );

  // motion.md, *The review*: going to a change pulses it (review/p4 A;
  // L315), the lines it lands on alone building for their flash (A320).
  group(
    'Given Design pages open on the phone, the picker 100 lines long, and your note on its line 60,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = pickerNotedOn(
          [
            for (var number = 1; number <= 100; number++)
              number == 60 ? _sixty : 'step$number();',
          ],
          noteOn: 60,
          words: 'Why sixty?',
        ),
      );

      testWidgets(
        "when Open review, the picker's row, Threads and your note's row are tapped, and the frames pass as the code goes there, "
        'then line 60 flashes once as the code lands and settles to no flash.',
        (tester) async {
          await _openThreadsOf(tester, backend);

          await tester.tap(
            inReviewList(find.textContaining('Why sixty?', findRichText: true)),
          );
          final flashes = <double?>[];
          for (var frame = 0; frame < 40; frame++) {
            await tester.pump(Motion.full.short ~/ 4);
            flashes.add(phoneFlashOn(tester, _sixty));
          }

          expect(
            (once: flashesOnce(flashes), last: flashes.last),
            (once: true, last: 0.0),
          );
        },
      );

      testWidgets(
        "when Open review, the picker's row, Threads and your note's row are tapped, and the frames pass as the code goes there, "
        'then neither the review nor its code builds in any of the frames line 60 flashes in.',
        (tester) async {
          await _openThreadsOf(tester, backend);

          await tester.tap(
            inReviewList(find.textContaining('Why sixty?', findRichText: true)),
          );
          final frames = <({int pane, int code, double? flash})>[];
          for (var frame = 0; frame < 40; frame++) {
            var code = 0;
            final pane = await buildsOf<ReviewPane>(() async {
              code = await buildsOf<ReviewPhoneCode>(
                () => tester.pump(Motion.full.short ~/ 4),
              );
            });
            frames.add((
              pane: pane,
              code: code,
              flash: phoneFlashOn(tester, _sixty),
            ));
          }

          final flashing = frames.where((frame) => (frame.flash ?? 0) > 0);
          expect(
            (
              flashed: flashing.isNotEmpty,
              pane: flashing.fold(0, (all, frame) => all + frame.pane),
              code: flashing.fold(0, (all, frame) => all + frame.code),
            ),
            (flashed: true, pane: 0, code: 0),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Design pages open on the phone, the picker 100 lines long, your note on its line 60, and the system's animations off, "
    "when Open review, the picker's row, Threads and your note's row are tapped, and the frames pass, "
    'then line 60 comes in sight, with no flash in any frame.',
    (tester) async {
      setReducedMotion(tester);
      await _openThreadsOf(
        tester,
        pickerNotedOn(
          [
            for (var number = 1; number <= 100; number++)
              number == 60 ? _sixty : 'step$number();',
          ],
          noteOn: 60,
          words: 'Why sixty?',
        ),
      );

      await tester.tap(
        inReviewList(find.textContaining('Why sixty?', findRichText: true)),
      );
      final flashes = <double?>[];
      for (var frame = 0; frame < 20; frame++) {
        await tester.pump(Motion.full.short ~/ 4);
        flashes.add(phoneFlashOn(tester, _sixty));
      }

      expect(
        (
          inSight: flashes.last != null,
          flashed: flashes.any((flash) => (flash ?? 0) > 0),
        ),
        (inSight: true, flashed: false),
      );
    },
  );

  group(
    'Given Design pages open on the phone, the review of its picker in its chat, its code not read yet by its language, the picker open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        "when its language's code comes, "
        "then line 12 draws its keyword in the keywords' colour, under its indent.",
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withCode(ReviewPage.picker, ReviewPage.pickerCode),
          );
          await letPageSettle(tester);

          expect(
            colourOf(
              tester,
              codeTextOf('final picked = ref.watch(pickedProvider);'),
              'final',
            ),
            codeColorOf(
              CodeKind.keyword,
              Palette.of(tester.element(phoneCode)),
            ),
          );
        },
      );

      testWidgets("when its language's code comes, "
          'then no line moves, wrapped ones too.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'picker.dart');
        List<Rect> places() => [
          for (final line in [
            'Widget build(BuildContext context, WidgetRef ref) {',
            'return ModelList(models, picked: picked);',
            'if (model == state) return;',
          ])
            tester.getRect(codeTextOf(line)),
        ];
        final before = places();

        backend.tellReview(
          backend
              .reviewOf(ReviewPage.id)!
              .withCode(ReviewPage.picker, ReviewPage.pickerCode),
        );
        await letPageSettle(tester);

        expect(places(), before);
      });

      testWidgets(
        "when its language's code comes, "
        'then the fold above its second change names that change’s symbol, PickerView.pick.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'picker.dart');

          backend.tellReview(
            backend
                .reviewOf(ReviewPage.id)!
                .withCode(ReviewPage.picker, ReviewPage.pickerCode),
          );
          await letPageSettle(tester);

          expect(
            inPhoneCode(find.bySemanticsLabel('26 lines, PickerView.pick')),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Design pages' review on the phone, its notes going together, your note on lines 42 to 43 sent, a follow-up of yours waiting to go, and its agent's reply after it,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          row: ReviewPage.row.copyWith(
            notes: PageNotes.together,
            sentUpTo: 1,
            watchedUpTo: 1,
          ),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PageEntry(
              kind: PageEntryKind.write,
              at: DateTime(2026, 11, 6, 13, 51),
              id: 'n2',
              note: 'n1',
              words: 'What happens with the default?',
            ),
            PageEntry(
              kind: PageEntryKind.reply,
              at: ReviewPage.reply.at,
              id: 'n3',
              note: 'n1',
              words: ReviewPage.reply.words,
            ),
          ]),
        ),
      );

      testWidgets('when the review opens, '
          'then Threads counts the 1 thread waiting on you, its reply.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        expect(
          find.descendant(of: phoneThreads, matching: find.text('1')),
          findsOneWidget,
        );
      });

      testWidgets('when the review opens and Threads is tapped, '
          'then its list has the thread under Waiting on you.', (tester) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(phoneThreads);
        await letPageSettle(tester);

        expect(inReviewList(find.text('WAITING ON YOU')), findsOneWidget);
      });

      testWidgets('when the review opens and Threads is tapped, '
          "then the list's Send notes counts the 1 follow-up waiting to go.", (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);

        await tester.tap(phoneThreads);
        await letPageSettle(tester);

        expect(
          find.descendant(of: listSendNotes, matching: find.text('1')),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given PR #212's review on the phone, its notes going together, your reply in tvaldez's thread on the picker's lines 42 to 43 not sent yet, and his comment on GitHub after it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PullReview.backend(
          thread: [
            PageEntry(
              kind: PageEntryKind.note,
              at: DateTime.utc(2026, 11, 23, 11),
              id: 'n4',
              note: 'n4',
              words: 'The second pick keeps nothing.',
              path: '${ReviewPage.picker}:42-43',
              github: 501,
            ),
          ],
          github: PullReview.githubOf(
            threads: [
              ReviewGitHubThread(
                id: 501,
                path: ReviewPage.picker,
                line: 43,
                startLine: 42,
                side: CodeSide.head,
                commit: ReviewPage.second,
                comments: [
                  ...PullReview.thread.comments,
                  ReviewGitHubComment(
                    id: 502,
                    who: 'tvaldez',
                    at: DateTime.utc(2026, 11, 23, 12),
                    body: 'Does a second pick ever come?',
                  ),
                ],
              ),
            ],
          ),
        );
      });

      testWidgets(
        'when it opens and Threads is tapped, '
        'then Threads counts the thread, its list has it under Waiting on you, and Send notes counts your reply.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          final badge = find
              .descendant(of: phoneThreads, matching: find.text('1'))
              .evaluate()
              .length;

          await tester.tap(phoneThreads);
          await letPageSettle(tester);

          expect(
            (
              badge: badge,
              waiting: inReviewList(
                find.text('WAITING ON YOU'),
              ).evaluate().length,
              sends: find
                  .descendant(of: listSendNotes, matching: find.text('1'))
                  .evaluate()
                  .length,
            ),
            (badge: 1, waiting: 1, sends: 1),
          );
        },
      );

      testWidgets(
        'when it opens and Threads is tapped, '
        "then the thread's row in its list doesn't say it's not sent, his comment its last word.",
        (tester) async {
          await openReviewOnPhone(tester, backend);

          await tester.tap(phoneThreads);
          await letPageSettle(tester);

          expect(
            (
              rows: inReviewList(
                find.textContaining('tvaldez: ', findRichText: true),
              ).evaluate().length,
              notSent: inReviewList(find.text('Not sent')).evaluate().length,
            ),
            (rows: 1, notSent: 0),
          );
        },
      );
    },
  );
}

/// The picker's line 60 where your note stands, past its spaces.
const _sixty = 'pickSixty();';

/// Opens [backend]'s review on the phone, its picker, and its threads in
/// its list over it, as a tap on each does, and waits out what each moves.
Future<void> _openThreadsOf(WidgetTester tester, FakeBackend backend) async {
  await openReviewOnPhone(tester, backend);
  await openOnPhone(tester, 'picker.dart');
  await tester.tap(phoneThreads);
  await letPageSettle(tester);
}
