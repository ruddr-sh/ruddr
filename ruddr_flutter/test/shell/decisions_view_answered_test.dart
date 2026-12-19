import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';

import '../support/decision_fixtures.dart';
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/semantics.dart';

// kestrel's Decisions view in round 2 of design page 2 (round2.html, rview),
// in the three groups of design page 14 (navigation.md, Every list in three
// groups): what waits on you, the newest first, then what you answered,
// waiting on its agent, with your option and the agent's name, then
// Settled.

/// P3 in Brief, waiting on you since 10:24.
final p3 = DecisionsPage.p3.copyWith(question: DecisionsPage.p3Question);

/// P10 in Design pages, waiting on you since 14:31.
final p10 = DecisionsPage.p10.copyWith(question: DecisionsPage.p10Question);

/// P8 in Design pages, answered A, waiting on its agent.
final p8Answered = DecisionsPage.p8.copyWith(
  question: DecisionsPage.p8Question,
  waitsOn: () => WaitsOn.agent,
  answered: () => const [TitledOption('A', 'Docked, with Pop out')],
);

/// The view state's decisions, with [more] of kestrel's, Find finding
/// [finds].
FakeBackend backendWith(
  List<Decision> more, {
  Map<(String, ProjectId?), List<DecisionMatch>> finds = const {},
}) => DecisionsView.backend(
  decisions: [...DecisionsView.kestrel, ...more, ...DecisionsView.larch],
  finds: finds,
);

/// The tops of the view's parts' headings that read [headings], in their
/// order, those that show.
List<double> headingTops(WidgetTester tester, List<String> headings) => [
  for (final heading in headings)
    tester.getTopLeft(inView(find.text(heading))).dy,
];

void main() {
  readsSemantics();

  group(
    "Given kestrel's decisions as the view state has them, with P10 and P3 waiting on you, and P8 answered A,",
    () {
      late FakeBackend backend;

      setUp(() => backend = backendWith([p10, p8Answered, p3]));

      testWidgets(
        "when kestrel's Decisions view shows, "
        'then its header counts 6 waiting on you, its four not blocking ones among them, 1 answered and 73 settled.',
        (tester) async {
          await showDecisionsView(tester, backend, Projects.kestrel.id);

          expect(
            find.descendant(
              of: find.byType(ProjectPageView),
              matching: find.text(
                'kestrel · 6 wait on you · 1 answered · 73 settled',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets("when kestrel's Decisions view shows, "
          'then Answered comes between Waiting on you and Settled.', (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        final tops = headingTops(tester, [
          'WAITING ON YOU',
          'ANSWERED',
          'SETTLED',
        ]);
        expect(tops, orderedEquals([...tops]..sort()));
      });

      testWidgets("when you click Open in kestrel's Decisions view, "
          'then Waiting on you and Answered show, and no Settled.', (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await clickInView(tester, 'Open');

        expect(
          [
            for (final part in ['WAITING ON YOU', 'ANSWERED', 'SETTLED'])
              inView(find.text(part)).evaluate().length,
          ],
          [1, 1, 0],
        );
      });

      testWidgets("when kestrel's Decisions view shows, "
          'then Waiting on you lists P10, then P3, the newest first.', (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        expect(
          rowsShown(tester, [
            DecisionsPage.p10Question,
            DecisionsPage.p3Question,
          ]),
          [DecisionsPage.p10Question, DecisionsPage.p3Question],
        );
      });

      testWidgets("when kestrel's Decisions view shows, "
          "then P8's row says you answered A and it waits on Design pages.", (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        expect(
          inRow(
            'P8. ${DecisionsPage.p8Question}',
            find.text('you answered A · waits on Design pages'),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when kestrel's Decisions view shows, "
          'then P8 is under Answered, before Settled.', (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        final answered = tester.getTopLeft(inView(find.text('ANSWERED'))).dy;
        final settled = tester.getTopLeft(inView(find.text('SETTLED'))).dy;
        expect(
          tester.getTopLeft(inView(find.text(DecisionsPage.p8Question))).dy,
          inExclusiveRange(answered, settled),
        );
      });
    },
  );

  testWidgets(
    "Given kestrel's decisions as the view state has them, with P10 and P3 waiting on you, Find finding both for 'next', "
    "when you type 'next' in kestrel's Find, "
    'then Waiting on you lists P3, then P10, the newest first, as the view does without Find.',
    (tester) async {
      final backend = backendWith(
        [p10, p3],
        finds: {
          ('next', Projects.kestrel.id): [
            DecisionMatch(decision: p10.id, where: MatchedIn.question),
            DecisionMatch(decision: p3.id, where: MatchedIn.question),
          ],
        },
      );
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await typeInFind(tester, 'next');

      expect(
        rowsShown(tester, [
          DecisionsPage.p10Question,
          DecisionsPage.p3Question,
        ]),
        [DecisionsPage.p10Question, DecisionsPage.p3Question],
      );
    },
  );

  testWidgets(
    "Given kestrel's decisions as the view state has them, with P8 waiting on Design pages for a note of yours, "
    "when kestrel's Decisions view shows, "
    "then P8's row says you wrote a note and it waits on Design pages.",
    (tester) async {
      final backend = backendWith([
        DecisionsPage.p8.copyWith(
          question: DecisionsPage.p8Question,
          waitsOn: () => WaitsOn.agent,
        ),
      ]);

      await showDecisionsView(tester, backend, Projects.kestrel.id);

      expect(
        inRow(
          'P8. ${DecisionsPage.p8Question}',
          find.text('you wrote a note · waits on Design pages'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved and waiting on Observações, "
    "when field_notebook's Decisions view shows, "
    'then its row says you approved it and it waits on Observações.',
    (tester) async {
      await showDecisionsView(
        tester,
        DecisionsPage.backend(
          decisions: [
            DecisionsPage.releaseCheck.copyWith(
              waitsOn: () => WaitsOn.agent,
              answered: () => const [],
            ),
          ],
        ),
        Projects.fieldNotebook.id,
      );

      expect(
        inRow(
          'C2. Release Observações screen',
          find.text('you approved · waits on Observações'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Observações's release, a check asking for a go, approved and settled, "
    "when field_notebook's Decisions view shows and its Observacoes topic is opened under Settled, "
    'then its row says Approved.',
    (tester) async {
      await showDecisionsView(
        tester,
        DecisionsPage.backend(
          decisions: [
            DecisionsPage.releaseCheck.copyWith(state: DecisionState.settled),
          ],
        ),
        Projects.fieldNotebook.id,
      );

      await clickRow(tester, 'Observacoes');

      expect(
        inRow('C2. Release Observações screen', find.text('Approved')),
        findsOneWidget,
      );
    },
  );
}
