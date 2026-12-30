import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/project.dart';
import 'package:ruddr_flutter/src/phone/live_page_screen.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/new_page_test.dart' show drift, livePagesOf;
import '../support/app.dart' show showChat;
import '../support/fixtures.dart' show Projects;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneStack;
import '../support/phone_issues.dart' show goBack;
import '../support/semantics.dart';

// A link on a page of Ruddr's, on the phone (live.md, *A link on a page*;
// A727): it opens the site's own screen, and Back returns to the page at its
// place. Another file the page's version keeps opens in the page's place, and
// Back brings the page back before it leaves it.

/// Shows Design pages on the phone, the decisions page open over it, 640 down.
Future<FakePageWeb> openPageOnPhone(WidgetTester tester) async {
  final web = siteWeb();
  await startPhoneWithPage(tester, PagesPage.backend(), web);
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
  web.shown
    ..y = 640
    ..tellPlaces();
  await letPageSettle(tester);
  return web;
}

void main() {
  readsSemantics();

  group(
    "Given the decisions page open on the phone from Design pages' chat, 640 down,",
    () {
      testWidgets('when its link to drift is tapped, '
          "then drift opens on its own screen, over the page's.", (
        tester,
      ) async {
        final web = await openPageOnPhone(tester);

        web.shown.asks(SiteLink(drift, LinkWay.front));
        await letPageSettle(tester);

        expect(
          {
            'screens': phoneStack(tester),
            'pages': livePagesOf(tester),
            'site': find.byType(LivePageScreen).hitTestable().evaluate().length,
          },
          {
            'screens': ['Home', 'ChatScreen', 'PageScreen', 'LivePageScreen'],
            'pages': [drift],
            'site': 1,
          },
        );
      });

      testWidgets(
        'when its link to drift is tapped and Back pressed, '
        'then the page is on screen in the view it was in, 640 down, never loaded again.',
        (tester) async {
          final web = await openPageOnPhone(tester);
          final loads = web.shown.loads.length;

          web.shown.asks(SiteLink(drift, LinkWay.front));
          await letPageSettle(tester);
          await goBack(tester);
          await letPageSettle(tester);

          expect(
            {
              'screens': phoneStack(tester),
              'views': web.surfaces.length,
              'loads': web.shown.loads.length - loads,
              'down': web.shown.y,
            },
            {
              'screens': ['Home', 'ChatScreen', 'PageScreen'],
              'views': 1,
              'loads': 0,
              'down': 640.0,
            },
          );
        },
      );

      testWidgets(
        'when its link to drift is clicked with Shift, as a mouse may on a tablet, '
        'then drift opens on its own screen, no Glance over a phone page.',
        (tester) async {
          final web = await openPageOnPhone(tester);

          web.shown.asks(SiteLink(drift, LinkWay.glance));
          await letPageSettle(tester);

          expect(phoneStack(tester).last, 'LivePageScreen');
        },
      );
    },
  );

  testWidgets(
    "Given the decisions page open on the phone from Design pages' chat, its project kestrel on GitHub at tide-dev/kestrel, "
    "when its link to kestrel's own issue 12 is tapped, "
    "then the issue's screen opens, as from the same link in a message, and no web page does.",
    (tester) async {
      final web = siteWeb();
      await startPhoneWithPage(
        tester,
        PagesPage.backend(
          projects: [
            Project(
              id: Projects.kestrel.id,
              name: Projects.kestrel.name,
              folder: Projects.kestrel.folder,
              palette: Projects.kestrel.palette,
              gitHub: 'tide-dev/kestrel',
            ),
          ],
        ),
        web,
      );
      await showChat(tester, PagesPage.chat.id);
      await openPageIn(tester);

      web.shown.asks(
        SiteLink(
          Uri.parse('https://github.com/tide-dev/kestrel/issues/12'),
          LinkWay.front,
        ),
      );
      await letPageSettle(tester);

      expect(
        {'screen': phoneStack(tester).last, 'pages': livePagesOf(tester)},
        {'screen': 'IssueScreen', 'pages': <Uri>[]},
      );
    },
  );

  group(
    "Given the decisions page open on the phone from Design pages' chat, 640 down, a link in it having taken its view to another file its version keeps,",
    () {
      Future<FakePageWeb> openAside(WidgetTester tester) async {
        final web = await openPageOnPhone(tester);
        web.shown.goesToFileBeside();
        await letPageSettle(tester);
        return web;
      }

      testWidgets('when Back is pressed, '
          'then the page is back, 640 down, its screen still up.', (
        tester,
      ) async {
        final web = await openAside(tester);

        await goBack(tester);
        await letPageSettle(tester);

        expect(
          {'down': web.shown.scrolledTo, 'screen': phoneStack(tester).last},
          {
            'down': [640.0],
            'screen': 'PageScreen',
          },
        );
      });

      testWidgets('when Back is pressed twice, '
          "then its screen goes, to Design pages' chat.", (tester) async {
        await openAside(tester);

        await goBack(tester);
        await letPageSettle(tester);
        await goBack(tester);
        await letPageSettle(tester);

        expect(phoneStack(tester).last, 'ChatScreen');
      });
    },
  );

  testWidgets(
    "Given the decisions page open on the phone from Design pages' chat, 640 down, a link in it having taken its view to another file its version keeps, whose load failed, "
    'when Back is pressed, '
    'then the page is back, 640 down, its screen still up.',
    (tester) async {
      final web = await openPageOnPhone(tester);
      web.shown.failsToFileBeside(
        Uri.parse('http://127.0.0.1:41234/p1/v1/design/decisions/drawing.html'),
      );
      await letPageSettle(tester);

      await goBack(tester);
      await letPageSettle(tester);

      expect(
        {'down': web.shown.scrolledTo, 'screen': phoneStack(tester).last},
        {
          'down': [640.0],
          'screen': 'PageScreen',
        },
      );
    },
  );
}
