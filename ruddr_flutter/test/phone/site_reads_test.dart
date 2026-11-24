import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/phone.dart';
import '../support/webview.dart';
import 'live_page_test.dart' show flutterTesting, syncDemo;

// A live page's view tells where it is as its newest reads of its view say
// (A144; SPEC §12.5): what the view answers late for a page it has left
// never takes the place of the page it went on to.

/// The sync demo's icon, as its page names it.
const syncDemoIcon = 'https://sync-demo.example/icon.png';

/// The Flutter docs' icon, as their page names it.
const flutterDocsIcon = 'https://docs.flutter.dev/assets/images/favicon.png';

void main() {
  group(
    "Given a live page's view on Android's web view, as big as the phone's screen,",
    () {
      testWidgets(
        'when it goes to the Flutter docs and on to the sync demo before it says whether it can go back from the docs, '
        'then its surface tells it is at the sync demo.',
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
          final docs = Completer<void>();
          view.historyWaits.add(docs.future);

          await view.goesTo(tester, Uri.parse(flutterTesting));
          await view.goesTo(tester, Uri.parse(syncDemo));
          await tester.pump();
          docs.complete();
          await tester.pump();

          expect('${told.last.url}', syncDemo);
        },
      );

      testWidgets(
        'when the Flutter docs load and their icon is still read as it goes on to the sync demo and that loads, '
        "then its surface tells the sync demo's icon.",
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
          final docsIcon = Completer<void>();
          view.iconAnswers.addAll([
            (wait: docsIcon.future, icon: flutterDocsIcon),
            (wait: Future.value(), icon: syncDemoIcon),
          ]);

          await view.goesTo(tester, Uri.parse(flutterTesting));
          await view.loads(tester, Uri.parse(flutterTesting));
          await view.goesTo(tester, Uri.parse(syncDemo));
          await view.loads(tester, Uri.parse(syncDemo));
          await tester.pump();
          docsIcon.complete();
          await tester.pump();

          expect('${told.last.icon}', syncDemoIcon);
        },
      );

      testWidgets(
        'when the Flutter docs load, it goes on to the sync demo while their icon is still read, and their icon then comes, '
        "then its surface tells the sync demo without the docs' icon.",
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
          final docsIcon = Completer<void>();
          view.iconAnswers.add((wait: docsIcon.future, icon: flutterDocsIcon));

          await view.goesTo(tester, Uri.parse(flutterTesting));
          await view.loads(tester, Uri.parse(flutterTesting));
          await view.goesTo(tester, Uri.parse(syncDemo));
          await tester.pump();
          docsIcon.complete();
          await tester.pump();

          expect(
            [
              for (final at in told)
                if ('${at.url}' == syncDemo) at.icon,
            ],
            [null],
          );
        },
      );

      testWidgets(
        'when the Flutter docs show and it goes on to the sync demo, which loads and names its icon before its view says whether it can go back from there, '
        'then its surface tells the sync demo with its icon.',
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
          final history = Completer<void>();
          addTearDown(() {
            if (!history.isCompleted) history.complete();
          });

          await view.goesTo(tester, Uri.parse(flutterTesting));
          await tester.pump();
          view
            ..historyWaits.add(history.future)
            ..iconAnswers.add((wait: Future.value(), icon: syncDemoIcon));
          await view.goesTo(tester, Uri.parse(syncDemo));
          await view.loads(tester, Uri.parse(syncDemo));
          await tester.pump();
          history.complete();
          await tester.pump();

          expect(
            (url: '${told.last.url}', icon: '${told.last.icon}'),
            (url: syncDemo, icon: syncDemoIcon),
          );
        },
      );

      testWidgets(
        'when the Flutter docs load, it goes on to the sync demo and back to the docs while their icon is still read, and their icon then comes, '
        'then its surface tells the docs with no icon.',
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
          final docsIcon = Completer<void>();
          view.iconAnswers.add((wait: docsIcon.future, icon: flutterDocsIcon));

          await view.goesTo(tester, Uri.parse(flutterTesting));
          await view.loads(tester, Uri.parse(flutterTesting));
          await tester.pump();
          await view.goesTo(tester, Uri.parse(syncDemo));
          await tester.pump();
          await view.goesTo(tester, Uri.parse(flutterTesting));
          await tester.pump();
          docsIcon.complete();
          await tester.pump();

          expect(
            (url: '${told.last.url}', icon: told.last.icon),
            (url: flutterTesting, icon: null),
          );
        },
      );
    },
  );
}
