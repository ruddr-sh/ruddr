import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PanelKind, sidePanelProvider;

import '../support/app.dart' show showChat;
import '../support/calls.dart' show containerOf;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/focus.dart' show chatRowOf;
import '../support/motion.dart' show motionLimit, settle;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/threads.dart' show iconNamed;
import 'review_card_test.dart' show boxInCode;
import 'review_notes_test.dart' show ctrlClick;

// A review you come back to stands where you left it (L627; shell.md,
// *Opens where you left it*): the same file at the same line, found again by
// the code it's on, a new note's box you were writing in sight.

const _quay = 'lib/quay.dart';

/// Quay's 200 lines, as the second commit added them.
final _quayLines = [for (var n = 1; n <= 200; n++) 'berth$n'];

/// The review with quay.dart, a file added whole, reading [lines] at its
/// head, whose text is [blob].
Review _withQuay(List<String> lines, {required String blob, bool at3 = false}) {
  final files = [
    ...ReviewPage.reviewOf().files,
    ReviewFile(
      path: _quay,
      status: ReviewFileStatus.added,
      newBlob: blob,
      changes: [
        ReviewChange(
          id: _quay,
          newStart: 1,
          newCount: lines.length,
          commits: const [ReviewPage.second],
          lines: [
            for (final (at, text) in lines.indexed)
              ReviewLine(
                kind: ReviewLineKind.added,
                newLine: at + 1,
                text: text,
                commit: ReviewPage.second,
              ),
          ],
        ),
      ],
    ),
  ];
  final review = at3
      ? ReviewPage.atThird(files: files)
      : ReviewPage.reviewOf(files: files);
  return review.withTexts({blob: lines.join('\n')});
}

Review get _atSecond => _withQuay(_quayLines, blob: 'quay-second');

/// The review once a third commit wrote sixty lines over quay.dart's line
/// [n].
Review _sixtyOver(int n) => _withQuay(
  [
    ..._quayLines.take(n - 1),
    for (var each = 1; each <= 60; each++) 'crane$each',
    ..._quayLines.skip(n - 1),
  ],
  blob: 'quay-third',
  at3: true,
);

/// [review] as the server sends it before quay.dart's lines and its text.
Review _beforeItsLines(Review review) => ReviewPage.atThird(
  files: [
    for (final file in review.files)
      if (file.path == _quay)
        file.withChanges([
          for (final change in file.changes)
            ReviewChange(
              id: change.id,
              newStart: change.newStart,
              newCount: change.newCount,
              commits: change.commits,
              lines: const [],
            ),
        ], linesIn: false)
      else
        file,
  ],
);

/// How far down the window quay.dart's line reading [text] stands.
double _topOf(WidgetTester tester, String text) =>
    tester.getTopLeft(codeLine(text)).dy;

/// Opens another chat, and waits out what that moves.
Future<void> _openAnotherChat(WidgetTester tester) async {
  await tester.tap(chatRowOf(DecisionsPage.brief.name));
  await letPageSettle(tester);
}

/// Opens the review's chat again, and waits out what that moves.
Future<void> _comeBack(WidgetTester tester) async {
  await tester.tap(chatRowOf(DecisionsPage.designPages.name));
  await settle(tester);
}

/// Whether the new note's box stands whole in the code's view.
bool _boxWhole(WidgetTester tester) {
  final view = tester.getRect(reviewCodeView).inflate(0.5);
  final box = tester.getRect(boxInCode);
  return view.contains(box.topLeft) && view.contains(box.bottomRight);
}

void main() {
  readsSemantics();

  group(
    "Given the review docked beside Design pages on quay.dart, its line 120 under the bar,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: _atSecond));

      /// Opens quay.dart in the docked review, and scrolls it to its line
      /// 120: how far down the window that line stands.
      Future<double> readTo120(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDockedOnFile(tester, 'quay.dart');
        await putUnderTheBar(tester, 'berth120');
        return _topOf(tester, 'berth120');
      }

      testWidgets('when another chat is opened, and Design pages again, '
          'then its line 120 stands where it stood.', (tester) async {
        final stood = await readTo120(tester);

        await _openAnotherChat(tester);
        await _comeBack(tester);

        expect(_topOf(tester, 'berth120'), moreOrLessEquals(stood));
      });

      testWidgets(
        'when another chat is opened, and Design pages again, '
        'then its line 120 stands where it stood from the first frame its code shows in.',
        (tester) async {
          final stood = await readTo120(tester);

          await _openAnotherChat(tester);
          await tester.tap(chatRowOf(DecisionsPage.designPages.name));
          const frame = Duration(milliseconds: 16);
          for (
            var waited = Duration.zero;
            waited < motionLimit &&
                inReviewCode(find.textContaining('berth')).evaluate().isEmpty;
            waited += frame
          ) {
            await tester.pump(frame);
          }
          final first = _topOf(tester, 'berth120');
          await settle(tester);

          expect(first, moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when another chat is opened, an agent's third commit writes sixty lines over the file's first, and Design pages is opened again, "
        'then the line it read stands where it stood, 180 now.',
        (tester) async {
          final stood = await readTo120(tester);

          await _openAnotherChat(tester);
          backend.tellReview(_sixtyOver(1));
          await settle(tester);
          await _comeBack(tester);

          expect(
            (
              moved: _topOf(tester, 'berth120').round() - stood.round(),
              is180: codeLineAt(_quay, 180).evaluate().length,
            ),
            (moved: 0, is180: 1),
          );
        },
      );

      testWidgets(
        "when another chat is opened, an agent's third commit writes sixty lines over the file's first, Design pages is opened again before the file's lines are read, and they then come, "
        'then the line it read stands where it stood, 180 now.',
        (tester) async {
          final stood = await readTo120(tester);

          await _openAnotherChat(tester);
          backend.tellReview(_beforeItsLines(_sixtyOver(1)));
          await settle(tester);
          await _comeBack(tester);
          backend.tellReview(_sixtyOver(1));
          await settle(tester);

          expect(
            (
              moved: _topOf(tester, 'berth120').round() - stood.round(),
              is180: codeLineAt(_quay, 180).evaluate().length,
            ),
            (moved: 0, is180: 1),
          );
        },
      );

      testWidgets(
        "when the chat's Decisions is clicked, and the panel then goes back to Code, "
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await tester.tap(doorTo(PanelKind.decisions));
          await letPageSettle(tester);
          containerOf(
            tester,
          ).read(sidePanelProvider.notifier).choose(PanelKind.code);
          await settle(tester);

          expect(_topOf(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when the panel turns to the chat's Threads, and then goes back to Code, "
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          final panel = containerOf(tester).read(sidePanelProvider.notifier);
          panel.choose(PanelKind.threads);
          await letPageSettle(tester);
          panel.choose(PanelKind.code);
          await settle(tester);

          expect(_topOf(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets('when the panel is closed, and the review opened anew, '
          'then its line 120 stands where it stood.', (tester) async {
        final stood = await readTo120(tester);

        await tester.tap(iconNamed('Close the panel'));
        await letPageSettle(tester);
        await openReviewDocked(tester);
        await settle(tester);

        expect(_topOf(tester, 'berth120'), moreOrLessEquals(stood));
      });

      testWidgets(
        "when its list is shown in the code's place, and folded again, "
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await showReviewList(tester);
          await tester.tap(listButton);
          await settle(tester);

          expect(_topOf(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its list is shown, another chat is opened, and Design pages again, "
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await showReviewList(tester);
          await _openAnotherChat(tester);
          await _comeBack(tester);

          expect(_topOf(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when another chat is opened, an agent's third commit takes the file out of the review, and Design pages is opened again, "
        'then none of its lines show.',
        (tester) async {
          await readTo120(tester);

          await _openAnotherChat(tester);
          backend.tellReview(ReviewPage.atThird());
          await settle(tester);
          await _comeBack(tester);

          expect(inReview(find.textContaining('berth')), findsNothing);
        },
      );

      testWidgets(
        'when another chat is opened, Design pages again, and the file is then clicked in the list, '
        'then it shows from its first line.',
        (tester) async {
          await readTo120(tester);

          await _openAnotherChat(tester);
          await _comeBack(tester);
          await showReviewList(tester);
          await tester.tap(inReviewList(find.text('quay.dart')).first);
          await letPageSettle(tester);

          expect(codeLineAt(_quay, 1), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given the review docked beside Design pages on quay.dart, its line 120 under the bar, and Why here? typed in a new note's box on its line 124,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: _atSecond));

      Finder words() =>
          find.descendant(of: boxInCode, matching: find.text('Why here?'));

      Future<void> writeOn124(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDockedOnFile(tester, 'quay.dart');
        await putUnderTheBar(tester, 'berth120');
        await ctrlClick(tester, 'berth124');
        await tester.enterText(
          find.descendant(of: boxInCode, matching: find.byType(EditableText)),
          'Why here?',
        );
        await settle(tester);
      }

      testWidgets('when another chat is opened, and Design pages again, '
          'then the box stands where it stood, with its words.', (
        tester,
      ) async {
        await writeOn124(tester);
        final stood = tester.getTopLeft(boxInCode).dy.round();

        await _openAnotherChat(tester);
        await _comeBack(tester);

        expect(
          (
            top: tester.getTopLeft(boxInCode).dy.round(),
            words: words().evaluate().length,
          ),
          (top: stood, words: 1),
        );
      });

      testWidgets(
        "when another chat is opened, an agent's third commit writes sixty lines over its line, and Design pages is opened again, "
        'then the box is in sight, whole, with its words.',
        (tester) async {
          await writeOn124(tester);

          await _openAnotherChat(tester);
          backend.tellReview(_sixtyOver(122));
          await settle(tester);
          await _comeBack(tester);

          expect(
            (whole: _boxWhole(tester), words: words().evaluate().length),
            (whole: true, words: 1),
          );
        },
      );

      testWidgets(
        'when the code is scrolled to its line 20, another chat is opened, and Design pages again, '
        'then the box is in sight, whole, with its words.',
        (tester) async {
          await writeOn124(tester);

          await putUnderTheBar(tester, 'berth20');
          await _openAnotherChat(tester);
          await _comeBack(tester);

          expect(
            (whole: _boxWhole(tester), words: words().evaluate().length),
            (whole: true, words: 1),
          );
        },
      );
    },
  );

  group(
    'Given the review docked beside Design pages on long_picker.dart, 300 of its lines folded between its two changes,',
    () {
      Future<void> openPicker(WidgetTester tester) async {
        await startWithReview(tester, LongReview.backend()..sendsTexts = true);
        await openReviewDockedOnFile(tester, 'long_picker.dart');
      }

      testWidgets(
        'when Whole file is clicked, its line 150 scrolled under the bar, another chat opened, and Design pages again, '
        'then its line 150 stands where it stood.',
        (tester) async {
          await openPicker(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          await putUnderTheBar(tester, LongReview.pickerLine(150));
          final stood = _topOf(tester, LongReview.pickerLine(150));
          await _openAnotherChat(tester);
          await _comeBack(tester);

          expect(
            _topOf(tester, LongReview.pickerLine(150)),
            moreOrLessEquals(stood),
          );
        },
      );

      testWidgets(
        "when its fold's next lines are opened, another chat is opened, and Design pages again, "
        'then the lines it opened show.',
        (tester) async {
          await openPicker(tester);

          await tester.tap(foldButtonsIn(foldHolding(tester, 150)).first);
          await letPageSettle(tester);
          final shown = codeShown(tester);
          await _openAnotherChat(tester);
          await _comeBack(tester);

          expect(codeShown(tester), shown);
        },
      );
    },
  );

  testWidgets(
    "Given the review docked beside Design pages, opened on its first file, picker.dart, none picked, "
    "when another chat is opened, picker_test.dart comes to stand first in the review's list, and Design pages is opened again, "
    'then picker.dart shows still.',
    (tester) async {
      final backend = ReviewPage.backend();
      await startWithReview(tester, backend);
      await openReviewDocked(tester);
      final shown = codeShown(tester);

      await _openAnotherChat(tester);
      backend.tellReview(
        ReviewPage.reviewOf(
          files: ReviewPage.reviewOf().files.reversed.toList(),
        ),
      );
      await settle(tester);
      await _comeBack(tester);

      expect(codeShown(tester), shown);
    },
  );

  testWidgets(
    'Given the review on the phone on quay.dart, its line 120 at the top, '
    "when another chat is opened, an agent's third commit writes sixty lines over the file's first, and Design pages is opened again, "
    'then the line it read stands where it stood.',
    (tester) async {
      final backend = ReviewPage.backend(review: _atSecond);
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'quay.dart');
      await putAtTopOf(tester, phoneCode, 'berth120');
      final stood = tester.getTopLeft(phoneLine('berth120')).dy;

      await showChat(tester, DecisionsPage.brief.id);
      await letPageSettle(tester);
      backend.tellReview(_sixtyOver(1));
      await settle(tester);
      await showChat(tester, ReviewPage.chat.id);
      await settle(tester);

      expect(
        tester.getTopLeft(phoneLine('berth120')).dy,
        moreOrLessEquals(stood),
      );
    },
  );
}
