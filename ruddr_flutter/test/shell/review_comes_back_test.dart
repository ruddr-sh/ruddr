import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PanelKind, sidePanelProvider;

import '../support/app.dart' show deliver, showChat, showProject;
import '../support/calls.dart' show containerOf;
import '../support/code_cursor.dart' show pathBarIn;
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart' show Projects;
import '../support/focus.dart' show chatRowOf;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart' show eachFrame, motionLimit, settle;
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_quay.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/threads.dart' show iconNamed;
import '../support/way_back.dart' show escapeToTheEnd;
import 'projects_rail_test.dart' show showView;
import 'review_card_test.dart' show boxInCode;
import 'review_notes_test.dart' show ctrlClick;
import 'team_review_test.dart' show openTeamReview;

// A review you come back to stands where you left it (L627; shell.md,
// *Opens where you left it*): the same file at the same line, found again by
// the code it's on, a new note's box you were writing in sight.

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

/// Clicks the panel's [button], and waits out what that moves.
Future<void> _click(WidgetTester tester, String button) async {
  await tester.tap(iconNamed(button));
  await letPageSettle(tester);
}

/// How far down the code's view quay.dart's line reading [text] stands,
/// docked or given the window.
double _downTheCode(WidgetTester tester, String text) =>
    topOfCode(tester, text) - tester.getTopLeft(reviewCodeView).dy;

/// Whether the new note's box stands whole in the code's view.
bool _boxWhole(WidgetTester tester) {
  final view = tester.getRect(reviewCodeView).inflate(0.5);
  final box = tester.getRect(boxInCode);
  return view.contains(box.topLeft) && view.contains(box.bottomRight);
}

/// How many rows of the code read [text].
int _rowsWith(WidgetTester tester, String text) =>
    codeShown(tester).where((row) => row.contains(text)).length;

void main() {
  readsSemantics();

  group(
    "Given the review docked beside Design pages on quay.dart, its line 120 under the bar,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: quayAtSecond));

      /// Opens quay.dart in the docked review, and scrolls it to its line
      /// 120: how far down the window that line stands.
      Future<double> readTo120(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDockedOnFile(tester, 'quay.dart');
        await putUnderTheBar(tester, 'berth120');
        return topOfCode(tester, 'berth120');
      }

      testWidgets('when another chat is opened, and Design pages again, '
          'then its line 120 stands where it stood.', (tester) async {
        final stood = await readTo120(tester);

        await _openAnotherChat(tester);
        await _comeBack(tester);

        expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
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
          final first = topOfCode(tester, 'berth120');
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
          backend.tellReview(sixtyOverQuay(1));
          await settle(tester);
          await _comeBack(tester);

          expect(
            (
              moved: topOfCode(tester, 'berth120').round() - stood.round(),
              is180: codeLineAt(quayPath, 180).evaluate().length,
            ),
            (moved: 0, is180: 1),
          );
        },
      );

      testWidgets(
        "when another chat is opened, an agent's third commit writes sixty lines over the file's first, and Design pages' row is clicked, "
        'then the line it read stands where it stood, 180 now, from the first frame on (A811).',
        (tester) async {
          final stood = await readTo120(tester);

          await _openAnotherChat(tester);
          backend.tellReview(sixtyOverQuay(1));
          await deliver(tester);
          await tester.tap(chatRowOf(DecisionsPage.designPages.name));
          final frames = await eachFrame(
            tester,
            const Duration(milliseconds: 500),
            () => (
              moved: topOfCode(tester, 'berth120').round() - stood.round(),
              is180: codeLineAt(quayPath, 180).evaluate().length,
            ),
          );

          expect(frames.toSet(), {(moved: 0, is180: 1)});
        },
      );

      testWidgets(
        "when another chat is opened, an agent's third commit writes sixty lines over the file's first, Design pages is opened again before the file's lines are read, and they then come, "
        'then the line it read stands where it stood, 180 now.',
        (tester) async {
          final stood = await readTo120(tester);

          await _openAnotherChat(tester);
          backend.tellReview(beforeQuaysLines(sixtyOverQuay(1)));
          await settle(tester);
          await _comeBack(tester);
          backend.tellReview(sixtyOverQuay(1));
          await settle(tester);

          expect(
            (
              moved: topOfCode(tester, 'berth120').round() - stood.round(),
              is180: codeLineAt(quayPath, 180).evaluate().length,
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

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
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

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets('when the panel is closed, and the review opened anew, '
          'then its line 120 stands where it stood.', (tester) async {
        final stood = await readTo120(tester);

        await tester.tap(iconNamed('Close the panel'));
        await letPageSettle(tester);
        await openReviewDocked(tester);
        await settle(tester);

        expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
      });

      testWidgets(
        "when its project's Overview is opened over its chat, and the review opened there given the window, "
        'then its line 120 stands as far down its code.',
        (tester) async {
          await readTo120(tester);
          final stood = _downTheCode(tester, 'berth120');

          await showProject(tester, Projects.kestrel.id);
          await letPageSettle(tester);
          await openReviewExpanded(tester);
          await settle(tester);

          expect(_downTheCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its project's Overview is opened over its chat, and Chats is clicked, "
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await showProject(tester, Projects.kestrel.id);
          await letPageSettle(tester);
          await showView(tester, 'Chats');

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        'when Escape is pressed until its chat stands alone, and the review opened anew, '
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await escapeToTheEnd(tester);
          await openReviewDocked(tester);
          await settle(tester);

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its list is shown in the code's place, and folded again, "
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await showReviewList(tester);
          await tester.tap(listButton);
          await settle(tester);

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its list is shown, another chat is opened, and Design pages again, "
        'then its list shows, as you left it (A811).',
        (tester) async {
          await readTo120(tester);

          await showReviewList(tester);
          await _openAnotherChat(tester);
          await _comeBack(tester);

          expect(inReviewList(find.text('quay.dart')), findsOneWidget);
        },
      );

      testWidgets(
        "when its list is shown, another chat is opened, Design pages again, and its list is folded, "
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await showReviewList(tester);
          await _openAnotherChat(tester);
          await _comeBack(tester);
          await tester.tap(listButton);
          await settle(tester);

          expect(topOfCode(tester, 'berth120'), moreOrLessEquals(stood));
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

          expect(codeLineAt(quayPath, 1), findsOneWidget);
        },
      );
    },
  );

  group(
    "Given the review docked beside Design pages and then given the window by Expand, quay.dart's line 120 under the bar,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: quayAtSecond));

      /// Opens quay.dart in the docked review, gives it the window, and
      /// scrolls it to its line 120: how far down its code that line stands.
      Future<double> readTo120(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewDockedOnFile(tester, 'quay.dart');
        await _click(tester, 'Expand');
        await putUnderTheBar(tester, 'berth120');
        return _downTheCode(tester, 'berth120');
      }

      testWidgets(
        'when its ✕ is clicked, and the review opened again given the window, '
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await _click(tester, 'Close the panel');
          await openReviewExpanded(tester);
          await settle(tester);

          expect(_downTheCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its ✕ is clicked, and the review opened docked beside its project's Code, "
        'then its line 120 stands as far down its code.',
        (tester) async {
          final stood = await readTo120(tester);

          await _click(tester, 'Close the panel');
          await openReviewDocked(tester);
          await settle(tester);

          expect(_downTheCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        'when its ✕ and then Chats are clicked, '
        'then its line 120 stands as far down its code docked beside Design pages.',
        (tester) async {
          final stood = await readTo120(tester);

          await _click(tester, 'Close the panel');
          await showView(tester, 'Chats');

          expect(_downTheCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its ✕ is clicked, the review opened docked beside its project's Code and read to its line 40, and Chats clicked, "
        'then its line 40 stands as far down its code docked beside Design pages.',
        (tester) async {
          await readTo120(tester);

          await _click(tester, 'Close the panel');
          await openReviewDocked(tester);
          await putUnderTheBar(tester, 'berth40');
          final stood = _downTheCode(tester, 'berth40');
          await showView(tester, 'Chats');

          expect(_downTheCode(tester, 'berth40'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its ✕ is clicked, the review opened docked beside its project's Code and read to its line 40, an agent's third commit writes sixty lines over the file's first, and Chats clicked, "
        'then the line it read there, 100 now, stands as far down its code docked beside Design pages (A641).',
        (tester) async {
          await readTo120(tester);

          await _click(tester, 'Close the panel');
          await openReviewDocked(tester);
          await putUnderTheBar(tester, 'berth40');
          final stood = _downTheCode(tester, 'berth40');
          backend.tellReview(sixtyOverQuay(1));
          await settle(tester);
          await showView(tester, 'Chats');

          expect(
            (
              moved: _downTheCode(tester, 'berth40').round() - stood.round(),
              is100: codeLineAt(quayPath, 100).evaluate().length,
            ),
            (moved: 0, is100: 1),
          );
        },
      );

      testWidgets(
        'when Escape is pressed until its chat stands alone, and the review opened again given the window, '
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await escapeToTheEnd(tester);
          await openReviewExpanded(tester);
          await settle(tester);

          expect(_downTheCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        'when another chat is opened, and the review opened there given the window, '
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await showChat(tester, DecisionsPage.brief.id);
          await letPageSettle(tester);
          await openReviewExpanded(tester);
          await settle(tester);

          expect(_downTheCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );

      testWidgets(
        "when its project's Overview is opened, and the review opened there given the window, "
        'then its line 120 stands where it stood.',
        (tester) async {
          final stood = await readTo120(tester);

          await showProject(tester, Projects.kestrel.id);
          await letPageSettle(tester);
          await openReviewExpanded(tester);
          await settle(tester);

          expect(_downTheCode(tester, 'berth120'), moreOrLessEquals(stood));
        },
      );
    },
  );

  group(
    "Given the review docked beside Design pages on quay.dart, its line 120 under the bar, and Why here? typed in a new note's box on its line 124,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend(review: quayAtSecond));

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
          backend.tellReview(sixtyOverQuay(122));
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
          final stood = topOfCode(tester, LongReview.pickerLine(150));
          await _openAnotherChat(tester);
          await _comeBack(tester);

          expect(
            topOfCode(tester, LongReview.pickerLine(150)),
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

  group(
    "Given the review on long_picker.dart, 300 of its lines folded between its two changes, given the window by Expand, closed with its ✕, and opened docked beside its project's Code,",
    () {
      Future<void> openBeside(WidgetTester tester) async {
        await startWithReview(tester, LongReview.backend()..sendsTexts = true);
        await openReviewDockedOnFile(tester, 'long_picker.dart');
        await _click(tester, 'Expand');
        await _click(tester, 'Close the panel');
        await openReviewDocked(tester);
        await settle(tester);
      }

      testWidgets(
        'when Whole file is clicked there, its line 150 scrolled under the bar, and Chats clicked, '
        'then its line 150 stands as far down its code docked beside Design pages (A641).',
        (tester) async {
          await openBeside(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          await putUnderTheBar(tester, LongReview.pickerLine(150));
          final stood = _downTheCode(tester, LongReview.pickerLine(150));
          await showView(tester, 'Chats');

          expect(
            _downTheCode(tester, LongReview.pickerLine(150)),
            moreOrLessEquals(stood),
          );
        },
      );

      testWidgets(
        'when Whole file is clicked and j pressed there, its line 150 scrolled under the bar, and Chats clicked, '
        'then its line 150 stands as far down its code docked beside Design pages, the change j went to left behind (A641).',
        (tester) async {
          await openBeside(tester);

          await tester.tap(wholeFileButton);
          await letPageSettle(tester);
          await pressKey(tester, LogicalKeyboardKey.keyJ);
          await letPageSettle(tester);
          await putUnderTheBar(tester, LongReview.pickerLine(150));
          final stood = _downTheCode(tester, LongReview.pickerLine(150));
          await showView(tester, 'Chats');

          expect(
            _downTheCode(tester, LongReview.pickerLine(150)),
            moreOrLessEquals(stood),
          );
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

  group(
    'Given the review given the window, opened on its first file, picker.dart, none picked, and closed with its ✕,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      /// Opens the review given the window, and closes it: the file it
      /// opened on.
      Future<String> openAndClose(WidgetTester tester) async {
        await startWithReview(tester, backend);
        await openReviewExpanded(tester);
        final shown = pathBarIn(tester).join('/');
        await _click(tester, 'Close the panel');
        return shown;
      }

      /// Takes picker.dart out of the review, its second commit made since
      /// your review, and opens it again.
      Future<void> openWithoutPicker(WidgetTester tester) async {
        backend.tellReview(
          ReviewPage.reviewOf(
            files: [ReviewPage.reviewOf().files.last],
            state: ReviewPage.stateOf(
              seenHead: ReviewPage.first,
              since: [ReviewPage.second],
            ),
          ),
        );
        await settle(tester);
        await openReviewExpanded(tester);
        await settle(tester);
      }

      /// The file shown, and how many rows of its code read its first line.
      ({String file, int code}) shownNow(WidgetTester tester) => (
        file: pathBarIn(tester).join('/'),
        code: _rowsWith(tester, 'void main() {'),
      );

      testWidgets(
        'when picker.dart leaves the review, and it is opened again, '
        'then it opens on its first file now, picker_test.dart, its code drawn (A636).',
        (tester) async {
          final before = await openAndClose(tester);

          await openWithoutPicker(tester);

          expect(
            (before: before, now: shownNow(tester)),
            (
              before: ReviewPage.picker,
              now: (file: ReviewPage.pickerTest, code: 1),
            ),
          );
        },
      );

      testWidgets(
        "when picker.dart leaves the review, it is opened again, and picker_test.dart's line 2 is clicked, "
        'then its code is drawn still.',
        (tester) async {
          await openAndClose(tester);
          await openWithoutPicker(tester);

          await tester.tap(codeLineAt(ReviewPage.pickerTest, 2));
          await letPageSettle(tester);

          expect(shownNow(tester), (file: ReviewPage.pickerTest, code: 1));
        },
      );

      testWidgets(
        'when picker.dart leaves the review, it is opened again, and j is pressed, '
        'then its code is drawn still.',
        (tester) async {
          await openAndClose(tester);
          await openWithoutPicker(tester);

          await pressKey(tester, LogicalKeyboardKey.keyJ);
          await letPageSettle(tester);

          expect(shownNow(tester), (file: ReviewPage.pickerTest, code: 1));
        },
      );

      testWidgets(
        'when picker.dart leaves the review, it is opened again, and Since your review is turned on and off, '
        'then its code is drawn as before.',
        (tester) async {
          await openAndClose(tester);
          await openWithoutPicker(tester);

          await tester.tap(sinceLens);
          await letPageSettle(tester);
          await tester.tap(sinceLens);
          await letPageSettle(tester);

          expect(shownNow(tester), (file: ReviewPage.pickerTest, code: 1));
        },
      );
    },
  );

  testWidgets(
    "Given Sync v2's team's work given the window, opened on its first unit, A110, none picked, "
    'when its ✕ is clicked, A110 lands, and the review is opened again, '
    'then it opens on its first unit now, S128, its code drawn (A636).',
    (tester) async {
      final all = TwoUnits.review();
      final backend = TeamReview.backend(review: all);
      await openTeamReview(tester, backend);
      final before = _rowsWith(tester, 'card.show();');

      await _click(tester, 'Close the panel');
      backend.tellReview(
        TeamReview.reviewOf(
          folders: [
            for (final folder in all.folders)
              if (folder.key != 'A110') folder,
          ],
          units: [
            for (final unit in all.units)
              if (unit.key != 'A110') unit,
          ],
          files: [
            for (final file in all.files)
              if (file.folderKey != 'A110') file,
          ],
          commits: [
            for (final commit in all.commits)
              if (commit.folderKey != 'A110') commit,
          ],
        ),
      );
      await settle(tester);
      await openPageExpanded(tester, id: TeamReview.id);
      await settle(tester);

      expect(
        (before: before, now: _rowsWith(tester, 'clock.elapse(minute);')),
        (before: 1, now: 1),
      );
    },
  );

  testWidgets(
    'Given the review on the phone on quay.dart, its line 120 at the top, '
    "when another chat is opened, an agent's third commit writes sixty lines over the file's first, and Design pages is opened again, "
    'then the line it read stands where it stood.',
    (tester) async {
      final backend = ReviewPage.backend(review: quayAtSecond);
      await openReviewOnPhone(tester, backend);
      await openOnPhone(tester, 'quay.dart');
      await putAtTopOf(tester, phoneCode, 'berth120');
      final stood = tester.getTopLeft(phoneLine('berth120')).dy;

      await showChat(tester, DecisionsPage.brief.id);
      await letPageSettle(tester);
      backend.tellReview(sixtyOverQuay(1));
      await settle(tester);
      await showChat(tester, ReviewPage.chat.id);
      await settle(tester);

      expect(
        tester.getTopLeft(phoneLine('berth120')).dy,
        moreOrLessEquals(stood),
      );
    },
  );

  testWidgets(
    'Given the review on the phone on quay.dart, its line 120 at the top, '
    'when a decision is opened over it, and Back pressed, '
    'then its line 120 stands where it stood.',
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend(review: quayAtSecond));
      await openOnPhone(tester, 'quay.dart');
      await putAtTopOf(tester, phoneCode, 'berth120');
      final stood = tester.getTopLeft(phoneLine('berth120')).dy;

      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).open(DecisionsPage.p8.id);
      await letPageOpen(tester);
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);

      expect(
        tester.getTopLeft(phoneLine('berth120')).dy,
        moreOrLessEquals(stood),
      );
    },
  );
}
