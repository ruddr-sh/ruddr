import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/phone/decision_screen.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_screen.dart';
import '../support/semantics.dart';
import 'chat_avatar_test.dart' show avatarOf;
import 'projects_rail_test.dart' show footValue, showView;

/// What each row of Focus's part under [heading], Needs you's or Not
/// blocking's, as it's set in capitals, says, top to bottom: its chat's
/// name, its wait, its line and its counts (needs-you/p2 E).
List<String> rowsUnder(WidgetTester tester, String heading) {
  final lines = focusLines(tester);
  final start = lines.indexWhere((line) => line.toUpperCase() == heading);
  if (start < 0) return const [];
  final labels = {for (final part in FocusPart.values) part.label};
  return [
    for (final name
        in lines.skip(start + 1).takeWhile((line) => !labels.contains(line)))
      switch (rowReads(tester, name)) {
        (:final line, :final time) =>
          '$name | $time | $line | ${countsOn(tester, name)}',
      },
  ];
}

/// The chat's row with a line that reads [line]: its name and project, or
/// what waits there.
Finder rowOf(String line) =>
    find.ancestor(of: find.text(line), matching: find.byType(ChatRow));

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
  readsSemantics();

  testWidgets(
    "Given the card state, with Retry fix's Allow? and three decisions waiting since 10:24, 14:29 and 14:31, "
    'when Focus lists Needs you, '
    "then it lists Retry fix's row and after it each chat's, the oldest first, each with its wait, its chat's own line and its count.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: DecisionsPage.backend());
      await readDecisions(tester);

      await lookThrough(tester, 'Focus');

      expect(rowsUnder(tester, 'NEEDS YOU'), [
        'Retry fix | 6 min | Allow? · git push origin fix/sync-retry | gold 1',
        'Brief | 4 h | PROTOTYPES.md is in, with three next steps. | gold 1',
        'Search | 2 min | Two layouts are ready, captured at both widths in light and dark. | gold 1',
        "Design pages | now | Two places for the live app's window, captured on both screens. | gold 1",
      ]);
    },
  );

  testWidgets("Given Search's agent stopped on an error and P8 waiting, "
      'when Focus lists Needs you, '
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

    await lookThrough(tester, 'Focus');

    expect(rowsUnder(tester, 'NEEDS YOU'), [
      'Search | 1 min | Stopped · Stopped on an error | gold 1',
      "Design pages | now | Two places for the live app's window, captured on both screens. | gold 1",
    ]);
  });

  testWidgets(
    "Given the card state, with Observações's question going on with A since 14:19 and its check since 14:06, "
    'when Focus lists Not blocking, '
    "then it lists Observações's row, since its newest, with its chat's own line and its ring.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: DecisionsPage.backend());
      await readDecisions(tester);

      await lookThrough(tester, 'Focus');

      expect(rowsUnder(tester, 'NOT BLOCKING'), [
        'Observações | 12 min | Waiting for your answer. | ring 2',
      ]);
    },
  );

  testWidgets('Given P17 going on with A and nothing waiting on you, '
      'when Focus shows, '
      "then it shows Not blocking's heading and no Needs you's.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(
      tester,
      backend: withDecisions([DecisionsPage.p17])..chats = askingNothing,
    );
    await readDecisions(tester);

    await lookThrough(tester, 'Focus');

    expect(
      (
        find.text('NOT BLOCKING').evaluate().length,
        find.text('NEEDS YOU').evaluate().length,
      ),
      (1, 0),
    );
  });

  testWidgets(
    'Given P8 waiting and P17 going on with A, nothing else waiting on you, in Focus, '
    'when P8 is settled, '
    "then midway Needs you's heading is folding away in place.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = withDecisions([DecisionsPage.p8, DecisionsPage.p17])
        ..chats = askingNothing;
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await lookThrough(tester, 'Focus');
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

  testWidgets('Given P17 going on with A and nothing waiting on you, in Focus, '
      'when P8 opens, '
      "then midway Needs you's heading is opening in over Not blocking.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p17])..chats = askingNothing;
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);
    await lookThrough(tester, 'Focus');

    backend.decisions = [DecisionsPage.p17, DecisionsPage.p8];
    await deliver(tester);
    await tester.pump();
    await tester.pump(midMotion);
    final opening = headingShown(tester, 'NEEDS YOU');
    await settle(tester);

    expect(opening, inExclusiveRange(0, headingShown(tester, 'NEEDS YOU')));
  });

  testWidgets(
    "Given P8 waiting and Observações' screen check going on without you, in Focus, "
    'when the check is settled, '
    "then midway Not blocking's heading is folding away in place.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = withDecisions([
        DecisionsPage.p8,
        DecisionsPage.screenCheck,
      ])..chats = askingNothing;
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await lookThrough(tester, 'Focus');
      final open = headingShown(tester, 'NOT BLOCKING');

      backend.decisions = [
        DecisionsPage.p8,
        DecisionsPage.screenCheck.copyWith(state: DecisionState.settled),
      ];
      await deliver(tester);
      await tester.pump(midMotion);

      expect(headingShown(tester, 'NOT BLOCKING'), inExclusiveRange(0, open));
    },
  );

  testWidgets(
    'Given P8, opened before the server kept its time, listed before P3, with no other need, '
    'when Focus lists Needs you, '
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

      await lookThrough(tester, 'Focus');

      expect(rowsUnder(tester, 'NEEDS YOU'), [
        'Brief | 4 h | PROTOTYPES.md is in, with three next steps. | gold 1',
        "Design pages |  | Two places for the live app's window, captured on both screens. | gold 1",
      ]);
    },
  );

  testWidgets('Given P8 waiting, '
      'when its agent patches its question in v2, '
      "then the card beside Design pages' row reads the new question.", (
    tester,
  ) async {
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
    await restOnRow(tester, 'Design pages');

    expect(
      inRowsCard(find.text("Where does the live app's window dock?")),
      findsOneWidget,
    );
  });

  testWidgets(
    'Given P8 and P3 waiting, in Focus, '
    'when P8 is settled, '
    "then within motion.md's limit Design pages' row is gone and Brief's stays.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = withDecisions([DecisionsPage.p3, DecisionsPage.p8]);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await lookThrough(tester, 'Focus');

      backend.decisions = [
        DecisionsPage.p3,
        DecisionsPage.p8.copyWith(state: DecisionState.settled),
      ];
      await deliver(tester);
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(
        (
          rowOf('Design pages · kestrel').evaluate().length,
          rowOf('Brief · kestrel').evaluate().length,
        ),
        (0, 1),
      );
    },
  );

  testWidgets('Given P8 and P3 waiting, in Focus, '
      'when P8 is settled, '
      "then midway Design pages' row is folding away in place.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p3, DecisionsPage.p8]);
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);
    await lookThrough(tester, 'Focus');
    final open = shownOf(tester, 'Design pages · kestrel');

    backend.decisions = [
      DecisionsPage.p3,
      DecisionsPage.p8.copyWith(state: DecisionState.settled),
    ];
    await deliver(tester);
    await tester.pump(midMotion);

    expect(
      shownOf(tester, 'Design pages · kestrel'),
      inExclusiveRange(0, open),
    );
  });

  testWidgets('Given P3 waiting, in Focus, '
      'when P8 opens, '
      "then midway Design pages' row is opening in at its place.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    final backend = withDecisions([DecisionsPage.p3]);
    await pumpApp(tester, backend: backend);
    await readDecisions(tester);
    await lookThrough(tester, 'Focus');

    backend.decisions = [DecisionsPage.p3, DecisionsPage.p8];
    await deliver(tester);
    await tester.pump();
    await tester.pump(midMotion);
    final opening = shownOf(tester, 'Design pages · kestrel');
    await settle(tester);

    expect(
      opening,
      inExclusiveRange(0, shownOf(tester, 'Design pages · kestrel')),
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

    expect(avatarOf(tester, 'Brief · kestrel').mark, AvatarMark.need);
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

    expect(avatarOf(tester, 'Brief · kestrel').mark, isNull);
  });

  testWidgets(
    "Given P3 waiting for Brief, kestrel's chat, and nothing else waiting on you, with Larch the open project, "
    'when Projects shows, '
    "then Larch's row at the foot counts kestrel, folded, as needing you.",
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
      "when P8 is clicked in the card beside Design pages' row, "
      'then Design pages opens, with P8 in the side panel.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);
    await showChat(tester, ChatState.retryFix.id);

    await restOnRow(tester, 'Design pages');
    await tester.tap(inRowsCard(find.text(DecisionsPage.p8Question)));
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
    "when Retry fix's row, naming its Allow?, is clicked, "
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

      await tester.tap(rowOf('Allow? · git push origin fix/sync-retry'));
      await settle(tester);

      expect(inChatArea('Retry fix').hitTestable(), findsOneWidget);
      expect(find.byType(SidePanelView), findsNothing);
    },
  );

  testWidgets('Given the card state on the phone, '
      "when Design pages' row is tapped, "
      "then Design pages' chat opens on its thread, not P8's own screen.", (
    tester,
  ) async {
    setWindowSize(tester, phoneScreen);
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);

    await tester.tap(rowOf('Design pages · kestrel'));
    await settle(tester);

    expect(
      (
        decision: find.byType(DecisionScreen).evaluate().length,
        chat: find.text('Message Design pages…').evaluate().length,
      ),
      (decision: 0, chat: 1),
    );
  });
}
