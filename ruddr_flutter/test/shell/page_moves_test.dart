import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/page_fixtures.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/webview.dart';
import 'page_failure_test.dart' show decisionsUrl;

// A page of Ruddr's never leaves its view (live.md, *A link on a page*; A727):
// its web view asks the app of each of its moves, on every system, naming the
// press of yours that began it, if any, as WebView2 and Android's do and WebKit
// doesn't. The page's own address goes on, another file its version keeps opens
// in the page's place as you ask for it, what else a press began opens beside
// it, and the rest goes nowhere; and so of the windows it asks for.

/// A page's address on the web, off the decisions page.
const next = 'https://example.com/next';

/// A drawing beside the decisions page, which its version keeps.
final drawing = '${decisionsUrl.resolve('drawing.html')}';

/// The decisions page on the server, its version keeping [drawing] beside it.
FakeBackend withDrawing() => PagesPage.backend(
  filesToo: {
    (PagesPage.id, 2, 'design/decisions/drawing.html'): utf8.encode(
      '<!doctype html><title>Drawing</title>',
    ),
  },
);

/// What a page's view told the app, and its view on its platform's stand-in.
class Shown {
  Shown(this.told);

  final List<PageEvent> told;

  /// The links it asked the app to open, in turn.
  List<SiteLink> get links => [
    for (final event in told)
      if (event case PageLink(:final link)) link,
  ];

  /// How many times it said its view goes to another file of the page's.
  int get asides => told.whereType<PageAside>().length;

  /// The files it said its page lacks, in turn.
  List<String> get lacks => [
    for (final event in told)
      if (event case PageLacks(:final file)) file,
  ];
}

/// Shows the decisions page in a view of [web]'s, [size] big, its page loading
/// from the app's server.
Future<Shown> showDecisions(
  WidgetTester tester, {
  required WebPageWeb web,
  Size size = const Size(800, 600),
}) => showPageAt(tester, decisionsUrl, web: web, size: size);

/// Shows the page the app's server has at [url], as [showDecisions] shows the
/// decisions page; or that file in the place of the page [beside] which it's kept.
Future<Shown> showPageAt(
  WidgetTester tester,
  Uri url, {
  required WebPageWeb web,
  Size size = const Size(800, 600),
  Uri? beside,
}) async {
  addTearDown(web.dispose);
  final told = <PageEvent>[];
  late final PageSurface surface;
  await showPageView(
    tester,
    size: size,
    zoom: 1,
    web: web,
    onPage: told.add,
    onSurface: (made) => surface = made as PageSurface,
  );
  unawaited(surface.load(url, beside: beside).catchError((Object _) {}));
  await tester.pump();
  await tester.pump();
  return Shown(told);
}

/// Whether each page its view said is ready was another file than its page, in turn.
List<bool> readyAsides(Shown page) => [
  for (final event in page.told)
    if (event case PageReady(:final aside)) aside,
];

void main() {
  group(
    'Given a drawing that the decisions page keeps, shown in the place of that page, which the app draws, in a view on WebView2,',
    () {
      late WebViewChannels view;

      setUp(() => view = WebViewChannels(wheelLines: 3));

      Future<Shown> show(WidgetTester tester) {
        view.answer(tester);
        return showPageAt(
          tester,
          Uri.parse(drawing),
          beside: decisionsUrl,
          web: WebPageWeb(withDrawing(), windows: true),
        );
      }

      Future<void> isReadyAt(WidgetTester tester, Uri url) async {
        await view.pageCalls(tester, 'ruddrReady', {
          'address': '',
          'path': url.path,
        });
        await tester.pump();
      }

      testWidgets('when its script is ready, '
          "then the app hears that it's off the page.", (tester) async {
        final page = await show(tester);

        await isReadyAt(tester, Uri.parse(drawing));

        expect(readyAsides(page), [true]);
      });

      testWidgets(
        'when its link back to the decisions page is clicked and that page is ready, '
        "then the app hears that it's on the page.",
        (tester) async {
          final page = await show(tester);
          await isReadyAt(tester, Uri.parse(drawing));

          await view.clicksLink(tester, '$decisionsUrl');
          await isReadyAt(tester, decisionsUrl);

          expect(view.loadsAsked.last, '$decisionsUrl');
          expect(readyAsides(page), [true, false]);
        },
      );
    },
  );

  group("Given the decisions page's view on WebView2,", () {
    late WebViewChannels view;

    setUp(() => view = WebViewChannels(wheelLines: 3));

    Future<Shown> show(WidgetTester tester) {
      view.answer(tester);
      return showDecisions(
        tester,
        web: WebPageWeb(withDrawing(), windows: true),
      );
    }

    testWidgets(
      'when its script moves it to example.com as you press a button, '
      'then the view stays, and the app hears of that address to open in front.',
      (tester) async {
        final page = await show(tester);

        final goesOn = await view.moves(tester, next, byPress: true);

        expect(goesOn, isFalse);
        expect(page.links, [SiteLink(Uri.parse(next), LinkWay.front)]);
      },
    );

    testWidgets(
      'when its script moves it to example.com with no press of yours, '
      'then the view stays, and the app hears of nothing to open.',
      (tester) async {
        final page = await show(tester);

        final goesOn = await view.moves(tester, next, byPress: false);

        expect(goesOn, isFalse);
        expect(page.links, isEmpty);
      },
    );

    testWidgets(
      'when its form posts to example.com in the view itself as you press its button, '
      'then the view stays, and the app hears of nothing to open.',
      (tester) async {
        final page = await show(tester);

        final goesOn = await view.moves(
          tester,
          next,
          method: 'POST',
          byPress: true,
        );

        expect(goesOn, isFalse);
        expect(page.links, isEmpty);
      },
    );

    testWidgets('when its script loads it again, at another part, '
        'then it goes on.', (tester) async {
      await show(tester);

      final goesOn = await view.moves(
        tester,
        '$decisionsUrl#d-card',
        byPress: false,
      );

      expect(goesOn, isTrue);
    });

    testWidgets(
      'when its link to a drawing its version keeps is clicked, '
      "then the view goes to the drawing, and the app hears that it's off the page.",
      (tester) async {
        final page = await show(tester);

        await view.clicksLink(tester, drawing);
        final goesOn = await view.moves(tester, drawing, byPress: true);

        expect(
          (asked: view.loadsAsked.last, goesOn: goesOn, asides: page.asides),
          (asked: drawing, goesOn: true, asides: 1),
        );
      },
    );

    testWidgets(
      'when its script moves it to a drawing its version keeps with no press of yours, '
      'then the view stays on the page.',
      (tester) async {
        final page = await show(tester);

        final goesOn = await view.moves(tester, drawing, byPress: false);

        expect(
          (goesOn: goesOn, asides: page.asides, links: page.links.length),
          (goesOn: false, asides: 0, links: 0),
        );
      },
    );

    testWidgets(
      'when its link to a drawing its version keeps is clicked, and the drawing fails to load, '
      "then the app hears that it's off the page, and then that it couldn't open.",
      (tester) async {
        final page = await show(tester);

        await view.clicksLink(tester, drawing);
        await view.moves(tester, drawing, byPress: true);
        await view.tells(tester, unreachedCall(Uri.parse(drawing), -6));
        await tester.pump();

        expect(
          [
            for (final event in page.told)
              if (event case PageAside() || PageFailed()) event.runtimeType,
          ],
          [PageAside, PageFailed],
        );
      },
    );

    testWidgets(
      "when its link to other.html, which its version doesn't keep, is clicked, "
      'then the view stays, and the app hears which file it lacks.',
      (tester) async {
        final page = await show(tester);
        final loads = view.loadsAsked.length;

        await view.clicksLink(tester, '${decisionsUrl.resolve('other.html')}');

        expect(
          (
            lacks: page.lacks.join(', '),
            loads: view.loadsAsked.length - loads,
            asides: page.asides,
          ),
          (lacks: 'other.html', loads: 0, asides: 0),
        );
      },
    );

    testWidgets(
      'when a move of its that the app stopped is told as a load of its own page that failed, as WebView2 tells it, '
      "then the app hears of no page that couldn't open.",
      (tester) async {
        final page = await show(tester);
        await view.moves(tester, next, byPress: true);

        await view.tells(tester, unreachedCall(decisionsUrl, -6));
        await tester.pump();

        expect(page.told.whereType<PageFailed>(), isEmpty);
      },
    );

    testWidgets(
      'when it asks for a window at example.com as you press a link to _blank, '
      'then the app takes the window, to open in front.',
      (tester) async {
        final page = await show(tester);

        final taken = await view.asksWindow(
          tester,
          next,
          window: 7,
          byPress: true,
        );

        expect(taken, isTrue);
        expect(page.links, [
          SiteLink(Uri.parse(next), LinkWay.front, window: 7),
        ]);
      },
    );

    testWidgets(
      'when its script asks for a window at example.com with no press of yours, which the plugin then loads in the view as its own, '
      'then the app takes none, the view stays, and the app hears of nothing to open.',
      (tester) async {
        final page = await show(tester);

        final taken = await view.asksWindow(
          tester,
          next,
          window: 7,
          byPress: false,
        );
        // WebView2 counts a load its host asks for as a press of yours.
        final goesOn = await view.moves(tester, next, byPress: true);

        expect(
          (taken: taken, goesOn: goesOn, links: page.links.length),
          (taken: false, goesOn: false, links: 0),
        );
      },
    );

    testWidgets(
      'when it asks for a window at a drawing its version keeps as you press a button, which the plugin then loads in the view, '
      "then the view goes to the drawing, and the app hears that it's off the page.",
      (tester) async {
        final page = await show(tester);

        final taken = await view.asksWindow(
          tester,
          drawing,
          window: 7,
          byPress: true,
        );
        final goesOn = await view.moves(tester, drawing, byPress: true);

        expect(
          (taken: taken, goesOn: goesOn, asides: page.asides),
          (taken: false, goesOn: true, asides: 1),
        );
      },
    );
  });

  testWidgets(
    "Given the decisions page's view on WebView2 in the demo, which opens no web pages, "
    'when it asks for a window at example.com as you press a link, which the plugin then loads in the view, '
    'then the app takes no window, the view stays, and the app hears of the address once.',
    (tester) async {
      final view = WebViewChannels(wheelLines: 3)..answer(tester);
      final page = await showDecisions(
        tester,
        web: WebPageWeb(withDrawing(), windows: true, opensWindows: false),
      );

      final taken = await view.asksWindow(
        tester,
        next,
        window: 7,
        byPress: true,
      );
      final goesOn = await view.moves(tester, next, byPress: true);

      expect((taken: taken, goesOn: goesOn), (taken: false, goesOn: false));
      expect(page.links, [SiteLink(Uri.parse(next), LinkWay.front)]);
    },
  );

  group("Given the decisions page's view on Android,", () {
    late AndroidWebViewCreation view;

    setUp(() => view = AndroidWebViewCreation());

    Future<Shown> show(WidgetTester tester) {
      view.answer(tester);
      return showDecisions(
        tester,
        web: WebPageWeb(withDrawing()),
        size: phoneDrawing,
      );
    }

    testWidgets(
      'when its script moves it to example.com as you tap a button, '
      'then the view stays, and the app hears of that address to open in front.',
      (tester) async {
        final page = await show(tester);

        final goesOn = await view.moves(tester, next, byPress: true);

        expect(goesOn, isFalse);
        expect(page.links, [SiteLink(Uri.parse(next), LinkWay.front)]);
      },
    );

    testWidgets('when its script moves it to example.com with no tap of yours, '
        'then the view stays, and the app hears of nothing to open.', (
      tester,
    ) async {
      final page = await show(tester);

      final goesOn = await view.moves(tester, next, byPress: false);

      expect(goesOn, isFalse);
      expect(page.links, isEmpty);
    });

    testWidgets('when a frame in it goes to another page, '
        'then it goes on, in its frame.', (tester) async {
      await show(tester);

      final goesOn = await view.moves(
        tester,
        next,
        main: false,
        byPress: false,
      );

      expect(goesOn, isTrue);
    });
  });

  group("Given the decisions page's view on a Mac,", () {
    late MacWebViewCreation view;

    setUp(() => view = MacWebViewCreation());

    Future<Shown> show(WidgetTester tester) {
      view.answer(tester);
      return showDecisions(tester, web: WebPageWeb(withDrawing()));
    }

    testWidgets('when its link to example.com is clicked, '
        'then the app hears of that address to open in front.', (tester) async {
      final page = await show(tester);

      await view.clicksLink(tester, next);

      expect(page.links, [SiteLink(Uri.parse(next), LinkWay.front)]);
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

    testWidgets(
      'when its script moves it to example.com, WebKit saying nothing of a press, '
      'then the view stays, and the app hears of nothing to open.',
      (tester) async {
        final page = await show(tester);

        final goesOn = await view.moves(tester, next);

        expect(goesOn, isFalse);
        expect(page.links, isEmpty);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.macOS),
    );

    testWidgets('when its link to a drawing its version keeps is clicked, '
        'then the view goes to the drawing.', (tester) async {
      await show(tester);

      await view.clicksLink(tester, drawing);
      final goesOn = await view.moves(tester, drawing);

      expect(
        (asked: view.loadsAsked.last, goesOn: goesOn),
        (asked: drawing, goesOn: true),
      );
    }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));
  });
}
