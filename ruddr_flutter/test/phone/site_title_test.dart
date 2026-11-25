import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/live_pages_test.dart' show openEach;
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/webview.dart';
import 'live_page_test.dart'
    show
        flutterTesting,
        onLiveScreen,
        openOpenPages,
        pullRequest,
        shownPage,
        showDesignPages,
        syncDemo;

// A live page's title (L124): its view tells its address and its title each
// on its own, in whatever order they come, the address only once the view
// says whether it can go back; whatever the order, the page keeps the title
// its site gives, as it opens and as it wakes, and once it loaded, the title
// its page holds, read through its view's keyed read (A145).

void main() {
  group(
    "Given a live page's view on Android's web view, as big as the phone's screen,",
    () {
      testWidgets('when it tells its title before its first address, '
          'then its surface tells the title at that address.', (tester) async {
        final view = AndroidWebViewCreation()..answer(tester);
        final told = <SiteAt>[];
        await showPageView(
          tester,
          size: phoneDrawing,
          zoom: 1,
          site: true,
          onSite: told.add,
        );

        await view.tellsTitle(tester, 'Testing Flutter apps');
        await view.goesTo(tester, Uri.parse(flutterTesting));
        await tester.pump();

        expect(
          (url: '${told.last.url}', title: told.last.title),
          (url: flutterTesting, title: 'Testing Flutter apps'),
        );
      });

      testWidgets(
        'when it tells its first address and its title before it says whether it can go back, '
        'then its surface tells the title at that address.',
        (tester) async {
          final view = AndroidWebViewCreation()..answer(tester);
          final told = <SiteAt>[];
          await showPageView(
            tester,
            size: phoneDrawing,
            zoom: 1,
            site: true,
            onSite: told.add,
          );

          await view.goesTo(tester, Uri.parse(flutterTesting));
          await view.tellsTitle(tester, 'Testing Flutter apps');
          await tester.pump();

          expect(
            (url: '${told.last.url}', title: told.last.title),
            (url: flutterTesting, title: 'Testing Flutter apps'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given the Flutter docs on their own screen on the phone, on Android's web view, untitled, "
    'when they load without their view telling their title on its own, '
    'then their app bar says their title, as their page holds it.',
    (tester) async {
      final view = AndroidWebViewCreation()
        ..answer(tester)
        ..title = 'Testing Flutter apps';
      final web = WebPageWeb(artifactBackend());
      addTearDown(web.dispose);
      await showDesignPages(tester, web);
      await openEach(tester, [flutterTesting]);

      await view.goesTo(tester, Uri.parse(flutterTesting));
      await view.loads(tester, Uri.parse(flutterTesting));
      await letPageSettle(tester);

      expect(onLiveScreen(find.text('Testing Flutter apps')), findsOneWidget);
    },
  );

  testWidgets(
    "Given the Flutter docs, titled, on their own screen on the phone, on Android's web view, "
    'when they go on to the sync demo, which loads before its view says whether it can go back, '
    'then the page keeps each address with its own title.',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      final web = WebPageWeb(artifactBackend());
      addTearDown(web.dispose);
      await showDesignPages(tester, web);
      await openEach(tester, [flutterTesting]);
      await view.goesTo(tester, Uri.parse(flutterTesting));
      await view.tellsTitle(tester, 'Testing Flutter apps');
      await letPageSettle(tester);

      final history = Completer<void>();
      view
        ..historyWaits.add(history.future)
        ..title = 'Sync demo';
      await view.goesTo(tester, Uri.parse(syncDemo));
      await view.loads(tester, Uri.parse(syncDemo));
      await letPageSettle(tester);
      String standing() => switch (shownPage(tester)) {
        final page? => '${page.url} · ${page.title}',
        null => 'none',
      };
      final stood = [standing()];
      history.complete();
      await letPageSettle(tester);
      stood.add(standing());

      expect(stood, [
        '$flutterTesting · Testing Flutter apps',
        '$syncDemo · Sync demo',
      ]);
    },
  );

  testWidgets(
    "Given the Flutter docs on their own screen on the phone, on Android's web view, untitled, "
    'when their renderer goes and their new view tells their title before their address, '
    'then their app bar says their title.',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      final web = WebPageWeb(artifactBackend());
      addTearDown(web.dispose);
      await showDesignPages(tester, web);
      await openEach(tester, [flutterTesting]);

      await view.rendererGoes(tester);
      await letPageSettle(tester);
      await view.tellsTitle(tester, 'Testing Flutter apps');
      await view.goesTo(tester, Uri.parse(flutterTesting));
      await letPageSettle(tester);

      expect(onLiveScreen(find.text('Testing Flutter apps')), findsOneWidget);
    },
  );

  testWidgets(
    "Given the sync demo, titled, asleep in Design pages on the phone behind the two opened after it, on Android's web view, "
    "when its row is tapped in the count's sheet and its new view tells its title before its address, "
    'then its app bar says its title.',
    (tester) async {
      final view = AndroidWebViewCreation()..answer(tester);
      final web = WebPageWeb(artifactBackend());
      addTearDown(web.dispose);
      await showDesignPages(tester, web);
      await openEach(tester, [syncDemo]);
      await view.goesTo(tester, Uri.parse(syncDemo));
      await letPageSettle(tester);
      await view.tellsTitle(tester, 'Sync demo');
      await letPageSettle(tester);
      await openEach(tester, [pullRequest, flutterTesting]);

      await openOpenPages(tester);
      await tester.tap(find.text('Sync demo'));
      await letPageSettle(tester);
      await view.tellsTitle(tester, 'Sync demo');
      await view.goesTo(tester, Uri.parse(syncDemo));
      await letPageSettle(tester);

      expect(onLiveScreen(find.text('Sync demo')), findsOneWidget);
    },
  );
}
