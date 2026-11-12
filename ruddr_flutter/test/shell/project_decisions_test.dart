import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show foldShown, inPanel, wordsIn;
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'projects_rail_test.dart' show projectView;

/// The questions of the Review page's seven, newest first.
final reviewQuestions = [
  for (final decision in DecisionsView.reviewPage.reversed) decision.question,
];

/// The questions of the GitHub page's fifteen, newest first.
final githubQuestions = [
  for (final decision in DecisionsView.githubPage.reversed) decision.question,
];

/// The questions of every herdr decision of the view state.
final herdrQuestions = [
  for (final decision in DecisionsView.herdr) decision.question,
];

void main() {
  group(
    "Given Projects open on herdr's Overview, the view state's decisions,",
    () {
      late FakeBackend backend;

      setUp(() => backend = DecisionsView.backend());

      testWidgets('when you click Decisions in its views, '
          "then the chat area shows herdr's Decisions, 73 settled.", (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(DecisionsView.drawnAt),
        );
        await readDecisions(tester);
        await showProject(tester, Projects.herdr.id);

        await tester.tap(projectView('Decisions'));
        await settle(tester);

        expect(
          find.descendant(
            of: find.byType(ProjectPageView),
            matching: find.text('herdr · 73 settled'),
          ),
          findsOneWidget,
        );
      });

      testWidgets('when you click Decisions in its views, '
          'then midway the view comes up from below as it fades in.', (
        tester,
      ) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          clock: drawingClock(DecisionsView.drawnAt),
        );
        await readDecisions(tester);
        await showProject(tester, Projects.herdr.id);

        await tester.tap(projectView('Decisions'));
        await tester.pump();
        await tester.pump(midMotion);
        final view = find.byType(ProjectDecisions);
        final midway = (
          top: tester.getTopLeft(view).dy,
          opacity: opacityOf(tester, view),
        );
        await settle(tester);

        expect(midway.opacity, inExclusiveRange(0, 1));
        expect(midway.top, greaterThan(tester.getTopLeft(view).dy));
      });
    },
  );

  testWidgets('Given Larch, its Search P3 waiting on you, '
      'when Projects opens on Larch, '
      'then its Decisions view counts 1.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: DecisionsView.backend());
    await readDecisions(tester);

    await showProject(tester, Projects.larch.id);

    expect(
      tester.getSemantics(
        find.descendant(
          of: find.byType(ProjectViews),
          matching: find.text('Decisions'),
        ),
      ),
      isSemantics(label: 'Decisions', value: '1'),
    );
  });

  testWidgets('Given herdr, none of its decisions waiting on you, '
      'when Projects opens on herdr, '
      'then its Decisions view counts nothing.', (tester) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: DecisionsView.backend());
    await readDecisions(tester);

    await showProject(tester, Projects.herdr.id);

    expect(
      find.descendant(of: projectView('Decisions'), matching: find.text('0')),
      findsNothing,
    );
    expect(
      tester.getSemantics(
        find.descendant(
          of: find.byType(ProjectViews),
          matching: find.text('Decisions'),
        ),
      ),
      isSemantics(label: 'Decisions', value: ''),
    );
  });

  group("Given the view state's decisions,", () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsView.backend());

    testWidgets("when herdr's Decisions view shows, "
        'then Waiting on you says nothing waits on you.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      expect(inView(find.text('Nothing waits on you.')), findsOneWidget);
    });

    testWidgets("when herdr's Decisions view shows, "
        'then Not blocking lists its four, newest first.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      expect(
        rowsShown(tester, [
          for (final decision in [
            DecisionsView.reviewScreen,
            DecisionsView.knot,
            DecisionsView.kinds,
            DecisionsView.pencil,
          ])
            decision.question,
        ]),
        [
          "Where does the first design's analysis run?",
          'Does the review screen edit code?',
          'What replaces Pencil in field_notebook?',
          'Which kinds does Larch prototype with?',
        ],
      );
    });

    testWidgets(
      "when herdr's Decisions view shows, "
      "then Brief's P1 says what its agent goes on with, its topic and its day.",
      (tester) async {
        await showDecisionsView(tester, backend, Projects.herdr.id);

        const row = 'P1. Does the review screen edit code?';
        expect(
          inRow(
            row,
            find.text('goes on with A · No, editing stays in VS Code'),
          ),
          findsOneWidget,
        );
        expect(inRow(row, find.text('Brief')), findsOneWidget);
        expect(inRow(row, find.text('Nov 6')), findsOneWidget);
      },
    );

    testWidgets(
      "when herdr's Decisions view shows, "
      'then Settled opens its newest topic, the Review page, with its three newest rows.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.herdr.id);

        expect(rowsShown(tester, reviewQuestions), [
          'Notes on the phone',
          'knot as the engine',
          'How your notes reach the agent',
        ]);
      },
    );

    testWidgets("when herdr's Decisions view shows, "
        "then the Review page's other four are a click away.", (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      expect(inView(find.text('4 more in Review page')), findsOneWidget);
    });

    testWidgets(
      "when herdr's Decisions view shows, "
      'then the other topics show closed, each with how many settled and when.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.herdr.id);

        expect(
          [
            inView(find.text('15 · 02:09')).evaluate().length,
            inView(find.text('12 · the newest at 01:31')).evaluate().length,
            inView(find.text('18 · the newest on Nov 6')).evaluate().length,
            rowsShown(tester, githubQuestions).length,
          ],
          [1, 1, 1, 0],
        );
      },
    );

    testWidgets("when herdr's Decisions view shows, "
        'then Built says nothing is built yet.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      expect(
        inView(
          find.text(
            'Nothing built yet. A settled decision moves here once one of '
            'its commits is on main.',
          ),
        ),
        findsOneWidget,
      );
    });

    testWidgets(
      "when herdr's Decisions view shows, "
      "then its topics' chips count each topic's decisions, the topic with the newest first.",
      (tester) async {
        await showDecisionsView(tester, backend, Projects.herdr.id);

        expect(wordsIn(tester, topicChips), [
          'All topics',
          'Review page',
          '7',
          'Github page',
          '15',
          'Decisions page',
          '12',
          'Shell',
          '18',
          'Interview',
          '20',
          'Brief',
          '2',
          'Prototypes',
          '3',
        ]);
      },
    );

    testWidgets("when you click 4 more in herdr's Review page, "
        'then its other four rows show too.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      await clickInView(tester, '4 more in Review page');

      expect(rowsShown(tester, reviewQuestions), reviewQuestions);
    });

    testWidgets("when you click herdr's Github page topic, "
        'then it opens with its three newest rows.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      await clickRow(tester, 'Github page');

      expect(
        rowsShown(tester, githubQuestions),
        githubQuestions.take(3).toList(),
      );
    });

    testWidgets("when you click herdr's Review page topic, open, "
        'then it closes, its rows gone.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      await clickRow(tester, 'Review page');

      expect(rowsShown(tester, reviewQuestions), isEmpty);
    });

    testWidgets("when you click herdr's Review page topic, open, "
        'then midway its rows are folding away.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);
      final row = inView(find.text('Notes on the phone'));
      final open = foldShown(tester, row);

      await tester.tap(rowOf('Review page'));
      await tester.pump();
      await tester.pump(midMotion);

      expect(foldShown(tester, row), inExclusiveRange(0, open));
    });

    testWidgets("when you click Open in herdr's Decisions view, "
        'then only Waiting on you and Not blocking show.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      await clickInView(tester, 'Open');

      expect(
        [
          for (final part in [
            'WAITING ON YOU',
            'NOT BLOCKING',
            'SETTLED',
            'BUILT',
          ])
            inView(find.text(part)).evaluate().length,
        ],
        [1, 1, 0, 0],
      );
    });

    testWidgets("when you click Settled in herdr's Decisions view, "
        'then only Settled shows.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      await clickInView(tester, 'Settled');

      expect(
        [
          for (final part in [
            'WAITING ON YOU',
            'NOT BLOCKING',
            'SETTLED',
            'BUILT',
          ])
            inView(find.text(part)).evaluate().length,
        ],
        [0, 0, 1, 0],
      );
    });

    testWidgets("when you click Built in herdr's Decisions view, "
        'then only Built shows, nothing built yet.', (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      await clickInView(tester, 'Built');

      expect(
        [
          for (final part in [
            'WAITING ON YOU',
            'NOT BLOCKING',
            'SETTLED',
            'BUILT',
          ])
            inView(find.text(part)).evaluate().length,
          inView(find.textContaining('Nothing built yet')).evaluate().length,
        ],
        [0, 0, 0, 1, 1],
      );
    });

    testWidgets("when you click Open in herdr's Decisions view, "
        'then midway the list is cross-fading to the open decisions.', (
      tester,
    ) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      await tester.tap(inView(find.text('Open')));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, inView(find.text('SETTLED'))),
        inExclusiveRange(0, 1),
      );
      expect(
        opacityOf(tester, inView(find.text('NOT BLOCKING')).last),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets("when you click Brief's chip in herdr's Decisions view, "
        "then the list holds Brief's two decisions alone.", (tester) async {
      await showDecisionsView(tester, backend, Projects.herdr.id);

      await clickChip(tester, 'Brief');

      expect(rowsShown(tester, herdrQuestions), [
        "Where does the first design's analysis run?",
        'Does the review screen edit code?',
      ]);
    });

    testWidgets(
      "when you click the Review page's chip in herdr's Decisions view, "
      'then Settled lists its seven rows, with no topic row over them.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.herdr.id);

        await clickChip(tester, 'Review page');

        expect(rowsShown(tester, reviewQuestions), reviewQuestions);
        expect(inView(find.text('7 · 02:20')), findsNothing);
      },
    );

    testWidgets(
      "when Brief's agent opens P3 in herdr's Decisions view, waiting on you, "
      'then midway its row is opening in under Waiting.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.herdr.id);

        backend.decisions = [
          ...backend.decisions,
          Decision(
            id: const DecisionId(300),
            project: Projects.herdr.id,
            topic: 'brief',
            code: 'p3',
            chat: DecisionsView.brief.id,
            state: DecisionState.waiting,
            kind: DecisionKind.one,
            latestVersion: 1,
            openedAt: DateTime(2026, 11, 7, 2, 25),
            question: 'Which page comes next?',
          ),
        ];
        await deliver(tester);
        await tester.pump(midMotion);
        final row = inView(find.text('Which page comes next?'));
        final opening = foldShown(tester, row);
        await settle(tester);

        expect(opening, inExclusiveRange(0, foldShown(tester, row)));
      },
    );
  });

  testWidgets(
    "Given herdr's Shell P30 built, from a server before S46, which says neither what it was settled on nor how many commits built it, "
    "when herdr's Decisions view lists it, "
    'then its row says nothing of either.',
    (tester) async {
      final built = Decision(
        id: const DecisionId(300),
        project: Projects.herdr.id,
        topic: 'shell',
        code: 'p30',
        chat: DecisionsView.designPages.id,
        state: DecisionState.built,
        kind: DecisionKind.one,
        latestVersion: 1,
        openedAt: DateTime(2026, 11, 6, 9, 0),
        question: 'Where does the inbox go?',
      );
      final backend = DecisionsView.backend(decisions: [built]);

      await showDecisionsView(tester, backend, Projects.herdr.id);

      expect(wordsIn(tester, rowOf('P30. Where does the inbox go?')), [
        'P30',
        'Where does the inbox go?',
        'Shell',
        'Nov 6',
      ]);
    },
  );

  testWidgets(
    "Given herdr's Shell P30 settled, from a server before S46, which doesn't say what it was settled on, "
    "when herdr's Decisions view lists it, "
    'then its row says nothing of it.',
    (tester) async {
      final settled = Decision(
        id: const DecisionId(300),
        project: Projects.herdr.id,
        topic: 'shell',
        code: 'p30',
        chat: DecisionsView.designPages.id,
        state: DecisionState.settled,
        kind: DecisionKind.one,
        latestVersion: 1,
        openedAt: DateTime(2026, 11, 6, 9, 0),
        question: 'Where does the inbox go?',
      );
      final backend = DecisionsView.backend(decisions: [settled]);

      await showDecisionsView(tester, backend, Projects.herdr.id);

      expect(wordsIn(tester, rowOf('P30. Where does the inbox go?')), [
        'P30',
        'Where does the inbox go?',
        'Shell',
        'Nov 6',
      ]);
    },
  );

  testWidgets("Given reduced motion, herdr's Decisions view, "
      'when you click Open, '
      'then one frame shows the open decisions alone, and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await showDecisionsView(tester, DecisionsView.backend(), Projects.herdr.id);

    await tester.tap(inView(find.text('Open')));
    await tester.pump();
    await tester.pump();

    expect(
      (
        inView(find.text('SETTLED')).evaluate().length,
        tester.hasRunningAnimations,
      ),
      (0, false),
    );
  });

  group("Given Larch's Decisions view, as the built state has it,", () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsView.backend());

    testWidgets('when it shows, '
        'then its header counts 1 waiting on you and 2 built.', (tester) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );

      expect(
        find.descendant(
          of: find.byType(ProjectPageView),
          matching: find.text('Larch · 1 wait on you · 2 built'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when it shows, '
        "then P2's row says it was built on B by 3 commits.", (tester) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );

      expect(
        inRow(
          'P2. Search: result rows. How dense are they?',
          find.text('B · Compact rows · 3 commits'),
        ),
        findsOneWidget,
      );
    });

    testWidgets('when it shows, '
        "then P3's row says the option its agent recommends.", (tester) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );

      expect(
        inRow(
          'P3. Search: empty state',
          find.text('B · Recent searches first'),
        ),
        findsOneWidget,
      );
    });

    testWidgets("when you click P2's row, "
        'then P2 opens in the side panel, beside the list.', (tester) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );

      await clickRow(tester, 'P2. Search: result rows. How dense are they?');

      expect(
        inPanel(find.text('Search: result rows. How dense are they?')),
        findsOneWidget,
      );
      expect(
        tester.getTopRight(find.byType(ProjectDecisions)).dx,
        lessThanOrEqualTo(tester.getTopLeft(find.byType(DecisionPane)).dx),
      );
    });

    testWidgets("when you click P2's row, "
        'then its row is selected.', (tester) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );

      await clickRow(tester, 'P2. Search: result rows. How dense are they?');

      expect(
        tester.getSemantics(
          rowOf('P2. Search: result rows. How dense are they?'),
        ),
        isSemantics(isSelected: true),
      );
    });

    testWidgets(
      "when you click P2's row, "
      'then the narrowed rows put what each goes with under its question, with no topic.',
      (tester) async {
        await showDecisionsView(
          tester,
          backend,
          Projects.larch.id,
          clock: drawingClock(DecisionsPage.drawnAt),
        );

        await clickRow(tester, 'P2. Search: result rows. How dense are they?');

        const row = 'P3. Search: empty state';
        expect(
          tester
              .getTopLeft(inRow(row, find.text('B · Recent searches first')))
              .dy,
          greaterThan(
            tester
                .getBottomLeft(inRow(row, find.text('Search: empty state')))
                .dy,
          ),
        );
        expect(inRow(row, find.text('Search')), findsNothing);
      },
    );
  });
}
