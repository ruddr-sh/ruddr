import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart';

import '../shell/chat_pages_test.dart' show headingsAndRows;
import '../shell/projects_rail_test.dart' show projectView;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import 'projects_test.dart' show screenTitle, viewNames;

// A project's Pages on the phone (L121; the owner, 2026-11-14: "Why don't I
// have a pages shortcut on the project (at least on mobile)?"): among the
// project's views on Home, a screen of its own over it, the chat's list of
// pages with the project as its scope, a pick opening the page full screen
// as from its chat's Pages.

void main() {
  group("Given Design pages holding the decisions page, P9 open on it, and Where things stand, its notes waiting on its agent, Brief holding kestrel's Projects page, and Retry fix holding pebble_sync's page, "
      'and Home in Projects on kestrel on the phone,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = KestrelPages.backend();
      web = FakePageWeb();
    });

    Future<void> showKestrel(WidgetTester tester) async {
      await startPhoneWithPage(tester, backend, web);
      await showProject(tester, Projects.kestrel.id, page: null);
    }

    testWidgets(
      'when it shows, '
      "then kestrel's views are Overview, Decisions, Pages, Notes, Code and Terminals.",
      (tester) async {
        await showKestrel(tester);

        expect(viewNames(tester), [
          'Overview',
          'Decisions',
          'Pages',
          'Notes',
          'Code',
          'Terminals',
        ]);
      },
    );

    testWidgets(
      'when you tap Pages, '
      "then kestrel's Pages opens as a screen, its app bar reading Pages over kestrel, with the style button.",
      (tester) async {
        await showKestrel(tester);

        await tester.tap(projectView('Pages'));
        await letPageSettle(tester);

        expect(screenTitle(tester), ('Pages', 'kestrel'));
        expect(
          find.descendant(
            of: find.byType(PhoneAppBar),
            matching: find.byType(PagesStyleButton),
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when you tap Pages, '
      "then its screen lists kestrel's pages in their groups, each naming its chat, and none of pebble_sync's.",
      (tester) async {
        await showKestrel(tester);

        await tester.tap(projectView('Pages'));
        await letPageSettle(tester);

        expect(
          find.descendant(of: find.byType(ProjectScreen), matching: pagesList),
          findsOneWidget,
        );
        expect(headingsAndRows(tester), [
          'WAITING ON YOU',
          'Decisions page · v2 · 1 question · Design pages',
          'ANSWERED',
          'Where things stand · v2 · 2 threads wait on Design pages · Design pages',
          'SETTLED',
          'Projects · v1 · Brief',
        ]);
      },
    );

    testWidgets("when you tap Pages and then Where things stand's row, "
        'then Where things stand opens full screen.', (tester) async {
      await showKestrel(tester);

      await tester.tap(projectView('Pages'));
      await letPageSettle(tester);
      await tester.tap(
        find.text(
          'Where things stand · v2 · 2 threads wait on Design pages · Design pages',
        ),
      );
      await letPageSettle(tester);

      expect(
        tester.widget<PageScreen>(find.byType(PageScreen)).page,
        KestrelPages.state.id,
      );
    });

    testWidgets(
      "when you tap Pages, then Where things stand's row, and then Android's Back twice, "
      "then the stack holds the page over kestrel's Pages, then kestrel's Pages, then Home, never a chat's Pages between.",
      (tester) async {
        await showKestrel(tester);
        await tester.tap(projectView('Pages'));
        await letPageSettle(tester);

        await tester.tap(
          find.text(
            'Where things stand · v2 · 2 threads wait on Design pages · Design pages',
          ),
        );
        await letPageSettle(tester);
        final opened = phoneStack(tester);
        await tester.binding.handlePopRoute();
        await letPageSettle(tester);
        final once = phoneStack(tester);
        await tester.binding.handlePopRoute();
        await letPageSettle(tester);
        final twice = phoneStack(tester);

        expect(
          [opened, once, twice],
          [
            ['Home', 'ProjectScreen', 'PageScreen'],
            ['Home', 'ProjectScreen'],
            ['Home'],
          ],
        );
      },
    );

    testWidgets(
      "when you tap Pages, then the decisions page's row, at P9, and then Android's Back twice, "
      "then the stack holds the page over kestrel's Pages, then kestrel's Pages, then Home, never a chat's Pages between.",
      (tester) async {
        await showKestrel(tester);
        await tester.tap(projectView('Pages'));
        await letPageSettle(tester);

        await tester.tap(
          find.text('Decisions page · v2 · 1 question · Design pages'),
        );
        await letPageSettle(tester);
        final opened = phoneStack(tester);
        await tester.binding.handlePopRoute();
        await letPageSettle(tester);
        final once = phoneStack(tester);
        await tester.binding.handlePopRoute();
        await letPageSettle(tester);
        final twice = phoneStack(tester);

        expect(
          [opened, once, twice],
          [
            ['Home', 'ProjectScreen', 'PageScreen'],
            ['Home', 'ProjectScreen'],
            ['Home'],
          ],
        );
      },
    );
  });
}
