import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_pane.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import 'chat_pages_test.dart' show headingsAndRows;
import 'projects_rail_test.dart' show projectView;

// A project's Pages (L121; shell.md, *A Projects view*; pages.md, *Pages,
// pictured*): among its views after Decisions, counting its pages waiting on
// you as a chat's door does; the chat's list of pages with the project as
// its scope, every page of its chats in the three groups, each naming its
// chat; a pick opens the page as from its chat's Pages.

void main() {
  group("Given Design pages holding the decisions page, P9 open on it, and Where things stand, its notes waiting on its agent, Brief holding kestrel's Projects page, and Retry fix holding pebble_sync's page, "
      "and Projects open on kestrel's Overview on the desktop,", () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = KestrelPages.backend();
      web = FakePageWeb();
    });

    Future<void> showKestrel(WidgetTester tester) async {
      await startWithPage(tester, backend, web);
      await showProject(tester, Projects.kestrel.id);
    }

    testWidgets(
      'when it shows, '
      "then kestrel's views have Pages after Decisions, counting the decisions page, which waits on you.",
      (tester) async {
        await showKestrel(tester);

        expect(
          tester.getRect(projectView('Pages')).left,
          greaterThanOrEqualTo(tester.getRect(projectView('Decisions')).right),
        );
        expect(
          find.descendant(of: projectView('Pages'), matching: find.text('1')),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when Pages is clicked in its views, '
      "then the chat area lists kestrel's pages in their groups, each naming its chat, and none of pebble_sync's.",
      (tester) async {
        await showKestrel(tester);

        await tester.tap(projectView('Pages'));
        await letPageSettle(tester);

        expect(
          find.descendant(
            of: find.byType(ProjectPageView),
            matching: pagesList,
          ),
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

    testWidgets(
      "when Pages is clicked in its views and then Where things stand's row, "
      'then Where things stand opens in the side panel.',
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

        expect(
          tester.widget<PagePane>(find.byType(PagePane)).page,
          KestrelPages.state.id,
        );
      },
    );
  });
}
