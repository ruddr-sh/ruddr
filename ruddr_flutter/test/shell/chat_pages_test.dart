import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';

// A chat's pages from its header (design page 9, The chat's pages): Pages,
// with how many, the list it opens in the side panel, a pick and back.

/// What the list names: its parts' headings and its rows' first lines.
List<String> headingsAndRows(WidgetTester tester) => [
  for (final text in pagesListed(tester))
    if (text.endsWith('PAGES') || text.contains(' · v')) text,
];

void main() {
  group('Given Design pages holding the decisions page, at v2 with P9 open, '
      'and Where things stand, opened after it, its v2 earlier, with two notes '
      "open, and Brief holding herdr's untitled Projects page,", () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = HerdrPages.backend();
      web = FakePageWeb();
    });

    testWidgets('when Design pages shows, '
        'then its header has Pages, counting its two pages.', (tester) async {
      await startWithPage(tester, backend, web);

      expect(
        find.descendant(of: pagesButton, matching: find.text('Pages')),
        findsOneWidget,
      );
      expect(
        find.descendant(of: pagesButton, matching: find.text('2')),
        findsOneWidget,
      );
    });

    testWidgets('when Triage, which holds no page, shows, '
        'then its header has no Pages.', (tester) async {
      await startWithPage(tester, backend, web);

      await showChat(tester, ChatState.triage.id);

      expect(pagesButton, findsNothing);
    });

    testWidgets('when Pages is clicked, '
        "then the side panel's Artifacts lists This chat's pages, the latest "
        'version first: the decisions page, then Where things stand, though '
        "it opened later; then herdr's other pages.", (tester) async {
      await startWithPage(tester, backend, web);

      await openPages(tester);

      expect(headingsAndRows(tester), [
        "THIS CHAT'S PAGES",
        'Decisions page · v2 · 1 thread',
        'Where things stand · v2 · 2 threads',
        "HERDR'S OTHER PAGES",
        'Projects · v1 · Brief',
      ]);
      expect(find.text('Artifacts'), findsOneWidget);
    });

    testWidgets('when Pages is clicked, '
        "then the decisions page's row has its title, v2, P9 as its open "
        "thread, v2's time and its file.", (tester) async {
      await startWithPage(tester, backend, web);

      await openPages(tester);

      expect(pagesListed(tester).skip(2).take(3), [
        'Decisions page · v2 · 1 thread',
        '14:20',
        PagesPage.file,
      ]);
    });

    testWidgets('when Pages is clicked, '
        "then Where things stand's row counts its two open notes, at its "
        "v2's time.", (tester) async {
      await startWithPage(tester, backend, web);

      await openPages(tester);

      expect(pagesListed(tester).skip(5).take(3), [
        'Where things stand · v2 · 2 threads',
        '14:12',
        HerdrPages.state.file,
      ]);
    });

    testWidgets('when Pages is clicked, '
        "then the Projects page's row, with no title, has its topic, no "
        'threads and Brief, its chat, opened yesterday.', (tester) async {
      await startWithPage(tester, backend, web);

      await openPages(tester);

      expect(pagesListed(tester).skip(8), [
        "HERDR'S OTHER PAGES",
        '1',
        'Projects · v1 · Brief',
        'Yesterday',
        HerdrPages.projects.file,
      ]);
    });

    testWidgets('when Pages is clicked, '
        "then it lists no page of another project's.", (tester) async {
      await startWithPage(tester, backend, web);

      await openPages(tester);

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
        await tester.tap(find.text('Where things stand · v2 · 2 threads'));
        await letPageSettle(tester);
      }

      testWidgets('then Where things stand opens docked beside the chat, '
          'in the list\'s place.', (tester) async {
        await pick(tester);

        final pane = tester.widget<PagePane>(find.byType(PagePane));
        expect((pane.page, pane.expanded), (HerdrPages.state.id, false));
        expect(pagesList, findsNothing);
      });

      testWidgets("then its bar has the back arrow to the chat's pages.", (
        tester,
      ) async {
        await pick(tester);

        expect(backToPages, findsOneWidget);
      });
    });

    group('when Where things stand, picked from Pages, '
        'has its back arrow clicked,', () {
      Future<void> pickAndGoBack(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        await openPages(tester);
        await tester.tap(find.text('Where things stand · v2 · 2 threads'));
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
    });

    testWidgets('when the decisions page opens from its card, '
        'then its bar has no back arrow, as it has no list to go back to.', (
      tester,
    ) async {
      await startWithPage(tester, backend, web);

      await tester.tap(find.widgetWithText(Button, 'Open page'));
      await letPageSettle(tester);

      expect(find.byType(PagePane), findsOneWidget);
      expect(backToPages, findsNothing);
    });

    testWidgets(
      'when the decisions page is open from its card and Pages is clicked, '
      "then the list takes the page's place.",
      (tester) async {
        await startWithPage(tester, backend, web);
        await tester.tap(find.widgetWithText(Button, 'Open page'));
        await letPageSettle(tester);

        await openPages(tester);

        expect(pagesList, findsOneWidget);
        expect(find.byType(PagePane), findsNothing);
      },
    );
  });

  testWidgets(
    'Given Where things stand picked from Design pages\' Pages, and reduced '
    'motion, '
    'when its back arrow is clicked, '
    'then the list shows whole at once.',
    (tester) async {
      setReducedMotion(tester);
      await startWithPage(tester, HerdrPages.backend(), FakePageWeb());
      await openPages(tester);
      await tester.tap(find.text('Where things stand · v2 · 2 threads'));
      await letPageSettle(tester);

      await tester.tap(backToPages);
      await tester.pump();

      expect(opacityOf(tester, pagesList), 1);
    },
  );
}
