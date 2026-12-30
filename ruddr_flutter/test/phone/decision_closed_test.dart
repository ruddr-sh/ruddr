import 'package:flutter/widgets.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart' show DecisionsScreen;
import 'package:ruddr_flutter/src/shell/composer.dart' show SendButton;
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show CaptureBar, CaptureWell, DecisionPane;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show agentWithdraws;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart' show goThrough, letPageSettle;
import '../support/phone.dart'
    show lowerKeyboard, pumpFrame, raiseKeyboard, setWindowSize;
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../shell/page_one_margin_test.dart' show marginBackend;
import '../shell/page_settled_questions_test.dart' show p9Settled;
import 'decision_passing_test.dart' show openFromNotification;
import 'page_notes_test.dart' show inSheet;
import 'page_settled_questions_test.dart' show openList, p9Row, resolvedInSheet;

// A decision keeps its pages on the phone once its agent closes it, as the
// one view of it does everywhere (A434; the owner, 2026-12-22, of a check
// they had approved an hour before): its question's page holds how it
// closed, the question, its context, its options, those it was settled on
// ticked, its commits and its thread, and each option's page opens as it
// did, with no Answer. What each state says is decision_one_view_test's.

/// After P13 settled, at 14:34.
final afterTheSettle = DateTime(2026, 11, 6, 14, 35);

const p13Context =
    'The phone does everything but deep review, so it needs the same areas as '
    'the desktop.';
const aTitle = 'Home is the only root';
const bTitle = 'Bottom tabs';
const aWords =
    'Needs you, then chats, with GitHub, Notes and Machine at its foot. No '
    'bottom tabs.';
const bWords =
    'Home, Needs you, GitHub and Machine, one tap apart from anywhere.';
const deleted = 'Its captures were deleted at settle';

/// P13 answered [answered] and settled on [options], the captures of the
/// others deleted, built by [commits].
DecisionView p13On(
  List<String> options, {
  required List<String> answered,
  List<DecisionCommit> commits = const [],
}) => PhoneDecisionPage.p13View.copyWith(
  captures: [
    for (final name in PhoneDecisionPage.p13Captures)
      if (options.contains(name[0].toUpperCase())) name,
  ],
  thread: [
    DecisionEntry(
      id: 'n1',
      kind: DecisionEntryKind.answer,
      at: DateTime(2026, 11, 6, 14, 33),
      version: 1,
      options: answered,
    ),
    DecisionEntry(
      kind: DecisionEntryKind.settle,
      at: DateTime(2026, 11, 6, 14, 34),
      options: options,
    ),
  ],
  commits: commits,
);

/// A backend with P13 in [state], its view [view].
FakeBackend p13In(DecisionState state, DecisionView view) =>
    PhoneDecisionPage.backend(
      decisions: PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(state: state),
      ),
      views: {PhoneDecisionPage.p13.id: view},
    );

/// P3, of several choices, settled on [options] with your answer of them.
FakeBackend p3On(List<String> options) => DecisionsPage.backend(
  decisions: DecisionsPage.decisionsWith(
    DecisionsPage.p3.copyWith(state: DecisionState.settled),
  ),
  views: {
    DecisionsPage.p3.id: DecisionsPage.p3View.copyWith(
      thread: [
        DecisionEntry(
          id: 'n1',
          kind: DecisionEntryKind.answer,
          at: DateTime(2026, 11, 6, 14, 33),
          version: 1,
          options: options,
        ),
        DecisionEntry(
          kind: DecisionEntryKind.settle,
          at: DateTime(2026, 11, 6, 14, 34),
          options: options,
        ),
      ],
    ),
  },
);

/// Tells that P13's agent settled it on [options], with your answer of A.
void agentSettles(FakeBackend backend, List<String> options) => backend
  ..tellView(PhoneDecisionPage.p13.id, p13On(options, answered: const ['A']))
  ..decisions = PhoneDecisionPage.decisionsWith(
    PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
  );

/// [view] of P13, B's words 80 lines in place of its own.
DecisionView withLinesOfB(DecisionView view) => DecisionView(
  version: view.version,
  captures: view.captures,
  thread: view.thread,
  blocks: [
    for (final block in view.blocks)
      block.id == 'B'
          ? DecisionBlock(
              id: 'B',
              title: bTitle,
              text: [
                for (var line = 1; line <= 80; line++) 'Line $line of B.',
              ].join('\n\n'),
            )
          : block,
  ],
);

/// Tells that P13's agent settled it on A, your answer, B's words 80 lines.
void settleOnA(FakeBackend backend) => backend
  ..tellView(
    PhoneDecisionPage.p13.id,
    withLinesOfB(p13On(const ['A'], answered: const ['A'])),
  )
  ..decisions = PhoneDecisionPage.decisionsWith(
    PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
  );

/// The three that tell a phone that P13's agent settled it on [options],
/// where it read [open] with your answer of A, each on its own, as the
/// server's streams may bring them in any order: its thread's settle, the
/// list of its captures without those it deleted, and its row.
({void Function() thread, void Function() list, void Function() row})
settleInParts(FakeBackend backend, List<String> options, DecisionView open) {
  final settled = p13On(options, answered: const ['A']);
  var told = open;
  void tell(DecisionView view) =>
      backend.tellView(PhoneDecisionPage.p13.id, told = view);
  return (
    thread: () => tell(told.copyWith(thread: settled.thread)),
    list: () => tell(
      told.copyWith(
        captures: settled.captures,
        capturesRead: told.capturesRead + 1,
      ),
    ),
    row: () => backend.decisions = PhoneDecisionPage.decisionsWith(
      PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
    ),
  );
}

/// Where [words] and the picture stand on an option's page.
({double words, Rect picture}) placesOf(WidgetTester tester, String words) => (
  words: tester.getTopLeft(wordsOnDecision(words)).dy,
  picture: tester.getRect(onDecision(find.byType(CaptureWell))),
);

/// [placesOf] in each frame as the decision's settle comes in, until it all
/// rests.
Future<Set<({double words, Rect picture})>> placesAsItSettles(
  WidgetTester tester,
  String words,
) async {
  await deliver(tester);
  final places = {placesOf(tester, words)};
  while (tester.binding.hasScheduledFrame) {
    await tester.pump(const Duration(milliseconds: 40));
    places.add(placesOf(tester, words));
  }
  return places;
}

/// What an option's page shows as each of [news] comes in, in turn: every
/// place [words] and the picture stood at, in any frame; the pictures it
/// showed; and whether its bar took a touch after each.
Future<
  ({
    Set<({double words, Rect picture})> places,
    Set<String> pictures,
    String bar,
  })
>
shownAsTheyCome(
  WidgetTester tester,
  String words,
  List<void Function()> news,
) async {
  final places = <({double words, Rect picture})>{};
  final pictures = <String>{};
  final bar = <String>[];
  for (final comes in news) {
    comes();
    places.addAll(await placesAsItSettles(tester, words));
    pictures.add(pictureShown(tester));
    bar.add(
      onDecision(find.text('Home')).hitTestable().evaluate().isEmpty
          ? 'off'
          : 'on',
    );
  }
  return (places: places, pictures: pictures, bar: bar.join(', '));
}

/// What an option's page says, whole, in order.
String wordsShown(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(
      of: onDecision(find.byType(SingleChildScrollView)),
      matching: find.byType(RichText),
    ),
  ))
    text.text.toPlainText(),
].join(' ');

/// The picture that shows, as its label names it.
String pictureShown(WidgetTester tester) =>
    tester.widget<CaptureWell>(onDecision(find.byType(CaptureWell))).label;

/// The name of the capture the picture draws; null as it reads Missing.
String? captureNow(WidgetTester tester) =>
    tester.widget<CaptureWell>(onDecision(find.byType(CaptureWell))).name;

/// Writes [words] in the decision's field and taps its Send.
Future<void> sendNote(WidgetTester tester, String words) async {
  await tester.enterText(decisionField, words);
  await tester.pump();
  await tester.tap(onDecision(find.byType(SendButton)));
  await deliver(tester);
}

/// The page that shows, 0 the question's.
double? pageShown(WidgetTester tester) =>
    tester.widget<PageView>(onDecision(find.byType(PageView))).controller?.page;

void main() {
  readsSemantics();

  testWidgets(
    "Given Observações's release, a check asking for a go, approved and settled, "
    'when its screen opens, '
    'then its context stands under how it closed and its question.',
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: [
          DecisionsPage.releaseCheck.copyWith(state: DecisionState.settled),
        ],
        views: {
          DecisionsPage.releaseCheck.id: DecisionsPage.releaseCheckSettledView,
        },
      );

      await showPhoneDecision(tester, backend, DecisionsPage.releaseCheck.id);

      final context = DecisionsPage.releaseCheckView.context;
      expect(wordsOnDecision(context), findsOneWidget);
      expect(
        tester.getTopLeft(wordsOnDecision(context)).dy,
        greaterThan(
          tester
              .getBottomLeft(
                onDecision(find.text(DecisionsPage.releaseCheckView.question)),
              )
              .dy,
        ),
      );
    },
  );

  testWidgets("Given Observações's screen check, done and settled, "
      'when its screen opens, '
      'then its context stands under its question.', (tester) async {
    final backend = PhoneDecisionPage.backend(
      decisions: [
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      ],
      views: {
        DecisionsPage.screenCheck.id: DecisionsPage.screenCheckView.copyWith(
          thread: [
            DecisionEntry(
              kind: DecisionEntryKind.settle,
              at: DateTime(2026, 11, 6, 14, 34),
              options: const [],
            ),
          ],
        ),
      },
    );

    await showPhoneDecision(tester, backend, DecisionsPage.screenCheck.id);

    expect(wordsOnDecision('Ready to check in the live app.'), findsOneWidget);
  });

  group('Given P13 answered A and settled on A,', () {
    late FakeBackend backend;

    setUp(
      () => backend = p13In(
        DecisionState.settled,
        p13On(const ['A'], answered: const ['A']),
      ),
    );

    Future<void> show(WidgetTester tester) => showPhoneDecision(
      tester,
      backend,
      PhoneDecisionPage.p13.id,
      at: afterTheSettle,
    );

    testWidgets('when its screen opens, '
        'then its context and both its options show under its question.', (
      tester,
    ) async {
      await show(tester);

      expect(
        [
          PhoneDecisionPage.p13Question,
          p13Context,
          aTitle,
          bTitle,
        ].map((words) => wordsOnDecision(words).evaluate().length),
        [1, 1, 1, 1],
      );
    });

    testWidgets('when its screen opens, '
        'then A reads ticked, and B not.', (tester) async {
      await show(tester);

      expect(ticked(tester, [aTitle, bTitle]), [true, false]);
    });

    testWidgets(
      'when its screen opens, '
      'then its band says it was settled as you answered, and B that its captures are gone.',
      (tester) async {
        await show(tester);

        expect(
          [
            'Settled on A at 14:34, as you answered',
            'Recommended · 8 captures, frozen',
            deleted,
          ].map((words) => onDecision(find.text(words)).evaluate().length),
          [1, 1, 1],
        );
      },
    );

    testWidgets('when its screen opens and A is tapped, '
        "then A's page shows its capture over its words.", (tester) async {
      await show(tester);

      await tapAndSettle(tester, onDecision(find.text(aTitle)));

      expect(
        (
          capture: onDecision(find.byType(CaptureWell)).evaluate().length,
          words: wordsOnDecision(aWords).evaluate().length,
        ),
        (capture: 1, words: 1),
      );
    });

    testWidgets('when its screen opens and you swipe to A, '
        'then its field asks for a note that reopens it, with no Answer.', (
      tester,
    ) async {
      await show(tester);

      await swipeLeft(tester);

      expect(
        (
          answers: answerButton.evaluate().length,
          asks: onDecision(find.text('Write to reopen it')).evaluate().length,
        ),
        (answers: 0, asks: 1),
      );
    });

    testWidgets('when its screen opens and B is tapped, '
        "then B's page shows its words and that its captures were deleted.", (
      tester,
    ) async {
      await show(tester);

      await tapAndSettle(tester, onDecision(find.text(bTitle)));

      expect(
        (
          capture: onDecision(find.byType(CaptureWell)).evaluate().length,
          words: wordsOnDecision(bWords).evaluate().length,
          deleted: onDecision(find.text(deleted)).evaluate().length,
        ),
        (capture: 0, words: 1, deleted: 1),
      );
    });

    testWidgets("when its screen opens, you swipe to A and use Android's Back, "
        "then its question's page shows.", (tester) async {
      await show(tester);
      await swipeLeft(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(pageShown(tester), 0);
    });

    testWidgets('when you swipe to A and send a note that reopens it, '
        "then A's page stays, with Answer under its field.", (tester) async {
      await show(tester);
      await swipeLeft(tester);

      await sendNote(tester, 'Tabs after all?');
      await settle(tester);

      expect(
        (page: pageShown(tester), answers: answerButton.evaluate().length),
        (page: 1, answers: 1),
      );
    });

    testWidgets('when you swipe to A and send a note that reopens it, '
        'then midway Answer is fading in under its field.', (tester) async {
      await show(tester);
      await swipeLeft(tester);

      await sendNote(tester, 'Tabs after all?');
      await tester.pump(midMotion);

      expect(opacityOf(tester, answerButton), inExclusiveRange(0, 1));
    });
  });

  group('Given P13 answered A and settled on B,', () {
    late FakeBackend backend;

    setUp(
      () => backend = p13In(
        DecisionState.settled,
        p13On(const ['B'], answered: const ['A']),
      ),
    );

    testWidgets('when its screen opens, '
        'then B reads ticked, and A not.', (tester) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      expect(ticked(tester, [aTitle, bTitle]), [false, true]);
    });
  });

  testWidgets('Given P3, of several choices, settled on 1 and 3, '
      'when its screen opens, '
      'then 1 and 3 read ticked, and 2 not.', (tester) async {
    await showPhoneDecision(
      tester,
      p3On(const ['1', '3']),
      DecisionsPage.p3.id,
      at: afterTheSettle,
    );

    expect(
      ticked(tester, [
        'Captures and the live view in the app',
        'The B harness in Larch',
        'A spike before C',
      ]),
      [true, false, true],
    );
  });

  group(
    "Given P13 answered A, B's words 80 lines, its page read down to line 30 on the phone,",
    () {
      const line30 = 'Line 30 of B.';

      late FakeBackend backend;

      setUp(
        () => backend = p13In(
          DecisionState.waiting,
          withLinesOfB(PhoneDecisionPage.p13View),
        ),
      );

      Future<void> readTo30(WidgetTester tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await swipeToOption(tester, pages: 2);
        await tester.dragUntilVisible(
          wordsOnDecision(line30),
          onDecision(find.byType(SingleChildScrollView)),
          const Offset(0, -60),
        );
        await settle(tester);
      }

      testWidgets('when its agent settles on A, '
          'then line 30 and the picture stay where they are, in each frame.', (
        tester,
      ) async {
        await readTo30(tester);
        final read = placesOf(tester, line30);

        settleOnA(backend);

        expect(await placesAsItSettles(tester, line30), {read});
      });

      testWidgets(
        'when its agent settles on A, and you then drag its words down, up and down again without letting go, '
        'then line 30 goes only where your finger does.',
        (tester) async {
          await readTo30(tester);
          settleOnA(backend);
          await deliver(tester);
          final finger = await tester.startGesture(
            tester.getCenter(wordsOnDecision(line30)),
          );
          // Past what a touch may move before it drags.
          await finger.moveBy(const Offset(0, -40));
          await tester.pump();
          final from = tester.getTopLeft(wordsOnDecision(line30)).dy;

          final strayed = <double>[];
          var dragged = 0.0;
          for (final step in [-30.0, -30.0, 50.0, 50.0, 30.0, -20.0]) {
            await finger.moveBy(Offset(0, step));
            await tester.pump(const Duration(milliseconds: 40));
            dragged += step;
            strayed.add(
              tester.getTopLeft(wordsOnDecision(line30)).dy - from - dragged,
            );
          }
          await finger.up();

          expect(strayed, everyElement(moreOrLessEquals(0, epsilon: .5)));
        },
      );

      testWidgets(
        "when its agent settles on A, and its thread's settle comes first, then the list of pictures without B's, then its row, "
        "then line 30 and B's picture stay as they are in each frame, and its bar is off from the first.",
        (tester) async {
          await readTo30(tester);
          final read = placesOf(tester, line30);
          final picture = pictureShown(tester);
          final settles = settleInParts(backend, const [
            'A',
          ], withLinesOfB(PhoneDecisionPage.p13View));

          final shown = await shownAsTheyCome(tester, line30, [
            settles.thread,
            settles.list,
            settles.row,
          ]);

          expect(shown.places, {read});
          expect(shown.pictures, {picture});
          expect(shown.bar, 'off, off, off');
        },
      );

      testWidgets(
        "when its agent settles on A, and its thread's settle comes first, then its row, then the list of pictures without B's, "
        "then line 30 and B's picture stay as they are in each frame, and its bar is off from the first.",
        (tester) async {
          await readTo30(tester);
          final read = placesOf(tester, line30);
          final picture = pictureShown(tester);
          final settles = settleInParts(backend, const [
            'A',
          ], withLinesOfB(PhoneDecisionPage.p13View));

          final shown = await shownAsTheyCome(tester, line30, [
            settles.thread,
            settles.row,
            settles.list,
          ]);

          expect(shown.places, {read});
          expect(shown.pictures, {picture});
          expect(shown.bar, 'off, off, off');
        },
      );

      testWidgets(
        "when its agent settles on A, and the list of pictures without B's comes first, then its thread's settle, then its row, "
        "then line 30 and B's picture stay as they are in each frame, and its bar is off from the first.",
        (tester) async {
          await readTo30(tester);
          final read = placesOf(tester, line30);
          final picture = pictureShown(tester);
          final settles = settleInParts(backend, const [
            'A',
          ], withLinesOfB(PhoneDecisionPage.p13View));

          final shown = await shownAsTheyCome(tester, line30, [
            settles.list,
            settles.thread,
            settles.row,
          ]);

          expect(shown.places, {read});
          expect(shown.pictures, {picture});
          expect(shown.bar, 'off, off, off');
        },
      );

      testWidgets(
        "when its agent settles on A, and the list of pictures without B's comes first, then its row, then its thread's settle, "
        "then line 30 and B's picture stay as they are in each frame, and its bar is off from the first.",
        (tester) async {
          await readTo30(tester);
          final read = placesOf(tester, line30);
          final picture = pictureShown(tester);
          final settles = settleInParts(backend, const [
            'A',
          ], withLinesOfB(PhoneDecisionPage.p13View));

          final shown = await shownAsTheyCome(tester, line30, [
            settles.list,
            settles.row,
            settles.thread,
          ]);

          expect(shown.places, {read});
          expect(shown.pictures, {picture});
          expect(shown.bar, 'off, off, off');
        },
      );

      testWidgets(
        "when its agent settles on A, and its row comes first, then its thread's settle, then the list of pictures without B's, "
        "then line 30 and B's picture stay as they are in each frame, and its bar is off from the first.",
        (tester) async {
          await readTo30(tester);
          final read = placesOf(tester, line30);
          final picture = pictureShown(tester);
          final settles = settleInParts(backend, const [
            'A',
          ], withLinesOfB(PhoneDecisionPage.p13View));

          final shown = await shownAsTheyCome(tester, line30, [
            settles.row,
            settles.thread,
            settles.list,
          ]);

          expect(shown.places, {read});
          expect(shown.pictures, {picture});
          expect(shown.bar, 'off, off, off');
        },
      );

      testWidgets(
        "when its agent settles on A, and its row comes first, then the list of pictures without B's, then its thread's settle, "
        "then line 30 and B's picture stay as they are in each frame, and its bar is off from the first.",
        (tester) async {
          await readTo30(tester);
          final read = placesOf(tester, line30);
          final picture = pictureShown(tester);
          final settles = settleInParts(backend, const [
            'A',
          ], withLinesOfB(PhoneDecisionPage.p13View));

          final shown = await shownAsTheyCome(tester, line30, [
            settles.row,
            settles.list,
            settles.thread,
          ]);

          expect(shown.places, {read});
          expect(shown.pictures, {picture});
          expect(shown.bar, 'off, off, off');
        },
      );
    },
  );

  group("Given P13 answered A, B's page at its top on the phone,", () {
    late FakeBackend backend;

    setUp(
      () => backend = p13In(DecisionState.waiting, PhoneDecisionPage.p13View),
    );

    Future<void> showB(WidgetTester tester) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeToOption(tester, pages: 2);
    }

    testWidgets(
      'when its agent settles on A, '
      'then its title, its picture and its words stay as they are, in each frame.',
      (tester) async {
        await showB(tester);
        final read = (placesOf(tester, bTitle), wordsShown(tester));

        agentSettles(backend, const ['A']);
        final places = await placesAsItSettles(tester, bTitle);

        expect((places.single, wordsShown(tester)), read);
      },
    );

    testWidgets('when its agent settles on A, and you tap Home in its bar, '
        "then B's picture stays, and A, turned to, shows Chat still.", (
      tester,
    ) async {
      await showB(tester);
      final before = pictureShown(tester);
      agentSettles(backend, const ['A']);
      await deliver(tester);
      await settle(tester);

      await tester.tap(onDecision(find.text('Home')), warnIfMissed: false);
      await settle(tester);

      final after = pictureShown(tester);
      await swipeRight(tester);

      expect(
        (after, pictureShown(tester)),
        (before, before.replaceFirst('B', 'A')),
      );
    });

    testWidgets(
      "when its agent settles on A, and its row comes first, then its thread's settle, then the list of pictures without B's, "
      'then its title and its picture stay as they are, in each frame.',
      (tester) async {
        await showB(tester);
        final read = placesOf(tester, bTitle);
        final settles = settleInParts(backend, const [
          'A',
        ], PhoneDecisionPage.p13View);

        final shown = await shownAsTheyCome(tester, bTitle, [
          settles.row,
          settles.thread,
          settles.list,
        ]);

        expect(shown.places, {read});
      },
    );

    testWidgets(
      "when you turn to A, and its agent settles on it, its thread's settle first, then the list without B's pictures, then its row, "
      "then A's picture stays, and its bar on.",
      (tester) async {
        await showB(tester);
        await swipeRight(tester);
        final picture = pictureShown(tester);
        final settles = settleInParts(backend, const [
          'A',
        ], PhoneDecisionPage.p13View);

        final shown = await shownAsTheyCome(tester, aTitle, [
          settles.thread,
          settles.list,
          settles.row,
        ]);

        expect((shown.pictures.single, shown.bar), (picture, 'on, on, on'));
      },
    );

    testWidgets(
      "when the list of pictures without B's comes, and then one with a new picture of B's, "
      'then its page shows the new one, its bar on again.',
      (tester) async {
        await showB(tester);
        settleInParts(backend, const ['A'], PhoneDecisionPage.p13View).list();
        await deliver(tester);
        await settle(tester);
        final before = tester.widget<CaptureWell>(
          onDecision(find.byType(CaptureWell)),
        );

        // B's comes drawn as A's was.
        for (final MapEntry(key: name, value: bytes)
            in PhoneDecisionPage.p13CaptureBytes.entries) {
          if (name.startsWith('a.')) {
            backend.setCapture(
              PhoneDecisionPage.p13.id,
              name.replaceFirst('a.', 'b.'),
              bytes,
            );
          }
        }
        backend.tellView(
          PhoneDecisionPage.p13.id,
          PhoneDecisionPage.p13View.copyWith(capturesRead: 7),
        );
        await deliver(tester);
        await settle(tester);

        final after = tester.widget<CaptureWell>(
          onDecision(find.byType(CaptureWell)),
        );
        expect(
          (
            same: after.read == before.read,
            bars: onDecision(find.text('Home')).hitTestable().evaluate().length,
          ),
          (same: false, bars: 1),
        );
      },
    );

    testWidgets('when its agent settles on A with the keyboard up, '
        'then its title and its picture stay where they are, in each frame.', (
      tester,
    ) async {
      await showB(tester);
      await raiseKeyboard(tester, 300);
      await settle(tester);
      final read = placesOf(tester, bTitle);

      agentSettles(backend, const ['A']);

      expect(await placesAsItSettles(tester, bTitle), {read});
    });

    testWidgets(
      'when the keyboard is up as its agent settles on A, and then goes, '
      'then its picture stands as before the keyboard came.',
      (tester) async {
        await showB(tester);
        final before = placesOf(tester, bTitle);
        await raiseKeyboard(tester, 300);
        agentSettles(backend, const ['A']);
        await deliver(tester);
        await settle(tester);

        await lowerKeyboard(tester, 300);
        await settle(tester);

        expect(placesOf(tester, bTitle), before);
      },
    );

    testWidgets(
      'when its agent settles on none of them, '
      'then its title, its picture and its words stay as they are, in each frame.',
      (tester) async {
        await showB(tester);
        final read = (placesOf(tester, bTitle), wordsShown(tester));

        agentSettles(backend, const []);
        final places = await placesAsItSettles(tester, bTitle);

        expect((places.single, wordsShown(tester)), read);
      },
    );

    testWidgets(
      'when its agent settles on A, and you turn to A and back, '
      'then B has no picture and no bar, and says its captures were deleted.',
      (tester) async {
        await showB(tester);
        agentSettles(backend, const ['A']);
        await deliver(tester);
        await settle(tester);

        await swipeRight(tester);
        await swipeLeft(tester);

        expect(
          (
            title: wordsOnDecision(bTitle).evaluate().length,
            pictures: onDecision(find.byType(CaptureWell)).evaluate().length,
            bars: onDecision(find.byType(CaptureBar)).evaluate().length,
            says: onDecision(find.text(deleted)).evaluate().length,
          ),
          (title: 1, pictures: 0, bars: 0, says: 1),
        );
      },
    );
  });

  testWidgets(
    "Given P13 with no picture of B's made at Home, and B's page on the phone at Chat, "
    'when you tap Home in its bar, '
    'then B reads missing there.',
    (tester) async {
      final backend = p13In(
        DecisionState.waiting,
        PhoneDecisionPage.p13View.copyWith(
          captures: [
            for (final name in PhoneDecisionPage.p13Captures)
              if (!name.startsWith('b.home')) name,
          ],
        ),
      );
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeToOption(tester, pages: 2);
      expect(captureNow(tester), isNotNull);

      await tester.tap(onDecision(find.text('Home')));
      await settle(tester);

      expect(captureNow(tester), isNull);
    },
  );

  testWidgets(
    "Given P13 waiting on no one, its agent going on with B, and B's page on the phone, "
    'when its agent settles on A, and its row comes first, '
    "then B's words stay, that its agent goes on with it among them.",
    (tester) async {
      final backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(
            state: DecisionState.notBlocking,
            goesOnWith: 'B',
          ),
        ),
        views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13View},
      );
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeToOption(tester, pages: 2);
      final read = wordsShown(tester);

      settleInParts(backend, const ['A'], PhoneDecisionPage.p13View).row();
      await deliver(tester);
      await settle(tester);

      expect(read, contains('goes on with this one until you answer'));
      expect(wordsShown(tester), read);
    },
  );

  testWidgets(
    "Given P13 answered A, with C beside B, each with captures, and B's page on the phone, "
    'when its agent settles on A, and you turn to C, '
    'then C has no picture and no bar.',
    (tester) async {
      const cTitle = 'A drawer';
      DecisionView withC(DecisionView view, {required bool captured}) =>
          DecisionView(
            version: view.version,
            captures: [...view.captures, if (captured) 'c.home.412.dark.png'],
            thread: view.thread,
            blocks: [
              ...view.blocks,
              const DecisionBlock(
                id: 'C',
                title: cTitle,
                text: 'The areas in a drawer, a swipe from the left.',
              ),
            ],
          );
      final backend = p13In(
        DecisionState.waiting,
        withC(PhoneDecisionPage.p13View, captured: true),
      );
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await swipeToOption(tester, pages: 2);
      backend
        ..tellView(
          PhoneDecisionPage.p13.id,
          withC(p13On(const ['A'], answered: const ['A']), captured: false),
        )
        ..decisions = PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
        );
      await deliver(tester);
      await settle(tester);

      await swipeLeft(tester);

      expect(
        (
          title: wordsOnDecision(cTitle).evaluate().length,
          pictures: onDecision(find.byType(CaptureWell)).evaluate().length,
          bars: onDecision(find.byType(CaptureBar)).evaluate().length,
        ),
        (title: 1, pictures: 0, bars: 0),
      );
    },
  );

  testWidgets('Given P3, of several choices, settled on none, '
      'when its screen opens, '
      'then its three options show, none ticked.', (tester) async {
    await showPhoneDecision(
      tester,
      p3On(const []),
      DecisionsPage.p3.id,
      at: afterTheSettle,
    );

    expect(
      ticked(tester, [
        'Captures and the live view in the app',
        'The B harness in Larch',
        'A spike before C',
      ]),
      [false, false, false],
    );
  });

  group('Given P13 settled on A and built by three commits,', () {
    late FakeBackend backend;

    setUp(
      () => backend = p13In(
        DecisionState.built,
        p13On(
          const ['A'],
          answered: const ['A'],
          commits: DecisionsPage.rowsCommits,
        ),
      ),
    );

    testWidgets('when its screen opens, '
        'then its commits stand over its thread, the newest linked first.', (
      tester,
    ) async {
      await showPhoneDecision(
        tester,
        backend,
        PhoneDecisionPage.p13.id,
        at: afterTheSettle,
      );

      final tops = [
        for (final words in [
          bTitle,
          'COMMITS',
          'Tests for compact result rows',
          'One line of context per result',
          'Compact result rows',
          'THREAD',
        ])
          tester.getTopLeft(onDecision(find.text(words))).dy,
      ];
      expect(tops, [...tops]..sort());
    });
  });

  testWidgets(
    'Given P13 withdrawn, "Opened twice: P12 asks it." its reason, '
    'when its screen opens, '
    'then its band gives the reason over its question, its context and its options, none ticked.',
    (tester) async {
      final backend = PhoneDecisionPage.backend();
      agentWithdraws(
        backend,
        PhoneDecisionPage.p13,
        view: PhoneDecisionPage.p13View,
        reason: 'Opened twice: P12 asks it.',
        at: DateTime(2026, 11, 6, 14, 33),
      );

      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      final tops = [
        for (final words in [
          'Opened twice: P12 asks it.',
          PhoneDecisionPage.p13Question,
          p13Context,
          aTitle,
          bTitle,
        ])
          tester.getTopLeft(wordsOnDecision(words).first).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(ticked(tester, [aTitle, bTitle]), [false, false]);
    },
  );

  group('Given P13 answered A and waiting on its agent,', () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(
            waitsOn: () => WaitsOn.agent,
            answered: () => const [TitledOption('A', aTitle)],
          ),
        ),
        views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Answered},
      ),
    );

    Future<void> show(WidgetTester tester) => showPhoneDecision(
      tester,
      backend,
      PhoneDecisionPage.p13.id,
      at: afterTheSettle,
    );

    testWidgets("when its agent settles it on A as you read A's page, "
        "then A's page stays, its capture where it was.", (tester) async {
      await show(tester);
      await swipeToOption(tester, pages: 1);
      final stood = tester.getRect(onDecision(find.byType(CaptureWell)));

      agentSettles(backend, const ['A']);
      await deliver(tester);
      await settle(tester);

      expect(pageShown(tester), 1);
      expect(tester.getRect(onDecision(find.byType(CaptureWell))), stood);
    });

    testWidgets("when its agent settles it on A as you read its question, "
        'then midway its commits are fading in over its thread.', (
      tester,
    ) async {
      await show(tester);
      final thread = onDecision(find.text('THREAD'));

      agentSettles(backend, const ['A']);
      await deliver(tester);
      await tester.pump(midMotion);

      final commits = onDecision(find.text('COMMITS'));
      expect(opacityOf(tester, commits), inExclusiveRange(0, 1));
      expect(
        tester.getTopLeft(commits).dy,
        lessThan(tester.getTopLeft(thread).dy),
      );
    });

    testWidgets("when its agent settles it on A as you read its question, "
        'then midway its question is gliding up as its band gets shorter.', (
      tester,
    ) async {
      await show(tester);
      double question() => tester
          .getTopLeft(onDecision(find.text(PhoneDecisionPage.p13Question)))
          .dy;
      final stood = question();

      agentSettles(backend, const ['A']);
      await deliver(tester);
      await tester.pump(midMotion);
      final midway = question();
      await settle(tester);

      expect(midway, inExclusiveRange(question(), stood));
    });

    testWidgets("when its agent settles it on A as you read its question, "
        'then midway how it closed is fading in over what you answered.', (
      tester,
    ) async {
      await show(tester);

      agentSettles(backend, const ['A']);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        [
          'Settled on A at 14:34, as you answered',
          'You answered A at 14:33, so its options are locked until Design '
              'pages settles it or replies. You can still add notes.',
        ].map((words) => opacityOf(tester, onDecision(find.text(words)))),
        everyElement(inExclusiveRange(0, 1)),
      );
    });
  });

  group('Given P13 waiting on you, its context longer than the screen,', () {
    late FakeBackend backend;
    late DecisionView long;

    setUp(() {
      long = DecisionView(
        version: 1,
        blocks: [
          for (final block in PhoneDecisionPage.p13View.blocks)
            block.id == 'ctx'
                ? DecisionBlock(
                    id: 'ctx',
                    text: [
                      for (var line = 0; line < 60; line++) 'Line $line.',
                    ].join('\n\n'),
                  )
                : block,
        ],
      );
      backend = PhoneDecisionPage.backend(
        views: {PhoneDecisionPage.p13.id: long},
      );
    });

    void agentSettlesIt() => backend
      ..tellView(
        PhoneDecisionPage.p13.id,
        long.copyWith(
          thread: [
            DecisionEntry(
              kind: DecisionEntryKind.settle,
              at: DateTime(2026, 11, 6, 14, 34),
              options: const ['A'],
            ),
          ],
        ),
      )
      ..decisions = PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(state: DecisionState.settled),
      );

    testWidgets('when its agent settles it as you read line 20, '
        'then line 20 stays where it is, midway and once it rests.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
      await tester.drag(
        onDecision(find.byType(PageView)),
        const Offset(0, -500),
      );
      await settle(tester);
      double line() => tester.getTopLeft(wordsOnDecision('Line 20.')).dy;
      final stood = line();

      agentSettlesIt();
      await deliver(tester);
      await tester.pump(midMotion);
      final midway = line();
      await settle(tester);

      expect([midway, line()], everyElement(moreOrLessEquals(stood)));
    });

    testWidgets('when its agent settles it as you read it from its top, '
        'then how it closed stands in sight over the question.', (
      tester,
    ) async {
      await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

      agentSettlesIt();
      await deliver(tester);
      await settle(tester);

      final screen = tester.getRect(onDecision(find.byType(PageView)));
      final band = tester.getRect(
        onDecision(find.text('Settled on A at 14:34')),
      );
      expect(band.top, greaterThan(screen.top));
      expect(
        band.bottom,
        lessThan(
          tester
              .getTopLeft(onDecision(find.text(PhoneDecisionPage.p13Question)))
              .dy,
        ),
      );
    });
  });

  group("Given P13 settled on A in Design pages' chat, its card in it,", () {
    late FakeBackend backend;

    setUp(
      () => backend = PhoneDecisionPage.backend(
        decisions: PhoneDecisionPage.decisionsWith(
          PhoneDecisionPage.p13.copyWith(
            state: DecisionState.settled,
            question: PhoneDecisionPage.p13Question,
            chosen: const [TitledOption('A', aTitle)],
          ),
        ),
        views: {
          PhoneDecisionPage.p13.id: p13On(const ['A'], answered: const ['A']),
        },
        threads: {
          DecisionsPage.designPages.id: PhoneDecisionPage.designPagesThread,
        },
      ),
    );

    testWidgets('when you tap its card, '
        'then its screen shows its context and its options.', (tester) async {
      await showHome(tester, backend, at: afterTheSettle);
      await showChat(tester, DecisionsPage.designPages.id);

      await tapAndSettle(tester, find.text(PhoneDecisionPage.p13Question));

      expect(
        [
          p13Context,
          aTitle,
          bTitle,
        ].map((words) => wordsOnDecision(words).evaluate().length),
        [1, 1, 1],
      );
    });

    testWidgets("when you tap its row under its topic in the chat's Decisions, "
        'then its screen shows its context and its options.', (tester) async {
      await showHome(tester, backend, at: afterTheSettle);
      await showChat(tester, DecisionsPage.designPages.id);
      await goThrough(tester, PanelKind.decisions);
      await tapAndSettle(
        tester,
        find.descendant(
          of: find.byType(DecisionsScreen),
          matching: find.text('Shell'),
        ),
      );

      await tapAndSettle(
        tester,
        find.descendant(
          of: find.byType(DecisionsScreen),
          matching: find.text('P13'),
        ),
      );

      expect(
        [
          p13Context,
          aTitle,
          bTitle,
        ].map((words) => wordsOnDecision(words).evaluate().length),
        [1, 1, 1],
      );
    });

    testWidgets('when you tap its notification, '
        'then its screen shows its context and its options.', (tester) async {
      await openFromNotification(tester, backend, PhoneDecisionPage.p13.id);

      expect(
        [
          p13Context,
          aTitle,
          bTitle,
        ].map((words) => wordsOnDecision(words).evaluate().length),
        [1, 1, 1],
      );
    });
  });

  testWidgets(
    "Given Design pages open on the phone, the decisions page's P9 settled on A, its sheet at its list, Resolved open, "
    "when P9's row is tapped, "
    'then the sheet shows its context and its options.',
    (tester) async {
      final backend = marginBackend();
      backend
        ..decisions = [
          for (final each in backend.decisions)
            each.id == PagesPage.p9.id ? p9Settled : each,
        ]
        ..tellView(
          PagesPage.p9.id,
          PagesPage.p9View.copyWith(
            thread: [
              ...PagesPage.p9View.thread,
              DecisionEntry(
                kind: DecisionEntryKind.settle,
                at: DateTime(2026, 11, 6, 14, 30),
                options: const ['A'],
              ),
            ],
          ),
        );
      await openList(tester, backend);
      await tester.tap(resolvedInSheet);
      await letPageSettle(tester);

      await tester.tap(p9Row);
      await letPageSettle(tester);

      expect(
        [
          PagesPage.p9View.context,
          'An overlay with its own instance',
          'In the App tab',
        ].map(
          (words) =>
              inSheet(find.text(words, findRichText: true)).evaluate().length,
        ),
        [1, 1, 1],
      );
    },
  );

  group(
    "Given P13 settled on A and built by three commits, on a phone 360 wide with its text at 130 %, Android's largest before 14,",
    () {
      Future<void> show(WidgetTester tester) async {
        setWindowSize(tester, const Size(360, 800));
        tester.platformDispatcher.textScaleFactorTestValue = 1.3;
        addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
        await pumpApp(
          tester,
          backend: p13In(
            DecisionState.built,
            p13On(
              const ['A'],
              answered: const ['A'],
              commits: DecisionsPage.rowsCommits,
            ),
          ),
          clock: drawingClock(afterTheSettle),
        );
        await readDecisions(tester);
        await openPhoneDecision(tester, PhoneDecisionPage.p13.id);
      }

      testWidgets('when its screen opens, '
          'then all it holds stands inside its sides, each over the next.', (
        tester,
      ) async {
        await show(tester);

        final parts = [
          for (final words in [
            'Settled on A at 14:34, as you answered, built by 3 commits',
            PhoneDecisionPage.p13Question,
            p13Context,
            aTitle,
            bTitle,
            'e2a7c13',
            '51f0b7d',
            '9c41e2a',
          ])
            tester.getRect(wordsOnDecision(words)),
        ];
        expect(parts, everyElement(insideAcross(0, 360)));
        for (final (index, part) in parts.skip(1).indexed) {
          expect(part.top, greaterThanOrEqualTo(parts[index].bottom));
        }
      });

      testWidgets(
        'when its screen opens and you swipe to A, '
        'then its capture, its words and its field stand each over the next.',
        (tester) async {
          await show(tester);

          await swipeLeft(tester);

          final parts = [
            onDecision(find.byType(CaptureWell)),
            onDecision(find.text(aTitle)),
            wordsOnDecision(aWords),
            decisionField,
          ].map(tester.getRect).toList();
          for (final (index, part) in parts.skip(1).indexed) {
            expect(part.top, greaterThanOrEqualTo(parts[index].bottom));
          }
        },
      );
    },
  );

  testWidgets("Given P13's screen on A's page, "
      'when the keyboard leaves its page less room than its capture keeps, '
      'then its capture still ends over its field.', (tester) async {
    await showPhoneDecision(
      tester,
      PhoneDecisionPage.backend(),
      PhoneDecisionPage.p13.id,
    );
    await swipeLeft(tester);

    await raiseKeyboard(tester, 560);
    await settle(tester);

    final capture = tester.getRect(onDecision(find.byType(CaptureWell)));
    expect(capture.height, inExclusiveRange(0, 160));
    expect(
      capture.bottom,
      lessThanOrEqualTo(tester.getRect(decisionField).top),
    );
  });

  testWidgets(
    "Given P13 built by three commits in a page's sheet 360 wide, its text at twice its size, "
    'when it shows, '
    'then each sha stands whole on one line, inside its row.',
    (tester) async {
      setWindowSize(tester, const Size(360, 1600));
      await pumpFrame(
        tester,
        MediaQuery(
          data: const MediaQueryData(
            size: Size(360, 1600),
            textScaler: TextScaler.linear(2),
            alwaysUse24HourFormat: true,
          ),
          child: DecisionPane(id: PhoneDecisionPage.p13.id, bar: false),
        ),
        backend: p13In(
          DecisionState.built,
          p13On(
            const ['A'],
            answered: const ['A'],
            commits: DecisionsPage.rowsCommits,
          ),
        ),
      );
      await settle(tester);

      final shas = [
        for (final commit in DecisionsPage.rowsCommits.reversed)
          find.text(commit.short),
      ];
      for (final sha in shas) {
        final words = tester.renderObject<RenderParagraph>(
          find.descendant(of: sha, matching: find.byType(RichText)),
        );
        expect(words.textSize, words.size);
        expect(
          words.size.width,
          greaterThanOrEqualTo(words.getMaxIntrinsicWidth(double.infinity)),
        );
      }
      for (final (index, sha) in shas.skip(1).indexed) {
        expect(
          tester.getRect(sha).top,
          greaterThanOrEqualTo(tester.getRect(shas[index]).bottom),
        );
      }
    },
  );
}

/// Matches a rectangle that stands between [left] and [right].
Matcher insideAcross(double left, double right) => isA<Rect>()
    .having((rect) => rect.left, 'left', greaterThanOrEqualTo(left))
    .having((rect) => rect.right, 'right', lessThanOrEqualTo(right));
