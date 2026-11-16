import 'package:flutter_test/flutter_test.dart';

import '../phone/renderer_gone_test.dart' show UnservedPageWeb;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/webview.dart';

// WebView2 ready with the app (chat/p1 B, the page's half): its
// environment is made as the app starts, once its first frame is drawn, so
// that a run's first page loses its wait and opens as fast as the next;
// nothing changes away from Windows.

void main() {
  group(
    'Given the app on Windows, its pages on WebView2, the decisions page in Design pages, on the desktop,',
    () {
      testWidgets(
        'when it starts, '
        "then WebView2's environment is made once, after its first frame is drawn, before any page opens.",
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = PagesPage.backend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);

          await startWithPage(tester, backend, web);

          expect(
            [for (final made in channels.environments) made.drawn],
            [true],
          );
          expect(channels.made, isEmpty);
        },
      );

      testWidgets(
        'when it starts and the decisions page opens, '
        "then the page's view takes the environment made at the start, and no other is made.",
        (tester) async {
          final channels = WebViewChannels(wheelLines: 3)..answer(tester);
          final backend = PagesPage.backend();
          final web = UnservedPageWeb(backend, windows: true);
          addTearDown(web.dispose);
          await startWithPage(tester, backend, web);

          await openPageIn(tester);

          expect(
            (
              environments: channels.environments.length,
              taken: channels.made.single['webViewEnvironmentId'],
            ),
            (environments: 1, taken: channels.environments.single.made['id']),
          );
        },
      );
    },
  );

  testWidgets(
    'Given the app away from Windows, its pages on the plugin, on the desktop, '
    'when it starts, '
    'then no WebView2 environment is made.',
    (tester) async {
      final channels = WebViewChannels(wheelLines: 3)..answer(tester);
      final backend = PagesPage.backend();
      final web = UnservedPageWeb(backend, windows: false);
      addTearDown(web.dispose);

      await startWithPage(tester, backend, web);

      expect(channels.environments, isEmpty);
    },
  );
}
