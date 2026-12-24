import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart'
    show WebResourceErrorType;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/linux_web_kit.dart';
import '../support/webview.dart';
import 'page_calls_test.dart' show addressesIn;
import 'page_failure_test.dart' show decisionsUrl, failuresIn;

// A page's and a site's view on the WebKit the app carries on Linux (A485), as
// our copy of the plugin's Linux part speaks for it: what they tell, how they
// rest and the theme they draw in are as on the other systems. The part's C++
// is integration_test/linux_pages.dart's to try, on Linux.

/// The app's web side on a Linux whose WebKit has started.
WebPageWeb onLinux() {
  final webKit = FakeLinuxWebKit()..tried().ignore();
  final web = WebPageWeb(FakeBackend(), windows: false, linux: webKit);
  addTearDown(web.dispose);
  return web;
}

void main() {
  group("Given a page's view on Linux's WebKit,", () {
    late WebKitChannels channels;
    late List<PageEvent> told;
    late WebSurface view;

    setUp(() {
      channels = WebKitChannels();
      told = [];
    });

    Future<void> show(WidgetTester tester) async {
      channels.answer(tester);
      await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
        web: onLinux(),
        onPage: told.add,
        onSurface: (surface) => view = surface,
      );
    }

    testWidgets('when its page tells the app where in it you are, '
        'then its surface tells of the address.', (tester) async {
      await show(tester);

      await channels.pageCalls(tester, 'ruddrAddress', {'address': '#tides'});
      await tester.pump();

      expect(addressesIn(told), ['#tides']);
    });

    testWidgets("when it's told the dark theme's scheme, "
        'then its WebKit draws its pages dark.', (tester) async {
      await show(tester);

      await view.scheme(Brightness.dark);

      expect(
        [
          for (final call in channels.scripts)
            if (call.method == 'setDarkMode') call.arguments,
        ],
        [
          {'dark': true},
        ],
      );
    });

    testWidgets('when the server answers its page with a 404, '
        'then its surface tells its page failed, answered 404.', (
      tester,
    ) async {
      await show(tester);

      await channels.tells(tester, answeredCall(decisionsUrl, 404));
      await tester.pump();

      expect(failuresIn(told), [LoadFailed(decisionsUrl, status: 404)]);
    });
  });

  group("Given a site's view on Linux's WebKit,", () {
    late WebKitChannels channels;
    late List<LoadFailed?> told;
    late WebSurface view;
    final site = Uri.parse('https://example.com/');

    setUp(() {
      channels = WebKitChannels();
      told = [];
    });

    Future<void> show(WidgetTester tester) async {
      channels.answer(tester);
      await showPageView(
        tester,
        size: const Size(600, 400),
        zoom: 1,
        site: true,
        web: onLinux(),
        onFailure: told.add,
        onSurface: (surface) => view = surface,
      );
    }

    testWidgets(
      "when its page's address isn't found, "
      "then its surface tells its page failed, as its address wasn't found.",
      (tester) async {
        await show(tester);

        await channels.tells(tester, unreachedCall(site, 'HOST_LOOKUP'));
        await tester.pump();

        expect(told, [
          LoadFailed(
            site,
            type: WebResourceErrorType.HOST_LOOKUP,
            reason: "its address wasn't found",
          ),
        ]);
      },
    );

    testWidgets('when it rests as its pane goes, '
        'then its WebKit holds its page as hidden.', (tester) async {
      await show(tester);

      view.pause();
      await tester.pump();

      expect(channels.visible, [false]);
    });

    testWidgets('when it rests and wakes, '
        'then its WebKit holds its page as in sight again.', (tester) async {
      await show(tester);

      view.pause();
      await tester.pump();
      view.resume();
      await tester.pump();

      expect(channels.visible, [false, true]);
    });
  });
}
