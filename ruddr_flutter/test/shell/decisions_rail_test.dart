import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/needs_you.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import 'chat_avatar_test.dart' show avatarOf;
import 'projects_rail_test.dart' show footValue, showView;

/// What each row under [heading], Needs you's or Not blocking's, says, top
/// to bottom: its first line, its wait, its second line and, of a chat's
/// decisions, its count.
List<String> rowsUnder(WidgetTester tester, String heading) {
  final top = tester.getRect(find.text(heading)).bottom;
  final below = [
    for (final other in ['NEEDS YOU', 'NOT BLOCKING'])
      if (other != heading && find.text(other).evaluate().isNotEmpty)
        tester.getRect(find.text(other)).top,
  ].where((each) => each > top);
  final end = below.isEmpty
      ? double.infinity
      : below.reduce((a, b) => a < b ? a : b);
  return [
    for (final element in find.byType(NeedRow).evaluate())
      if (tester.getRect(find.byElementPredicate((each) => each == element))
          case final rect when rect.top > top && rect.top < end)
        tester
            .widgetList<RichText>(
              find.descendant(
                of: find.byElementPredicate((each) => each == element),
                matching: find.byType(RichText),
              ),
            )
            .map((text) => text.text.toPlainText())
            .join(' | '),
  ];
}

/// The row of Needs you or Not blocking whose first line reads [line].
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(NeedRow));

/// How much of the row whose first line reads [line] shows as it opens or
/// folds.
double shownOf(WidgetTester tester, String line) => tester
    .getSize(
      find
          .ancestor(of: rowOf(line), matching: find.bySubtype<SizeTransition>())
          .first,
    )
    .height;

/// How much of [heading], Needs you's or Not blocking's, shows as it opens
/// or folds.
double headingShown(WidgetTester tester, String heading) => tester
    .getSize(
      find
          .ancestor(
            of: find.text(heading),
            matching: find.bySubtype<SizeTransition>(),
          )
          .first,
    )
    .height;

/// The card state's backend with [decisions] in place of its own.
FakeBackend withDecisions(List<Decision> decisions) =>
    DecisionsPage.backend(decisions: decisions);

/// The card state's chats with no Allow?, Retry fix's gone.
final askingNothing = [
  for (final chat in DecisionsPage.chats) chat.copyWith(approvals: const []),
];

void main() {
  testWidgets(
    "Given the card state, with Retry fix's Allow? and three decisions waiting since 10:24, 14:29 and 14:31, "
    'when the rail shows, '
    'then Needs you lists the Allow? and after it a row for each chat, the oldest first, each with its question, its wait and its count.',
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: DecisionsPage.backend());
      await readDecisions(tester);

      expect(rowsUnder(tester, 'NEEDS YOU'), [
        'git push origin fix/sync-retry | 6 min | Allow? · Retry fix',
        'Brief · herdr | 4 h | Decision · Which next steps start now? | 1',
        'Search · Larch | 2 min | Decision · Search: empty state | 1',
        "Design pages · herdr | now | Decision · Where does the live app's window go? | 1",
      ]);
    },
  );

  testWidgets("Given Search's agent stopped on an error and P8 waiting, "
      'when the rail shows, '
      'then the stop comes before the decision.', (tester) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p8])
      ..chats = [
        for (final chat in DecisionsPage.chats)
          chat.id == ChatState.search.id
              ? chat.copyWith(
                  state: AgentState.stopped,
                  stop: AgentStop.error,
                  since: DateTime(2026, 11, 6, 14, 30),
                )
              : chat.copyWith(approvals: const []),
      ];
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);

    expect(rowsUnder(tester, 'NEEDS YOU'), [
      'Stopped on an error | 1 min | Stopped · Search',
      "Design pages · herdr | now | Decision · Where does the live app's window go? | 1",
    ]);
  });

  testWidgets(
    "Given the card state, with Observações's sort order going on with A since 14:19 and its check since 14:06, "
    'when the rail shows, '
    "then Not blocking lists Observações's row, since its newest, with the option its agent goes on with and its check.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: DecisionsPage.backend());
      await readDecisions(tester);

      expect(rowsUnder(tester, 'NOT BLOCKING'), [
        'Observações · field_notebook | 12 min | Goes on with A, and a check | 2',
      ]);
    },
  );

  testWidgets('Given P17 going on with A and nothing waiting on you, '
      'when the rail shows, '
      "then it shows Not blocking's heading and no Needs you's.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: withDecisions([DecisionsPage.p17])..chats = askingNothing,
    );
    await readDecisions(tester);

    expect(
      (
        find.text('NOT BLOCKING').evaluate().length,
        find.text('NEEDS YOU').evaluate().length,
      ),
      (1, 0),
    );
  });

  testWidgets(
    'Given P8 waiting and P17 going on with A, nothing else waiting on you, '
    'when P8 is settled, '
    "then midway Needs you's heading is folding away in place.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = withDecisions([DecisionsPage.p8, DecisionsPage.p17])
        ..chats = askingNothing;
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      final open = headingShown(tester, 'NEEDS YOU');

      backend.decisions = [
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
        DecisionsPage.p17,
      ];
      await deliver(tester);
      await tester.pump(midMotion);

      expect(headingShown(tester, 'NEEDS YOU'), inExclusiveRange(0, open));
    },
  );

  testWidgets('Given P17 going on with A and nothing waiting on you, '
      'when P8 opens, '
      "then midway Needs you's heading is opening in over Not blocking.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p17])..chats = askingNothing;
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);

    backend.decisions = [DecisionsPage.p17, DecisionsPage.p8];
    await deliver(tester);
    await tester.pump();
    await tester.pump(midMotion);
    final opening = headingShown(tester, 'NEEDS YOU');
    await settle(tester);

    expect(opening, inExclusiveRange(0, headingShown(tester, 'NEEDS YOU')));
  });

  testWidgets('Given P8 waiting and P17 going on with A, '
      'when P17 is settled, '
      "then midway Not blocking's heading is folding away in place.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p8, DecisionsPage.p17])
      ..chats = askingNothing;
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);
    final open = headingShown(tester, 'NOT BLOCKING');

    backend.decisions = [
      DecisionsPage.p8,
      DecisionsPage.p17.copyWith(state: DecisionState.settled),
    ];
    await deliver(tester);
    await tester.pump(midMotion);

    expect(headingShown(tester, 'NOT BLOCKING'), inExclusiveRange(0, open));
  });

  testWidgets(
    'Given P8, opened before the server kept its time, listed before P3, with no other need, '
    'when the rail shows, '
    "then Design pages' row comes after Brief's, with no wait.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final untimed = Decision(
        id: DecisionsPage.p8.id,
        project: DecisionsPage.p8.project,
        topic: DecisionsPage.p8.topic,
        code: DecisionsPage.p8.code,
        chat: DecisionsPage.p8.chat,
        state: DecisionState.waiting,
        kind: DecisionKind.one,
        latestVersion: 1,
      );
      await pumpApp(
        tester,
        backend: withDecisions([untimed, DecisionsPage.p3])
          ..chats = askingNothing,
      );
      await readDecisions(tester);

      expect(rowsUnder(tester, 'NEEDS YOU'), [
        'Brief · herdr | 4 h | Decision · Which next steps start now? | 1',
        "Design pages · herdr |  | Decision · Where does the live app's window go? | 1",
      ]);
    },
  );

  testWidgets('Given P8 waiting, '
      'when its agent patches its question in v2, '
      "then Design pages' row reads the new question.", (tester) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p8]);
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);

    backend.patch(
      DecisionsPage.p8.id,
      DecisionView(
        version: 2,
        blocks: [
          const DecisionBlock(
            id: 'q',
            text: "Where does the live app's window dock?",
          ),
          ...DecisionsPage.p8View.blocks.skip(1),
        ],
        captures: DecisionsPage.p8Captures,
      ),
    );
    await readDecisions(tester);

    expect(
      rowOf("Decision · Where does the live app's window dock?"),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given P8 and P3 waiting, '
    'when P8 is settled, '
    "then within motion.md's limit Design pages' row is gone and Brief's stays.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = withDecisions([DecisionsPage.p3, DecisionsPage.p8]);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);

      backend.decisions = [
        DecisionsPage.p3,
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      ];
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(
        (
          rowOf('Design pages · herdr').evaluate().length,
          rowOf('Brief · herdr').evaluate().length,
        ),
        (0, 1),
      );
    },
  );

  testWidgets('Given P8 and P3 waiting, '
      'when P8 is settled, '
      "then midway Design pages' row is folding away in place.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p3, DecisionsPage.p8]);
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);
    final open = shownOf(tester, 'Design pages · herdr');

    backend.decisions = [
      DecisionsPage.p3,
      DecisionsPage.p8.copyWith(state: DecisionState.settled),
    ];
    await deliver(tester);
    await tester.pump(midMotion);

    expect(shownOf(tester, 'Design pages · herdr'), inExclusiveRange(0, open));
  });

  testWidgets('Given P3 waiting, '
      'when P8 opens, '
      "then midway Design pages' row is opening in at its place.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p3]);
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);

    backend.decisions = [DecisionsPage.p3, DecisionsPage.p8];
    await deliver(tester);
    await tester.pump();
    await tester.pump(midMotion);
    final opening = shownOf(tester, 'Design pages · herdr');
    await settle(tester);

    expect(
      opening,
      inExclusiveRange(0, shownOf(tester, 'Design pages · herdr')),
    );
  });

  testWidgets('Given P3 waiting for Brief, '
      'when the chats show, '
      "then Brief's avatar carries the mark of one that needs you.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: withDecisions([DecisionsPage.p3]));
    await readDecisions(tester);

    expect(avatarOf(tester, 'Brief · herdr').mark, AvatarMark.need);
  });

  testWidgets('Given P3 not blocking Brief, '
      'when the chats show, '
      "then Brief's avatar carries no mark.", (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: withDecisions([
        DecisionsPage.p3.copyWith(
          state: DecisionState.notBlocking,
          goesOnWith: '1',
        ),
      ]),
    );
    await readDecisions(tester);

    expect(avatarOf(tester, 'Brief · herdr').mark, isNull);
  });

  testWidgets(
    "Given P3 waiting for Brief, herdr's chat, and nothing else waiting on you, with Larch the open project, "
    'when Projects shows, '
    "then Larch's row at the foot counts herdr, folded, as needing you.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = withDecisions([DecisionsPage.p3])..chats = askingNothing;
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await showView(tester, 'Projects');

      expect(footValue(tester, 'Larch'), '1 folded project needs you');
    },
  );

  testWidgets('Given the card state with Retry fix open, '
      "when Design pages' row in Needs you is tapped, "
      'then Design pages opens, with P8 in the side panel.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);
    await showChat(tester, ChatState.retryFix.id);

    await tester.tap(rowOf('Design pages · herdr'));
    await settle(tester);

    expect(
      (
        find.text('Message Design pages…').evaluate().length,
        find
            .byWidgetPredicate(
              (widget) =>
                  widget is DecisionPane && widget.id == DecisionsPage.p8.id,
            )
            .evaluate()
            .length,
      ),
      (1, 1),
    );
  });

  testWidgets(
    "Given P8 docked in place of Design pages' chat, in a window snapped to half a screen, "
    "when Retry fix's Allow? row in Needs you is clicked, "
    "then Retry fix's chat shows, with no panel over it.",
    (tester) async {
      setWindowSize(tester, halfScreenWindow);
      await pumpApp(
        tester,
        backend: DecisionsPage.backend(),
        frame: FakeFrame(),
      );
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.designPages.id);
      openDecision(tester, DecisionsPage.p8.id);
      await tester.pump();
      await settle(tester);

      await tester.tap(rowOf('git push origin fix/sync-retry'));
      await settle(tester);

      expect(inChatArea('Retry fix').hitTestable(), findsOneWidget);
      expect(find.byType(SidePanelView), findsNothing);
    },
  );

  testWidgets('Given the card state on the phone, '
      "when Design pages' row in Needs you is tapped, "
      "then P8's own screen opens, not Design pages' chat.", (tester) async {
    setWindowSize(tester, phoneScreen);
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);

    await tester.tap(rowOf('Design pages · herdr'));
    await settle(tester);

    expect(find.byType(DecisionScreen), findsOneWidget);
    expect(find.text('Message Design pages…'), findsNothing);
  });
}
