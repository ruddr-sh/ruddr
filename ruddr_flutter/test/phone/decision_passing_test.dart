import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show decisionsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PageList, sidePanelProvider;
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/calls.dart' show FakePush, containerOf;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart'
    show FakePageWeb, letPageSettle, startPhoneWithPage, theSheet;
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// The phone's decision screen in round 2 of design page 2 (round2.html, On
// the phone): Answer slides on to the next one on you where you opened it,
// Not blocking ones included, and never another chat's (navigation.md,
// *Your answer passes on where you opened it*; A80), with a line for what
// you answered, and the app bar says how many still wait in the chat; with
// none left there, back to the screen it came from (L180); an
// answered one opened again shows your pick and whom it waits on, its
// options locked, its field for a note.

/// The brief of the option titled [title] on the question's page.
Finder briefOf(String title) => find
    .ancestor(
      of: onDecision(find.text(title)),
      matching: find.byType(Container),
    )
    .first;

/// Chooses A on P13's screen, and taps Answer on its sheet, and waits out
/// what that moves.
Future<void> answerP13(WidgetTester tester) async {
  await chooseOn(tester, option: 'A', pages: 1);
  await tapAndSettle(tester, inSheet(find.text('Answer')));
}

/// Chooses A on P13's screen, and taps Answer on its sheet, then pumps
/// frames, with no time passing, until decision [to]'s screen comes.
Future<void> answerP13Until(WidgetTester tester, DecisionId to) async {
  await chooseOn(tester, option: 'A', pages: 1);
  await tester.tap(inSheet(find.text('Answer')));
  for (var frame = 0; frame < 10 && screenOf(to).evaluate().isEmpty; frame++) {
    await tester.pump();
  }
}

/// Starts the phone on [backend], its pages on [web], opens Design pages
/// and taps its page's card's Open page, which opens the page full screen
/// at P9, whole in the page's sheet (A67c, A78).
Future<void> showP9InItsSheet(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web,
) async {
  await startPhoneWithPage(tester, backend, web);
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
}

/// [finder]'s widgets in the page's sheet.
Finder inPageSheet(Finder finder) =>
    find.descendant(of: theSheet, matching: finder);

/// Picks P9's A in the page's sheet, and then Answer A, and waits out what
/// that moves.
Future<void> answerP9InItsSheet(WidgetTester tester) async {
  final option = inPageSheet(find.text('An overlay with its own instance'));
  await tester.ensureVisible(option);
  await tester.tap(option);
  await settle(tester);
  await tapAndSettle(tester, inPageSheet(find.text('Answer A')));
}

/// Starts the phone on [backend], Home showing, and taps the notification
/// of decision [id], Design pages', which opens its screen.
Future<void> openFromNotification(
  WidgetTester tester,
  FakeBackend backend,
  DecisionId id,
) async {
  final push = FakePush(first: 'fcm-1');
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(DecisionsPage.drawnAt),
    overrides: [pushProvider.overrideWithValue(push)],
  );
  await readDecisions(tester);
  push.tap(
    CallItem(CallType.decision, DecisionsPage.designPages.id, decision: id),
  );
  await settle(tester);
}

void main() {
  readsSemantics();

  group(
    'Given P13, and P10 at 14:40 and P8 at 14:45 opened after it, waiting on you in Design pages, P13 on its screen over Home,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            ...PhoneDecisionPage.p13Alone,
            DecisionsPage.p8.copyWith(openedAt: DateTime(2026, 11, 6, 14, 45)),
            DecisionsPage.p10.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
          ],
        ),
      );

      testWidgets('when you answer A, '
          "then P8's screen shows in its place.", (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await answerP13(tester);

        expect(
          [
            screenOf(DecisionsPage.p8.id),
            screenOf(PhoneDecisionPage.p13.id),
          ].map((screen) => screen.evaluate().length),
          [1, 0],
        );
      });

      testWidgets(
        'when you answer A, '
        "then a line over P8's question says what you answered and whom it waits on.",
        (tester) async {
          await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

          await answerP13(tester);

          expect(wordsIn(tester, onDecision(find.byType(PageView))).take(2), [
            'P13 answered with A, and it waits on Design pages.',
            DecisionsPage.p8Question,
          ]);
        },
      );

      testWidgets(
        'when you answer A, '
        'then the app bar says 1 of the 2 left in Design pages waits on you.',
        (tester) async {
          await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

          await answerP13(tester);

          expect(
            onDecision(find.text('Design pages · 1 of 2 waiting on you')),
            findsOneWidget,
          );
        },
      );

      testWidgets("when you answer A, and then P8's A, "
          "then P10's screen shows in its place, opened after P13.", (
        tester,
      ) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await answerP13(tester);

        await chooseOn(tester, option: 'A', pages: 1);
        await tapAndSettle(tester, inSheet(find.text('Answer')));

        expect(
          [
            screenOf(DecisionsPage.p10.id),
            screenOf(DecisionsPage.p8.id),
          ].map((screen) => screen.evaluate().length),
          [1, 0],
        );
      });

      testWidgets('when you answer A, and then tap ←, '
          'then Home shows again.', (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await answerP13(tester);

        await tapAndSettle(tester, onDecision(findGlyph(Glyphs.back)));

        expect(find.byType(DecisionScreen), findsNothing);
      });

      testWidgets('when you answer A, '
          "then P8's screen starts at the right edge.", (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await answerP13Until(tester, DecisionsPage.p8.id);

        expect(
          tester.getTopLeft(screenOf(DecisionsPage.p8.id)).dx,
          phoneDrawing.width,
        );
      });

      testWidgets('when you answer A, '
          "then midway P8's screen is sliding in from the right.", (
        tester,
      ) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await answerP13Until(tester, DecisionsPage.p8.id);

        await tester.pump(midMotion);

        expect(
          tester.getTopLeft(screenOf(DecisionsPage.p8.id)).dx,
          inExclusiveRange(0, phoneDrawing.width),
        );
      });

      testWidgets('when you answer A, '
          "then within motion.md's limit P8's screen is in place.", (
        tester,
      ) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await answerP13Until(tester, DecisionsPage.p8.id);

        await tester.pump(motionLimit);

        expect(tester.getTopLeft(screenOf(DecisionsPage.p8.id)).dx, 0);
      });

      testWidgets('when you answer A with reduced motion, '
          "then P8's screen is in place in the next frame.", (tester) async {
        setReducedMotion(tester);
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);
        await answerP13Until(tester, DecisionsPage.p8.id);

        await tester.pump();

        expect(tester.getTopLeft(screenOf(DecisionsPage.p8.id)).dx, 0);
      });
    },
  );

  group(
    "Given P8 and P13 waiting on you in Design pages, and P17, Not blocking, on you there too, opened in that order, P13's screen opened from its notification,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            DecisionsPage.p8,
            ...PhoneDecisionPage.p13Alone,
            DecisionsPage.p17,
          ],
        ),
      );

      testWidgets('when you answer A, '
          "then P17's screen shows in its place.", (tester) async {
        await openFromNotification(tester, backend, PhoneDecisionPage.p13.id);

        await answerP13(tester);

        expect(
          [
            screenOf(DecisionsPage.p17.id),
            screenOf(PhoneDecisionPage.p13.id),
          ].map((screen) => screen.evaluate().length),
          [1, 0],
        );
      });

      testWidgets("when you answer A, and then P17's A, "
          "then Design pages' chat shows, with P8 still waiting on you.", (
        tester,
      ) async {
        await openFromNotification(tester, backend, PhoneDecisionPage.p13.id);
        await answerP13(tester);

        await chooseOn(tester, option: 'A', pages: 1);
        await tapAndSettle(tester, inSheet(find.text('Answer')));

        expect(find.byType(DecisionScreen), findsNothing);
        expect(
          tester.widget<ChatScreen>(find.byType(ChatScreen)).chat.id,
          DecisionsPage.designPages.id,
        );
        expect(
          containerOf(tester)
              .read(decisionsProvider)
              .value
              ?.firstWhere((each) => each.id == DecisionsPage.p8.id)
              .onYou,
          isTrue,
        );
      });
    },
  );

  group(
    'Given P13 waiting on you and P17, Not blocking, on you in Design pages, and P3 waiting on you in Brief, P13 on its screen over Home,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [
            ...PhoneDecisionPage.p13Alone,
            DecisionsPage.p3,
            DecisionsPage.p17,
          ],
        ),
      );

      testWidgets('when you answer A, '
          "then P17's screen shows in its place.", (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await answerP13(tester);

        expect(
          [
            screenOf(DecisionsPage.p17.id),
            screenOf(PhoneDecisionPage.p13.id),
          ].map((screen) => screen.evaluate().length),
          [1, 0],
        );
      });
    },
  );

  group(
    'Given P13 the one decision on you in Design pages, and P3 waiting on you in Brief, P13 on its screen over Home,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: [...PhoneDecisionPage.p13Alone, DecisionsPage.p3],
        ),
      );

      testWidgets('when you answer A, '
          'then Home shows again.', (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await answerP13(tester);

        expect(find.byType(DecisionScreen), findsNothing);
      });
    },
  );

  group(
    'Given P13 answered A at 14:33, waiting on Design pages, on its screen,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PhoneDecisionPage.backend(
          decisions: PhoneDecisionPage.decisionsWith(
            PhoneDecisionPage.p13.copyWith(
              waitsOn: () => WaitsOn.agent,
              answered: () => const [
                TitledOption('A', 'Home is the only root'),
              ],
            ),
          ),
          views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Answered},
        ),
      );

      testWidgets('when it shows, '
          'then its app bar says it is answered and waits on Design pages.', (
        tester,
      ) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        expect(
          onDecision(
            find.text('Design pages · answered, waits on Design pages'),
          ),
          findsOneWidget,
        );
      });

      testWidgets(
        'when it shows, '
        'then a band says your answer locks its options until Design pages replies.',
        (tester) async {
          await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

          expect(
            onDecision(
              find.text(
                'You answered A · Home is the only root. Its options are locked '
                'until Design pages replies.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when it shows, '
          'then A says it is your answer, at 14:33.', (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        expect(
          find.descendant(
            of: briefOf('Home is the only root'),
            matching: find.text('Recommended · Your answer, at 14:33'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when it shows, '
          'then A is ticked in place of its chevron.', (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        expect(
          [findGlyph(Glyphs.check), findGlyph(Glyphs.chevronRight)].map(
            (glyph) => find
                .descendant(
                  of: briefOf('Home is the only root'),
                  matching: glyph,
                )
                .evaluate()
                .length,
          ),
          [1, 0],
        );
      });

      testWidgets('when it shows, '
          'then B has no chevron to choose it.', (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        expect(
          find.descendant(
            of: briefOf('Bottom tabs'),
            matching: findGlyph(Glyphs.chevronRight),
          ),
          findsNothing,
        );
      });

      testWidgets("when you swipe to A's page, "
          'then it offers no Choose A.', (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await swipeLeft(tester);

        expect(onDecision(find.text('Choose A')), findsNothing);
      });

      testWidgets('when it shows, '
          'then its field asks for a note for Design pages.', (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        expect(
          onDecision(find.text('Add a note for Design pages')),
          findsOneWidget,
        );
      });

      testWidgets('when you write a note and tap Send, '
          'then the server takes the note.', (tester) async {
        await showPhoneDecision(tester, backend, PhoneDecisionPage.p13.id);

        await tester.enterText(
          onDecision(find.byType(EditableText)),
          'And on the phone?',
        );
        await tester.pump();
        await tapAndSettle(tester, onDecision(find.byType(SendButton)));

        final (id, note) = backend.decided.single;
        expect(id, PhoneDecisionPage.p13.id);
        expect(note.kind, DecisionEntryKind.note);
        expect(note.text, 'And on the phone?');
      });
    },
  );

  group(
    "Given P9 and P10 waiting on you on the decisions page, and P8, opened before them, in Design pages, P9 whole in the page's sheet,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9, PagesPage.p10],
        );
        backend.decisions = [
          Decision(
            id: DecisionsPage.p8.id,
            project: DecisionsPage.p8.project,
            topic: DecisionsPage.p8.topic,
            code: DecisionsPage.p8.code,
            chat: DecisionsPage.p8.chat,
            state: DecisionState.waiting,
            kind: DecisionKind.one,
            latestVersion: 1,
            openedAt: DateTime(2026, 11, 6, 13),
          ),
          PagesPage.p9,
          PagesPage.p10,
        ];
        web = FakePageWeb();
      });

      testWidgets('when you answer A, '
          "then the sheet shows P10, 2 of 2, on no decision's screen.", (
        tester,
      ) async {
        await showP9InItsSheet(tester, backend, web);

        await answerP9InItsSheet(tester);

        expect(inPageSheet(find.text('2 of 2')), findsOneWidget);
        expect(find.byType(DecisionScreen), findsNothing);
      });

      testWidgets('when you answer A, '
          "then the page goes to P10's element.", (tester) async {
        await showP9InItsSheet(tester, backend, web);

        await answerP9InItsSheet(tester);

        final went = web.shown.wentTo.last;
        expect(
          (went.address, went.path),
          (PagesPage.p10.pageAt, PagesPage.p10.pageOn),
        );
      });
    },
  );

  group(
    "Given P9 waiting on you and P10, Not blocking, on you on the decisions page, P9 whole in the page's sheet,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2),
          view: PagesPage.v2,
          questions: [
            PagesPage.p9,
            PagesPage.p10.copyWith(state: DecisionState.notBlocking),
          ],
        );
        web = FakePageWeb();
      });

      testWidgets('when you answer A, '
          "then the page goes to P10's element.", (tester) async {
        await showP9InItsSheet(tester, backend, web);

        await answerP9InItsSheet(tester);

        final went = web.shown.wentTo.last;
        expect(
          (went.address, went.path),
          (PagesPage.p10.pageAt, PagesPage.p10.pageOn),
        );
      });
    },
  );

  group(
    "Given P9 the one question waiting on you on the decisions page, and P8 in Design pages, P9 whole in the page's sheet,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = PagesPage.backend(
          row: PagesPage.page.copyWith(latestVersion: 2),
          view: PagesPage.v2,
          questions: [PagesPage.p9],
        ),
      );

      testWidgets(
        'when you answer A, '
        "then the page shows with no decision's screen over it, its sheet listing its threads.",
        (tester) async {
          await showP9InItsSheet(tester, backend, FakePageWeb());

          await answerP9InItsSheet(tester);

          expect(
            containerOf(tester).read(sidePanelProvider).pageShows,
            const PageList(),
          );
          expect(
            [
              find.byType(PagePane),
              find.byType(DecisionScreen),
            ].map((shown) => shown.evaluate().length),
            [1, 0],
          );
        },
      );
    },
  );
}
