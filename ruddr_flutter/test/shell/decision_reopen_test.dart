import 'package:flutter/widgets.dart' show Padding;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';

// A closed decision keeps its field on the desktop (A383; the owner,
// 2026-12-21: "I should be able to send a message to a decision that was
// closed to reopen it"): settled, built or withdrawn, it takes a note
// alone, its placeholder saying so, and nothing under it says who waits,
// as its band says why. The note reopens it, waiting on its agent, there
// and in its project's Decisions view.

/// P8 settled on A at 14:44, its question as the view's rows read it.
final p8Settled = DecisionsPage.p8.copyWith(
  state: DecisionState.settled,
  question: DecisionsPage.p8Question,
);

/// P8 once its agent settled it on A at 14:44: its thread ending with the
/// settle, and A's captures alone.
final p8SettledView = DecisionsPage.p8View.copyWith(
  captures: [
    for (final name in DecisionsPage.p8Captures)
      if (name.startsWith('a.')) name,
  ],
  thread: [
    ...DecisionsPage.p8View.thread,
    DecisionEntry(
      kind: DecisionEntryKind.settle,
      at: DateTime(2026, 11, 6, 14, 44),
      options: const ['A'],
    ),
  ],
);

/// The labels of what answers at the panel decision's foot.
List<String> footButtons(WidgetTester tester) => [
  for (final button in tester.widgetList<Button>(inFoot(find.byType(Button))))
    button.label,
];

void main() {
  readsSemantics();

  group('Given P8 settled on A, open in the side panel,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(p8Settled),
        views: {DecisionsPage.p8.id: p8SettledView},
      ),
    );

    testWidgets('when it shows, '
        'then its field asks for a note that reopens it.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(inFoot(find.text('Write to reopen it')), findsOneWidget);
    });

    testWidgets(
      'when it shows, '
      'then its foot is its box alone, with its ↑ and nothing that answers.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        expect(footSend, findsOneWidget);
        expect(footButtons(tester), isEmpty);
      },
    );

    testWidgets(
      'when it shows, '
      'then under its box nothing says who waits, its words alone in its foot.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        expect(wordsIn(tester, decisionFoot), ['Write to reopen it']);
      },
    );

    testWidgets('when you write "The rules are still there" and click Send, '
        'then the server takes it as a note on the question.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'The rules are still there');
      await clickFoot(tester, 'Send');

      expect(
        [
          for (final (id, entry) in backend.decided)
            (id, entry.kind, entry.pin, entry.text),
        ],
        [
          (
            DecisionsPage.p8.id,
            DecisionEntryKind.note,
            'q',
            'The rules are still there',
          ),
        ],
      );
    });

    testWidgets(
      'when you write "The rules are still there" and click Send, '
      'then under its field it says Design pages has your note, as an open one waiting on its agent.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);

        await writeInDecision(tester, 'The rules are still there');
        await clickFoot(tester, 'Send');
        await settle(tester);

        expect(inFoot(find.text('Design pages has your note')), findsOneWidget);
      },
    );

    testWidgets('when you write "The rules are still there" and click Send, '
        'then its field asks for a note again, for Design pages, or a pick.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, 'The rules are still there');
      await clickFoot(tester, 'Send');
      await settle(tester);

      expect(
        inFoot(
          find.text(
            'Write a note for Design pages, or pick an option to answer',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      'when you write "The rules are still there" and click Send, '
      'then halfway through, the words under its field show partly as they open in.',
      (tester) async {
        await showDecision(tester, backend, DecisionsPage.p8.id);
        await writeInDecision(tester, 'The rules are still there');

        await clickFoot(tester, 'Send');
        await tester.pump(midMotion);

        final words = inFoot(find.text('Design pages has your note'));
        // What the fold opens to: its words, and the room over them.
        final whole = tester.getSize(
          find.ancestor(of: words, matching: find.byType(Padding)).first,
        );
        expect(foldShown(tester, words), inExclusiveRange(0, whole.height));
      },
    );
  });

  group('Given P8 withdrawn by its agent, open in the side panel,', () {
    late FakeBackend backend;

    setUp(
      () => backend = DecisionsPage.backend(
        decisions: DecisionsPage.decisionsWith(
          DecisionsPage.p8.copyWith(
            state: DecisionState.withdrawn,
            withdrawnAt: DateTime(2026, 11, 6, 14, 33),
            withdrawnReason: 'Opened twice.',
          ),
        ),
        views: {
          DecisionsPage.p8.id: DecisionsPage.p8View.copyWith(
            thread: [
              ...DecisionsPage.p8View.thread,
              DecisionEntry(
                kind: DecisionEntryKind.withdraw,
                at: DateTime(2026, 11, 6, 14, 33),
                text: 'Opened twice.',
              ),
            ],
          ),
        },
      ),
    );

    testWidgets('when it shows, '
        'then its field asks for a note that reopens it.', (tester) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      expect(inFoot(find.text('Write to reopen it')), findsOneWidget);
    });

    testWidgets('when you write "It isn\'t twice" and click Send, '
        'then under its field it says Design pages has your note.', (
      tester,
    ) async {
      await showDecision(tester, backend, DecisionsPage.p8.id);

      await writeInDecision(tester, "It isn't twice");
      await clickFoot(tester, 'Send');
      await settle(tester);

      expect(inFoot(find.text('Design pages has your note')), findsOneWidget);
    });
  });

  group("Given P8 settled on A in kestrel's Decisions view,", () {
    late FakeBackend backend;

    setUp(
      () => backend =
          DecisionsView.backend(
            decisions: [
              ...DecisionsView.kestrel,
              p8Settled,
              ...DecisionsView.larch,
            ],
          )..tellView(
            DecisionsPage.p8.id,
            p8SettledView.copyWith(captures: const []),
          ),
    );

    testWidgets(
      'when you open P8 in the side panel, write "The rules are still there" and click Send, '
      'then its row says you wrote a note and it waits on Design pages.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);
        openDecision(tester, DecisionsPage.p8.id);
        await tester.pump();
        await settle(tester);

        await writeInDecision(tester, 'The rules are still there');
        await clickFoot(tester, 'Send');
        await settle(tester);

        expect(
          inRow(
            'P8. ${DecisionsPage.p8Question}',
            find.text('you wrote a note · waits on Design pages'),
          ),
          findsOneWidget,
        );
      },
    );
  });
}
