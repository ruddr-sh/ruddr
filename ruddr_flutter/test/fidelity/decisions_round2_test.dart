import 'package:clock/clock.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_field.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/rail_page_fixtures.dart';
import '../support/system.dart';
import 'decisions_test.dart' show decodeCaptures, drawDecision;
import 'pages_test.dart' show drawPage, thirdRule;

// Round 2 of design page 2 (design/decisions/round2.html): P8 through its
// states in the side panel and its card, the next one after you answer,
// kestrel's Decisions view, a page's next question, and the phone's screens.

/// When you answer, as the round's drawing has it.
final answeredAt = DateTime(2026, 11, 6, 14, 41);

/// P10 as the round draws it, asked at 09:40: the newest waiting on you in
/// Design pages after P8, Rail page's questions asked before it
/// ([railQuestions]).
final p10 = Decision(
  id: DecisionsPage.p10.id,
  project: DecisionsPage.p10.project,
  topic: DecisionsPage.p10.topic,
  code: DecisionsPage.p10.code,
  chat: DecisionsPage.p10.chat,
  state: DecisionState.waiting,
  kind: DecisionsPage.p10.kind,
  latestVersion: DecisionsPage.p10.latestVersion,
  openedAt: DateTime(2026, 11, 6, 9, 40),
);

/// P8 as the round draws it, asked at 09:30, before P10 and after Rail
/// page's questions, so that answering it passes on to P10 alone: an answer
/// in a chat passes on only to what the chat opened after it (L151), the
/// newest first (L280).
final p8 = DecisionsPage.p8.copyWith(openedAt: DateTime(2026, 11, 6, 9, 30));

/// Rail page's questions as the round's next state has them: asked at 09:20,
/// before P8, so that answering P8 passes on to P10, as the round draws it.
final railQuestions = [
  for (final question in RailPage.questions)
    question.copyWith(openedAt: DateTime(2026, 11, 6, 9, 20)),
];

/// Design pages with Rail page's card and P8's, P8, P10 and Rail page's
/// three questions waiting on you there, and P3 in Brief, the server
/// telling the time of what it takes as [answeredAt].
FakeBackend round2() => DecisionsPage.backend(
  decisions: [
    DecisionsPage.observacoesQuestion,
    DecisionsPage.screenCheck,
    DecisionsPage.p3,
    p8,
    p10,
    ...railQuestions,
  ],
  threads: {
    DecisionsPage.designPages.id: [
      RailPage.card,
      ...DecisionsPage.designPagesCardThread,
    ],
  },
  clock: Clock.fixed(answeredAt),
)..agentPages = [RailPage.page];

/// What [finder] finds in the side panel's decision.
Finder inPane(Finder finder) =>
    find.descendant(of: find.byType(DecisionPane), matching: finder);

/// Picks the panel's option titled [title], answers it as [option], and
/// waits out what it moves, decoding the captures that come.
Future<void> answerInPanel(
  WidgetTester tester, {
  required String title,
  required String option,
}) async {
  await tester.tap(inPane(find.text(title)));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.tap(
    find.descendant(
      of: find.byType(DecisionFoot),
      matching: find.text('Answer $option'),
    ),
  );
  await deliver(tester);
  await settle(tester);
  await decodeCaptures(tester);
}

/// The round's next state: P8 answered A, and the panel on P10, with the
/// line for what you answered.
Future<void> drawNext(WidgetTester tester, Brightness brightness) async {
  await drawDecision(
    tester,
    brightness,
    backend: round2(),
    chat: DecisionsPage.designPages.id,
    decision: DecisionsPage.p8.id,
  );
  await answerInPanel(tester, title: 'Docked, with Pop out', option: 'A');
}

/// The round's answered state: P8 opened again from the line, its options
/// locked until Design pages replies.
Future<void> drawAnswered(WidgetTester tester, Brightness brightness) async {
  await drawNext(tester, brightness);
  await tester.tap(inPane(find.text('Open P8')));
  await tester.pump();
  await settle(tester);
  await decodeCaptures(tester);
}

/// The round's back state: Design pages replied to your answer, so P8
/// waits on you again.
Future<FakeBackend> drawBack(WidgetTester tester, Brightness brightness) async {
  final backend = round2();
  await drawDecision(
    tester,
    brightness,
    backend: backend,
    chat: DecisionsPage.designPages.id,
    decision: DecisionsPage.p8.id,
  );
  await answerInPanel(tester, title: 'Docked, with Pop out', option: 'A');
  await tester.tap(inPane(find.text('Open P8')));
  await tester.pump();
  await settle(tester);
  backend.replyToDecision(
    DecisionsPage.p8.id,
    "Docked at the panel's width, or at the 1280 × 800 preset when there's "
    'room?',
  );
  await deliver(tester);
  await settle(tester);
  await decodeCaptures(tester);
  return backend;
}

/// kestrel's Decisions view as the round draws it: what waits on you, the
/// newest first (L280), Rail page's questions under it, then P8, answered A, then
/// Not blocking and Settled.
Future<void> drawView(WidgetTester tester, Brightness brightness) async {
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: DecisionsView.backend(
      decisions: [
        ...DecisionsView.kestrel,
        p10.copyWith(question: DecisionsPage.p10Question),
        DecisionsPage.p3.copyWith(question: DecisionsPage.p3Question),
        ...RailPage.questions,
        DecisionsPage.p8.copyWith(
          question: DecisionsPage.p8Question,
          waitsOn: () => WaitsOn.agent,
          answered: () => const [TitledOption('A', 'Docked, with Pop out')],
        ),
        ...DecisionsView.larch,
      ],
    )..agentPages = [RailPage.page],
    frame: FakeFrame(),
    clock: drawingClock(DecisionsView.drawnAt),
  );
  await readDecisions(tester);
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.decisions);
}

/// The decisions page at v2, P9 and P10 waiting on you on it, given the
/// window at P9, P9 answered A, and the margin on P10 with the line for it.
Future<void> drawPageNext(WidgetTester tester, Brightness brightness) async {
  await drawPage(
    tester,
    brightness,
    backend: PagesPage.backend(
      row: PagesPage.page.copyWith(latestVersion: 2, seenVersion: 2),
      view: PagesPage.v2,
      questions: [PagesPage.p10, PagesPage.p9],
      clock: Clock.fixed(answeredAt),
    ),
    shows: PageQuestionShows(PagesPage.p9.id),
    still: 2,
    questionPlaces: {
      '${PagesPage.p9.id.value}': thirdRule,
      '${PagesPage.p10.id.value}': thirdRule.shift(const Offset(0, 120)),
    },
  );
  await answerInPanel(
    tester,
    title: 'An overlay with its own instance',
    option: 'A',
  );
  await letPageSettle(tester);
}

/// P13, and P10 at 14:40 and P8 at 14:45 opened after it, waiting on you in
/// Design pages, P13 answered A on the phone, and its screen passed on to
/// P8's, the newest: an answer in a chat passes on only to what the chat
/// opened after it (L151), the newest first (L280).
Future<void> drawPhoneNext(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    PhoneDecisionPage.backend(
      decisions: [
        ...PhoneDecisionPage.p13Alone,
        DecisionsPage.p8.copyWith(openedAt: DateTime(2026, 11, 6, 14, 45)),
        DecisionsPage.p10.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
      ],
      views: {DecisionsPage.p8.id: DecisionsPage.p8View},
    ),
    PhoneDecisionPage.p13.id,
  );
  await chooseOn(tester, option: 'A', pages: 1);
  await tapAndSettle(tester, inSheet(find.text('Answer')));
}

/// P13 answered A on the phone, opened again, its options locked until
/// Design pages replies.
Future<void> drawPhoneAnswered(
  WidgetTester tester,
  Brightness brightness,
) async {
  setSystemBrightness(tester, brightness);
  await showPhoneDecision(
    tester,
    PhoneDecisionPage.backend(
      decisions: PhoneDecisionPage.decisionsWith(
        PhoneDecisionPage.p13.copyWith(
          waitsOn: () => WaitsOn.agent,
          answered: () => const [TitledOption('A', 'Home is the only root')],
        ),
      ),
      views: {PhoneDecisionPage.p13.id: PhoneDecisionPage.p13Answered},
    ),
    PhoneDecisionPage.p13.id,
  );
}

void main() {
  testWidgets('Given the round 2 next drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNext(tester, Brightness.light);

    final size = await captureWindow(tester, 'decisions-r2-next.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the round 2 next drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNext(tester, Brightness.dark);

    final size = await captureWindow(tester, 'decisions-r2-next.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the round 2 answered drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawAnswered(tester, Brightness.light);

    final size = await captureWindow(tester, 'decisions-r2-answered.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the round 2 answered drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawAnswered(tester, Brightness.dark);

    final size = await captureWindow(tester, 'decisions-r2-answered.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the round 2 back drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawBack(tester, Brightness.light);

    final size = await captureWindow(tester, 'decisions-r2-back.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the round 2 back drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawBack(tester, Brightness.dark);

    final size = await captureWindow(tester, 'decisions-r2-back.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the round 2 Decisions view drawing in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawView(tester, Brightness.light);

    final size = await captureWindow(tester, 'decisions-r2-view.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the round 2 Decisions view drawing in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawView(tester, Brightness.dark);

    final size = await captureWindow(tester, 'decisions-r2-view.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the round 2 page drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawPageNext(tester, Brightness.light);

    final size = await captureWindow(tester, 'decisions-r2-page.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the round 2 page drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawPageNext(tester, Brightness.dark);

    final size = await captureWindow(tester, 'decisions-r2-page.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given the round 2 phone's You answer drawing in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawPhoneNext(tester, Brightness.light);

      final size = await captureWindow(tester, 'phone-decisions-r2-next.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given the round 2 phone's You answer drawing in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneNext(tester, Brightness.dark);

    final size = await captureWindow(tester, 'phone-decisions-r2-next.dark');

    expect(size, phoneDrawing);
  });

  testWidgets("Given the round 2 phone's answered drawing in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneAnswered(tester, Brightness.light);

    final size = await captureWindow(
      tester,
      'phone-decisions-r2-answered.light',
    );

    expect(size, phoneDrawing);
  });

  testWidgets("Given the round 2 phone's answered drawing in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawPhoneAnswered(tester, Brightness.dark);

    final size = await captureWindow(
      tester,
      'phone-decisions-r2-answered.dark',
    );

    expect(size, phoneDrawing);
  });
}
