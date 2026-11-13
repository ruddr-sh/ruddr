import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/decision_panel.dart' show foldShown;
import '../support/decisions_view.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'page_questions_test.dart' show needOf;
import 'reopen_view_test.dart' show clickReopen;

// A chat's pages from its header (design page 9, The chat's pages;
// navigation.md, One door per kind and Every list in three groups): Pages,
// counting those waiting on you, the list it opens in the side panel, in
// Waiting on you, Answered and Settled, with its project's other pages
// folded after them, a pick and back; and back to the list from a page in
// the chat's panel however it opened, by its back arrow or Pages (L60),
// and from a page in a project view's panel to its own chat's (L62).

/// What the list names: its groups' headings, its rows' first lines and
/// the row its project's other pages fold under.
List<String> headingsAndRows(WidgetTester tester) => [
  for (final text in pagesListed(tester))
    if (const {'WAITING ON YOU', 'ANSWERED', 'SETTLED'}.contains(text) ||
        text.endsWith('other pages') ||
        text.contains(' · v'))
      text,
];

/// The row herdr's other pages fold under, in the chat's list.
Finder get herdrsOtherPages =>
    find.descendant(of: pagesList, matching: find.text("herdr's other pages"));

void main() {
  group(
    "Given Design pages holding the decisions page, at v2 with P9 open, and Where things stand, opened after it, its v2 earlier, with two notes open, and Brief holding herdr's untitled Projects page,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = HerdrPages.backend();
        web = FakePageWeb();
      });

      testWidgets(
        'when Design pages shows, '
        'then its header has Pages, counting the decisions page, whose P9 waits on you, and not Where things stand, whose notes wait on its agent.',
        (tester) async {
          await startWithPage(tester, backend, web);

          expect(
            find.descendant(of: pagesButton, matching: find.text('Pages')),
            findsOneWidget,
          );
          expect(
            find.descendant(of: pagesButton, matching: find.text('1')),
            findsOneWidget,
          );
        },
      );

      testWidgets('when Triage, which holds no page, shows, '
          'then its header has no Pages.', (tester) async {
        await startWithPage(tester, backend, web);

        await showChat(tester, ChatState.triage.id);

        expect(pagesButton, findsNothing);
      });

      testWidgets(
        'when Pages is clicked, '
        "then the side panel's Pages lists the decisions page under Waiting on you, Where things stand under Answered, and herdr's other pages folded after them.",
        (tester) async {
          await startWithPage(tester, backend, web);

          await openPages(tester);

          expect(headingsAndRows(tester), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'ANSWERED',
            'Where things stand · v2 · 2 threads wait on Design pages',
            "herdr's other pages",
          ]);
          expect(panelNamed('Pages'), findsOneWidget);
        },
      );

      testWidgets(
        'when Pages is clicked, '
        "then the decisions page's row has its title, v2, its one question waiting on you, v2's time and its file.",
        (tester) async {
          await startWithPage(tester, backend, web);

          await openPages(tester);

          expect(pagesListed(tester).skip(2).take(3), [
            'Decisions page · v2 · 1 question',
            '14:20',
            PagesPage.file,
          ]);
        },
      );

      testWidgets(
        'when Pages is clicked, '
        "then Where things stand's row says its two open notes wait on Design pages, at its v2's time.",
        (tester) async {
          await startWithPage(tester, backend, web);

          await openPages(tester);

          expect(pagesListed(tester).skip(7).take(3), [
            'Where things stand · v2 · 2 threads wait on Design pages',
            '14:12',
            HerdrPages.state.file,
          ]);
        },
      );

      testWidgets('when Pages is clicked, '
          "then herdr's other pages fold under one row, which counts them.", (
        tester,
      ) async {
        await startWithPage(tester, backend, web);

        await openPages(tester);

        expect(pagesListed(tester).skip(10), ["herdr's other pages", '1']);
      });

      testWidgets(
        "when Pages is clicked and herdr's other pages opened, "
        "then the Projects page's row, with no title, has its topic, Brief, its chat, and opened yesterday.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);

          await tester.tap(herdrsOtherPages);
          await letPageSettle(tester);

          expect(pagesListed(tester).skip(10), [
            "herdr's other pages",
            '1',
            'Projects · v1 · Brief',
            'Yesterday',
            HerdrPages.projects.file,
          ]);
        },
      );

      testWidgets(
        "when Pages is clicked and herdr's other pages opened, "
        "then the Projects page's row opens in under their row, partly midway and whole by motion.md's limit.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);

          await tester.tap(herdrsOtherPages);
          await tester.pump();
          await tester.pump(midMotion);
          final row = find.text('Projects · v1 · Brief');
          final opening = foldShown(tester, row);
          await tester.pump(motionLimit - midMotion);
          final atLimit = foldShown(tester, row);
          await letPageSettle(tester);

          expect(opening, inExclusiveRange(0, atLimit));
          expect(atLimit, foldShown(tester, row));
        },
      );

      testWidgets("when Pages is clicked and herdr's other pages opened, "
          "then it lists no page of another project's.", (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        await tester.tap(herdrsOtherPages);
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: pagesList,
            matching: find.textContaining('Conflict resolution'),
          ),
          findsNothing,
        );
      });

      group('when Pages is clicked and Where things stand picked,', () {
        Future<void> pick(WidgetTester tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);
          await tester.tap(
            find.text(
              'Where things stand · v2 · 2 threads wait on Design pages',
            ),
          );
          await letPageSettle(tester);
        }

        testWidgets(
          "then Where things stand opens docked beside the chat, in the list's place.",
          (tester) async {
            await pick(tester);

            final pane = tester.widget<PagePane>(find.byType(PagePane));
            expect((pane.page, pane.expanded), (HerdrPages.state.id, false));
            expect(pagesList, findsNothing);
          },
        );

        testWidgets("then its bar has the back arrow to the chat's pages.", (
          tester,
        ) async {
          await pick(tester);

          expect(backToPages, findsOneWidget);
        });
      });

      group(
        'when Where things stand, picked from Pages, has its back arrow clicked,',
        () {
          Future<void> pickAndGoBack(WidgetTester tester) async {
            await startWithPage(tester, backend, web);
            await openPages(tester);
            await tester.tap(
              find.text(
                'Where things stand · v2 · 2 threads wait on Design pages',
              ),
            );
            await letPageSettle(tester);
            await tester.tap(backToPages);
          }

          testWidgets("then the chat's pages show again in the page's place.", (
            tester,
          ) async {
            await pickAndGoBack(tester);
            await letPageSettle(tester);

            expect(pagesList, findsOneWidget);
            expect(find.byType(PagePane), findsNothing);
          });

          testWidgets('then the list fades in within the motion limit.', (
            tester,
          ) async {
            await pickAndGoBack(tester);
            await tester.pump();
            await tester.pump(midMotion);
            final fading = opacityOf(tester, pagesList);
            await tester.pump(motionLimit - midMotion);

            expect(fading, inExclusiveRange(0, 1));
            expect(opacityOf(tester, pagesList), 1);
          });
        },
      );

      testWidgets(
        'when the decisions page opens from its card and its back arrow is clicked, '
        "then Design pages' list takes the page's place (L60).",
        (tester) async {
          await startWithPage(tester, backend, web);
          await tester.tap(find.widgetWithText(Button, 'Open page'));
          await letPageSettle(tester);

          await tester.tap(backToPages);
          await letPageSettle(tester);

          expect(headingsAndRows(tester).take(4), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'ANSWERED',
            'Where things stand · v2 · 2 threads wait on Design pages',
          ]);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      testWidgets(
        "when Triage shows, Design pages' row in Needs you is clicked, which opens the decisions page, and then its back arrow, "
        "then Design pages' list takes the page's place.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await showChat(tester, ChatState.triage.id);
          await tester.tap(needOf('Design pages · herdr'));
          await letPageSettle(tester);

          await tester.tap(backToPages);
          await letPageSettle(tester);

          expect(headingsAndRows(tester).take(4), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'ANSWERED',
            'Where things stand · v2 · 2 threads wait on Design pages',
          ]);
          expect(find.byType(PagePane), findsNothing);
        },
      );

      group(
        'when, in a full-HD window, the decisions page opens from its card, its threads beside it as the chat keeps its least, and Pages is clicked,',
        () {
          Future<void> openAndClickPages(WidgetTester tester) async {
            await startWithPage(tester, backend, web, size: wideWindow);
            await tester.tap(find.widgetWithText(Button, 'Open page'));
            await letPageSettle(tester);
            await tester.tap(pagesButton);
          }

          testWidgets("then Design pages' list takes the page's place.", (
            tester,
          ) async {
            await openAndClickPages(tester);
            await letPageSettle(tester);

            expect(headingsAndRows(tester).take(4), [
              'WAITING ON YOU',
              'Decisions page · v2 · 1 question',
              'ANSWERED',
              'Where things stand · v2 · 2 threads wait on Design pages',
            ]);
            expect(find.byType(PagePane), findsNothing);
          });

          testWidgets('then the list fades in within the motion limit.', (
            tester,
          ) async {
            await openAndClickPages(tester);
            await tester.pump();
            await tester.pump(midMotion);
            final fading = opacityOf(tester, pagesList);
            await tester.pump(motionLimit - midMotion);

            expect(fading, inExclusiveRange(0, 1));
            expect(opacityOf(tester, pagesList), 1);
          });
        },
      );

      group("and the decisions page's v2 line in Design pages' chat,", () {
        setUp(() {
          backend = HerdrPages.backend(
            lines: [
              PageLine(
                id: 'page:1:v2:0',
                at: PagesPage.v2Entry.at,
                page: PagesPage.id,
                entry: PagesPage.v2Entry,
              ),
            ],
          );
        });

        testWidgets("when the line is clicked and then the page's back arrow, "
            "then Design pages' list takes the page's place.", (tester) async {
          await startWithPage(tester, backend, web);
          await tester.tap(find.text('Decisions page v2'));
          await letPageSettle(tester);

          await tester.tap(backToPages);
          await letPageSettle(tester);

          expect(headingsAndRows(tester).take(4), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'ANSWERED',
            'Where things stand · v2 · 2 threads wait on Design pages',
          ]);
          expect(find.byType(PagePane), findsNothing);
        });
      });

      group('in a desktop window with another build installed,', () {
        late FakeInstall install;

        setUp(() {
          install = FakeInstall(build: 'b2');
        });

        testWidgets(
          "when the decisions page opens from its card, Reopen is clicked, the app it starts comes up and the page's back arrow is clicked, "
          "then Design pages' list takes the page's place.",
          (tester) async {
            await startWithPage(
              tester,
              backend,
              web,
              frame: FakeFrame(),
              overrides: runningBuild('b1', install: install),
            );
            await tester.tap(find.widgetWithText(Button, 'Open page'));
            await letPageSettle(tester);
            final args = await clickReopen(tester, install);
            await startReopened(
              tester,
              args,
              backend: backend,
              frame: FakeFrame(),
              web: FakePageWeb(),
            );

            await tester.tap(backToPages);
            await letPageSettle(tester);

            expect(headingsAndRows(tester).take(4), [
              'WAITING ON YOU',
              'Decisions page · v2 · 1 question',
              'ANSWERED',
              'Where things stand · v2 · 2 threads wait on Design pages',
            ]);
            expect(find.byType(PagePane), findsNothing);
          },
        );
      });

      testWidgets(
        "when herdr's Decisions view shows, P9's row is clicked and then the decisions page's back arrow, "
        "then Design pages' list takes the page's place, the panel's head naming herdr · Design pages (L62).",
        (tester) async {
          await startWithPage(tester, backend, web);
          await showProject(
            tester,
            Projects.herdr.id,
            page: ProjectPage.decisions,
          );
          await tester.tap(inView(find.text('Decisions page P9')));
          await letPageSettle(tester);

          await tester.tap(backToPages);
          await letPageSettle(tester);

          expect(headingsAndRows(tester).take(4), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'ANSWERED',
            'Where things stand · v2 · 2 threads wait on Design pages',
          ]);
          expect(find.byType(PagePane), findsNothing);
          expect(
            find.descendant(
              of: find.byType(SidePanelView),
              matching: find.text('herdr · Design pages'),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the decisions page is open, picked from Pages, and Pages is clicked again, '
        "then the list takes the page's place.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);
          await tester.tap(find.text('Decisions page · v2 · 1 question'));
          await letPageSettle(tester);

          await openPages(tester);

          expect(pagesList, findsOneWidget);
          expect(find.byType(PagePane), findsNothing);
        },
      );
    },
  );

  testWidgets(
    "Given Where things stand picked from Design pages' Pages, and reduced motion, "
    'when its back arrow is clicked, '
    'then the list shows whole at once.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, HerdrPages.backend(), FakePageWeb());
      await openPages(tester);
      await tester.tap(
        find.text('Where things stand · v2 · 2 threads wait on Design pages'),
      );
      await letPageSettle(tester);

      await tester.tap(backToPages);
      await tester.pump();

      expect(opacityOf(tester, pagesList), 1);
    },
  );

  group(
    "Given Design pages holding the decisions page at v2, P9 waiting on you on it, and Where things stand, opened after it, its v2 earlier, its agent's reply the last word in your n1,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = HerdrPages.backend(stateThread: HerdrPages.stateReplied);
      });

      testWidgets(
        'when Pages is clicked, '
        "then Waiting on you lists both, the latest version first, Where things stand's row saying its thread waits on you.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await openPages(tester);

          expect(headingsAndRows(tester), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'Where things stand · v2 · 1 thread',
            "herdr's other pages",
          ]);
        },
      );

      testWidgets('when Design pages shows, '
          'then its Pages counts both pages, waiting on you.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        expect(
          find.descendant(of: pagesButton, matching: find.text('2')),
          findsOneWidget,
        );
      });
    },
  );

  testWidgets(
    "Given Design pages' Pages listed, the decisions page under Waiting on you and Where things stand under Answered, "
    "when its agent's reply comes in Where things stand's n1, "
    "then its row glides up into Waiting on you, under the decisions page, on its way midway and there by motion.md's limit.",
    (tester) async {
      final backend = HerdrPages.backend();
      await startWithPage(tester, backend, FakePageWeb());
      await openPages(tester);
      final from = tester
          .getTopLeft(
            find.text(
              'Where things stand · v2 · 2 threads wait on Design pages',
            ),
          )
          .dy;

      backend.tellPage(HerdrPages.state.id, HerdrPages.stateReplied);
      await deliver(tester);
      await tester.pump(midMotion);
      final row = find.text('Where things stand · v2 · 1 thread');
      final midway = tester.getTopLeft(row).dy;
      await tester.pump(motionLimit - midMotion);
      final atLimit = tester.getTopLeft(row).dy;
      await letPageSettle(tester);

      expect(midway, inExclusiveRange(atLimit, from));
      expect(atLimit, tester.getTopLeft(row).dy);
    },
  );

  testWidgets(
    "Given Design pages' Pages listed, Where things stand under Answered, and reduced motion, "
    "when its agent's reply comes in Where things stand's n1, "
    'then one frame takes its row into Waiting on you, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      final backend = HerdrPages.backend();
      await startWithPage(tester, backend, FakePageWeb());
      await openPages(tester);

      backend.tellPage(HerdrPages.state.id, HerdrPages.stateReplied);
      await deliver(tester);
      await tester.pump();

      expect(headingsAndRows(tester), [
        'WAITING ON YOU',
        'Decisions page · v2 · 1 question',
        'Where things stand · v2 · 1 thread',
        "herdr's other pages",
      ]);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    "Given Design pages' Pages listed, herdr's other pages folded, and reduced motion, "
    "when herdr's other pages is clicked, "
    "then one frame shows the Projects page's row, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, HerdrPages.backend(), FakePageWeb());
      await openPages(tester);

      await tester.tap(herdrsOtherPages);
      await tester.pump();

      expect(
        (
          find.text('Projects · v1 · Brief').evaluate().length,
          tester.hasRunningAnimations,
        ),
        (1, false),
      );
    },
  );

  testWidgets(
    "Given Design pages holding the decisions page going together, P9 waiting on you on it, its agent's reply the last word in your n1, and n4 and your write in it waiting to be sent, "
    'when Pages is clicked, '
    'then its row says its question, its two notes to send and its thread, in that order.',
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together.copyWith(sentUpTo: 2, watchedUpTo: 2),
        view: AgentPageView(
          page: PagesPage.id,
          version: 1,
          file: PagesPage.file,
          thread: [
            PagesPage.note,
            PagesPage.reply,
            PagesPage.n4,
            PagesPage.n4More,
          ],
        ),
        questions: [PagesPage.p9],
      );
      await startWithPage(tester, backend, FakePageWeb());

      await openPages(tester);

      expect(headingsAndRows(tester), [
        'WAITING ON YOU',
        'Decisions page · v1 · 1 question · 2 notes to send · 1 thread',
      ]);
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, your note on it open, with no reply, and P9 on it answered, waiting on Design pages, '
    'when Pages is clicked, '
    'then Answered holds its row, which says its question and its thread wait on Design pages.',
    (tester) async {
      final backend = PagesPage.backend(
        view: PagesPage.v1,
        questions: [PagesPage.p9.copyWith(waitsOn: () => WaitsOn.agent)],
      );
      await startWithPage(tester, backend, FakePageWeb());

      await openPages(tester);

      expect(headingsAndRows(tester), [
        'ANSWERED',
        'Decisions page · v1 · 1 question and 1 thread wait on Design pages',
      ]);
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, nothing open on it, '
    'when Pages is clicked, '
    'then Settled holds its row, which says its version alone.',
    (tester) async {
      await startWithPage(tester, PagesPage.backend(), FakePageWeb());

      await openPages(tester);

      expect(headingsAndRows(tester), ['SETTLED', 'Decisions page · v1']);
    },
  );
}
