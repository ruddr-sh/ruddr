import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'chat_links_test.dart' show artifacts, links, shown;
import 'chat_pages_test.dart' show headingsAndRows;
import 'pages_styles_test.dart' show tileOf;
import '../support/keys.dart' show findTip;

// Find a page (pages.md, *Find a page*; shell.md, *One Find*; L155): the
// one Find, at the top of a chat's Pages and of a project's. As you type,
// in each style, the pages and artifacts whose title, file or why line hold
// your words stay in their groups, and so do the live pages and links
// whose title or address do, with how many; a group with none left folds
// away, the folds open while it looks, the project's other pages too, and
// × or Escape clears it, the list as it was.

/// Where you type what Pages' Find looks for.
Finder get findField => find.descendant(
  of: find.byType(PagesFind),
  matching: find.byType(EditableText),
);

/// What [finder] finds in Pages' Find.
Finder inFind(Finder finder) =>
    find.descendant(of: find.byType(PagesFind), matching: finder);

/// Types [text] in Pages' Find, and waits out what it moves.
Future<void> typeInFind(WidgetTester tester, String text) async {
  await tester.enterText(findField, text);
  await letPageSettle(tester);
}

/// The row of Where things stand in the list of pages.
Finder get stateRow => find.descendant(
  of: pagesList,
  matching: find.text(
    'Where things stand · v2 · 2 threads wait on Design pages',
  ),
);

/// Whether the list of pages shows a row or a tile whose words hold
/// [title], in any style.
bool listsPage(WidgetTester tester, AgentPage page) => find
    .descendant(of: pagesList, matching: find.textContaining(page.titleLabel))
    .evaluate()
    .isNotEmpty;

void main() {
  group(
    "Given Design pages holding the decisions page, at v2 with P9 open, and Where things stand, its notes waiting on its agent, and Brief holding kestrel's untitled Projects page, Design pages' Pages open on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend();
      });

      testWidgets('when Pages opens, '
          'then Find a page stands over the list.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());

        await openPages(tester);

        expect(inFind(find.text('Find a page')), findsOneWidget);
        expect(
          tester.getRect(find.byType(PagesFind)).bottom,
          lessThanOrEqualTo(tester.getRect(pagesList).top),
        );
      });

      testWidgets('when you type STAND in Find, '
          'then only Where things stand shows, under Answered, and 1 found.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await typeInFind(tester, 'STAND');

        expect(headingsAndRows(tester), [
          'ANSWERED',
          'Where things stand · v2 · 2 threads wait on Design pages',
        ]);
        expect(inFind(find.text('1 found')), findsOneWidget);
      });

      testWidgets('when you type state/index in Find, '
          'then only Where things stand shows, by its file.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await typeInFind(tester, 'state/index');

        expect(headingsAndRows(tester), [
          'ANSWERED',
          'Where things stand · v2 · 2 threads wait on Design pages',
        ]);
      });

      testWidgets('when you type 1 question in Find, '
          'then only the decisions page shows, by its why line.', (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await typeInFind(tester, '1 question');

        expect(headingsAndRows(tester), [
          'WAITING ON YOU',
          'Decisions page · v2 · 1 question',
        ]);
      });

      testWidgets('when you type design/projects in Find, '
          "then kestrel's other pages show open on Brief's Projects page.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await typeInFind(tester, 'design/projects');

        expect(headingsAndRows(tester), [
          "kestrel's other pages",
          'Projects · v1',
        ]);
      });

      testWidgets('when you type STAND in Find and click its ×, '
          "then the list shows as it was, kestrel's other pages folded.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await typeInFind(tester, 'STAND');
        await tester.tap(inFind(findTip('Clear')));
        await letPageSettle(tester);

        expect(headingsAndRows(tester), [
          'WAITING ON YOU',
          'Decisions page · v2 · 1 question',
          'ANSWERED',
          'Where things stand · v2 · 2 threads wait on Design pages',
          "kestrel's other pages",
        ]);
      });

      testWidgets('when you type STAND in Find and press Escape, '
          "then the list shows as it was, kestrel's other pages folded.", (
        tester,
      ) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await typeInFind(tester, 'STAND');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await letPageSettle(tester);

        expect(headingsAndRows(tester), [
          'WAITING ON YOU',
          'Decisions page · v2 · 1 question',
          'ANSWERED',
          'Where things stand · v2 · 2 threads wait on Design pages',
          "kestrel's other pages",
        ]);
      });

      testWidgets(
        'when you type STAND in Find, '
        "then Where things stand glides up as the rows over it fold away, on its way midway and there by motion.md's limit.",
        (tester) async {
          await startWithPage(tester, backend, FakePageWeb());
          await openPages(tester);
          final from = tester.getTopLeft(stateRow).dy;

          await tester.enterText(findField, 'STAND');
          await tester.pump();
          await tester.pump(midMotion);
          final midway = tester.getTopLeft(stateRow).dy;
          await tester.pump(motionLimit - midMotion);
          final atLimit = tester.getTopLeft(stateRow).dy;
          await letPageSettle(tester);

          expect(midway, inExclusiveRange(atLimit, from));
          expect(atLimit, tester.getTopLeft(stateRow).dy);
        },
      );
    },
  );

  testWidgets(
    "Given Design pages holding the decisions page and Where things stand, Design pages' Pages open on the desktop, the system asking for no animations, "
    'when you type STAND in Find, '
    'then one frame after, only Where things stand shows, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await openPages(tester);

      await tester.enterText(findField, 'STAND');
      await tester.pump();

      expect(headingsAndRows(tester), [
        'ANSWERED',
        'Where things stand · v2 · 2 threads wait on Design pages',
      ]);
      expect(moving(tester), isFalse);
    },
  );

  group(
    "Given Design pages holding the decisions page and Where things stand, Brief kestrel's Projects page, the server keeping the pictured rows as the desktop's style,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend();
        backend.pagesStyles[false] = PagesStyle.pictures;
      });

      testWidgets('when you open Pages and type STAND in Find, '
          'then only Where things stand shows.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await typeInFind(tester, 'STAND');

        expect(
          [
            for (final page in [
              KestrelPages.decisions,
              KestrelPages.state,
              KestrelPages.projects,
            ])
              listsPage(tester, page),
          ],
          [false, true, false],
        );
      });
    },
  );

  group(
    "Given Design pages holding the decisions page and Where things stand, Brief kestrel's Projects page, the server keeping the gallery as the desktop's style,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = KestrelPages.backend();
        backend.pagesStyles[false] = PagesStyle.gallery;
      });

      testWidgets('when you open Pages and type STAND in Find, '
          'then only Where things stand\'s tile shows.', (tester) async {
        await startWithPage(tester, backend, FakePageWeb());
        await openPages(tester);

        await typeInFind(tester, 'STAND');

        expect(
          [
            for (final page in [
              KestrelPages.decisions,
              KestrelPages.state,
              KestrelPages.projects,
            ])
              tileOf(page).evaluate().isNotEmpty,
          ],
          [false, true, false],
        );
      });
    },
  );

  group(
    "Given Design pages' agent with seven artifacts published and seven links gone by, Design pages' Pages open on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = PagesPage.backend()
          ..chatLinks[PagesPage.chat.id] = ChatLinks(
            artifacts: artifacts,
            links: links,
          );
      });

      testWidgets(
        'when you type sync in Find, '
        'then the artifacts and links that hold it show in their groups, by title, file or address, and 5 found.',
        (tester) async {
          await startWithPage(tester, backend, siteWeb());
          await openPages(tester);

          await typeInFind(tester, 'sync');

          expect(shown(tester), [
            'ARTIFACTS 3',
            'Sync time by batch size · v3',
            'Where a sync spends its time · v1',
            'Sync errors by day · v1',
            'LINKS 2',
            'localhost:5173 · local',
            'github.com/acme/pebble_sync/pull/203',
          ]);
          expect(inFind(find.text('5 found')), findsOneWidget);
        },
      );

      testWidgets('when you type charts/ in Find, '
          'then all seven artifacts show, none folded under 2 more.', (
        tester,
      ) async {
        await startWithPage(tester, backend, siteWeb());
        await openPages(tester);

        await typeInFind(tester, 'charts/');

        expect(shown(tester), [
          'ARTIFACTS 7',
          for (final artifact in artifacts)
            '${artifact.title} · v${artifact.version}',
        ]);
      });
    },
  );

  testWidgets(
    "Given kestrel's Pages view, its pages the decisions page, Where things stand and Brief's Projects page, "
    'when you type brief in the header\'s Find, '
    'then only the Projects page shows, by the chat its why line names.',
    (tester) async {
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);
      await letPageSettle(tester);

      await typeInFind(tester, 'brief');

      expect(
        [
          for (final page in [
            KestrelPages.decisions,
            KestrelPages.state,
            KestrelPages.projects,
          ])
            listsPage(tester, page),
        ],
        [false, false, true],
      );
    },
  );

  testWidgets(
    "Given Design pages holding the decisions page and Where things stand, Design pages' Pages open on the phone, "
    "when you type STAND in the app bar's Find, "
    'then only Where things stand shows.',
    (tester) async {
      await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await showChat(tester, PagesPage.chat.id);
      await goThrough(tester, PanelKind.pages);

      await typeInFind(tester, 'STAND');

      expect(
        [
          for (final page in [KestrelPages.decisions, KestrelPages.state])
            listsPage(tester, page),
        ],
        [false, true],
      );
    },
  );

  group(
    "Given Design pages' agent with seven artifacts published and seven links gone by, Design pages' Pages open, Find looking for sync,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startWithPage(
          tester,
          PagesPage.backend()
            ..chatLinks[PagesPage.chat.id] = ChatLinks(
              artifacts: artifacts,
              links: links,
            ),
          siteWeb(),
        );
        await openPages(tester);
        await typeInFind(tester, 'sync');

        expect(await captureWindow(tester, 'l155/panel.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startWithPage(
          tester,
          PagesPage.backend()
            ..chatLinks[PagesPage.chat.id] = ChatLinks(
              artifacts: artifacts,
              links: links,
            ),
          siteWeb(),
        );
        await openPages(tester);
        await typeInFind(tester, 'sync');

        expect(await captureWindow(tester, 'l155/panel.dark'), desktopDrawing);
      });
    },
  );

  group("Given kestrel's Pages view, Find looking for state,", () {
    testWidgets('when it is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);
      await letPageSettle(tester);
      await typeInFind(tester, 'state');

      expect(await captureWindow(tester, 'l155/project.light'), desktopDrawing);
    });

    testWidgets('when it is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithPage(tester, KestrelPages.backend(), FakePageWeb());
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);
      await letPageSettle(tester);
      await typeInFind(tester, 'state');

      expect(await captureWindow(tester, 'l155/project.dark'), desktopDrawing);
    });
  });

  group(
    "Given Design pages' Pages open on the phone, Find looking for stand,",
    () {
      testWidgets('when it is captured in the light theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
        await goThrough(tester, PanelKind.pages);
        await typeInFind(tester, 'stand');
        await settle(tester);

        expect(await captureWindow(tester, 'l155/phone.light'), phoneDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          "then the capture is the phone's drawing's size.", (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
        await showChat(tester, PagesPage.chat.id);
        await goThrough(tester, PanelKind.pages);
        await typeInFind(tester, 'stand');
        await settle(tester);

        expect(await captureWindow(tester, 'l155/phone.dark'), phoneDrawing);
      });
    },
  );
}
