import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show GroupRow;
import 'package:ruddr_flutter/src/shell/project_decisions.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/projects_rail.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart' show foldShown, inPanel, wordsIn;
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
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

/// The questions of every kestrel decision of the view state.
final kestrelQuestions = [
  for (final decision in DecisionsView.kestrel) decision.question,
];

void main() {
  readsSemantics();

  group(
    "Given Projects open on kestrel's Overview, the view state's decisions,",
    () {
      late FakeBackend backend;

      setUp(() => backend = DecisionsView.backend());

      testWidgets(
        'when you click Decisions in its views, '
        "then the chat area shows kestrel's Decisions, 4 waiting on you and 73 settled.",
        (tester) async {
          setDesktopDrawingSize(tester);
          await pumpApp(
            tester,
            backend: backend,
            clock: drawingClock(DecisionsView.drawnAt),
          );
          await readDecisions(tester);
          await showProject(tester, Projects.kestrel.id);

          await tester.tap(projectView('Decisions'));
          await settle(tester);

          expect(
            find.descendant(
              of: find.byType(ProjectPageView),
              matching: find.text('kestrel · 4 wait on you · 73 settled'),
            ),
            findsOneWidget,
          );
        },
      );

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
        await showProject(tester, Projects.kestrel.id);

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

  testWidgets(
    'Given Larch, its Search P3 waiting on you and its Home P1 going on without you, '
    'when Projects opens on Larch, '
    "then its Decisions view counts 2, as a chat's door counts.",
    (tester) async {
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
        isSemantics(label: 'Decisions', value: '2'),
      );
    },
  );

  testWidgets(
    'Given kestrel, none of its decisions waiting on you but the four its agents go on without, '
    'when Projects opens on kestrel, '
    "then its Decisions view counts the four, as a chat's door counts.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: DecisionsView.backend());
      await readDecisions(tester);

      await showProject(tester, Projects.kestrel.id);

      expect(
        tester.getSemantics(
          find.descendant(
            of: find.byType(ProjectViews),
            matching: find.text('Decisions'),
          ),
        ),
        isSemantics(label: 'Decisions', value: '4'),
      );
    },
  );

  testWidgets(
    'Given Larch, its Search P3 waiting on you and its Home P1 going on without you, '
    'when Projects opens on Larch, '
    "then its Decisions view's count stands on the accent, as a chat's door's does.",
    (tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: DecisionsView.backend());
      await readDecisions(tester);

      await showProject(tester, Projects.larch.id);

      // The count's words, and the ground right under them.
      final count = find.descendant(
        of: projectView('Decisions'),
        matching: find.text('2'),
      );
      final ground = find
          .ancestor(of: count, matching: find.byType(Container))
          .first;
      expect(
        (tester.widget<Container>(ground).decoration as BoxDecoration?)?.color,
        Palette.of(tester.element(count)).accent,
      );
    },
  );

  group("Given the view state's decisions,", () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsView.backend());

    testWidgets(
      "when kestrel's Decisions view shows, "
      'then it shows Waiting on you and Settled alone, with no Not blocking, Built or line saying nothing waits.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        expect(
          [
            for (final part in [
              'WAITING ON YOU',
              'ANSWERED',
              'SETTLED',
              'NOT BLOCKING',
              'BUILT',
              'Nothing waits on you.',
            ])
              inView(find.text(part)).evaluate().length,
          ],
          [1, 0, 1, 0, 0, 0],
        );
      },
    );

    testWidgets(
      "when kestrel's Decisions view shows, "
      'then Waiting on you lists its four not blocking ones, the newest first.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        expect(
          rowsShown(tester, [
            for (final decision in [
              DecisionsView.reviewScreen,
              DecisionsView.knot,
              DecisionsView.kinds,
              DecisionsView.kestrelKind,
            ])
              decision.question,
          ]),
          [
            "Where does knot's analysis run?",
            'Does the review screen edit code?',
            'Which kind does kestrel prototype with?',
            'Which kinds does Larch prototype with?',
          ],
        );
      },
    );

    testWidgets(
      "when kestrel's Decisions view shows, "
      "then Brief's P1 says what its agent goes on with, its topic and its day.",
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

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
      "when kestrel's Decisions view shows, "
      "then Settled's topics all show closed, the Review page's too, each with how many settled and when.",
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        expect(
          [
            inView(find.text('7 · 02:20')).evaluate().length,
            inView(find.text('15 · 02:09')).evaluate().length,
            inView(find.text('12 · the newest at 01:31')).evaluate().length,
            inView(find.text('18 · the newest on Nov 6')).evaluate().length,
            rowsShown(tester, reviewQuestions).length,
            rowsShown(tester, githubQuestions).length,
          ],
          [1, 1, 1, 1, 0, 0],
        );
      },
    );

    testWidgets(
      "when kestrel's Decisions view shows, "
      "then Settled's topics stand the latest first, the Review page, the Github page, the Decisions page and the Shell.",
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        const topics = [
          'Shell',
          'Decisions page',
          'Review page',
          'Github page',
        ];
        final tops = {
          for (final topic in topics) topic: tester.getTopLeft(rowOf(topic)).dy,
        };
        expect([...topics]..sort((a, b) => tops[a]!.compareTo(tops[b]!)), [
          'Review page',
          'Github page',
          'Decisions page',
          'Shell',
        ]);
      },
    );

    testWidgets("when you click kestrel's Review page topic, "
        'then it opens with its three newest rows.', (tester) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await clickRow(tester, 'Review page');

      expect(rowsShown(tester, reviewQuestions), [
        'Notes on the phone',
        'knot as the engine',
        'How your notes reach the agent',
      ]);
    });

    testWidgets("when you click kestrel's Review page topic, "
        'then its other four are a click away.', (tester) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await clickRow(tester, 'Review page');

      expect(inView(find.text('4 more in Review page')), findsOneWidget);
    });

    testWidgets("when kestrel's Decisions view shows, "
        'then no row of topics stands over its list: its tabs alone.', (
      tester,
    ) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      expect(
        (
          allTopics: inView(find.text('All topics')).evaluate().length,
          topics: inView(find.bySemanticsLabel('Topics')).evaluate().length,
          tabs: [
            for (final tab in ['All', 'Open', 'Settled', 'Built'])
              if (inView(find.text(tab)).evaluate().isNotEmpty) tab,
          ].join(', '),
        ),
        (allTopics: 0, topics: 0, tabs: 'All, Open, Settled, Built'),
      );
    });

    testWidgets(
      "when kestrel's Decisions view shows, "
      "then Settled goes by topic, each topic's row closed, the topic with the newest first.",
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        expect(
          [
            for (final row in tester.widgetList<GroupRow>(
              inView(find.byType(GroupRow)),
            ))
              (row.label, row.open),
          ],
          [
            ('Review page', false),
            ('Github page', false),
            ('Decisions page', false),
            ('Shell', false),
            ('Interview', false),
            ('Prototypes', false),
          ],
        );
      },
    );

    testWidgets(
      "when you open kestrel's Review page topic and click 4 more in it, "
      'then its other four rows show too.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);
        await clickRow(tester, 'Review page');

        await clickInView(tester, '4 more in Review page');

        expect(rowsShown(tester, reviewQuestions), reviewQuestions);
      },
    );

    testWidgets("when you click kestrel's Github page topic, "
        'then it opens with its three newest rows.', (tester) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await clickRow(tester, 'Github page');

      expect(
        rowsShown(tester, githubQuestions),
        githubQuestions.take(3).toList(),
      );
    });

    testWidgets(
      "when you click kestrel's Github page topic, "
      "then its rows open in under it, partly midway and whole by motion.md's limit.",
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await tester.tap(rowOf('Github page'));
        await tester.pump();
        await tester.pump(midMotion);
        final row = inView(find.text(githubQuestions.first));
        final opening = foldShown(tester, row);
        await tester.pump(motionLimit - midMotion);
        final atLimit = foldShown(tester, row);
        await settle(tester);

        expect(opening, inExclusiveRange(0, atLimit));
        expect(atLimit, foldShown(tester, row));
      },
    );

    testWidgets("when you click kestrel's Review page topic, opened, again, "
        'then it closes, its rows gone.', (tester) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);
      await clickRow(tester, 'Review page');

      await clickRow(tester, 'Review page');

      expect(rowsShown(tester, reviewQuestions), isEmpty);
    });

    testWidgets(
      "when you click kestrel's Review page topic, opened, again, "
      "then its rows fold away, partly midway and gone by motion.md's limit.",
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);
        await clickRow(tester, 'Review page');
        final row = inView(find.text('Notes on the phone'));
        final open = foldShown(tester, row);

        await tester.tap(rowOf('Review page'));
        await tester.pump();
        await tester.pump(midMotion);
        final folding = foldShown(tester, row);
        await tester.pump(motionLimit - midMotion);

        expect(folding, inExclusiveRange(0, open));
        expect(row, findsNothing);
      },
    );

    testWidgets("when you click Open in kestrel's Decisions view, "
        'then only Waiting on you shows, as nothing waits on its agent.', (
      tester,
    ) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await clickInView(tester, 'Open');

      expect(
        [
          for (final part in ['WAITING ON YOU', 'ANSWERED', 'SETTLED'])
            inView(find.text(part)).evaluate().length,
        ],
        [1, 0, 0],
      );
    });

    testWidgets("when you click Settled in kestrel's Decisions view, "
        'then only Settled shows.', (tester) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await clickInView(tester, 'Settled');

      expect(
        [
          for (final part in ['WAITING ON YOU', 'ANSWERED', 'SETTLED'])
            inView(find.text(part)).evaluate().length,
        ],
        [0, 0, 1],
      );
    });

    testWidgets("when you click Built in kestrel's Decisions view, "
        'then the list says nothing is built yet, and nothing else.', (
      tester,
    ) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await clickInView(tester, 'Built');

      expect(
        [
          for (final part in ['WAITING ON YOU', 'ANSWERED', 'SETTLED', 'BUILT'])
            inView(find.text(part)).evaluate().length,
          inView(
            find.text(
              'Nothing built yet. A settled decision moves here once one '
              'of its commits is on main.',
            ),
          ).evaluate().length,
        ],
        [0, 0, 0, 0, 1],
      );
    });

    testWidgets("when you click Open in kestrel's Decisions view, "
        'then midway the list is cross-fading to the open decisions.', (
      tester,
    ) async {
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await tester.tap(inView(find.text('Open')));
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        opacityOf(tester, inView(find.text('SETTLED'))),
        inExclusiveRange(0, 1),
      );
      expect(
        opacityOf(tester, inView(find.text('WAITING ON YOU')).last),
        inExclusiveRange(0, 1),
      );
    });

    testWidgets(
      "when Brief's agent opens P3 in kestrel's Decisions view, waiting on you, "
      'then midway its row is opening in under Waiting.',
      (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        backend.decisions = [
          ...backend.decisions,
          Decision(
            id: const DecisionId(300),
            project: Projects.kestrel.id,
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
    "Given kestrel's Shell P30 built, from a server before S46, which says neither what it was settled on nor how many commits built it, "
    "when kestrel's Decisions view lists it and its Shell topic is opened under Settled, "
    'then its row says nothing of either.',
    (tester) async {
      final built = Decision(
        id: const DecisionId(300),
        project: Projects.kestrel.id,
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

      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await clickRow(tester, 'Shell');

      expect(wordsIn(tester, rowOf('P30. Where does the inbox go?')), [
        'P30',
        'Where does the inbox go?',
        'Shell',
        'Nov 6',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's Shell P30 settled, from a server before S46, which doesn't say what it was settled on, "
    "when kestrel's Decisions view lists it and its Shell topic is opened under Settled, "
    'then its row says nothing of it.',
    (tester) async {
      final settled = Decision(
        id: const DecisionId(300),
        project: Projects.kestrel.id,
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

      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await clickRow(tester, 'Shell');

      expect(wordsIn(tester, rowOf('P30. Where does the inbox go?')), [
        'P30',
        'Where does the inbox go?',
        'Shell',
        'Nov 6',
      ]);
    },
  );

  testWidgets(
    "Given kestrel holding Shell's P30 alone, settled, "
    "when kestrel's Decisions view shows, "
    'then it shows Settled alone, with no Waiting on you, no line saying nothing waits and no Built.',
    (tester) async {
      final settled = Decision(
        id: const DecisionId(300),
        project: Projects.kestrel.id,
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

      await showDecisionsView(tester, backend, Projects.kestrel.id);

      expect(
        [
          for (final part in [
            'WAITING ON YOU',
            'Nothing waits on you.',
            'SETTLED',
            'BUILT',
          ])
            inView(find.text(part)).evaluate().length,
          inView(find.textContaining('Nothing built yet')).evaluate().length,
        ],
        [0, 0, 1, 0, 0],
      );
    },
  );

  testWidgets("Given kestrel holding Shell's P30 alone, built, "
      "when kestrel's Decisions view shows, "
      'then Settled holds it under its Shell topic, with no Built.', (
    tester,
  ) async {
    final built = Decision(
      id: const DecisionId(300),
      project: Projects.kestrel.id,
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

    await showDecisionsView(tester, backend, Projects.kestrel.id);

    expect(
      [
        for (final part in ['SETTLED', 'BUILT', '1 · Nov 6'])
          inView(find.text(part)).evaluate().length,
        rowOf('Shell').evaluate().length,
      ],
      [1, 0, 1, 1],
    );
  });

  testWidgets('Given kestrel with no decision, '
      "when kestrel's Decisions view shows, "
      'then it says nothing waits on you, and nothing else.', (tester) async {
    await showDecisionsView(
      tester,
      DecisionsView.backend(decisions: const []),
      Projects.kestrel.id,
    );

    expect(
      [
        inView(find.text('Nothing waits on you.')).evaluate().length,
        inView(find.textContaining('Nothing built yet')).evaluate().length,
        for (final part in ['WAITING ON YOU', 'SETTLED', 'BUILT'])
          inView(find.text(part)).evaluate().length,
      ],
      [1, 0, 0, 0, 0],
    );
  });

  testWidgets(
    'Given kestrel holding "Does the review screen edit code?" alone, not blocking and waiting on you, '
    "when kestrel's Decisions view shows, "
    'then its header counts it as waiting on you, as Waiting on you lists it.',
    (tester) async {
      await showDecisionsView(
        tester,
        DecisionsView.backend(decisions: [DecisionsView.reviewScreen]),
        Projects.kestrel.id,
      );

      expect(
        find.descendant(
          of: find.byType(ProjectPageView),
          matching: find.text('kestrel · 1 wait on you'),
        ),
        findsOneWidget,
      );
    },
  );

  testWidgets("Given reduced motion, kestrel's Decisions view, "
      'when you click Open, '
      'then one frame shows the open decisions alone, and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    await showDecisionsView(
      tester,
      DecisionsView.backend(),
      Projects.kestrel.id,
    );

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

    testWidgets(
      'when it shows, '
      'then its header counts 2 waiting on you, its not blocking one among them, and 2 built.',
      (tester) async {
        await showDecisionsView(
          tester,
          backend,
          Projects.larch.id,
          clock: drawingClock(DecisionsPage.drawnAt),
        );

        expect(
          find.descendant(
            of: find.byType(ProjectPageView),
            matching: find.text('Larch · 2 wait on you · 2 built'),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets('when its Search topic is opened under Settled, '
        "then P2's row says it was built on B by 3 commits.", (tester) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );

      await clickRow(tester, 'Search');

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

    testWidgets("when you open its Search topic and click P2's row, "
        'then P2 opens in the side panel, beside the list.', (tester) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await clickRow(tester, 'Search');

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

    testWidgets("when you open its Search topic and click P2's row, "
        'then its row is selected.', (tester) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );
      await clickRow(tester, 'Search');

      await clickRow(tester, 'P2. Search: result rows. How dense are they?');

      expect(
        tester.getSemantics(
          rowOf('P2. Search: result rows. How dense are they?'),
        ),
        isSemantics(isSelected: true),
      );
    });

    testWidgets(
      "when you open its Search topic and click P2's row, "
      'then the narrowed rows put what each goes with under its question, with no topic.',
      (tester) async {
        await showDecisionsView(
          tester,
          backend,
          Projects.larch.id,
          clock: drawingClock(DecisionsPage.drawnAt),
        );
        await clickRow(tester, 'Search');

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

    testWidgets(
      'when it shows, '
      'then P3 and its not blocking Home P1 wait on you, and Settled holds its two built, under Search, with no Built.',
      (tester) async {
        await showDecisionsView(
          tester,
          backend,
          Projects.larch.id,
          clock: drawingClock(DecisionsPage.drawnAt),
        );

        expect(
          [
            for (final part in ['WAITING ON YOU', 'SETTLED', 'BUILT'])
              inView(find.text(part)).evaluate().length,
            for (final row in [
              'P3. Search: empty state',
              'P1. Home: header spacing',
              'Search',
            ])
              rowOf(row).evaluate().length,
            inView(find.text('2 · the newest at 09:15')).evaluate().length,
          ],
          [1, 1, 0, 1, 1, 1, 1],
        );
      },
    );

    testWidgets('when you click Built and open its Search topic, '
        'then Settled holds its two built alone, under Search.', (
      tester,
    ) async {
      await showDecisionsView(
        tester,
        backend,
        Projects.larch.id,
        clock: drawingClock(DecisionsPage.drawnAt),
      );

      await clickInView(tester, 'Built');
      await clickRow(tester, 'Search');

      expect(
        [
          for (final part in ['WAITING ON YOU', 'SETTLED'])
            inView(find.text(part)).evaluate().length,
          ...rowsShown(tester, [
            'Search: empty state',
            'Search: result rows. How dense are they?',
            'Search: where the field sits',
          ]),
        ],
        [
          0,
          1,
          'Search: result rows. How dense are they?',
          'Search: where the field sits',
        ],
      );
    });
  });
}
