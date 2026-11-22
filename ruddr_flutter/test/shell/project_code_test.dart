import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/widgets/count_pill.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';

import '../support/app.dart' show deliver;
import '../support/calls.dart' show containerOf;
import '../support/decision_panel.dart' show foldShown;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'projects_rail_test.dart' show projectView, showView;

// A project's Code (A115; review.md, *Round 3: where Review lives*; round 3
// of design page 4, `#d-code`): among its views after Notes, counting the
// work that waits on you; its Work, Find first, then each chat's and each
// team's work in the three groups, Reviewed folded; a row opening its
// review given the window, as a page of its chat, ‹ coming back to Code.
// Its rows are kept in memory for the window's life, so Code reopens on
// them before the server answers; with none yet, and the server's reading
// not ended, it stands blank (S159).

/// Code's Work, while it shows.
Finder get codeWork => find.byType(ProjectWork);

/// What Code's Work lists, in its order: each heading's words and count,
/// then each row's words, its name, what it is, its chips, its files and
/// lines and its time, joined by ` / `.
List<String> workListed(WidgetTester tester) => [
  for (final element
      in find
          .descendant(
            of: codeWork,
            matching: find.byWidgetPredicate(
              (widget) => widget is ListSection || widget is WorkRowTile,
            ),
          )
          .evaluate())
    [
      for (final text
          in find
              .descendant(
                of: find.byElementPredicate((each) => each == element),
                matching: find.byType(Text),
              )
              .evaluate())
        switch (text.widget as Text) {
          final text => text.data ?? text.textSpan!.toPlainText(),
        },
    ].join(element.widget is ListSection ? ' ' : ' / '),
];

/// The row of the work of the chat named [name].
Finder workRow(String name) => find.ancestor(
  of: find.descendant(of: codeWork, matching: find.text(name)),
  matching: find.byType(WorkRowTile),
);

/// Opens herdr's Code from its views, and lets it settle.
Future<void> openCode(WidgetTester tester) async {
  await tester.tap(projectView('Code'));
  await letPageSettle(tester);
}

void main() {
  group(
    "Given herdr's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, Projects open on herdr's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend());

      testWidgets(
        'when it shows, '
        "then herdr's views have Code after Notes, counting Optimizer's work, which waits on you.",
        (tester) async {
          await startOnHerdr(tester, backend);

          expect(
            (
              below:
                  tester.getRect(projectView('Code')).top >
                  tester.getRect(projectView('Notes')).top,
              count: find
                  .descendant(of: projectView('Code'), matching: find.text('1'))
                  .evaluate()
                  .length,
            ),
            (below: true, count: 1),
          );
        },
      );

      testWidgets("when Optimizer's work comes to stand to review, "
          'then Code counts none.', (tester) async {
        await startOnHerdr(tester, backend);

        backend.tellWork(Projects.herdr.id, [
          CodeWork.optimizerToReview,
          CodeWork.teamWork,
          CodeWork.briefWork,
          CodeWork.implementer2Work,
        ]);
        await letPageSettle(tester);

        expect(
          (
            code: projectView('Code').evaluate().length,
            count: find
                .descendant(
                  of: projectView('Code'),
                  matching: find.byType(CountPill),
                )
                .evaluate()
                .length,
          ),
          (code: 1, count: 0),
        );
      });

      testWidgets('when Code is clicked in its views, '
          "then its head reads Code, with herdr and its folder, and Work.", (
        tester,
      ) async {
        await startOnHerdr(tester, backend);

        await openCode(tester);

        expect(
          [
            for (final text
                in find
                    .descendant(
                      of: find.byType(ProjectPageView),
                      matching: find.byType(Text),
                    )
                    .evaluate()
                    .take(3))
              (text.widget as Text).data,
          ],
          ['Code', 'herdr · ~/code/herdr', 'Work'],
        );
      });

      testWidgets(
        'when Code is clicked in its views, '
        "then Work stands right after herdr's folder in its head, not at its end.",
        (tester) async {
          await startOnHerdr(tester, backend);

          await openCode(tester);

          final head = find.byType(ProjectPageView);
          final folder = tester.getRect(
            find.descendant(
              of: head,
              matching: find.text('herdr · ~/code/herdr'),
            ),
          );
          final work = tester.getRect(
            find.descendant(of: head, matching: find.text('Work')),
          );
          expect(
            (
              after: work.left > folder.right,
              near: work.left - folder.right < folder.width,
            ),
            (after: true, near: true),
          );
        },
      );

      testWidgets('when Code is clicked in its views, '
          'then its Work lists Optimizer waiting on you, Design pages and Brief to review, the latest first, and Reviewed folded.', (
        tester,
      ) async {
        await startOnHerdr(tester, backend);

        await openCode(tester);

        expect(workListed(tester), [
          'WAITING ON YOU 1',
          'Optimizer / Claude · asks you to check its work / herdr-optimizer · measure-tokens / herdr · not committed / 4 files · +219 −1 / 15:40',
          'TO REVIEW 2',
          'Design pages / a team · 4 units / A110 / S125 / S128 / L167 / herdr · projects / 61 files · +3.1k −240 / now',
          'Brief / Claude / herdr · not committed / 2 files · +14 −3 / 14:20',
          'REVIEWED 1',
        ]);
      });

      testWidgets(
        "when Code is clicked in its views and then Reviewed's heading, "
        'then app-implementer-2 opens under it, with no changes.',
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);

          await tester.tap(
            find.descendant(
              of: codeWork,
              matching: find.byType(FoldingSection),
            ),
          );
          await letPageSettle(tester);

          expect(workListed(tester).skip(5), [
            'REVIEWED 1',
            'app-implementer-2 / Claude · ended / kestrel-app2 · app2 / no changes / Nov 17',
          ]);
        },
      );

      testWidgets(
        "when Code is clicked in its views and then Reviewed's heading, "
        "then app-implementer-2's row opens in under it, partly midway and whole by motion.md's limit.",
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);

          await tester.tap(
            find.descendant(
              of: codeWork,
              matching: find.byType(FoldingSection),
            ),
          );
          await tester.pump();
          await tester.pump(midMotion);
          final row = workRow('app-implementer-2');
          final midway = foldShown(tester, row);
          await tester.pump(motionLimit - midMotion);
          final atLimit = foldShown(tester, row);
          await letPageSettle(tester);
          final whole = foldShown(tester, row);

          expect(
            (partly: midway > 0 && midway < whole, atLimit: atLimit),
            (partly: true, atLimit: whole),
          );
        },
      );

      testWidgets(
        "when Code is clicked in its views and Brief's agent then answers your note on its work, "
        "then Brief's row stands first under Waiting on you, saying its agent answered your note.",
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);

          backend.tellWork(Projects.herdr.id, [
            CodeWork.optimizerWork,
            CodeWork.teamWork,
            CodeWork.briefAnswered,
            CodeWork.implementer2Work,
          ]);
          await letPageSettle(tester);

          expect(workListed(tester), [
            'WAITING ON YOU 2',
            'Brief / Claude · answered your note / herdr · not committed / 2 files · +14 −3 / 15:41',
            'Optimizer / Claude · asks you to check its work / herdr-optimizer · measure-tokens / herdr · not committed / 4 files · +219 −1 / 15:40',
            'TO REVIEW 1',
            'Design pages / a team · 4 units / A110 / S125 / S128 / L167 / herdr · projects / 61 files · +3.1k −240 / now',
            'REVIEWED 1',
          ]);
        },
      );

      testWidgets(
        "when Code is clicked in its views and Optimizer's work then comes to stand to review, "
        "then midway Optimizer's row is gliding from where it stood to where it goes.",
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);
          final from = tester.getTopLeft(workRow('Optimizer')).dy;

          backend.tellWork(Projects.herdr.id, [
            CodeWork.optimizerToReview,
            CodeWork.teamWork,
            CodeWork.briefWork,
            CodeWork.implementer2Work,
          ]);
          await deliver(tester);
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(workRow('Optimizer')).dy;
          await letPageSettle(tester);
          final to = tester.getTopLeft(workRow('Optimizer')).dy;

          expect(midway, inExclusiveRange(from, to));
        },
      );

      testWidgets(
        'when Code is clicked in its views and two minutes pass, '
        "then Design pages' row, whose work came at 15:42, says 15:42 rather than now.",
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);

          await tester.pump(const Duration(minutes: 2));
          await tester.pump();

          expect(
            [
              for (final text
                  in find
                      .descendant(
                        of: workRow('Design pages'),
                        matching: find.byType(Text),
                      )
                      .evaluate())
                (text.widget as Text).data,
            ].last,
            '15:42',
          );
        },
      );

      testWidgets(
        'when Code is clicked in its views and then a chat with no work gets a message, '
        "then Brief's row isn't built again.",
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);
          final brief = tester.element(workRow('Brief'));
          final before = debugOnRebuildDirtyWidget;
          addTearDown(() => debugOnRebuildDirtyWidget = before);
          var built = 0;
          debugOnRebuildDirtyWidget = (element, builtOnce) {
            if (element == brief) built++;
            before?.call(element, builtOnce);
          };

          backend.chats = [
            for (final chat in backend.chats)
              if (chat.id == ChatState.search.id)
                chat.copyWith(latest: 'The next search result is ready.')
              else
                chat,
          ];
          await deliver(tester);
          debugOnRebuildDirtyWidget = before;

          expect(built, 0);
        },
      );

      testWidgets(
        "when every unit of Design pages' team has landed and Reviewed's heading is clicked in Code, "
        "then the team's row stands under Reviewed, saying its units landed.",
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);

          backend.tellWork(Projects.herdr.id, [
            CodeWork.optimizerWork,
            CodeWork.teamLanded,
            CodeWork.briefWork,
            CodeWork.implementer2Work,
          ]);
          await letPageSettle(tester);
          await tester.tap(
            find.descendant(
              of: codeWork,
              matching: find.byType(FoldingSection),
            ),
          );
          await letPageSettle(tester);

          expect(workListed(tester).skip(4), [
            'REVIEWED 2',
            'Design pages / a team · its units landed / A110 / S125 / S128 / L167 / herdr · projects / no changes / now',
            'app-implementer-2 / Claude · ended / kestrel-app2 · app2 / no changes / Nov 17',
          ]);
        },
      );

      testWidgets('when kestrel-app2 is typed in its Find, '
          'then its Work holds app-implementer-2 alone, under Reviewed, open.', (
        tester,
      ) async {
        await startOnHerdr(tester, backend);
        await openCode(tester);

        await tester.enterText(
          find.descendant(
            of: find.byType(WorkFind),
            matching: find.byType(EditableText),
          ),
          'kestrel-app2',
        );
        await letPageSettle(tester);

        expect(workListed(tester), [
          'REVIEWED 1',
          'app-implementer-2 / Claude · ended / kestrel-app2 · app2 / no changes / Nov 17',
        ]);
      });

      testWidgets('when A110 is typed in its Find, '
          "then its Work holds Design pages' team's alone, under To review.", (
        tester,
      ) async {
        await startOnHerdr(tester, backend);
        await openCode(tester);

        await tester.enterText(
          find.descendant(
            of: find.byType(WorkFind),
            matching: find.byType(EditableText),
          ),
          'A110',
        );
        await letPageSettle(tester);

        expect(workListed(tester), [
          'TO REVIEW 1',
          'Design pages / a team · 4 units / A110 / S125 / S128 / L167 / herdr · projects / 61 files · +3.1k −240 / now',
        ]);
      });

      testWidgets("when Design pages' row is clicked in Code, "
          "then its review stands given the window, in Code's panel.", (
        tester,
      ) async {
        await startOnHerdr(tester, backend);
        await openCode(tester);

        await tester.tap(workRow('Design pages'));
        await letPageSettle(tester);

        final container = containerOf(tester);
        expect(
          (
            view: container.read(openPageProvider)?.$2,
            page: container.read(sidePanelProvider).agentPage,
            expanded: container.read(sidePanelProvider).expanded,
            review: theReview.evaluate().length,
          ),
          (
            view: ProjectPage.code,
            page: CodeWork.teamWork.page,
            expanded: true,
            review: 1,
          ),
        );
      });

      testWidgets(
        "when Design pages' row is clicked in Code and then the review's ‹, "
        'then the review stands docked beside Code.',
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);
          await tester.tap(workRow('Design pages'));
          await letPageSettle(tester);

          await tester.tap(inReview(find.byType(BackButtonGhost)));
          await letPageSettle(tester);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (
              page: panel.agentPage,
              expanded: panel.expanded,
              work: codeWork.evaluate().length,
            ),
            (page: CodeWork.teamWork.page, expanded: false, work: 1),
          );
        },
      );

      testWidgets(
        "when Design pages' row is clicked in Code and then the review's ‹ twice, "
        'then Code stands alone, its panel closed.',
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);
          await tester.tap(workRow('Design pages'));
          await letPageSettle(tester);

          await tester.tap(inReview(find.byType(BackButtonGhost)));
          await letPageSettle(tester);
          await tester.tap(inReview(find.byType(BackButtonGhost)));
          await letPageSettle(tester);

          expect(
            (
              open: containerOf(tester).read(sidePanelProvider).open,
              review: theReview.evaluate().length,
              work: codeWork.evaluate().length,
            ),
            (open: false, review: 0, work: 1),
          );
        },
      );

      testWidgets(
        "when Brief's row, with no review yet, is clicked in Code, "
        "then the server opens Brief's review, which stands given the window.",
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);

          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (
              opened: backend.reviewsOpened.join(', '),
              page: panel.agentPage,
              expanded: panel.expanded,
              review: theReview.evaluate().length,
            ),
            (
              opened: '${CodeWork.brief.id}',
              page: CodeWork.briefReview,
              expanded: true,
              review: 1,
            ),
          );
        },
      );
    },
  );

  group(
    "Given herdr with no work read yet, the server's reading of it going on, Projects open on herdr's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = CodeWork.backend()
              ..tellWork(Projects.herdr.id, const [], read: false),
      );

      testWidgets('when Code is clicked in its views, '
          'then its Work stands blank, with no Find and no row.', (
        tester,
      ) async {
        await startOnHerdr(tester, backend);

        await openCode(tester);

        expect(
          [
            codeWork.evaluate().length,
            find
                .descendant(of: codeWork, matching: find.byType(WorkFind))
                .evaluate()
                .length,
            workListed(tester),
          ],
          [1, 0, isEmpty],
        );
      });

      testWidgets(
        'when Code is clicked in its views and the reading then ends with no work, '
        'then its Work shows its Find alone.',
        (tester) async {
          await startOnHerdr(tester, backend);
          await openCode(tester);

          backend.tellWork(Projects.herdr.id, const []);
          await letPageSettle(tester);

          expect(
            [
              find
                  .descendant(of: codeWork, matching: find.byType(WorkFind))
                  .evaluate()
                  .length,
              workListed(tester),
            ],
            [1, isEmpty],
          );
        },
      );
    },
  );

  // The server's snapshot is held inside the tester's zone, where it can
  // come while the test runs.
  testWidgets(
    "Given herdr's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, Code open on it on the desktop, "
    "when the rail shows Chats, then Projects again, the server holding herdr's work, and Code is clicked, "
    'then its Work lists the rows it last told, before the server answers, on a watch of its own.',
    (tester) async {
      final held = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      final backend = CodeWork.backend();
      await startOnHerdr(tester, backend);
      await openCode(tester);

      await showView(tester, 'Chats');
      backend.workHeld = held.future;
      await showView(tester, 'Projects');
      await openCode(tester);

      expect(
        [
          workListed(tester),
          backend.watchedWork.where((each) => each == Projects.herdr.id).length,
        ],
        [
          [
            'WAITING ON YOU 1',
            'Optimizer / Claude · asks you to check its work / herdr-optimizer · measure-tokens / herdr · not committed / 4 files · +219 −1 / 15:40',
            'TO REVIEW 2',
            'Design pages / a team · 4 units / A110 / S125 / S128 / L167 / herdr · projects / 61 files · +3.1k −240 / now',
            'Brief / Claude / herdr · not committed / 2 files · +14 −3 / 14:20',
            'REVIEWED 1',
          ],
          2,
        ],
      );
    },
  );

  group(
    "Given reduced motion, and herdr's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, Projects open on herdr's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend());

      testWidgets(
        "when Code is clicked in its views and Optimizer's work then comes to stand to review, "
        "then the frame that brings it has Optimizer's row under To review, after Design pages, where it stays, and nothing moves.",
        (tester) async {
          setReducedMotion(tester);
          await startOnHerdr(tester, backend);
          await openCode(tester);

          backend.tellWork(Projects.herdr.id, [
            CodeWork.optimizerToReview,
            CodeWork.teamWork,
            CodeWork.briefWork,
            CodeWork.implementer2Work,
          ]);
          await deliver(tester);
          final shown = (
            listed: [
              for (final entry in workListed(tester)) entry.split(' / ').first,
            ].join(', '),
            top: tester.getTopLeft(workRow('Optimizer')).dy,
            moving: moving(tester),
          );
          await letPageSettle(tester);
          final settled = tester.getTopLeft(workRow('Optimizer')).dy;

          expect(shown, (
            listed: 'TO REVIEW 3, Design pages, Optimizer, Brief, REVIEWED 1',
            top: settled,
            moving: false,
          ));
        },
      );

      testWidgets(
        "when Code is clicked in its views and then Reviewed's heading, "
        "then the next frame shows app-implementer-2's row under it, Work as tall as it stays, and nothing moves.",
        (tester) async {
          setReducedMotion(tester);
          await startOnHerdr(tester, backend);
          await openCode(tester);
          final column = find
              .descendant(of: codeWork, matching: find.byType(GlideColumn))
              .first;
          final folded = tester.getSize(column).height;

          await tester.tap(
            find.descendant(
              of: codeWork,
              matching: find.byType(FoldingSection),
            ),
          );
          await tester.pump();
          final shown = (
            row: workRow('app-implementer-2').evaluate().length,
            grew: tester.getSize(column).height > folded,
            height: tester.getSize(column).height,
            moving: moving(tester),
          );
          await letPageSettle(tester);
          final settled = tester.getSize(column).height;

          expect(shown, (row: 1, grew: true, height: settled, moving: false));
        },
      );
    },
  );

  // The server's answer is held inside the tester's zone, where it can
  // come while the test runs.
  testWidgets(
    "Given herdr's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, a server slow to open Brief's review, and Projects open on herdr's Overview on the desktop, "
    "when Brief's row and Design pages' row are clicked in Code before the server opens Brief's review, "
    "then Design pages' review, the later, stays in Code's panel once Brief's opens.",
    (tester) async {
      final opens = Completer<void>();
      final backend = CodeWork.backend()..reviewOpensWait.add(opens.future);
      await startOnHerdr(tester, backend);
      await openCode(tester);

      await tester.tap(workRow('Brief'));
      await tester.pump();
      await tester.tap(workRow('Design pages'));
      await letPageSettle(tester);
      opens.complete();
      await letPageSettle(tester);

      expect(
        (
          opened: backend.reviewsOpened.join(', '),
          page: containerOf(tester).read(sidePanelProvider).agentPage,
        ),
        (opened: '${CodeWork.brief.id}', page: CodeWork.teamWork.page),
      );
    },
  );
}
