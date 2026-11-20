import 'dart:async';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/page_fixtures.dart';
import '../support/webview.dart';

// A web view's content process ended on a Mac, as WebKit ends one that
// crashed or ran out of memory (A123): every view of the app hears it, as
// it hears Android's renderer going (A93), so that the app runs on and the
// page opens again.

void main() {
  testWidgets("Given a page's view on a Mac's WKWebView, "
      'when WebKit ends its content process, '
      'then its surface tells it went.', (tester) async {
    final view = MacWebViewCreation()..answer(tester);
    var told = 0;
    await showPageView(
      tester,
      size: const Size(800, 600),
      zoom: 1,
      onGone: () => told++,
    );

    await view.contentProcessEnds(tester);
    await tester.pump();

    expect(told, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets("Given a live page's view on a Mac's WKWebView, "
      'when WebKit ends its content process, '
      'then its surface tells it went.', (tester) async {
    final view = MacWebViewCreation()..answer(tester);
    var told = 0;
    await showPageView(
      tester,
      size: const Size(800, 600),
      zoom: 1,
      site: true,
      onGone: () => told++,
    );

    await view.contentProcessEnds(tester);
    await tester.pump();

    expect(told, 1);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets(
    "Given the decisions page rendering off the window on a Mac's WKWebView, "
    'when WebKit ends its content process, '
    'then the render fails.',
    (tester) async {
      final run = MacHeadlessRun()..answer(tester);
      final web = WebPageWeb(FakeBackend());
      addTearDown(web.dispose);
      Object? failed;
      unawaited(
        web
            .render(Uri.parse('http://page.test/p1/v1/${PagesPage.file}'))
            .then((_) {}, onError: (Object error) => failed = error),
      );
      await tester.pump();

      await run.contentProcessEnds(tester);
      await tester.pump();

      expect(failed, isA<StateError>());
    },
    variant: TargetPlatformVariant.only(TargetPlatform.macOS),
  );
}
