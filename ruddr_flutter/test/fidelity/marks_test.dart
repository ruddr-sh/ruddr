import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/call_toast_test.dart' show callIn, readSearchOnDesktop;
import '../shell/marks_test.dart'
    show markedCall, markedPage, patchedP3, searchWith;
import '../shell/need_card_test.dart' show restOn;
import '../shell/page_margin_test.dart' show p9Card, webWith;
import '../shell/page_one_margin_test.dart' as margin show restOn;
import '../shell/team_test.dart' show openStrip;
import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/marks.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/phone_decision_fixtures.dart';
import '../support/quiet_fixtures.dart';
import '../support/semantics.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// Each place that draws words an agent or you wrote, with words written
// with bold, code, a link, a list and a code block (A69), in the light and
// the dark theme.

/// Search's thread, a run after each of your messages: the reviewer's
/// mail, the start of the reviewer, the message to it, the update of S24
/// and your note on P3, then words in a turn a mail started, each written
/// with marks.
final _linesThread = <ThreadItem>[
  YourMessage(
    id: 'ask',
    at: DateTime(2026, 11, 6, 14, 10),
    text: 'Next: the empty state for Search.',
  ),
  FromAgent(
    id: 'mail',
    at: DateTime(2026, 11, 6, 14, 11),
    text: markedWords,
    terminal: 't12',
    name: 'reviewer',
  ),
  for (final (minute, item) in [
    (
      12,
      TeamCall(
        id: 'start',
        at: DateTime(2026, 11, 6, 14, 13),
        kind: TeamCallKind.started,
        text: markedWords,
        toName: 'reviewer',
        toChat: TeamState.reviewer.id,
      ),
    ),
    (
      14,
      TeamCall(
        id: 'send',
        at: DateTime(2026, 11, 6, 14, 15),
        kind: TeamCallKind.sent,
        text: markedWords,
        toName: 'reviewer',
        toChat: TeamState.reviewer.id,
      ),
    ),
    (
      18,
      StateChange(
        id: 'update',
        at: DateTime(2026, 11, 6, 14, 19),
        block: 's24',
        line: markedWords,
      ),
    ),
    (
      20,
      DecisionLine(
        id: 'note',
        at: DateTime(2026, 11, 6, 14, 21),
        decision: DecisionsPage.search.id,
        entry: DecisionEntry(
          id: 'n1',
          kind: DecisionEntryKind.note,
          at: DateTime(2026, 11, 6, 14, 21),
          pin: 'q',
          version: 1,
          text: markedWords,
        ),
      ),
    ),
  ]) ...[
    YourMessage(
      id: 'you-$minute',
      at: DateTime(2026, 11, 6, 14, minute),
      text: 'Go on.',
    ),
    item,
  ],
  FromAgent(
    id: 'approved',
    at: DateTime(2026, 11, 6, 14, 22),
    text: 'approved: B, with no history too.',
    terminal: 't12',
    name: 'reviewer',
  ),
  AgentMessage(
    id: 'words',
    at: DateTime(2026, 11, 6, 14, 23),
    text: markedWords,
  ),
];

/// Starts the app as a desktop drawing on Search at work, saying what it
/// does, its latest message, its headline and its thread's lines written
/// with marks.
Future<void> _showLines(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: [
        for (final chat in TeamState.chats)
          chat.id == TeamState.search.id
              ? chat.copyWith(latest: markedWords, status: markedWords)
              : chat,
      ],
      threads: {TeamState.search.id: _linesThread},
      decisions: [DecisionsPage.search],
      decisionViews: {DecisionsPage.search.id: DecisionsPage.searchView},
      states: {
        TeamState.search.id: StateView(
          blocks: [
            StateBlock(
              id: StateBlock.now,
              lines: [
                QuietPage.line(
                  1,
                  14,
                  20,
                  'Building **A69**: `MessageLine` and a '
                  '[link](https://example.com/marks)',
                ),
              ],
              changedAt: DateTime(2026, 11, 6, 14, 20),
            ),
          ],
          seenAt: DateTime(2026, 11, 6, 14, 30),
        ),
      },
    ),
  );
  await readDecisions(tester);
  await showChat(tester, TeamState.search.id);
  await settle(tester);
}

/// Starts the app as a desktop drawing and opens Search's team strip, its
/// prototyper saying what it does with marks.
Future<void> _showTeam(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await openStrip(
    tester,
    TeamState.search.id,
    backend: FakeBackend(
      chats: [
        for (final chat in TeamState.chats)
          chat.id == TeamState.prototyper.id
              ? chat.copyWith(status: markedWords)
              : chat,
      ],
    ),
  );
}

/// Starts the app as a desktop drawing on field_notebook's Overview, its
/// implementer saying what it does with marks.
Future<void> _showOverview(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: [
        for (final chat in ProjectState.chats)
          chat.id == ProjectState.implementer.id
              ? chat.copyWith(status: markedWords)
              : chat,
      ],
    ),
    clock: drawingClock(ProjectState.drawnAt),
  );
  await showProject(tester, Projects.fieldNotebook.id);
}

/// Opens the state of Round 2 working alone, S24 titled with marks and a
/// line of it written with them.
Future<void> _showState(WidgetTester tester) async {
  await showRound2(
    tester,
    QuietPage.backend(
      state: StateView(
        blocks: [
          QuietPage.now,
          StateBlock(
            id: 's24',
            title: markedWords,
            lines: [
              QuietPage.line(2, 16, 30, markedWords),
              QuietPage.line(1, 15, 30, 'Through the gate, in review'),
            ],
            changedAt: QuietPage.at(16, 30),
          ),
        ],
        seenAt: QuietPage.lookedAt,
      ),
      chats: QuietPage.alone(QuietPage.chats),
    ),
  );
  await openState(tester);
}

/// The prototyper waiting on its Allow?, forwarded with a note written
/// with marks.
final _forwarded = ForwardState.asking.copyWith(
  approvals: [ForwardState.capture.forwarded(markedWords)],
);

/// Starts the app as a desktop drawing with P3's question written with
/// marks and the prototyper's Allow? forwarded with a note so too, and
/// rests the pointer on Search's row of Needs you, whose card opens.
Future<void> _showNeeds(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ForwardState.chatsWith(_forwarded),
      decisions: [DecisionsPage.search],
      decisionViews: {
        DecisionsPage.search.id: searchWith(const [
          DecisionBlock(id: 'q', text: markedWords),
          DecisionBlock(id: 'A', title: 'A blank page'),
          DecisionBlock(id: 'B', title: 'Recent searches first'),
        ]),
      },
    ),
  );
  await readDecisions(tester);
  await restOn(tester, 'Search · Larch');
  await settle(tester);
}

/// Starts the app as a desktop drawing on the prototyper's chat, its
/// Allow? forwarded with a note written with marks.
Future<void> _showForward(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      chats: ForwardState.chatsWith(_forwarded),
      threads: {TeamState.prototyper.id: ForwardState.prototyperThread},
    ),
    frame: FakeFrame(),
  );
  await showChat(tester, TeamState.prototyper.id);
  await settle(tester);
}

/// P3 with its question, option A's title and its context's table written
/// with marks.
final _markedP3 = searchWith(const [
  DecisionBlock(id: 'q', text: markedWords),
  DecisionBlock(
    id: 'ctx',
    text:
        '| Option | Says |\n'
        '|---|---|\n'
        '| **A** | `code` and a [link](https://example.com/marks) |',
  ),
  DecisionBlock(id: 'A', title: markedWords),
  DecisionBlock(id: 'B', title: 'Recent searches first', recommended: true),
]);

/// Starts the app as a desktop drawing on Search, its thread ending in
/// P3's card, [_markedP3].
Future<void> _showCard(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: DecisionsPage.backend(
      views: {DecisionsPage.search.id: _markedP3},
      threads: {
        ChatState.search.id: [
          YourMessage(
            id: 'ask',
            at: DateTime(2026, 11, 6, 14, 28),
            text: 'Next: the empty state for Search.',
          ),
          DecisionCard(
            id: 'decision:20',
            at: DateTime(2026, 11, 6, 14, 29),
            decision: DecisionsPage.search.id,
          ),
        ],
      },
    ),
  );
  await readDecisions(tester);
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Opens Larch's decisions and looks for bold, which P3's context's line
/// holds, P3's question written with marks.
Future<void> _showFind(WidgetTester tester) async {
  await showDecisionsView(
    tester,
    FakeBackend(
      chats: DecisionsView.chats,
      projects: Projects.all,
      decisions: [DecisionsPage.search.copyWith(question: markedWords)],
      decisionViews: {DecisionsPage.search.id: _markedP3},
      decisionFinds: {
        ('bold', Projects.larch.id): [
          DecisionMatch(
            decision: DecisionsPage.search.id,
            where: MatchedIn.context,
            line: markedWords.split('\n').first,
          ),
        ],
      },
    ),
    Projects.larch.id,
  );
  await typeInFind(tester, 'bold');
}

/// Opens the decisions page in the side panel, its list with your note
/// n4 and P9 written with marks, beside Design pages' thread ending in your
/// note's line, written so too.
Future<void> _showPageList(WidgetTester tester) async {
  final backend = markedPage(
    lines: [
      PageLine(
        id: 'note-line',
        at: PagesPage.n4.at,
        page: PagesPage.id,
        entry: PageEntry(
          kind: PageEntryKind.note,
          at: PagesPage.n4.at,
          id: 'n4',
          note: 'n4',
          words: markedWords,
          version: 1,
          path: PagesPage.n4.path,
          text: PagesPage.n4.text,
          address: '#d-card',
        ),
      ),
    ],
  );
  await startWithPage(tester, backend, webWith());
  await openPageIn(tester);
}

/// Opens the decisions page given the window, its threads beside it, n4
/// folded and P9's card unfolded as the pointer rests on it.
Future<void> _showPageMargin(WidgetTester tester) async {
  await startWithPage(tester, markedPage(), webWith());
  await openPageExpanded(tester);
  await openThreads(tester);
  await margin.restOn(tester, p9Card);
  await settle(tester);
}

/// P13 with its question and option A's title written with marks.
FakeBackend _markedP13() => PhoneDecisionPage.backend(
  views: {
    PhoneDecisionPage.p13.id: DecisionView(
      version: 1,
      captures: PhoneDecisionPage.p13Captures,
      blocks: [
        for (final block in PhoneDecisionPage.p13View.blocks)
          switch (block.id) {
            'q' => const DecisionBlock(id: 'q', text: markedWords),
            'A' => DecisionBlock(
              id: 'A',
              title: markedWords,
              text: block.text,
              recommended: block.recommended,
            ),
            _ => block,
          },
      ],
    ),
  },
);

/// Starts the app at the phone drawing's size on Home, Search's latest
/// message and P3's question written with marks.
Future<void> _showPhoneHome(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: DecisionsPage.backend(views: {DecisionsPage.search.id: _markedP3})
      ..chats = [
        for (final chat in DecisionsPage.chats)
          chat.id == ChatState.search.id
              ? chat.copyWith(latest: markedWords)
              : chat,
      ],
    clock: drawingClock(DecisionsPage.drawnAt),
  );
  await readDecisions(tester);
  await settle(tester);
}

/// Starts the app as a desktop drawing on Search, and lets P3's call come
/// in as a toast, its question written with marks.
Future<void> _showToast(WidgetTester tester) async {
  setDesktopDrawingSize(tester);
  final backend = callsBackend();
  await readSearchOnDesktop(tester, backend);
  await callIn(tester, backend, markedCall);
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given Search in the light theme, its row, its strip, what it does and its thread's lines written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showLines(tester);

      final size = await captureWindow(tester, 'marks-lines.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search in the dark theme, its row, its strip, what it does and its thread's lines written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showLines(tester);

      final size = await captureWindow(tester, 'marks-lines.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's team strip in the light theme, its prototyper saying what it does with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showTeam(tester);

      final size = await captureWindow(tester, 'marks-team.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's team strip in the dark theme, its prototyper saying what it does with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showTeam(tester);

      final size = await captureWindow(tester, 'marks-team.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given field_notebook's Overview in the light theme, its implementer saying what it does with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showOverview(tester);

      final size = await captureWindow(tester, 'marks-overview.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given field_notebook's Overview in the dark theme, its implementer saying what it does with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showOverview(tester);

      final size = await captureWindow(tester, 'marks-overview.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Round 2 working alone, its state open in the light theme, S24's title and line written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showState(tester);

      final size = await captureWindow(tester, 'marks-state.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Round 2 working alone, its state open in the dark theme, S24's title and line written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showState(tester);

      final size = await captureWindow(tester, 'marks-state.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Needs you in the light theme, P3's question and the prototyper's forwarded note written with marks, Search's card open, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showNeeds(tester);

      final size = await captureWindow(tester, 'marks-needs.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Needs you in the dark theme, P3's question and the prototyper's forwarded note written with marks, Search's card open, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showNeeds(tester);

      final size = await captureWindow(tester, 'marks-needs.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the prototyper's chat in the light theme, its Allow? forwarded with a note written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showForward(tester);

      final size = await captureWindow(tester, 'marks-forward.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the prototyper's chat in the dark theme, its Allow? forwarded with a note written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showForward(tester);

      final size = await captureWindow(tester, 'marks-forward.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P3's card in Search's thread in the light theme, its question and option A written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showCard(tester);

      final size = await captureWindow(tester, 'marks-card.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P3's card in Search's thread in the dark theme, its question and option A written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showCard(tester);

      final size = await captureWindow(tester, 'marks-card.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P3 in the side panel in the light theme, its question, option A and its table written with marks, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDecision(
        tester,
        DecisionsPage.backend(views: {DecisionsPage.search.id: _markedP3}),
        DecisionsPage.search.id,
      );

      final size = await captureWindow(tester, 'marks-decision.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given P3 in the side panel in the dark theme, its question, option A and its table written with marks, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDecision(
        tester,
        DecisionsPage.backend(views: {DecisionsPage.search.id: _markedP3}),
        DecisionsPage.search.id,
      );

      final size = await captureWindow(tester, 'marks-decision.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P3's history in the light theme, its patches and your note written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDecision(tester, patchedP3(), DecisionsPage.search.id);
      await clickHistory(tester);

      final size = await captureWindow(tester, 'marks-history.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P3's history in the dark theme, its patches and your note written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDecision(tester, patchedP3(), DecisionsPage.search.id);
      await clickHistory(tester);

      final size = await captureWindow(tester, 'marks-history.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Larch's decisions in the light theme, looking for bold in P3, written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showFind(tester);

      final size = await captureWindow(tester, 'marks-find.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Larch's decisions in the dark theme, looking for bold in P3, written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showFind(tester);

      final size = await captureWindow(tester, 'marks-find.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page's list in the light theme, n4 and P9 written with marks, beside your note's line, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showPageList(tester);

      final size = await captureWindow(tester, 'marks-page-list.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page's list in the dark theme, n4 and P9 written with marks, beside your note's line, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showPageList(tester);

      final size = await captureWindow(tester, 'marks-page-list.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page's threads beside it in the light theme, n4 folded and P9 unfolded, written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showPageMargin(tester);

      final size = await captureWindow(tester, 'marks-page-margin.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the decisions page's threads beside it in the dark theme, n4 folded and P9 unfolded, written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showPageMargin(tester);

      final size = await captureWindow(tester, 'marks-page-margin.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P13's screen in the light theme, its question and option A written with marks, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(tester, _markedP13(), PhoneDecisionPage.p13.id);

      final size = await captureWindow(tester, 'marks-phone-question.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's screen in the dark theme, its question and option A written with marks, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(tester, _markedP13(), PhoneDecisionPage.p13.id);

      final size = await captureWindow(tester, 'marks-phone-question.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given P13's A in the light theme, its title written with marks, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhoneDecision(tester, _markedP13(), PhoneDecisionPage.p13.id);
    await swipeLeft(tester);

    final size = await captureWindow(tester, 'marks-phone-option.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given P13's A in the dark theme, its title written with marks, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhoneDecision(tester, _markedP13(), PhoneDecisionPage.p13.id);
    await swipeLeft(tester);

    final size = await captureWindow(tester, 'marks-phone-option.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given P13's answer sheet for A in the light theme, its title written with marks, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneDecision(tester, _markedP13(), PhoneDecisionPage.p13.id);
      await chooseOn(tester, option: 'A', pages: 1);

      final size = await captureWindow(tester, 'marks-phone-sheet.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P13's answer sheet for A in the dark theme, its title written with marks, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneDecision(tester, _markedP13(), PhoneDecisionPage.p13.id);
      await chooseOn(tester, option: 'A', pages: 1);

      final size = await captureWindow(tester, 'marks-phone-sheet.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Home on the phone in the light theme, Search's latest message and P3's question written with marks, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showPhoneHome(tester);

      final size = await captureWindow(tester, 'marks-phone-home.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Home on the phone in the dark theme, Search's latest message and P3's question written with marks, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showPhoneHome(tester);

      final size = await captureWindow(tester, 'marks-phone-home.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given P3's call as a toast in the light theme, its question written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await _showToast(tester);

      final size = await captureWindow(tester, 'marks-toast.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given P3's call as a toast in the dark theme, its question written with marks, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await _showToast(tester);

      final size = await captureWindow(tester, 'marks-toast.dark');

      expect(size, desktopDrawing);
    },
  );
}
