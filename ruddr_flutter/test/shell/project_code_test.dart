import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/model/work.dart' show WorkWaits;
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/review_pane.dart' show ReviewPane;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/list_groups.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/project_work.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/decision_view.dart'
    show BackButtonGhost;
import 'package:ruddr_flutter/src/widgets/count_pill.dart';
import 'package:ruddr_flutter/src/widgets/unread_dot.dart' show UnreadDot;

import '../support/app.dart' show deliver, showChat;
import '../support/calls.dart' show containerOf;
import '../support/chat_menu.dart' show railRowOf;
import '../support/decision_panel.dart' show foldShown;
import '../support/fixtures.dart';
import '../support/long_lists.dart' show listExtentIn;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/wait_faces.dart' show agentsIn;
import '../support/work_fixtures.dart';
import 'chat_doors_test.dart' show doorRead;
import 'projects_rail_test.dart' show projectView, showView;
import '../support/keys.dart' show findTip;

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
/// then each row's words as it draws them: what it leads with, what it is, each
/// line of its folders, its time, and its last line, joined by ` / `.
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

/// The name that leads the row of the work of the chat named [name], clear of what
/// hangs from the row, which a click opens by itself.
Finder workName(String name) =>
    find.descendant(of: codeWork, matching: find.text(name));

/// How many dots the row of the work of the chat named [name] carries.
int dotsOn(String name) => find
    .descendant(of: workRow(name), matching: find.byType(UnreadDot))
    .evaluate()
    .length;

/// Opens Reviewed's fold in Code's Work, and lets it settle.
Future<void> openReviewed(WidgetTester tester) async {
  await tester.tap(
    find.descendant(of: codeWork, matching: find.byType(FoldingSection)),
  );
  await letPageSettle(tester);
}

/// Opens kestrel's Code from its views, and lets it settle.
Future<void> openCode(WidgetTester tester) async {
  await tester.tap(projectView('Code'));
  await letPageSettle(tester);
}

/// kestrel's work, or [on], its server holding its next opening of a review
/// until [opens] completes, made in the tester's zone, where it can come while
/// the test runs.
({FakeBackend backend, Completer<void> opens}) heldOnce({FakeBackend? on}) {
  final opens = Completer<void>();
  addTearDown(() => opens.isCompleted ? null : opens.complete());
  return (
    backend: (on ?? CodeWork.backend())..reviewOpensWait.add(opens.future),
    opens: opens,
  );
}

/// kestrel's work, its server holding its next two openings of reviews, the
/// first until [first] completes, the second until [second] does, made in
/// the tester's zone.
({FakeBackend backend, Completer<void> first, Completer<void> second})
heldTwice() {
  final first = Completer<void>();
  final second = Completer<void>();
  addTearDown(() {
    if (!first.isCompleted) first.complete();
    if (!second.isCompleted) second.complete();
  });
  return (
    backend: CodeWork.backend()
      ..reviewOpensWait.addAll([first.future, second.future]),
    first: first,
    second: second,
  );
}

void main() {
  readsSemantics();

  group(
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, Projects open on kestrel's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend());

      testWidgets(
        'when it shows, '
        "then kestrel's views have Code after Notes, counting Optimizer's work, which waits on you.",
        (tester) async {
          await startOnKestrel(tester, backend);

          expect(
            (
              after:
                  tester.getRect(projectView('Code')).left >=
                  tester.getRect(projectView('Notes')).right,
              count: find
                  .descendant(of: projectView('Code'), matching: find.text('1'))
                  .evaluate()
                  .length,
            ),
            (after: true, count: 1),
          );
        },
      );

      testWidgets("when Optimizer's work comes to stand to review, "
          'then Code counts none.', (tester) async {
        await startOnKestrel(tester, backend);

        backend.tellWork(Projects.kestrel.id, [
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
          "then its head reads Code, with kestrel and its folder, and Work.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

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
              switch (text.widget as Text) {
                // A compact tab's label is rich, for the count it can
                // carry (A151).
                final text => text.data ?? text.textSpan!.toPlainText(),
              },
          ],
          ['Code', 'kestrel · ~/code/kestrel', 'Work'],
        );
      });

      testWidgets(
        'when Code is clicked in its views, '
        "then Work stands right after kestrel's folder in its head, not at its end.",
        (tester) async {
          await startOnKestrel(tester, backend);

          await openCode(tester);

          final head = find.byType(ProjectPageView);
          final folder = tester.getRect(
            find.descendant(
              of: head,
              matching: find.text('kestrel · ~/code/kestrel'),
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
        await startOnKestrel(tester, backend);

        await openCode(tester);

        expect(workListed(tester), [
          'WAITING ON YOU 1',
          'Optimizer / Claude / kestrel-optimizer · measure-tokens / 15:40 / kestrel · not committed · 4 files +219 −1 in all / asks you to check its work',
          'TO REVIEW 2',
          'Design pages / a team · 4 units / kestrel · projects · 61 files +3.1k −240 / now / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
          'Brief / Claude / kestrel · not committed · 2 files +14 −3 / 14:20',
          'REVIEWED 1',
        ]);
      });

      testWidgets(
        "when Code is clicked in its views and then Reviewed's heading, "
        'then app-implementer-2 opens under it, with no changes.',
        (tester) async {
          await startOnKestrel(tester, backend);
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
            'app-implementer-2 / Claude · ended / kestrel-app2 · app2 · no changes / Nov 17',
          ]);
        },
      );

      testWidgets(
        "when Code is clicked in its views and then Reviewed's heading, "
        "then app-implementer-2's row opens in under it, partly midway and whole by motion.md's limit.",
        (tester) async {
          await startOnKestrel(tester, backend);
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
          await startOnKestrel(tester, backend);
          await openCode(tester);

          backend.tellWork(Projects.kestrel.id, [
            CodeWork.optimizerWork,
            CodeWork.teamWork,
            CodeWork.briefAnswered,
            CodeWork.implementer2Work,
          ]);
          await letPageSettle(tester);

          expect(workListed(tester), [
            'WAITING ON YOU 2',
            'Brief / Claude / kestrel · not committed · 2 files +14 −3 / 15:41 / answered your note',
            'Optimizer / Claude / kestrel-optimizer · measure-tokens / 15:40 / kestrel · not committed · 4 files +219 −1 in all / asks you to check its work',
            'TO REVIEW 1',
            'Design pages / a team · 4 units / kestrel · projects · 61 files +3.1k −240 / now / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
            'REVIEWED 1',
          ]);
        },
      );

      testWidgets(
        "when Code is clicked in its views and Optimizer's work then comes to stand to review, "
        "then midway Optimizer's row is gliding from where it stood to where it goes.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCode(tester);
          final from = tester.getTopLeft(workRow('Optimizer')).dy;

          backend.tellWork(Projects.kestrel.id, [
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
          await startOnKestrel(tester, backend);
          await openCode(tester);

          await tester.pump(const Duration(minutes: 2));
          await tester.pump();

          expect(
            workListed(tester)[3],
            'Design pages / a team · 4 units / kestrel · projects · 61 files +3.1k −240 / 15:42 / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
          );
        },
      );

      testWidgets(
        'when Code is clicked in its views and then a chat with no work gets a message, '
        "then Brief's row isn't built again.",
        (tester) async {
          await startOnKestrel(tester, backend);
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
          await startOnKestrel(tester, backend);
          await openCode(tester);

          backend.tellWork(Projects.kestrel.id, [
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
            'Design pages / a team · its units landed / kestrel · projects · no changes / now',
            'app-implementer-2 / Claude · ended / kestrel-app2 · app2 · no changes / Nov 17',
          ]);
        },
      );

      testWidgets('when kestrel-app2 is typed in its Find, '
          'then its Work holds app-implementer-2 alone, under Reviewed, open.', (
        tester,
      ) async {
        await startOnKestrel(tester, backend);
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
          'app-implementer-2 / Claude · ended / kestrel-app2 · app2 · no changes / Nov 17',
        ]);
      });

      testWidgets('when A110 is typed in its Find, '
          "then its Work holds Design pages' team's alone, under To review.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);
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
          'Design pages / a team · 4 units / kestrel · projects · 61 files +3.1k −240 / now / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
        ]);
      });

      testWidgets("when Design pages' row is clicked in Code, "
          "then its review stands given the window, in Code's panel.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);
        await openCode(tester);

        await tester.tap(workName('Design pages'));
        await letPageSettle(tester);

        final container = containerOf(tester);
        expect(
          (
            view: container.read(openPageProvider)?.$2,
            page: container.read(sidePanelProvider).code.review,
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
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(workName('Design pages'));
          await letPageSettle(tester);

          await tester.tap(inReview(find.byType(BackButtonGhost)));
          await letPageSettle(tester);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (
              page: panel.code.review,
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
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(workName('Design pages'));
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
          await startOnKestrel(tester, backend);
          await openCode(tester);

          await tester.tap(workRow('Brief'));
          await letPageSettle(tester);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (
              opened: backend.reviewsOpened.join(', '),
              page: panel.code.review,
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
    "Given kestrel with no work read yet, the server's reading of it going on, Projects open on kestrel's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = CodeWork.backend()
              ..tellWork(Projects.kestrel.id, const [], read: false),
      );

      testWidgets('when Code is clicked in its views, '
          'then its Work stands blank, with no Find and no row.', (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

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
          await startOnKestrel(tester, backend);
          await openCode(tester);

          backend.tellWork(Projects.kestrel.id, const []);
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
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, Code open on it on the desktop, "
    "when the rail shows Chats, then Projects again, the server holding kestrel's work, and Code is clicked, "
    'then its Work lists the rows it last told, before the server answers, on a watch of its own.',
    (tester) async {
      final held = Completer<void>();
      addTearDown(() {
        if (!held.isCompleted) held.complete();
      });
      final backend = CodeWork.backend();
      await startOnKestrel(tester, backend);
      await openCode(tester);

      await showView(tester, 'Chats');
      backend.workHeld = held.future;
      await showView(tester, 'Projects');
      await openCode(tester);

      expect(
        [
          workListed(tester),
          backend.watchedWork
              .where((each) => each == Projects.kestrel.id)
              .length,
        ],
        [
          [
            'WAITING ON YOU 1',
            'Optimizer / Claude / kestrel-optimizer · measure-tokens / 15:40 / kestrel · not committed · 4 files +219 −1 in all / asks you to check its work',
            'TO REVIEW 2',
            'Design pages / a team · 4 units / kestrel · projects · 61 files +3.1k −240 / now / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
            'Brief / Claude / kestrel · not committed · 2 files +14 −3 / 14:20',
            'REVIEWED 1',
          ],
          2,
        ],
      );
    },
  );

  group(
    "Given reduced motion, and kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, Projects open on kestrel's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() => backend = CodeWork.backend());

      testWidgets(
        "when Code is clicked in its views and Optimizer's work then comes to stand to review, "
        "then the frame that brings it has Optimizer's row under To review, after Design pages, where it stays, and nothing moves.",
        (tester) async {
          setReducedMotion(tester);
          await startOnKestrel(tester, backend);
          await openCode(tester);

          backend.tellWork(Projects.kestrel.id, [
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
          await startOnKestrel(tester, backend);
          await openCode(tester);
          double tall() => listExtentIn(tester, codeWork);
          final folded = tall();

          await tester.tap(
            find.descendant(
              of: codeWork,
              matching: find.byType(FoldingSection),
            ),
          );
          await tester.pump();
          final shown = (
            row: workRow('app-implementer-2').evaluate().length,
            grew: tall() > folded,
            height: tall(),
            moving: moving(tester),
          );
          await letPageSettle(tester);
          final settled = tall();

          expect(shown, (row: 1, grew: true, height: settled, moving: false));
        },
      );
    },
  );

  // The server's answer is held inside the tester's zone, where it can
  // come while the test runs.
  testWidgets(
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, a server slow to open Brief's review, and Projects open on kestrel's Overview on the desktop, "
    "when Brief's row and Design pages' row are clicked in Code before the server opens Brief's review, "
    "then Design pages' review, the later, stays in Code's panel once Brief's opens.",
    (tester) async {
      final opens = Completer<void>();
      final backend = CodeWork.backend()..reviewOpensWait.add(opens.future);
      await startOnKestrel(tester, backend);
      await openCode(tester);

      await tester.tap(workRow('Brief'));
      await tester.pump();
      await tester.tap(workName('Design pages'));
      await letPageSettle(tester);
      opens.complete();
      await letPageSettle(tester);

      expect(
        (
          opened: backend.reviewsOpened.join(', '),
          page: containerOf(tester).read(sidePanelProvider).code.review,
        ),
        (opened: '${CodeWork.brief.id}', page: CodeWork.teamWork.page),
      );
    },
  );

  // The server's answer is held inside the tester's zone, where it can
  // come while the test runs.
  testWidgets(
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, a server slow to open Brief's review, and Code open on it on the desktop, "
    "when Brief's row is clicked and 600 ms pass, "
    "then Code's panel holds Brief's face over \"Reading the review…\".",
    (tester) async {
      final opens = Completer<void>();
      addTearDown(() => opens.isCompleted ? null : opens.complete());
      final backend = CodeWork.backend()..reviewOpensWait.add(opens.future);
      await startOnKestrel(tester, backend);
      await openCode(tester);

      await tester.tap(workRow('Brief'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      final face = find.descendant(
        of: find.byType(SidePanelView),
        matching: find.byType(OnItsWayFace),
      );
      expect(
        (
          says: find
              .descendant(of: face, matching: find.text('Reading the review…'))
              .evaluate()
              .length,
          whose: agentsIn(tester, face).join(', '),
        ),
        (says: 1, whose: 'Brief'),
      );
    },
  );

  testWidgets(
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, with no review open, a server slow to refuse app-implementer-2's, and Code open on it on the desktop, Reviewed unfolded, "
    "when app-implementer-2's row is clicked and the server refuses its review, "
    "then Code's panel closes on nothing.",
    (tester) async {
      final opens = Completer<void>();
      addTearDown(() => opens.isCompleted ? null : opens.complete());
      final backend = CodeWork.backend()..reviewOpensWait.add(opens.future);
      await startOnKestrel(tester, backend);
      await openCode(tester);
      await tester.tap(
        find.descendant(of: codeWork, matching: find.byType(FoldingSection)),
      );
      await letPageSettle(tester);

      await tester.tap(workRow('app-implementer-2'));
      await tester.pump();
      opens.complete();
      await letPageSettle(tester);

      expect(containerOf(tester).read(sidePanelProvider).open, isFalse);
    },
  );

  testWidgets(
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, a server slow to open Brief's review, and Code open on it on the desktop, "
    "when Brief's row is clicked, its panel closed as the review is on its way, and the server opens it, "
    "then Code's panel stays closed.",
    (tester) async {
      final opens = Completer<void>();
      addTearDown(() => opens.isCompleted ? null : opens.complete());
      final backend = CodeWork.backend()..reviewOpensWait.add(opens.future);
      await startOnKestrel(tester, backend);
      await openCode(tester);
      await tester.tap(workRow('Brief'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 600));

      await tester.tap(findTip('Close the panel'));
      await letPageSettle(tester);
      opens.complete();
      await letPageSettle(tester);

      expect(containerOf(tester).read(sidePanelProvider).open, isFalse);
    },
  );

  // Each opening of a review is its own request, which lands in the panel
  // it was asked in, shown or not, while it's still that panel's (A132,
  // round 4's rule 1). The server's answers are held inside the tester's
  // zone, where they can come while the test runs.
  group(
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, a server slow to answer two openings of reviews, and Code open on it on the desktop,",
    () {
      testWidgets(
        "when Brief's row is clicked, its panel closed, the row clicked again, and the first answer comes before the second, "
        "then Brief's review stands in Code's panel.",
        (tester) async {
          final (:backend, :first, :second) = heldTwice();
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(workRow('Brief'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          await tester.tap(findTip('Close the panel'));
          await letPageSettle(tester);

          await tester.tap(workRow('Brief'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          first.complete();
          await letPageSettle(tester);
          second.complete();
          await letPageSettle(tester);

          expect(
            containerOf(tester).read(sidePanelProvider).reviewPageShown,
            CodeWork.briefReview,
          );
        },
      );

      testWidgets(
        "when Brief's row is clicked, its panel closed, the row clicked again, and the second answer comes before the first, "
        "then Brief's review stands in Code's panel.",
        (tester) async {
          final (:backend, :first, :second) = heldTwice();
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(workRow('Brief'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          await tester.tap(findTip('Close the panel'));
          await letPageSettle(tester);

          await tester.tap(workRow('Brief'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          second.complete();
          await letPageSettle(tester);
          first.complete();
          await letPageSettle(tester);

          expect(
            containerOf(tester).read(sidePanelProvider).reviewPageShown,
            CodeWork.briefReview,
          );
        },
      );

      testWidgets(
        "when Brief's row is clicked, its panel closed, the row clicked again, and the server refuses the first before it opens the second, "
        "then no toast says Brief has no review, and Brief's review stands in Code's panel.",
        (tester) async {
          final (:backend, :first, :second) = heldTwice();
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(workRow('Brief'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));
          await tester.tap(findTip('Close the panel'));
          await letPageSettle(tester);

          await tester.tap(workRow('Brief'));
          await tester.pump();
          first.completeError(
            const Refused('its branch has no commit beyond main yet'),
          );
          await letPageSettle(tester);
          second.complete();
          await letPageSettle(tester);

          expect(
            (
              toast: find.text('No review of Brief yet').evaluate().length,
              page: containerOf(tester).read(sidePanelProvider).reviewPageShown,
            ),
            (toast: 0, page: CodeWork.briefReview),
          );
        },
      );

      testWidgets(
        "when app-implementer-2's row is clicked under Reviewed, then Brief's, and the server refuses app-implementer-2's before it opens Brief's, "
        "then no toast says app-implementer-2 has no review, and Brief's review stands in Code's panel.",
        (tester) async {
          final (:backend, :first, :second) = heldTwice();
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(
            find.descendant(
              of: codeWork,
              matching: find.byType(FoldingSection),
            ),
          );
          await letPageSettle(tester);

          await tester.tap(workRow('app-implementer-2'));
          await tester.pump();
          await tester.tap(workRow('Brief'));
          await tester.pump();
          first.complete();
          await letPageSettle(tester);
          second.complete();
          await letPageSettle(tester);

          expect(
            (
              toast: find
                  .text('No review of app-implementer-2 yet')
                  .evaluate()
                  .length,
              page: containerOf(tester).read(sidePanelProvider).reviewPageShown,
            ),
            (toast: 0, page: CodeWork.briefReview),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's work: Optimizer's waiting on you, Design pages' team's and Brief's to review, and app-implementer-2's reviewed, a server slow to open Brief's review, and Code open on it on the desktop,",
    () {
      testWidgets(
        "when Brief's row is clicked, Escape docks its panel as the review is on its way, and the server opens it, "
        "then Brief's review stands in the panel, docked.",
        (tester) async {
          final (:backend, :opens) = heldOnce();
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(workRow('Brief'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          opens.complete();
          await letPageSettle(tester);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (page: panel.reviewPageShown, expanded: panel.expanded),
            (page: CodeWork.briefReview, expanded: false),
          );
        },
      );

      testWidgets(
        "when Brief's row is clicked, Design pages' review opens in its place as Brief's is on its way, and the server opens Brief's, "
        "then Design pages' review stays in Code's panel.",
        (tester) async {
          final (:backend, :opens) = heldOnce();
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(workRow('Brief'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));

          await openPageIn(tester, id: ReviewPage.id);
          opens.complete();
          await letPageSettle(tester);

          expect(
            containerOf(tester).read(sidePanelProvider).reviewPageShown,
            ReviewPage.id,
          );
        },
      );

      testWidgets(
        "when Brief's row is clicked, Escape docks its panel and Optimizer's chat is opened from Chats as its review is on its way, the server opens it, and Code is opened again from Projects, "
        "then Brief's review stands in Code's panel.",
        (tester) async {
          final (:backend, :opens) = heldOnce();
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await tester.tap(workRow('Brief'));
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));

          // The panel given the window covers the rail until it docks.
          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await letPageSettle(tester);
          await showView(tester, 'Chats');
          await tester.tap(railRowOf('Optimizer'));
          await letPageSettle(tester);
          opens.complete();
          await letPageSettle(tester);
          await showView(tester, 'Projects');
          await openCode(tester);

          expect(
            (
              page: containerOf(tester).read(sidePanelProvider).reviewPageShown,
              pane: find.byType(ReviewPane).evaluate().length,
            ),
            (page: CodeWork.briefReview, pane: 1),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's work: Design pages' review of PR #212, Pick a model from the list, closed as the PR merged, under Reviewed for your note on the picker's lines 42 to 43 in its thread, Projects open on kestrel's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            CodeWork.pullClosed(ReviewClose.merged, title: PullReview.title),
          ],
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            PullReview.closeAs(ReviewClose.merged),
          ]),
        ),
      );

      testWidgets(
        "when Code is clicked in its views and then Reviewed's heading, "
        "then the PR's row stands under Reviewed, saying merged under its title, with no count of changes and no dot.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCode(tester);

          await openReviewed(tester);

          expect(
            [workListed(tester), dotsOn(PullReview.title)],
            [
              [
                'REVIEWED 1',
                'Pick a model from the list / rocket-sled · picker / 15:10 / Design pages · merged',
              ],
              0,
            ],
          );
        },
      );

      testWidgets(
        "when Code is clicked in its views, then Reviewed's heading, then the PR's row, "
        "then the PR's review stands given the window, in Code's panel.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCode(tester);
          await openReviewed(tester);

          await tester.tap(workRow(PullReview.title));
          await letPageSettle(tester);

          final panel = containerOf(tester).read(sidePanelProvider);
          expect(
            (
              page: panel.code.review,
              expanded: panel.expanded,
              review: theReview.evaluate().length,
            ),
            (page: ReviewPage.id, expanded: true, review: 1),
          );
        },
      );
    },
  );

  group(
    "Given kestrel's work: Design pages' review of PR #212, Pick a model from the list, closed as the PR merged, under Reviewed for your note on the picker's lines 42 to 43 in its thread, which its agent answered since you last read it, Projects open on kestrel's Overview on the desktop,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = CodeWork.backend(
          work: [
            CodeWork.pullClosed(
              ReviewClose.merged,
              title: PullReview.title,
              waits: WorkWaits.answer,
            ),
          ],
          review: PullReview.closedReview(),
          view: ReviewPage.viewOf([
            ReviewPage.note,
            ReviewPage.reply,
            PullReview.closeAs(ReviewClose.merged),
          ]),
        ),
      );

      testWidgets(
        "when Code is clicked in its views and then Reviewed's heading, "
        "then the PR's row reads its title, merged, and that its agent answered your note, with the dot.",
        (tester) async {
          await startOnKestrel(tester, backend);
          await openCode(tester);

          await openReviewed(tester);

          expect(
            [workListed(tester), dotsOn(PullReview.title)],
            [
              [
                'REVIEWED 1',
                'Pick a model from the list / rocket-sled · picker / 15:10 / Design pages · merged · answered your note',
              ],
              1,
            ],
          );
        },
      );

      testWidgets('when it shows, '
          "then kestrel's Code counts the PR's review, which waits on you.", (
        tester,
      ) async {
        await startOnKestrel(tester, backend);

        expect(
          find
              .descendant(
                of: projectView('Code'),
                matching: find.byType(CountPill),
              )
              .evaluate()
              .map((pill) => (pill.widget as CountPill).count)
              .toList(),
          [1],
        );
      });

      testWidgets('when Design pages shows, '
          'then its Code door reads Code, 1 waits on you.', (tester) async {
        await startOnKestrel(tester, backend);

        await showChat(tester, CodeWork.designPages.id);

        expect(doorRead(tester, PanelKind.code).label, 'Code, 1 waits on you');
      });
    },
  );
  testWidgets(
    "Given kestrel's work, Design pages' team with 4 units in flight and 3 landed today, Projects open on kestrel's Overview on the desktop, "
    'when Code is clicked in its views, '
    "then Design pages' row says it's a team, with 4 units in flight and 3 landed today (S374).",
    (tester) async {
      final backend = CodeWork.backend(
        work: [
          CodeWork.implementer2Work,
          CodeWork.briefWork,
          CodeWork.optimizerWork,
          CodeWork.teamCounting(inFlight: 4, landedToday: 3),
        ],
      );
      await startOnKestrel(tester, backend);

      await openCode(tester);

      expect(workListed(tester).where((row) => row.startsWith('Design pages')), [
        'Design pages / a team · 4 units in flight, 3 landed today / kestrel · projects · 61 files +3.1k −240 / now / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
      ]);
    },
  );

  testWidgets(
    "Given kestrel's work, Design pages' team with 1 unit in flight and none landed today, Projects open on kestrel's Overview on the desktop, "
    'when Code is clicked in its views, '
    "then Design pages' row says it's a team, with 1 unit in flight alone (S374).",
    (tester) async {
      final backend = CodeWork.backend(
        work: [
          CodeWork.implementer2Work,
          CodeWork.briefWork,
          CodeWork.optimizerWork,
          CodeWork.teamCounting(inFlight: 1, landedToday: 0),
        ],
      );
      await startOnKestrel(tester, backend);

      await openCode(tester);

      expect(workListed(tester).where((row) => row.startsWith('Design pages')), [
        'Design pages / a team · 1 unit in flight / kestrel · projects · 61 files +3.1k −240 / now / A110  Cards / in review / S125  Roles / passed / S128  Clocks / fixing its findings / 1 more unit',
      ]);
    },
  );
}
