import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_model.dart'
    show ChatPageChanged, ChatPageState;
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/bar_panel.dart' show PanelBack;
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/side_panel.dart';
import 'package:ruddr_flutter/src/shell/web_page_pane.dart' show LiveHead;
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart' show DecisionsPage;
import '../support/decision_panel.dart' show foldShown;
import '../support/decisions_view.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'page_margin_test.dart' show n4Card;
import 'page_one_margin_test.dart' show marginBackend, marginWeb;
import 'page_resolve_note_test.dart' show resolveOf;
import 'reopen_view_test.dart' show clickReopen;
import 'up_one_level_test.dart' show pressEscape;

// A chat's pages from its header (design page 9, The chat's pages;
// navigation.md, One door per kind and Every list in three groups): Pages,
// counting those waiting on you, the list it opens in the side panel, in
// Waiting on you, Answered and Settled, with its project's other pages
// folded after them, a pick and back; and back to the list from a page in
// the chat's panel however it opened, by its back arrow or Pages (L60,
// L370),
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

/// The row kestrel's other pages fold under, in the chat's list.
Finder get kestrelsOtherPages => find.descendant(
  of: pagesList,
  matching: find.text("kestrel's other pages"),
);

void main() {
  readsSemantics();

  group(
    "Given Design pages holding the decisions page, at v2 with P9 open, and Where things stand, opened after it, its v2 earlier, with two notes open, and Brief holding kestrel's untitled Projects page,",
    () {
      late FakeBackend backend;
      late FakePageWeb web;

      setUp(() {
        backend = KestrelPages.backend();
        web = FakePageWeb();
      });

      testWidgets(
        'when Design pages shows, '
        'then its header has its Pages door, named in its tip, counting the decisions page, whose P9 waits on you, and not Where things stand, whose notes wait on its agent (newchat/p1 A).',
        (tester) async {
          await startWithPage(tester, backend, web);

          expect(doorTipOf(PanelKind.pages, 'Pages'), findsOneWidget);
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
        "then the side panel's Pages lists the decisions page under Waiting on you, Where things stand under Answered, and kestrel's other pages folded after them.",
        (tester) async {
          await startWithPage(tester, backend, web);

          await openPages(tester);

          expect(headingsAndRows(tester), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'ANSWERED',
            'Where things stand · v2 · 2 threads wait on Design pages',
            "kestrel's other pages",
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
            KestrelPages.state.file,
          ]);
        },
      );

      testWidgets('when Pages is clicked, '
          "then kestrel's other pages fold under one row, which counts them.", (
        tester,
      ) async {
        await startWithPage(tester, backend, web);

        await openPages(tester);

        expect(pagesListed(tester).skip(10), ["kestrel's other pages", '1']);
      });

      testWidgets(
        "when Pages is clicked and kestrel's other pages opened, "
        "then the Projects page's row comes under its chat's name, Brief, with no title, its topic, and opened yesterday.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);

          await tester.tap(kestrelsOtherPages);
          await letPageSettle(tester);

          expect(pagesListed(tester).skip(10), [
            "kestrel's other pages",
            '1',
            'Brief',
            '1',
            'Projects · v1',
            'Yesterday',
            KestrelPages.projects.file,
          ]);
        },
      );

      testWidgets(
        "when Pages is clicked and kestrel's other pages opened, "
        "then the Projects page's row opens in under their row, partly midway and whole by motion.md's limit.",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);

          await tester.tap(kestrelsOtherPages);
          await tester.pump();
          await tester.pump(midMotion);
          final row = find.text('Projects · v1');
          final opening = foldShown(tester, row);
          await tester.pump(motionLimit - midMotion);
          final atLimit = foldShown(tester, row);
          await letPageSettle(tester);

          expect(opening, inExclusiveRange(0, atLimit));
          expect(atLimit, foldShown(tester, row));
        },
      );

      testWidgets("when Pages is clicked and kestrel's other pages opened, "
          "then it lists no page of another project's.", (tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);

        await tester.tap(kestrelsOtherPages);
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
            expect((pane.page, pane.expanded), (KestrelPages.state.id, false));
            expect(pagesList, findsNothing);
          },
        );

        testWidgets(
          "then the panel's head starts with the panel's ‹, Back to Pages, before the page's title (L370).",
          (tester) async {
            await pick(tester);

            final back = find.descendant(
              of: find.byType(LiveHead),
              matching: find.byWidgetPredicate(
                (widget) =>
                    widget is PanelBack && widget.label == 'Back to Pages',
              ),
            );
            expect(
              tester.getRect(back).right <=
                  tester
                      .getRect(
                        find.descendant(
                          of: find.byType(LiveHead),
                          matching: find.byType(PageHeadTitle),
                        ),
                      )
                      .left,
              isTrue,
            );
          },
        );
      });

      group(
        "when Where things stand, picked from Pages, and then the chat's Pages door is clicked,",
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
            await tester.tap(pagesButton);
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
        "when Where things stand, picked from Pages, and then the head's ‹ Pages is clicked, "
        "then the chat's pages show again in the page's place (L370).",
        (tester) async {
          await startWithPage(tester, backend, web);
          await openPages(tester);
          await tester.tap(
            find.text(
              'Where things stand · v2 · 2 threads wait on Design pages',
            ),
          );
          await letPageSettle(tester);

          await tester.tap(inLiveHead(find.bySemanticsLabel('Back to Pages')));
          await letPageSettle(tester);

          expect(
            (
              pages: pagesList.evaluate().length,
              page: find.byType(PagePane).evaluate().length,
            ),
            (pages: 1, page: 0),
          );
        },
      );

      testWidgets(
        "when the decisions page opens from its card, at P9, and the chat's Pages door is clicked, "
        "then Design pages' list takes the page's place (L60).",
        (tester) async {
          await startWithPage(tester, backend, web);
          await tester.tap(find.widgetWithText(Button, 'Open page'));
          await letPageSettle(tester);

          await openPages(tester);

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
          backend = KestrelPages.backend(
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

        testWidgets("when the line is clicked and then the chat's Pages door, "
            "then Design pages' list takes the page's place.", (tester) async {
          await startWithPage(tester, backend, web);
          await tester.tap(find.text('Decisions page v2'));
          await letPageSettle(tester);

          await openPages(tester);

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
          "when the decisions page opens from its card, at P9, Reopen is clicked, the app it starts comes up and the chat's Pages door is clicked, "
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

            await openPages(tester);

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
        "when kestrel's Decisions view shows, P9's row is clicked and then Escape is pressed past the margin to the page, and once more, "
        "then Design pages' list takes the page's place, the panel's head naming kestrel · Design pages (L62).",
        (tester) async {
          await startWithPage(tester, backend, web);
          await showProject(
            tester,
            Projects.kestrel.id,
            page: ProjectPage.decisions,
          );
          await tester.tap(inView(find.text(PagesPage.p9Question)));
          await letPageSettle(tester);

          await pressEscape(tester);
          await pressEscape(tester);
          await pressEscape(tester);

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
              matching: find.text('kestrel · Design pages'),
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
    "when the chat's Pages door is clicked, "
    'then the list shows whole at once.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await openPages(tester);
      await tester.tap(
        find.text('Where things stand · v2 · 2 threads wait on Design pages'),
      );
      await letPageSettle(tester);

      await tester.tap(pagesButton);
      await tester.pump();

      expect(opacityOf(tester, pagesList), 1);
    },
  );

  group(
    "Given Design pages holding the decisions page at v2, P9 waiting on you on it, and Where things stand, opened after it, its v2 earlier, its agent's reply the last word in your n1,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend(stateThread: KestrelPages.stateReplied);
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
            "kestrel's other pages",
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
      final backend = KestrelPages.backend();
      await startWithPage(tester, backend, FakePageWeb());
      await openPages(tester);
      final from = tester
          .getTopLeft(
            find.text(
              'Where things stand · v2 · 2 threads wait on Design pages',
            ),
          )
          .dy;

      backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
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
      final backend = KestrelPages.backend();
      await startWithPage(tester, backend, FakePageWeb());
      await openPages(tester);

      backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
      await deliver(tester);
      await tester.pump();

      expect(headingsAndRows(tester), [
        'WAITING ON YOU',
        'Decisions page · v2 · 1 question',
        'Where things stand · v2 · 1 thread',
        "kestrel's other pages",
      ]);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    "Given Design pages' Pages listed, kestrel's other pages folded, and reduced motion, "
    "when kestrel's other pages is clicked, "
    "then one frame shows the Projects page's row, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await openPages(tester);

      await tester.tap(kestrelsOtherPages);
      await tester.pump();

      expect(
        (
          find.text('Projects · v1').evaluate().length,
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

  // The list and the head's count come from the chat's model alone, whole
  // in their first frame, with no page's own view read (A138).
  group(
    "Given Design pages holding the decisions page, at v2 with P9 open, and Where things stand, opened after it, its v2 earlier, with two notes open, its agent's reply the last word in the first, a server slow to read each page's own view, Design pages' Pages open, and Triage shown since,",
    () {
      late FakeBackend backend;

      setUp(() {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend = KestrelPages.backend(stateThread: KestrelPages.stateReplied)
          ..pageViewHeld = held.future;
      });

      testWidgets(
        'when Design pages is opened again, '
        'then its Pages list stands in its first frame with the decisions page and Where things stand under Waiting on you.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          await showChat(tester, ChatState.triage.id);

          openChat(tester, PagesPage.chat.id);
          await tester.pump();

          expect(headingsAndRows(tester), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'Where things stand · v2 · 1 thread',
            "kestrel's other pages",
          ]);
        },
      );

      testWidgets('when Design pages is opened again, '
          "then its header's Pages counts both pages in its first frame.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);
        await showChat(tester, ChatState.triage.id);

        openChat(tester, PagesPage.chat.id);
        await tester.pump();

        expect(
          find.descendant(of: pagesButton, matching: find.text('2')),
          findsOneWidget,
        );
      });

      testWidgets('when Design pages is opened again, '
          "then no page's own view has been read.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);
        await showChat(tester, ChatState.triage.id);

        openChat(tester, PagesPage.chat.id);
        await tester.pump();

        expect(backend.watchedPages, isEmpty);
      });
    },
  );

  group(
    "Given Design pages holding the decisions page, at v2 with P9 open, and Where things stand, opened after it, its v2 earlier, with two notes open, a server slow to read each page's own view, and Design pages' Pages open,",
    () {
      late FakeBackend backend;

      setUp(() {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend = KestrelPages.backend()..pageViewHeld = held.future;
      });

      testWidgets(
        "when Where things stand's agent replies in your first note, "
        'then Where things stand moves to Waiting on you, after the decisions page.',
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);

          backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
          await deliver(tester);
          await letPageSettle(tester);

          expect(headingsAndRows(tester), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'Where things stand · v2 · 1 thread',
            "kestrel's other pages",
          ]);
        },
      );

      testWidgets("when Where things stand's agent replies in your first note, "
          'then its row moves from where it was drawn to another place.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);
        final row = find.descendant(
          of: pagesList,
          matching: find.text(KestrelPages.state.file),
        );
        final from = tester.getTopLeft(row);

        backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
        await deliver(tester);
        final started = tester.getTopLeft(row);
        await letPageSettle(tester);
        final settled = tester.getTopLeft(row);

        expect(
          (started: started, moved: settled != from),
          (started: from, moved: true),
        );
      });

      testWidgets("when Where things stand's agent replies in your first note, "
          "then no page's own view has been read.", (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        backend.tellPage(KestrelPages.state.id, KestrelPages.stateReplied);
        await deliver(tester);
        await letPageSettle(tester);

        expect(backend.watchedPages, isEmpty);
      });
    },
  );

  group(
    "Given Design pages holding the decisions page, at v2 with P9 open, and Where things stand, opened after it, its v2 earlier, with two notes open, and a server slow to list the pages' rows,",
    () {
      late FakeBackend backend;

      setUp(() {
        final held = Completer<void>();
        addTearDown(() => held.isCompleted ? null : held.complete());
        backend = KestrelPages.backend()..pagesHeld = held.future;
      });

      testWidgets(
        'when Pages is clicked and 600 ms pass, '
        "then the side panel's Pages lists the decisions page under Waiting on you and Where things stand under Answered, from the chat's model, and kestrel's other pages after them, from its kept list.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());

          await tester.tap(pagesButton);
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 600));

          expect(headingsAndRows(tester), [
            'WAITING ON YOU',
            'Decisions page · v2 · 1 question',
            'ANSWERED',
            'Where things stand · v2 · 2 threads wait on Design pages',
            "kestrel's other pages",
          ]);
        },
      );
    },
  );

  // An archived chat's model is read once as it opens, and the stream
  // keeps it no longer: its list reads what stands now (A138).
  testWidgets(
    "Given Design pages, archived, open with the decisions page at v1, P9 and P10 open, and n4 its agent's reply its last word, "
    "when n4 is resolved from its card, Collapse clicked and the chat's Pages door, "
    'then the decisions page waits on you for its two questions alone.',
    (tester) async {
      final backend = marginBackend()
        ..chats = [
          for (final chat in DecisionsPage.chats)
            chat.id == PagesPage.chat.id
                ? chat.copyWith(archivedAt: DateTime(2026, 11, 6, 9))
                : chat,
        ];
      await startWithPage(tester, backend, marginWeb());
      await openPageExpanded(tester);
      await openThreads(tester);

      await tester.tap(n4Card);
      await letPageSettle(tester);
      await tester.tap(resolveOf(n4Card));
      await letPageSettle(tester);
      await tester.tap(
        find.descendant(
          of: find.byType(SidePanelView),
          matching: find.bySemanticsLabel('Collapse'),
        ),
      );
      await letPageSettle(tester);
      await openPages(tester);

      expect(headingsAndRows(tester), [
        'WAITING ON YOU',
        'Decisions page · v1 · 2 questions',
      ]);
    },
  );

  // A page is resolved once, for every list that shows it: as the live
  // model of the chat it names has it, else a live model whose turn holds
  // it (A138's round 4).
  testWidgets(
    "Given Design pages holding the decisions page, Brief holding Where things stand and its Projects page, and the Projects page moving to Design pages, whose model has it as its own while Brief's and the server's list still have it as Brief's, "
    "when Design pages' Pages is opened and kestrel's other pages opened, "
    'then the Projects page is listed once.',
    (tester) async {
      final backend = KestrelPages.backend()
        ..agentPages = [
          KestrelPages.decisions,
          KestrelPages.state.copyWith(chat: DecisionsPage.brief.id),
          KestrelPages.projects,
          KestrelPages.offline,
        ];
      await startWithPage(tester, backend, FakePageWeb());
      backend.tellModels(
        ChatPageChanged(
          PagesPage.chat.id,
          ChatPageState(
            KestrelPages.projects.copyWith(chat: PagesPage.chat.id),
            view: KestrelPages.projectsView,
          ),
        ),
      );
      await letPageSettle(tester);

      await openPages(tester);
      await tester.tap(kestrelsOtherPages);
      await letPageSettle(tester);

      expect(
        pagesListed(tester).where((text) => text == 'Projects · v1').length,
        1,
      );
    },
  );

  testWidgets(
    "Given the decisions page, at v2 with P9 open, moved from Design pages to Brief, archived, its card still in Design pages' chat, and the decisions slow to come, "
    "when Design pages' Pages is opened and kestrel's other pages opened, "
    "then the decisions page is listed under Brief as Design pages' model has it, its question waiting on you.",
    (tester) async {
      final decisions = Completer<void>();
      addTearDown(() => decisions.isCompleted ? null : decisions.complete());
      final backend = KestrelPages.backend()
        ..chats = [
          for (final chat in DecisionsPage.chats)
            chat.id == DecisionsPage.brief.id
                ? chat.copyWith(archivedAt: DateTime(2026, 11, 6, 9))
                : chat,
        ]
        ..agentPages = [
          KestrelPages.decisions.copyWith(chat: DecisionsPage.brief.id),
          KestrelPages.state,
          KestrelPages.projects,
          KestrelPages.offline,
        ]
        ..decisionsHeld = decisions.future;
      await startWithPage(tester, backend, FakePageWeb());

      await openPages(tester);
      await tester.tap(kestrelsOtherPages);
      await letPageSettle(tester);

      expect(
        pagesListed(
          tester,
        ).skip(pagesListed(tester).indexOf("kestrel's other pages")),
        containsAllInOrder([
          "kestrel's other pages",
          'Brief',
          'Decisions page · v2 · 1 question',
        ]),
      );
    },
  );

  testWidgets(
    "Given Design pages holding the decisions page, at v2 with P9 open, the newest waiting on you there, and Where things stand, opened after it, its v2 earlier, with two notes open, "
    "when Triage shows, P9 is clicked in the card beside Design pages' row, which opens the decisions page at P9, and then the chat's Pages door is clicked, "
    "then Design pages' list takes the page's place.",
    (tester) async {
      await startWithPage(
        tester,
        KestrelPages.backend(
          p9: PagesPage.p9.copyWith(openedAt: DateTime(2026, 11, 6, 14, 40)),
        ),
        FakePageWeb(),
      );
      await showChat(tester, ChatState.triage.id);
      await restOnRow(tester, 'Design pages');
      await tester.tap(inRowsCard(find.text(PagesPage.p9Question)));
      await letPageSettle(tester);

      await openPages(tester);

      expect(headingsAndRows(tester).take(4), [
        'WAITING ON YOU',
        'Decisions page · v2 · 1 question',
        'ANSWERED',
        'Where things stand · v2 · 2 threads wait on Design pages',
      ]);
      expect(find.byType(PagePane), findsNothing);
    },
  );
}
