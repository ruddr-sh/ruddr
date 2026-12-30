import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewCommitDiff;
import 'package:ruddr_flutter/src/shell/review_code.dart'
    show ReviewPhoneCode, ReviewPhoneLine;

import '../shell/files_test.dart' show socketPathRows;
import '../shell/review_note_in_sight_test.dart' show helpers, reviewOfLines;
import '../support/files_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart' show largestText, setTextScale;
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/selection.dart' show longPressAt;
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show inFileScreen, inFileSheet, showFilesOnPhone;
import 'staged_test.dart' show hapticsHeard;

// A note on the phone takes the lines a finger holds (A530; review.md;
// design page 127, *A note on several lines, on the phone*): held on a
// line, dragged on over others, and the note opens on all of them as it
// lifts, in a review, in Files and in History alike.

/// Holds a finger on [line] until it's taken.
Future<TestGesture> holdOn(WidgetTester tester, Finder line) =>
    longPressAt(tester, tester.getCenter(line));

/// Drags [finger] on to [line].
Future<void> dragOnTo(
  WidgetTester tester,
  TestGesture finger,
  Finder line,
) async {
  await finger.moveTo(tester.getCenter(line));
  await tester.pump();
}

/// Lifts [finger], and waits out what that moves.
Future<void> lift(WidgetTester tester, TestGesture finger) async {
  await finger.up();
  await letPageSettle(tester);
}

/// The numbers of the lines the phone's code shades as a note's, down it.
String linesTaken(WidgetTester tester) => [
  for (final line in tester.widgetList<ReviewPhoneLine>(
    inPhoneCode(find.byType(ReviewPhoneLine)),
  ))
    if (line.taken != null) line.row.line.number,
].join(' ');

/// How far down the phone's code stands scrolled, and how far it goes.
({double at, double end}) scrolledOf(WidgetTester tester) {
  final position = tester.widget<ReviewPhoneCode>(phoneCode).scroll.position;
  return (at: position.pixels, end: position.maxScrollExtent);
}

/// Draws [count] of the phone's frames, the finger still where it is.
Future<void> keepForFrames(WidgetTester tester, int count) async {
  for (var frame = 0; frame < count; frame++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Draws the phone's frames, the finger still where it is, until the code
/// stands scrolled [down] to its last line, or up to its first.
Future<void> keepUntilAtEnd(WidgetTester tester, {required bool down}) async {
  for (var frame = 0; frame < 1000; frame++) {
    final (:at, :end) = scrolledOf(tester);
    if (at == (down ? end : 0)) return;
    await tester.pump(const Duration(milliseconds: 16));
  }
  fail('The code never came to its ${down ? 'last' : 'first'} line.');
}

void main() {
  readsSemantics();

  group(
    'Given the review of helpers.dart, 120 lines long, open on the phone at its first line,',
    () {
      late FakeBackend backend;

      setUp(() => backend = reviewOfLines(120));

      testWidgets('when a finger is held on line 5, '
          'then the line is taken with one vibration, and no note opens yet.', (
        tester,
      ) async {
        final vibrations = hapticsHeard(tester);
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'helpers.dart');

        await holdOn(tester, phoneText('line5'));
        await letPageSettle(tester);

        expect(
          (
            taken: linesTaken(tester),
            vibrations: vibrations.length,
            note: inReviewSheet(find.textContaining('On “')).evaluate().length,
          ),
          (taken: '5', vibrations: 1, note: 0),
        );
      });

      testWidgets('when a finger held on line 5 is dragged down to line 9, '
          'then lines 5 to 9 are taken, and no note opens yet.', (
        tester,
      ) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'helpers.dart');
        final finger = await holdOn(tester, phoneText('line5'));

        await dragOnTo(tester, finger, phoneText('line9'));

        expect(
          (
            taken: linesTaken(tester),
            note: inReviewSheet(find.textContaining('On “')).evaluate().length,
          ),
          (taken: '5 6 7 8 9', note: 0),
        );
      });

      testWidgets(
        'when a finger held on line 5 is dragged down to line 9 and lifted, '
        'then a new note opens on lines 5 to 9.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          final finger = await holdOn(tester, phoneText('line5'));
          await dragOnTo(tester, finger, phoneText('line9'));

          await lift(tester, finger);

          expect(
            inReviewSheet(find.text('On “helpers.dart 5–9”')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when a finger held on line 5 is dragged up to line 2 and lifted, '
        'then a new note opens on lines 2 to 5.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          final finger = await holdOn(tester, phoneText('line5'));
          await dragOnTo(tester, finger, phoneText('line2'));

          await lift(tester, finger);

          expect(
            inReviewSheet(find.text('On “helpers.dart 2–5”')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when a finger held on line 5 is dragged down to line 9 and back to line 7, '
        'then lines 8 and 9 are given up.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          final finger = await holdOn(tester, phoneText('line5'));
          await dragOnTo(tester, finger, phoneText('line9'));

          await dragOnTo(tester, finger, phoneText('line7'));

          expect(linesTaken(tester), '5 6 7');
        },
      );

      testWidgets(
        'when a finger held on line 5 is dragged down to line 9, back to line 5 and lifted, '
        'then a new note opens on line 5 alone.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          final finger = await holdOn(tester, phoneText('line5'));
          await dragOnTo(tester, finger, phoneText('line9'));
          await dragOnTo(tester, finger, phoneText('line5'));

          await lift(tester, finger);

          expect(
            inReviewSheet(find.text('On “helpers.dart 5”')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when a finger held on line 5 is dragged to the code's foot, kept there until the code has scrolled to its last line, and lifted, "
        'then a new note opens on lines 5 to 120.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          final finger = await holdOn(tester, phoneText('line5'));
          await finger.moveTo(
            tester.getRect(phoneCode).bottomCenter - const Offset(0, 4),
          );
          await keepUntilAtEnd(tester, down: true);

          await lift(tester, finger);

          expect(
            inReviewSheet(find.text('On “helpers.dart 5–120”')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when the code is scrolled to its foot, and a finger held on line 118 is dragged to its top, kept there until the code has scrolled to its first line, and lifted, "
        'then a new note opens on lines 1 to 118.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          await takeCodeInToFoot(tester, phoneCode);
          final finger = await holdOn(tester, phoneText('line118'));
          await finger.moveTo(
            tester.getRect(phoneCode).topCenter + const Offset(0, 4),
          );
          await keepUntilAtEnd(tester, down: false);

          await lift(tester, finger);

          expect(
            inReviewSheet(find.text('On “helpers.dart 1–118”')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when a finger held on line 5 is dragged near the code's foot, and then nearer it, for as long, "
        'then the code scrolls farther the second time.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          final finger = await holdOn(tester, phoneText('line5'));
          final foot = tester.getRect(phoneCode).bottomCenter;

          await finger.moveTo(foot - const Offset(0, 35));
          await keepForFrames(tester, 20);
          final near = scrolledOf(tester).at;
          await finger.moveTo(foot - const Offset(0, 5));
          await keepForFrames(tester, 20);
          final nearer = scrolledOf(tester).at - near;

          expect((near > 0, nearer > near), (true, true));
        },
      );

      testWidgets(
        "when a note's sheet is up on line 3, and a finger held on line 5 is dragged to 36 points over the sheet and kept there, "
        'then the code scrolls on.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          await lift(tester, await holdOn(tester, phoneText('line3')));
          final before = scrolledOf(tester).at;
          final finger = await holdOn(tester, phoneText('line5'));

          await finger.moveTo(
            tester.getRect(reviewSheet).topCenter - const Offset(0, 36),
          );
          await keepForFrames(tester, 20);

          expect(scrolledOf(tester).at, greaterThan(before));
        },
      );

      testWidgets(
        'when a finger held on line 5 is dragged down to line 9, a second finger lands, and both are lifted, '
        'then no line is taken, and no note opens.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          final finger = await holdOn(tester, phoneText('line5'));
          await dragOnTo(tester, finger, phoneText('line9'));

          final second = await tester.startGesture(
            tester.getCenter(phoneText('line20')),
          );
          await tester.pump();
          await second.up();
          await lift(tester, finger);

          expect(
            (
              taken: linesTaken(tester),
              note: inReviewSheet(
                find.textContaining('On “'),
              ).evaluate().length,
            ),
            (taken: '', note: 0),
          );
        },
      );

      testWidgets(
        'when a finger held on line 5 is dragged down to line 9, and a call takes the screen, '
        'then no line is taken, and no note opens.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          final finger = await holdOn(tester, phoneText('line5'));
          await dragOnTo(tester, finger, phoneText('line9'));

          await finger.cancel();
          await letPageSettle(tester);

          expect(
            (
              taken: linesTaken(tester),
              note: inReviewSheet(
                find.textContaining('On “'),
              ).evaluate().length,
            ),
            (taken: '', note: 0),
          );
        },
      );

      testWidgets('when a finger is dragged up 200 px from line 20 at once, '
          'then the code scrolls, and no line is taken.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'helpers.dart');

        await tester.drag(phoneText('line20'), const Offset(0, -200));
        await letPageSettle(tester);

        expect(
          (scrolled: scrolledOf(tester).at > 0, taken: linesTaken(tester)),
          (scrolled: true, taken: ''),
        );
      });

      testWidgets(
        "when Wrap is turned off, and a finger held on line 5 is dragged down to line 9 and lifted, "
        'then a new note opens on lines 5 to 9.',
        (tester) async {
          await openReviewOnPhone(tester, backend);
          await openOnPhone(tester, 'helpers.dart');
          await tester.tap(reviewWrap);
          await letPageSettle(tester);
          final finger = await holdOn(tester, phoneText('line5'));
          await dragOnTo(tester, finger, phoneText('line9'));

          await lift(tester, finger);

          expect(
            inReviewSheet(find.text('On “helpers.dart 5–9”')),
            findsOneWidget,
          );
        },
      );

      testWidgets("when a screen reader's long press is made on line 5, "
          'then a new note opens on line 5.', (tester) async {
        await openReviewOnPhone(tester, backend);
        await openOnPhone(tester, 'helpers.dart');
        final line = tester.getSemantics(phoneText('line5')).id;

        tester.semantics.longPress(
          find.semantics.byPredicate((node) => node.id == line),
        );
        await letPageSettle(tester);

        expect(inReviewSheet(find.text('On “helpers.dart 5”')), findsOneWidget);
      });
    },
  );

  testWidgets(
    "Given the review of picker.dart open on the phone, the lines between its two changes folded, "
    'when a finger held on line 13 is dragged past them to line 43 and lifted, '
    "then a new note opens on lines 13 to 43, as the desktop's drag says them.",
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());
      await openOnPhone(tester, 'picker.dart');
      final finger = await holdOn(
        tester,
        phoneText('return ModelList(models, picked: picked);'),
      );
      await dragOnTo(tester, finger, phoneText('state = model;'));

      await lift(tester, finger);

      expect(
        inReviewSheet(find.text('On “picker.dart 13–43”')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given the review of picker.dart open on the phone, your note's thread on its lines 42 to 43, "
    'when a finger held on line 41 is dragged over them to line 44 and lifted, '
    'then a new note opens on lines 41 to 44.',
    (tester) async {
      await openReviewOnPhone(
        tester,
        ReviewPage.backend(view: ReviewPage.viewOf([ReviewPage.note])),
      );
      await openOnPhone(tester, 'picker.dart');
      final finger = await holdOn(
        tester,
        phoneText('void pick(Model model) {'),
      );
      await dragOnTo(tester, finger, phoneText('_keep(model);'));

      await lift(tester, finger);

      expect(
        inReviewSheet(find.text('On “picker.dart 41–44”')),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given socket_path.dart open in kestrel's Files on the phone, its long lines wrapped, "
    'when a finger held on line 8 is dragged down to line 12 and lifted, '
    'then a new note opens on lines 8 to 12.',
    (tester) async {
      await showFilesOnPhone(
        tester,
        CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );
      await openInTree(tester, socketPathRows);
      final finger = await holdOn(
        tester,
        inFileScreen(
          lineTextReading('if (runtime == null || runtime.isEmpty) {'),
        ),
      );
      await dragOnTo(tester, finger, inFileScreen(lineTextReading(');')));

      await lift(tester, finger);

      expect(
        inFileSheet(
          find.text('On “socket_path.dart 8–12”', findRichText: true),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given picker.dart open in the review's History on the phone, on its second commit, "
    'when a finger held on line 12 is dragged down to line 13 and lifted, '
    'then a new note opens on lines 12 to 13.',
    (tester) async {
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          commitDiffs: [ReviewPage.secondDiffWhole],
          commitTexts: ReviewPage.secondTexts,
        ),
      );
      await tester.tap(historyFileRow(ReviewPage.picker));
      await letPageSettle(tester);
      final finger = await holdOn(
        tester,
        historyLine('    final picked = ref.watch(pickedProvider);'),
      );
      await dragOnTo(
        tester,
        finger,
        historyLine('    return ModelList(models, picked: picked);'),
      );

      await lift(tester, finger);

      expect(
        inReviewSheet(find.text('On “picker.dart 12–13”')),
        findsOneWidget,
      );
    },
  );

  group(
    "Given helpers.dart, 120 lines long, open in the review's History on the phone, scrolled until its commit's header and its own row stand pinned over its lines, and a finger held on line 35,",
    () {
      Future<TestGesture> holdUnderPinned(WidgetTester tester) async {
        await openHistoryOnPhone(
          tester,
          ReviewPage.backend(
            commitDiffs: [
              ReviewCommitDiff(
                key: ReviewPage.second,
                sha: ReviewPage.second,
                parent: ReviewPage.first,
                files: [ReviewPage.addedLines(helpers, 120)],
              ),
            ],
          ),
        );
        await tester.tap(historyFileRow(helpers));
        await letPageSettle(tester);
        await tester.dragFrom(
          tester.getCenter(phoneCode),
          const Offset(0, -300),
        );
        await letPageSettle(tester);
        await tester.dragFrom(
          tester.getCenter(phoneCode),
          const Offset(0, -300),
        );
        await letPageSettle(tester);
        return holdOn(tester, historyLine('line35'));
      }

      testWidgets(
        "when it is dragged up onto the commit's header, "
        'then the first line taken is the first in sight under the pinned rows.',
        (tester) async {
          final finger = await holdUnderPinned(tester);
          final pinned = tester.getRect(historyFileRow(helpers).first).bottom;
          final inSight = [
            for (final line in find.byType(ReviewPhoneLine).evaluate())
              if (tester.getRect(find.byWidget(line.widget)).bottom > pinned)
                (line.widget as ReviewPhoneLine).row.line.number,
          ].first;

          await finger.moveTo(
            tester.getRect(phoneCode).topCenter + const Offset(0, 4),
          );
          await tester.pump();

          expect(linesTaken(tester).split(' ').first, '$inSight');
        },
      );

      testWidgets(
        "when it is dragged to just under the file's row, kept there until the code has scrolled to its first line, and lifted, "
        'then a new note opens on lines 1 to 35.',
        (tester) async {
          final finger = await holdUnderPinned(tester);
          await finger.moveTo(
            tester.getRect(historyFileRow(helpers).first).bottomCenter +
                const Offset(0, 10),
          );
          for (var frame = 0; frame < 300; frame++) {
            await tester.pump(const Duration(milliseconds: 16));
          }

          await lift(tester, finger);

          expect(
            inReviewSheet(find.text('On “helpers.dart 1–35”')),
            findsOneWidget,
          );
        },
      );
    },
  );

  testWidgets(
    "Given helpers.dart, 120 lines long, open in the review's History on the phone at its largest text, line 20's foot behind that of the file's pinned row, and a finger held on line 25, "
    "when it is dragged up onto the commit's header, "
    'then the first line taken is line 21, the first in sight.',
    (tester) async {
      setTextScale(tester, largestText);
      await openHistoryOnPhone(
        tester,
        ReviewPage.backend(
          commitDiffs: [
            ReviewCommitDiff(
              key: ReviewPage.second,
              sha: ReviewPage.second,
              parent: ReviewPage.first,
              files: [ReviewPage.addedLines(helpers, 120)],
            ),
          ],
        ),
      );
      await tester.tap(historyFileRow(helpers));
      await letPageSettle(tester);
      final position = codeScrollIn(tester, phoneCode);
      while (historyLine('line25').evaluate().isEmpty) {
        position.jumpTo(position.pixels + 200);
        await tester.pump();
      }
      await letPageSettle(tester);
      // Behind the row's foot by less than the row has grown with its words.
      position.jumpTo(
        position.pixels +
            tester.getBottomLeft(historyLine('line20')).dy -
            tester.getBottomLeft(historyFileRow(helpers).first).dy +
            8,
      );
      await letPageSettle(tester);
      final finger = await holdOn(tester, historyLine('line25'));

      await finger.moveTo(
        tester.getRect(phoneCode).topCenter + const Offset(0, 4),
      );
      await tester.pump();

      expect(linesTaken(tester).split(' ').first, '21');
    },
  );
}
