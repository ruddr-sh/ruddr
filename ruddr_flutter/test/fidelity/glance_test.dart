import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/head_beside_page_test.dart' show openBeside, siteTab;
import '../shell/new_page_test.dart' show drift, testing, transactions;
import '../shell/site_clicks_test.dart'
    show clickDriftAt, linkPoint, restOnGlanceEdge, surfaceAt;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'pages_test.dart' show decodeStill;

// A Glance as design page 50 draws it (*The panel's head*, states g and gx;
// rule 11; live.md, *Round 2: the head beside the page*), the panel given
// the window: drift's transactions page over drift, the page under it
// dimmed, its bar a thin edge, then rested on. Made-up sites, each a
// still.

/// Draws the decisions page given the window beside Design pages in
/// [brightness], in a window with its frame, drift and Flutter's testing
/// docs open beside it, drift on screen, and a Glance of drift's
/// transactions page asked for over it.
Future<void> drawGlance(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final web = await openBeside(tester, [drift, testing], frame: FakeFrame());
  web.siteTitles[transactions] = 'Transactions';
  await tester.tap(siteTab('drift'));
  await letPageSettle(tester);
  await clickDriftAt(tester, linkPoint(tester));
  surfaceAt(web, drift).asks(SiteLink(transactions, LinkWay.glance));
  await letPageSettle(tester);
  await decodeStill(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a Glance of drift's transactions page over drift, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawGlance(tester, Brightness.light);

      final size = await captureWindow(tester, 'glance-edge.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a Glance of drift's transactions page over drift, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawGlance(tester, Brightness.dark);

      final size = await captureWindow(tester, 'glance-edge.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a Glance of drift's transactions page over drift, the pointer resting on its edge, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawGlance(tester, Brightness.light);
      await restOnGlanceEdge(tester);

      final size = await captureWindow(tester, 'glance-bar.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a Glance of drift's transactions page over drift, the pointer resting on its edge, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawGlance(tester, Brightness.dark);
      await restOnGlanceEdge(tester);

      final size = await captureWindow(tester, 'glance-bar.dark');

      expect(size, desktopDrawing);
    },
  );
}
