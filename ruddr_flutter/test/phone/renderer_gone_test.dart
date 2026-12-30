import 'dart:async';

import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_inappwebview_android/flutter_inappwebview_android.dart';
import 'package:flutter_inappwebview_platform_interface/flutter_inappwebview_platform_interface.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/phone/live_page_screen.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/live_pages_test.dart' show openEach;
import '../support/app.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/webview.dart';
import 'live_page_test.dart'
    show
        flutterTesting,
        openOpenPages,
        pullRequest,
        showDesignPages,
        syncDemo,
        threeSitesWeb;

// A web view's renderer gone, as Android ends it under memory pressure
// (A93): every view of the app asks to hear it, so that the app runs on;
// each live page then falls asleep in its place, opening again from its
// address as it shows, and Ruddr's own pages (L56) open again from the
// server's copy where they stood.

/// Each live page of Design pages, its address and whether it's asleep, in
/// their places.
List<(String, bool)> designPagesLive(WidgetTester tester) => [
  for (final page in ProviderScope.containerOf(
    tester.element(find.byType(RuddrApp)),
  ).read(livePagesProvider).of(PagesPage.chat.id))
    ('${page.url}', page.asleep),
];

/// The web side of pages on the plugin, as the app makes it on the phone,
/// or on Windows when [windows] says, but with no version of a page served
/// yet: a page's view is made as it shows, and loads nothing.
class UnservedPageWeb extends WebPageWeb {
  UnservedPageWeb(super.backend, {super.windows});

  @override
  PageRoot pageRoot(PageId page) => _UnservedRoot();
}

class _UnservedRoot implements PageRoot {
  @override
  Future<Uri> urlOf(int version, String file, {String address = ''}) =>
      Completer<Uri>().future;

  @override
  Future<void> drop() async {}
}

/// Has the renderer of every view [web] made go, as Android tells each
/// view whose renderer it ended.
void sitesLoseTheirRenderer(FakePageWeb web) {
  for (final site in [...web.sites]) {
    site.rendererGoes();
  }
}

void main() {
  group(
    "Given a page's view on Android's web view, as big as the phone's screen,",
    () {
      testWidgets(
        'when it is made, '
        'then it asks Android to tell it its renderer went, so that the app runs on when Android ends it.',
        (tester) async {
          final view = AndroidWebViewCreation()..answer(tester);

          await showPageView(tester, size: phoneDrawing, zoom: 1);

          expect(view.settings['useOnRenderProcessGone'], isTrue);
        },
      );

      testWidgets('when its renderer goes, '
          'then its surface tells it went.', (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        var told = 0;
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          onGone: () => told++,
        );

        await view.rendererGoes(tester);
        await tester.pump();

        expect(told, 1);
      });
    },
  );

  group(
    "Given a live page's view on Android's web view, as big as the phone's screen,",
    () {
      testWidgets(
        'when it is made, '
        'then it asks Android to tell it its renderer went, so that the app runs on when Android ends it.',
        (tester) async {
          final view = AndroidWebViewCreation()..answer(tester);

          await showPageView(tester, size: phoneDrawing, zoom: 1, site: true);

          expect(view.settings['useOnRenderProcessGone'], isTrue);
        },
      );

      testWidgets('when its renderer goes, '
          'then its surface tells it went.', (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        var told = 0;
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          site: true,
          onGone: () => told++,
        );

        await view.rendererGoes(tester);
        await tester.pump();

        expect(told, 1);
      });
    },
  );

  testWidgets(
    "Given a live page's view on Android's web view, kept alive out of the window, "
    'when its renderer goes, '
    'then its surface tells it went.',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      var told = 0;
      await showPageView(
        tester,
        size: phoneDrawing,
        zoom: 1,
        site: true,
        onGone: () => told++,
      );
      await tester.pumpWidget(const SizedBox());

      await view.rendererGoes(tester);
      await tester.pump();

      expect(told, 1);
    },
  );

  testWidgets(
    "Given a live page's view on Android's web view, kept alive out of the window, "
    'when the app lets it go and its renderer goes after, '
    'then the page hears nothing of it.',
    (tester) async {
      AndroidInAppWebViewPlatform.registerWith();
      answerManager(tester);
      final keepAlive = InAppWebViewKeepAlive();
      var told = 0;
      final view = AndroidInAppWebViewController(
        PlatformInAppWebViewControllerCreationParams(
          id: keepAlive.id,
          webviewParams: PlatformInAppWebViewWidgetCreationParams(
            keepAlive: keepAlive,
            onRenderProcessGone: (_, _) => told++,
          ),
        ),
      );
      view.dispose(isKeepAlive: true);

      await view.disposeKeepAlive(keepAlive);
      await rendererGoesOn(tester, viewChannelOf(keepAlive.id));
      await tester.pump();

      expect(told, 0);
    },
  );

  group(
    "Given the decisions page rendering off the window on Android's web view,",
    () {
      late AndroidHeadlessRun run;
      Object? failed;

      setUp(() {
        run = AndroidHeadlessRun();
        failed = null;
      });

      /// Starts the render, keeping what it fails with: in the test's own
      /// time, where its pumps run what the render waits on.
      Future<void> render(WidgetTester tester) async {
        run.answer(tester);
        final web = WebPageWeb(FakeBackend());
        addTearDown(web.dispose);
        unawaited(
          web
              .render(Uri.parse('http://page.test/p1/v1/${PagesPage.file}'))
              .then((_) {}, onError: (Object error) => failed = error),
        );
        await tester.pump();
      }

      testWidgets('when its renderer goes, '
          'then the render fails.', (tester) async {
        await render(tester);

        await run.rendererGoes(tester);
        await tester.pump();

        expect(failed, isA<StateError>());
      });

      testWidgets(
        'when its renderer goes, '
        'then its view had asked Android to tell it, so that the app runs on.',
        (tester) async {
          await render(tester);

          await run.rendererGoes(tester);
          await tester.pump();

          expect(run.settings['useOnRenderProcessGone'], isTrue);
        },
      );
    },
  );

  testWidgets(
    "Given the Flutter docs on their own screen on the phone, on Android's web view, "
    'when their renderer goes, '
    'then another view is made for them.',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      final web = WebPageWeb(artifactBackend());
      addTearDown(web.dispose);
      await showDesignPages(tester, web);
      await openEach(tester, [flutterTesting]);

      await view.rendererGoes(tester);
      await letPageSettle(tester);

      expect(view.made, 2);
    },
  );

  testWidgets(
    "Given the pull request behind the Flutter docs on the phone, on Android's web view, "
    'when their renderer goes, '
    'then the pull request is asleep in its place, and the docs, on screen, awake again.',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      final web = WebPageWeb(artifactBackend());
      addTearDown(web.dispose);
      await showDesignPages(tester, web);
      await openEach(tester, [pullRequest, flutterTesting]);

      await view.rendererGoes(tester);
      await letPageSettle(tester);

      expect(designPagesLive(tester), [
        (pullRequest, true),
        (flutterTesting, false),
      ]);
    },
  );

  testWidgets(
    "Given the decisions page open on the phone from its card, on Android's web view, its version not served yet, "
    'when its renderer goes, '
    'then another view is made for it.',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      final backend = PagesPage.backend();
      final web = UnservedPageWeb(backend);
      addTearDown(web.dispose);
      await startPhoneWithPage(tester, backend, web);
      await showChat(tester, PagesPage.chat.id);
      await tester.tap(find.text('Open page'));
      await letPageSettle(tester);

      await view.rendererGoes(tester);
      await letPageSettle(tester);

      expect(view.made, 2);
    },
  );

  testWidgets(
    'Given the sync demo open on the phone, gone on to a second address, and its server down since, '
    "when its renderer goes and Android's Back is pressed, "
    'then you go up from it, never back into a history that went (L696).',
    (tester) async {
      final web = threeSitesWeb();
      await showDesignPages(tester, web);
      await openEach(tester, [syncDemo]);
      web.shownSite.go(Uri.parse('http://localhost:5173/#/search'));
      await letPageSettle(tester);
      web.siteFails = (url) =>
          LoadFailed(url, reason: 'it refused the connection');

      web.shownSite.rendererGoes();
      await letPageSettle(tester);
      await tester.binding.handlePopRoute();
      await letPageSettle(tester);

      expect(find.byType(LivePageScreen), findsNothing);
    },
  );

  group(
    'Given the pull request and the Flutter docs awake in Design pages on the phone, the docs on screen,',
    () {
      late FakePageWeb web;

      setUp(() => web = threeSitesWeb());

      Future<void> openTwo(WidgetTester tester) async {
        await showDesignPages(tester, web);
        await openEach(tester, [pullRequest, flutterTesting]);
      }

      testWidgets(
        'when their renderer goes, '
        'then the pull request is asleep in its place, and the docs, on screen, awake again.',
        (tester) async {
          await openTwo(tester);

          sitesLoseTheirRenderer(web);
          await letPageSettle(tester);

          expect(designPagesLive(tester), [
            (pullRequest, true),
            (flutterTesting, false),
          ]);
        },
      );

      testWidgets(
        'when their renderer goes, '
        'then the docs load again from their address in a new view, the old one let go.',
        (tester) async {
          await openTwo(tester);
          final docs = web.shownSite;

          sitesLoseTheirRenderer(web);
          await letPageSettle(tester);

          expect(web.shownSite, isNot(same(docs)));
          expect(web.shownSite.loads, [Uri.parse(flutterTesting)]);
          expect(docs.disposed, isTrue);
        },
      );

      testWidgets(
        "when their renderer goes and the pull request's row is tapped in the count's sheet, "
        'then the pull request loads again from its address.',
        (tester) async {
          await openTwo(tester);

          sitesLoseTheirRenderer(web);
          await letPageSettle(tester);
          await openOpenPages(tester);
          await tester.tap(
            find.text('Retry the chip on the last error · #203'),
          );
          await letPageSettle(tester);

          expect(web.shownSite.loads, [Uri.parse(pullRequest)]);
        },
      );
    },
  );

  group(
    'Given the decisions page open on the phone from its card, at its Try it state, 340 px down,',
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      Future<void> openAtTryIt(WidgetTester tester) async {
        await startPhoneWithPage(tester, PagesPage.backend(), web);
        await showChat(tester, PagesPage.chat.id);
        await tester.tap(find.text('Open page'));
        await letPageSettle(tester);
        web.shown
          ..tell(const PageAt(address: '#d-tryit', name: 'Try it'))
          ..scrollBy(340);
        await letPageSettle(tester);
      }

      testWidgets(
        'when its renderer goes, '
        "then it loads again from the server's copy, at its Try it state, in a new view.",
        (tester) async {
          await openAtTryIt(tester);
          final first = web.shown;

          first.rendererGoes();
          await letPageSettle(tester);

          expect(web.shown, isNot(same(first)));
          expect(web.shown.loads, [
            Uri.parse('http://page.test/p1/v1/${PagesPage.file}#d-tryit'),
          ]);
        },
      );

      testWidgets('when its renderer goes, '
          'then it stands 340 px down again.', (tester) async {
        await openAtTryIt(tester);
        final first = web.shown;

        first.rendererGoes();
        await letPageSettle(tester);

        expect(web.shown.scrolledTo, [340]);
      });
    },
  );
}
