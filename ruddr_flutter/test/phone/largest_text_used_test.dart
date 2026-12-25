import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart' show DemoBand;
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/shell/feedback.dart' show AnswerSheet;

import '../shell/page_answers_test.dart' show p9A, p9Answered, p9B, p9Of;
import '../shell/page_margin_test.dart' show webWith;
import '../support/changes_fixtures.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/terminal.dart' show keyBytes;
import 'demo_root_test.dart'
    show leave, leaveTheDemo, letTheDemoMove, openOnPairing, tryTheDemo;
import 'emergency_test.dart' show onScreen, pushRetryFixScreen;
import 'page_answers_test.dart' show answerInSheet, openP9InItsSheet;
import 'page_notes_test.dart' show inSheet, n1OnPhone, n4OnPhone;
import 'review_phone_test.dart' show line13, line42, marksOf, removed12;
import 'whats_new_test.dart' show sheet, startWith;

// What the walk of the phone's screens ([large_text_test.dart]) can't tell of
// the four whose largest text took the most (A497): that what's read there is
// in sight, and that what's pressed does what it does at 100 %.

/// Turns the phone to one 360 points wide, as its screen shows, and waits out
/// what that moves.
Future<void> standNarrow(WidgetTester tester) async {
  setWindowSize(tester, narrowPhone);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Whether what [finder] finds stands whole in the window.
bool inSight(WidgetTester tester, Finder finder) {
  final at = tester.getRect(finder);
  final window =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  // A line as wide as the window ends where it does, by a pixel's rounding.
  return window.inflate(.5).expandToInclude(at) == window.inflate(.5);
}

void main() {
  readsSemantics();

  group(
    "Given a review's code on a phone 360 points wide, its text at 200 %,",
    () {
      late FakeBackend backend;

      setUp(() {
        setTextScaleOfPhone(largestText);
        backend = ReviewPage.backend();
      });

      Future<void> openCode(WidgetTester tester) async {
        await openReviewOnPhone(tester, backend, size: narrowPhone);
        await openOnPhone(tester, 'picker.dart');
      }

      testWidgets(
        'when it opens and is scrolled to its first change, '
        'then the change is in sight, each of its lines under the one before and as tall as its words.',
        (tester) async {
          await openCode(tester);
          await putAtTopOf(tester, phoneCode, removed12);

          final removed = tester.getRect(phoneLine(removed12.trimLeft()));
          final added = tester.getRect(phoneLine(line13.trimLeft()));
          final words = tester.getRect(phoneText(removed12.trimLeft()));
          expect(
            (
              inSight: inSight(tester, phoneLine(removed12.trimLeft())),
              under: added.top >= removed.bottom - .5,
              whole:
                  words.top >= removed.top - .5 &&
                  words.bottom <= removed.bottom + .5,
            ),
            (inSight: true, under: true, whole: true),
          );
        },
      );

      testWidgets("when its first change's box is tapped, "
          'then the server marks the change reviewed.', (tester) async {
        await openCode(tester);

        await tester.tap(phoneBoxOn(removed12.trimLeft()));
        await letPageSettle(tester);

        expect(marksOf(backend), ['c1']);
      });

      testWidgets(
        'when line 42 is long pressed, and a note is written on it and sent, '
        'then the server keeps the note on line 42.',
        (tester) async {
          await openCode(tester);
          await putAtTopOf(tester, phoneCode, line42);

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
              for (final (_, entry) in backend.pageNotes)
                '${entry.path} ${entry.words}',
            ],
            ['${ReviewPage.picker}:42 Why here?'],
          );
        },
      );
    },
  );

  group(
    "Given a page's question of two options, on a phone 360 points wide, its text at 200 %,",
    () {
      late FakeBackend backend;

      setUp(() {
        setTextScaleOfPhone(largestText);
        backend = PagesPage.backend(
          row: PagesPage.atOnce,
          view: PagesPage.v1Talked,
          questions: [PagesPage.p9],
        );
      });

      Future<void> openQuestion(WidgetTester tester) async {
        await startPhoneWithPage(
          tester,
          backend,
          webWith(n4: n4OnPhone, n1: n1OnPhone),
          size: narrowPhone,
        );
        await openP9InItsSheet(tester);
      }

      testWidgets(
        'when the page opens at it, '
        "then its sheet's head and what's asked are in sight, the page over them.",
        (tester) async {
          await openQuestion(tester);

          final sheetTop = tester.getRect(theSheet).top;
          final page = tester.getRect(thePage);
          expect(
            (
              threads: inSight(tester, inSheet(find.text('Threads'))),
              asked: inSight(tester, inSheet(find.text(PagesPage.p9Question))),
              page: page.top < sheetTop,
            ),
            (threads: true, asked: true, page: true),
          );
        },
      );

      testWidgets('when its first option is picked and answered with, '
          'then the server keeps A as its answer.', (tester) async {
        await openQuestion(tester);

        await answerInSheet(tester, title: p9A, option: 'A');

        expect(p9Answered(backend), ['A']);
        expect(p9Of(backend).onAgent, isTrue);
      });

      testWidgets('when its last option is picked and answered with, '
          'then the server keeps B as its answer.', (tester) async {
        await openQuestion(tester);

        await answerInSheet(tester, title: p9B, option: 'B');

        expect(p9Answered(backend), ['B']);
        expect(p9Of(backend).onAgent, isTrue);
      });
    },
  );

  group(
    "Given What's new over Home on a phone 360 points wide, its text at 200 %,",
    () {
      setUp(() => setTextScaleOfPhone(largestText));

      Future<void> showNews(WidgetTester tester) async {
        await startWith(tester, PageChanges.afterReopen, version: '1.1.0');
        await standNarrow(tester);
      }

      testWidgets('when it shows, '
          'then its name, its newest change and its buttons are in sight.', (
        tester,
      ) async {
        await showNews(tester);

        expect(
          [
            for (final words in [
              "What's new",
              PageChanges.bold.text,
              'All changes',
              'Close',
            ])
              inSight(
                tester,
                find.descendant(of: sheet, matching: find.text(words)),
              ),
          ],
          [true, true, true, true],
        );
      });

      testWidgets('when All changes is tapped and what it lists scrolled, '
          'then the build before is there too.', (tester) async {
        await showNews(tester);
        final before = find.descendant(
          of: sheet,
          matching: find.text('Today 12:45'),
        );

        await tester.tap(find.text('All changes'));
        await settle(tester);
        await tester.dragUntilVisible(
          before,
          find.descendant(of: sheet, matching: find.byType(CustomScrollView)),
          const Offset(0, -200),
        );
        await settle(tester);

        expect(inSight(tester, before), isTrue);
      });

      testWidgets('when Close is tapped, '
          'then it goes down, leaving Home.', (tester) async {
        await showNews(tester);

        await tester.tap(
          find.descendant(of: sheet, matching: find.text('Close')),
        );
        await settle(tester);

        expect(sheet, findsNothing);
      });
    },
  );

  testWidgets(
    "Given an agent's screen on a phone 360 points wide, its text at 200 %, asking whether to send Ctrl+C, "
    'when Send is tapped, '
    'then the agent gets Ctrl+C, and the question goes.',
    (tester) async {
      setTextScale(tester, largestText);
      final backend = FakeBackend(
        chats: FailedState.atRest(FailedState.blocked),
        threads: {ChatState.retryFix.id: FailedState.thread},
      )..screens[ChatState.retryFix.id] = FailedState.screen;
      await pushRetryFixScreen(tester, backend);
      await standNarrow(tester);
      await tester.tap(onScreen(find.text('^C')));
      await settle(tester);

      await tester.tap(onScreen(find.text('Send')));
      await settle(tester);

      expect(backend.typedIn(ChatState.retryFix.id), keyBytes.ctrlC);
      expect(onScreen(find.text('Send Ctrl+C to the agent?')), findsNothing);
    },
  );

  testWidgets(
    "Given P3's option 1 ticked on a phone 360 points wide, its text at 200 %, a six-line note in its field over a keyboard 360 tall, "
    'when Answer is tapped, '
    'then the answer goes with option 1 and the note.',
    (tester) async {
      const note =
          'Keep the captures.\nKeep the live view.\nRun the spike first.\n'
          'Compare both.\nShow the result.\nThen build it.';
      setTextScale(tester, largestText);
      final backend = PhoneDecisionPage.backend();
      await showPhoneDecision(tester, backend, DecisionsPage.p3.id);
      await standNarrow(tester);
      await swipeLeft(tester);
      await tapAndSettle(tester, onDecision(find.text('Tick 1')));
      await tester.showKeyboard(decisionField);
      tester.view.viewInsets = const FakeViewPadding(bottom: 360);
      await tester.enterText(decisionField, note);
      await settle(tester);

      await tapAndSettle(tester, answerButton);

      final (_, answer) = backend.decided.single;
      expect(
        (options: answer.options.join(', '), note: answer.text),
        (options: '1', note: note),
      );
    },
  );

  group('Given the demo on a phone 360 points wide, its text at 200 %,', () {
    setUp(() => setTextScaleOfPhone(largestText));

    Future<void> showBand(WidgetTester tester) async {
      await openOnPairing(tester);
      await tryTheDemo(tester);
      await standNarrow(tester);
    }

    testWidgets(
      'when Home shows, '
      "then its band's words and both its buttons are in sight, the buttons under the words.",
      (tester) async {
        await showBand(tester);

        final words = tester.getRect(find.text(DemoBand.words));
        expect(
          (
            words: inSight(tester, find.text(DemoBand.words)),
            feedback: inSight(tester, find.text(DemoBand.feedbackLabel)),
            leave: inSight(tester, find.text(DemoBand.leaveLabel)),
            under:
                tester.getRect(find.text(DemoBand.leaveLabel)).top >=
                words.bottom,
          ),
          (words: true, feedback: true, leave: true, under: true),
        );
      },
    );

    testWidgets("when its band's Feedback is tapped, "
        'then the form to send it opens.', (tester) async {
      await showBand(tester);

      await tester.tap(find.text(DemoBand.feedbackLabel));
      await letTheDemoMove(tester);

      expect(find.byType(AnswerSheet), findsOneWidget);
    });

    testWidgets("when its band's Leave is tapped, "
        'then Pair with your PC shows, and the demo no more.', (tester) async {
      await showBand(tester);

      await leaveTheDemo(tester);

      expect(find.byType(PairWithPcScreen), findsOneWidget);
      expect(leave, findsNothing);
    });
  });
}
