import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/project_decisions.dart';

import '../support/app.dart';
import '../support/decision_panel.dart' show wordsIn;
import '../support/decisions_view.dart';
import '../support/decisions_view_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';

/// The questions of what Find finds for `thread` in kestrel, newest first.
const threadQuestions = [
  'Where do your notes go?',
  'Do notes get threads?',
  'How should the fork work?',
  'What should a decision be?',
];

/// What Find finds for `brief` in kestrel: Brief's two by their codes, as
/// the server finds a topic by its name (L164), and Prototypes' P1 in its
/// context, which names the brief.
final briefFound = [
  DecisionMatch(decision: DecisionsView.reviewScreen.id, where: MatchedIn.code),
  DecisionMatch(decision: DecisionsView.knot.id, where: MatchedIn.code),
  DecisionMatch(
    decision: DecisionsView.kinds.id,
    where: MatchedIn.context,
    line: 'The brief names the kinds it needs.',
  ),
];

void main() {
  readsSemantics();

  group(
    "Given the view state's decisions, Find finding Brief's two by their codes for 'brief', "
    "then Prototypes' P1, opened before them, in its context,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsView.backend(
          finds: {('brief', Projects.kestrel.id): briefFound},
        ),
      );

      testWidgets(
        "when you type 'brief' in kestrel's Find, "
        "then the list holds Brief's two first, the newest first, then Prototypes' P1.",
        (tester) async {
          await showDecisionsView(tester, backend, Projects.kestrel.id);

          await typeInFind(tester, 'brief');

          expect(
            rowsShown(tester, [
              for (final decision in DecisionsView.kestrel) decision.question,
            ]),
            [
              "Where does knot's analysis run?",
              'Does the review screen edit code?',
              'Which kinds does Larch prototype with?',
            ],
          );
        },
      );
    },
  );

  group(
    "Given the view state's decisions, Find finding four of kestrel's for 'thread',",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsView.backend(
          finds: {('thread', Projects.kestrel.id): DecisionsView.threadFound},
        ),
      );

      testWidgets("when you type 'thread' in kestrel's Find, "
          "then it looks for 'thread' among kestrel's decisions.", (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await typeInFind(tester, 'thread');

        expect(backend.finds, [('thread', Projects.kestrel.id)]);
      });

      testWidgets("when you type 'thread' in kestrel's Find, "
          'then it says it found 4.', (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await typeInFind(tester, 'thread');

        expect(inFind(find.text('4 found')), findsOneWidget);
      });

      testWidgets("when you type 'thread' in kestrel's Find, "
          'then the list holds the four under Settled, newest first.', (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await typeInFind(tester, 'thread');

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
        expect(
          rowsShown(tester, [
            for (final decision in DecisionsView.kestrel) decision.question,
          ]),
          threadQuestions,
        );
      });

      testWidgets("when you type 'thread' in kestrel's Find, "
          'then each row says where it matched, and on what line.', (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await typeInFind(tester, 'thread');

        expect(
          inRow(
            'P2. Where do your notes go?',
            find.text('in option A · One thread, each note pinned'),
          ),
          findsOneWidget,
        );
        expect(
          inRow('P9. Do notes get threads?', find.text('in the question')),
          findsOneWidget,
        );
        expect(
          inRow(
            'P17. How should the fork work?',
            find.text(
              'in your answer · …the main agent reads and answers the threads, '
              'with its full power to change anything.',
            ),
          ),
          findsOneWidget,
        );
        expect(
          inRow(
            'P5. What should a decision be?',
            find.text(
              'in your note · I pictured a simple thread that runs as a fork '
              'and folds as an answer into the decision.',
            ),
          ),
          findsOneWidget,
        );
      });

      testWidgets("when you type 'thread' in kestrel's Find, "
          "then it marks each 'thread' to its word's end.", (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await typeInFind(tester, 'thread');

        expect(marksIn(tester, find.byType(ProjectDecisions)), [
          'thread',
          'threads',
          'threads',
          'thread',
        ]);
      });

      testWidgets(
        "when you type 'thread' in kestrel's Find, "
        'then the tabs give way to where it looks, kestrel or all projects.',
        (tester) async {
          await showDecisionsView(tester, backend, Projects.kestrel.id);

          await typeInFind(tester, 'thread');

          expect(inView(find.text('kestrel')), findsOneWidget);
          expect(inView(find.text('All projects')), findsOneWidget);
          expect(inView(find.text('Open')), findsNothing);
        },
      );

      testWidgets("when you type 'thread' in kestrel's Find, "
          'then midway the list is cross-fading to what it found.', (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await tester.enterText(findField, 'thread');
        await tester.pump();
        await tester.pump(midMotion);

        expect(
          opacityOf(tester, inView(find.text('WAITING ON YOU'))),
          inExclusiveRange(0, 1),
        );
        expect(
          opacityOf(
            tester,
            inView(find.text('in option A · One thread, each note pinned')),
          ),
          inExclusiveRange(0, 1),
        );
      });

      testWidgets("when you look for 'thread' in all projects, "
          "then it looks for 'thread' among every project's decisions.", (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await typeInFind(tester, 'thread');
        await clickInView(tester, 'All projects');

        expect(backend.finds.last, ('thread', null));
      });

      testWidgets("when you press Escape after typing 'thread' in Find, "
          'then Find is empty again.', (tester) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await typeInFind(tester, 'thread');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(tester.widget<EditableText>(findField).controller.text, isEmpty);
        expect(inFind(find.textContaining('found')), findsNothing);
      });

      testWidgets("when you press Escape after typing 'thread' in Find, "
          "then the list is kestrel's decisions again, by where they stand.", (
        tester,
      ) async {
        await showDecisionsView(tester, backend, Projects.kestrel.id);

        await typeInFind(tester, 'thread');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);

        expect(
          [
            for (final part in ['WAITING ON YOU', 'SETTLED'])
              inView(find.text(part)).evaluate().length,
            rowOf('Review page').evaluate().length,
          ],
          [1, 1, 1],
        );
      });
    },
  );

  testWidgets(
    "Given Find finding Larch's Search P3 for 'search' in every project, and nothing in kestrel, "
    "when you look for 'search' in all projects from kestrel's view, "
    'then its row names its topic and its project.',
    (tester) async {
      final backend = DecisionsView.backend(
        finds: {
          ('search', null): [
            DecisionMatch(
              decision: DecisionsView.search.id,
              where: MatchedIn.question,
              line: 'Search: empty state',
            ),
          ],
        },
      );
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await typeInFind(tester, 'search');
      await clickInView(tester, 'All projects');

      expect(
        inRow('P3. Search: empty state', find.text('Search · Larch')),
        findsOneWidget,
      );
    },
  );

  testWidgets("Given Find finding nothing in kestrel for 'xyz', "
      "when you type 'xyz' in kestrel's Find, "
      'then the list says no decision holds it, and Find found none.', (
    tester,
  ) async {
    await showDecisionsView(
      tester,
      DecisionsView.backend(),
      Projects.kestrel.id,
    );

    await typeInFind(tester, 'xyz');

    expect(inView(find.text('No decision holds “xyz”.')), findsOneWidget);
    expect(inFind(find.text('0 found')), findsOneWidget);
  });

  testWidgets(
    "Given Find's answer for 'th' held back, and four of kestrel's found for 'thread', "
    "when you type 'th', then 'thread', and the answer for 'th' comes last, "
    "then the list holds what 'thread' found.",
    (tester) async {
      final th = Completer<void>();
      final backend = DecisionsView.backend(
        finds: {
          ('th', Projects.kestrel.id): [
            DecisionMatch(
              decision: DecisionsView.githubPage.first.id,
              where: MatchedIn.question,
              line: "The GitHub page's question 1",
            ),
          ],
          ('thread', Projects.kestrel.id): DecisionsView.threadFound,
        },
      )..findsAfter['th'] = th.future;
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await typeInFind(tester, 'th');
      await typeInFind(tester, 'thread');
      th.complete();
      await deliver(tester);
      await settle(tester);

      expect(inFind(find.text('4 found')), findsOneWidget);
    },
  );

  testWidgets(
    "Given four of kestrel's found for 'thread', and Find's answer for 'threads', P9 alone, held back, "
    "when you type 'thread', then 'threads', "
    "then the list keeps what 'thread' found while Find waits.",
    (tester) async {
      final threads = Completer<void>();
      final backend = DecisionsView.backend(
        finds: {
          ('thread', Projects.kestrel.id): DecisionsView.threadFound,
          ('threads', Projects.kestrel.id): [DecisionsView.threadFound[1]],
        },
      )..findsAfter['threads'] = threads.future;
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await typeInFind(tester, 'thread');
      await typeInFind(tester, 'threads');

      expect(inFind(find.text('4 found')), findsOneWidget);
      expect(rowsShown(tester, threadQuestions), threadQuestions);
    },
  );

  testWidgets(
    "Given four of kestrel's found for 'thread', and Find's answer for 'threads', P9 alone, held back, "
    "when you type 'thread', then 'threads', and its answer comes, "
    "then the list holds P9 alone, as 'threads' found.",
    (tester) async {
      final threads = Completer<void>();
      final backend = DecisionsView.backend(
        finds: {
          ('thread', Projects.kestrel.id): DecisionsView.threadFound,
          ('threads', Projects.kestrel.id): [DecisionsView.threadFound[1]],
        },
      )..findsAfter['threads'] = threads.future;
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await typeInFind(tester, 'thread');
      await typeInFind(tester, 'threads');
      threads.complete();
      await deliver(tester);
      await settle(tester);

      expect(rowsShown(tester, threadQuestions), ['Do notes get threads?']);
    },
  );

  testWidgets(
    "Given Find finding the Decisions page's P2 and the shell's P9 for 'notes', both settled at 01:31, P2 the later opened and first, as the server gives them, "
    "when you type 'notes' in kestrel's Find, "
    'then P2 comes first, the one opened later.',
    (tester) async {
      final p9 = DecisionsView.shell[8].copyWith(
        settledAt: DateTime(2026, 11, 7, 1, 31),
      );
      final backend = DecisionsView.backend(
        decisions: [
          for (final decision in DecisionsView.kestrel)
            decision.id == p9.id ? p9 : decision,
        ],
        finds: {
          ('notes', Projects.kestrel.id): [
            DecisionMatch(
              decision: DecisionsView.decisionsPage[1].id,
              where: MatchedIn.question,
              line: 'Where do your notes go?',
            ),
            DecisionMatch(
              decision: p9.id,
              where: MatchedIn.question,
              line: 'Do notes get threads?',
            ),
          ],
        },
      );
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await typeInFind(tester, 'notes');

      expect(rowsShown(tester, threadQuestions), [
        'Where do your notes go?',
        'Do notes get threads?',
      ]);
    },
  );

  testWidgets("Given Find finding the shell's P9 by its code, "
      "when you type 'p9' in kestrel's Find, "
      'then its row reads as the list has it, with no line under it.', (
    tester,
  ) async {
    final backend = DecisionsView.backend(
      finds: {
        ('p9', Projects.kestrel.id): [
          DecisionMatch(
            decision: DecisionsView.shell[8].id,
            where: MatchedIn.code,
          ),
        ],
      },
    );
    await showDecisionsView(tester, backend, Projects.kestrel.id);

    await typeInFind(tester, 'p9');

    expect(wordsIn(tester, rowOf('P9. Do notes get threads?')), [
      'P9',
      'Do notes get threads?',
      'B · Notes stay plain',
      'Shell',
      'Nov 6',
    ]);
  });

  testWidgets(
    "Given Find finding the Decisions page's P2 for 'pin' where the app doesn't know, as a newer server might, "
    "when you type 'pin' in kestrel's Find, "
    'then its row reads as the list has it, with no line under it.',
    (tester) async {
      final backend = DecisionsView.backend(
        finds: {
          ('pin', Projects.kestrel.id): [
            DecisionMatch(
              decision: DecisionsView.decisionsPage[1].id,
              where: null,
              line: 'A thread per pin.',
            ),
          ],
        },
      );
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await typeInFind(tester, 'pin');

      expect(wordsIn(tester, rowOf('P2. Where do your notes go?')), [
        'P2',
        'Where do your notes go?',
        'A · One thread, each note pinned',
        'Decisions page',
        '01:31',
      ]);
    },
  );

  testWidgets(
    "Given Find finding Brief's P1, which its agent goes on without, and Larch's Search P2, built, for 'rows' in every project, "
    "when you look for 'rows' in all projects, "
    'then P1 shows under Waiting on you and P2 under Settled, with no Not blocking or Built.',
    (tester) async {
      final backend = DecisionsView.backend(
        finds: {
          ('rows', null): [
            DecisionMatch(
              decision: DecisionsView.reviewScreen.id,
              where: MatchedIn.option,
              option: 'A',
              line: 'No, editing stays in VS Code',
            ),
            DecisionMatch(
              decision: DecisionsView.rows.id,
              where: MatchedIn.question,
              line: 'Search: result rows. How dense are they?',
            ),
          ],
        },
      );
      await showDecisionsView(tester, backend, Projects.kestrel.id);

      await typeInFind(tester, 'rows');
      await clickInView(tester, 'All projects');

      final tops = [
        for (final row in [
          inView(find.text('WAITING ON YOU')),
          rowOf('P1. Does the review screen edit code?'),
          inView(find.text('SETTLED')),
          rowOf('P2. Search: result rows. How dense are they?'),
        ])
          tester.getTopLeft(row).dy,
      ];
      expect(tops, [...tops]..sort());
      expect(
        [
          for (final part in ['NOT BLOCKING', 'BUILT'])
            inView(find.text(part)).evaluate().length,
        ],
        [0, 0],
      );
    },
  );
}
