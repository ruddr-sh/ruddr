import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/app.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/keys.dart' show findTip;

// What changed since you last looked, on the phone as on the desktop
// (decisions.md, *One version per round*; L262): the page outlines it until
// you press Seen, an icon with its tip in the page's app bar, and Seen
// marks the one seen version both devices read.

/// Seen in the page's app bar on the phone, by its tip.
Finder get phoneSeen =>
    find.descendant(of: find.byType(PhoneAppBar), matching: findTip('Seen'));

/// Opens Design pages on the phone, taps the page's card's Open page, and
/// publishes [version] of the page, waiting out what each moves.
Future<void> openAndPublish(
  WidgetTester tester,
  FakeBackend backend,
  FakePageWeb web,
  AgentPageView version,
) async {
  await startPhoneWithPage(tester, backend, web);
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(find.text('Open page'));
  await letPageSettle(tester);
  backend.publishPage(PagesPage.id, version);
  await letPageSettle(tester);
}

void main() {
  group('Given the page seen at v1, open on the phone from its card,', () {
    late FakeBackend backend;
    late FakePageWeb web;

    setUp(() {
      backend = PagesPage.backend(row: PagesPage.page.copyWith(seenVersion: 1));
      web = FakePageWeb();
    });

    testWidgets('when v2 is published, '
        'then the page outlines what changed.', (tester) async {
      await openAndPublish(tester, backend, web, PagesPage.v2);

      expect(web.shown.layers.last.changes, [
        'html>body:2>main:1>section:2>ol:2>li:3',
        'html>body:2>main:1>section:2>ol:2>li:4',
        'html>body:2>main:1>section:3>ul:2>li:4',
      ]);
    });

    testWidgets('when v2 is published, '
        'then the app bar has Seen, with its tip.', (tester) async {
      await openAndPublish(tester, backend, web, PagesPage.v2);

      expect(phoneSeen, findsOneWidget);
    });

    testWidgets('when v2 is published and Seen is tapped, '
        'then the server is told you saw v2.', (tester) async {
      await openAndPublish(tester, backend, web, PagesPage.v2);

      await tester.tap(phoneSeen);
      await letPageSettle(tester);

      expect(backend.pagesSeen.last, (PagesPage.id, 2));
    });

    testWidgets('when v2 is published and Seen is tapped, '
        'then the page outlines nothing, and Seen is gone.', (tester) async {
      await openAndPublish(tester, backend, web, PagesPage.v2);

      await tester.tap(phoneSeen);
      await letPageSettle(tester);

      expect(web.shown.layers.last.changes, isEmpty);
      expect(phoneSeen, findsNothing);
    });

    testWidgets(
      'when v2 is published, Seen is tapped, and the page opens on the desktop, '
      "then the desktop's bar has no Seen, and its page outlines nothing.",
      (tester) async {
        await openAndPublish(tester, backend, web, PagesPage.v2);
        await tester.tap(phoneSeen);
        await letPageSettle(tester);
        await tester.pumpWidget(const SizedBox());
        final desktop = FakePageWeb();

        await startWithPage(tester, backend, desktop);
        await openPageIn(tester);

        expect(inPage(find.widgetWithText(Button, 'Seen')), findsNothing);
        expect(desktop.shown.layers.last.changes, isEmpty);
      },
    );
  });
}
