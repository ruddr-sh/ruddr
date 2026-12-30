import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart'
    show WebResourceErrorType;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';

import '../support/app.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/webview.dart';
import 'waits_for_test.dart' show faceSays;

// A page that can't open (L256; loading.md, *Out of reach*): its view's
// main frame failing, never a picture's or a script's inside it, on each
// platform's web view; its agent's face stands still in its place, saying
// why, the words the button that tries again, but for a page the server
// hasn't, which says so with none; while the server can't be reached, it
// waits for it, and opens by itself as it answers. A site's page the same,
// in words of its web view's reason.

/// The decisions page's address on the app's server, as a view loads it.
final decisionsUrl = Uri.parse(
  'http://127.0.0.1:41234/a-word/p1/v2/design/decisions/index.html',
);

/// Whether the face's words are the button that tries again, as many as
/// there are.
Finder get triesAgain => find.descendant(
  of: find.byType(OnItsWayFace),
  matching: find.byType(TouchTarget),
);

/// The failures [events] tell, a page's surface's, in turn.
List<LoadFailed> failuresIn(List<PageEvent> events) => [
  for (final event in events)
    if (event case PageFailed(:final failed)) failed,
];

/// Starts the app with Design pages open on the desktop, its pages on
/// [web], and opens the decisions page in its panel.
Future<void> openDecisionsOn(WidgetTester tester, FakePageWeb web) async {
  await startWithPage(tester, KestrelPages.backend(), web);
  await openPageIn(tester);
}

void main() {
  group("Given a page's view on Android's web view,", () {
    late AndroidWebViewCreation view;
    late List<PageEvent> told;

    setUp(() {
      view = AndroidWebViewCreation();
      told = [];
    });

    testWidgets('when the server answers its page with a 404, '
        'then its surface tells its page failed, answered 404.', (
      tester,
    ) async {
      view.answer(tester);
      await showPageView(tester, size: phoneDrawing, zoom: 1, onPage: told.add);

      await view.tells(tester, answeredCall(decisionsUrl, 404));
      await tester.pump();

      expect(failuresIn(told), [LoadFailed(decisionsUrl, status: 404)]);
    });

    testWidgets('when a picture in its page is answered with a 404, '
        'then its surface tells no failure.', (tester) async {
      view.answer(tester);
      await showPageView(tester, size: phoneDrawing, zoom: 1, onPage: told.add);

      await view.tells(
        tester,
        answeredCall(decisionsUrl.resolve('rules.png'), 404, mainFrame: false),
      );
      await tester.pump();

      expect(failuresIn(told), isEmpty);
    });

    testWidgets(
      "when its page's address refuses the connection, "
      'then its surface tells its page failed, as it refused the connection.',
      (tester) async {
        view.answer(tester);
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          onPage: told.add,
        );

        await view.tells(tester, unreachedCall(decisionsUrl, -6));
        await tester.pump();

        expect(failuresIn(told), [
          LoadFailed(
            decisionsUrl,
            type: WebResourceErrorType.CANNOT_CONNECT_TO_HOST,
            reason: 'it refused the connection',
          ),
        ]);
      },
    );
  });

  group("Given a site's view on Android's web view,", () {
    late AndroidWebViewCreation view;
    late List<LoadFailed?> told;
    final site = Uri.parse('https://example.com/');

    setUp(() {
      view = AndroidWebViewCreation();
      told = [];
    });

    testWidgets(
      "when its page's address isn't found, "
      "then its surface tells its page failed, as its address wasn't found.",
      (tester) async {
        view.answer(tester);
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          site: true,
          onFailure: told.add,
        );

        await view.tells(tester, unreachedCall(site, -2));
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

    testWidgets('when the site answers its page with a 404 of its own, '
        'then its surface tells no failure, the page being its own.', (
      tester,
    ) async {
      view.answer(tester);
      await showPageView(
        tester,
        size: phoneDrawing,
        zoom: 1,
        site: true,
        onFailure: told.add,
      );

      await view.tells(tester, answeredCall(site, 404));
      await tester.pump();

      expect(told, isEmpty);
    });
  });

  testWidgets("Given a page's view on WebView2, "
      'when the server answers its page with a 404, '
      'then its surface tells its page failed, answered 404.', (tester) async {
    final channels = WebViewChannels(wheelLines: 3)..answer(tester);
    final told = <PageEvent>[];
    await showPageView(
      tester,
      size: const Size(800, 600),
      zoom: 1,
      onPage: told.add,
    );

    await channels.tells(tester, answeredCall(decisionsUrl, 404));
    await tester.pump();

    expect(failuresIn(told), [LoadFailed(decisionsUrl, status: 404)]);
  });

  testWidgets("Given a page's view on a Mac's WKWebView, "
      'when its navigation fails to reach its address, saying no frame, '
      'then its surface tells its page failed, as it refused the connection.', (
    tester,
  ) async {
    final view = MacWebViewCreation()..answer(tester);
    final told = <PageEvent>[];
    await showPageView(
      tester,
      size: const Size(800, 600),
      zoom: 1,
      onPage: told.add,
    );

    await view.tells(tester, unreachedCall(decisionsUrl, -6, mainFrame: null));
    await tester.pump();

    expect(failuresIn(told), [
      LoadFailed(
        decisionsUrl,
        type: WebResourceErrorType.CANNOT_CONNECT_TO_HOST,
        reason: 'it refused the connection',
      ),
    ]);
  });

  group(
    "Given Design pages on the desktop, the server without the decisions page's v2,",
    () {
      late FakePageWeb web;

      setUp(
        () => web = FakePageWeb()
          ..failing = (
            status: 404,
            why: const Refused('no design/decisions/index.html in v2'),
          ),
      );

      testWidgets(
        'when the decisions page opens, '
        "then its place says to ask its agent to publish it again, with no button.",
        (tester) async {
          await openDecisionsOn(tester, web);

          expect(
            (
              says: faceSays(
                "This page can't be opened. Ask its agent to publish it again.",
              ).evaluate().length,
              button: triesAgain.evaluate().length,
            ),
            (says: 1, button: 0),
          );
        },
      );
    },
  );

  group(
    "Given Design pages on the desktop, the server's read of the decisions page failing for no answer in 20 s,",
    () {
      late FakePageWeb web;

      setUp(
        () => web = FakePageWeb()
          ..failing = (
            status: 502,
            why: TimeoutException('pages.file', const Duration(seconds: 20)),
          ),
      );

      testWidgets(
        'when the decisions page opens, '
        "then its place says it couldn't open it, in Design pages, as the server didn't answer in 20 s, the words a button.",
        (tester) async {
          await openDecisionsOn(tester, web);

          expect(
            (
              says: faceSays(
                "Couldn't open Decisions page, in Design pages",
              ).evaluate().length,
              why: faceSays(
                "The server didn't answer in 20 s",
              ).evaluate().length,
              button: triesAgain.evaluate().length,
            ),
            (says: 1, why: 1, button: 1),
          );
        },
      );

      testWidgets(
        'when the decisions page opens, the server answers again, and its words are clicked, '
        'then the page shows, its place saying nothing.',
        (tester) async {
          await openDecisionsOn(tester, web);
          web.failing = null;

          await tester.tap(
            faceSays("Couldn't open Decisions page, in Design pages"),
          );
          await letPageSettle(tester);

          expect(
            (
              face: find.byType(OnItsWayFace).evaluate().length,
              loads: web.shown.loads.length,
            ),
            (face: 0, loads: 2),
          );
        },
      );
    },
  );

  group(
    "Given Design pages on the desktop, the server lost, its pages failing to come meanwhile,",
    () {
      late FakePageWeb web;
      late FakeBackend backend;

      setUp(() {
        web = FakePageWeb()
          ..failing = (
            status: 502,
            why: TimeoutException('pages.file', const Duration(seconds: 20)),
          );
        backend = KestrelPages.backend();
      });

      /// Starts the app on [backend], loses the server, and opens the
      /// decisions page.
      Future<void> openWhileLost(WidgetTester tester) async {
        await startWithPage(tester, backend, web);
        backend.loseServer(after: const Duration(seconds: 3));
        await deliver(tester);
        await openPageIn(tester);
      }

      testWidgets('when the decisions page opens, '
          'then its place waits for the server.', (tester) async {
        await openWhileLost(tester);

        expect(faceSays('Waiting for the server'), findsOneWidget);
      });

      testWidgets('when the decisions page opens and the server answers again, '
          'then the page opens by itself, its place saying nothing.', (
        tester,
      ) async {
        await openWhileLost(tester);

        web.failing = null;
        backend.reachServer();
        await deliver(tester);
        await letPageSettle(tester);

        expect(
          (
            face: find.byType(OnItsWayFace).evaluate().length,
            loads: web.shown.loads.length,
          ),
          (face: 0, loads: 2),
        );
      });
    },
  );

  group("Given Design pages on the desktop, example.com's address not found,", () {
    late FakePageWeb web;
    final site = Uri.parse('https://example.com/');

    setUp(
      () => web = siteWeb()
        ..siteFails = (url) => url.host == 'example.com'
            ? LoadFailed(
                url,
                type: WebResourceErrorType.HOST_LOOKUP,
                reason: reasonOf(WebResourceErrorType.HOST_LOOKUP, ''),
              )
            : null,
    );

    testWidgets(
      'when example.com opens in its panel, '
      "then its place says it couldn't open example.com, as its address wasn't found, the words a button.",
      (tester) async {
        await startWithPage(tester, artifactBackend(), web);

        await openLink(tester, site);

        expect(
          (
            says: faceSays("Couldn't open example.com").evaluate().length,
            why: faceSays("its address wasn't found").evaluate().length,
            button: triesAgain.evaluate().length,
          ),
          (says: 1, why: 1, button: 1),
        );
      },
    );

    testWidgets(
      'when example.com opens in its panel, its address is found again, and its words are clicked, '
      'then the site loads again, its place saying nothing.',
      (tester) async {
        await startWithPage(tester, artifactBackend(), web);
        await openLink(tester, site);
        web.siteFails = null;

        await tester.tap(faceSays("Couldn't open example.com"));
        await letPageSettle(tester);

        expect(
          (
            face: find.byType(OnItsWayFace).evaluate().length,
            loads: web.shownSite.loads.length,
          ),
          (face: 0, loads: 2),
        );
      },
    );
  });
}
