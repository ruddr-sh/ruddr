import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:ruddr_flutter/src/shell/page_web.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/zoom.dart' show Unzoomed;

import '../support/captures.dart' show paintWindow;
import '../support/motion.dart' show motionLimit;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/webview.dart';

// Behind a page's view stands the page's own ground, which shows where the
// panel grew and the view hasn't drawn yet (motion.md, *Side panel*; L765). The
// tests' views draw nothing, so the ground is what shows. What a page tells of
// it is page_ground_script_test's.

const _navy = Color(0xFF123456);
const _cream = Color(0xFFFBF3E4);

/// The colour that shows by the left foot of the place of the view on show,
/// clear of a face in its middle.
Future<Color> _shownAtFoot(WidgetTester tester) async {
  final place = tester.getRect(find.byType(Unzoomed).last);
  return (await paintWindow(
    tester,
  )).at(place.bottomLeft + const Offset(24, -24));
}

/// The app's colours, as the pane on show takes them.
Palette _palette(WidgetTester tester) =>
    Palette.of(tester.element(find.byType(Unzoomed).last));

void main() {
  group("Given Design pages' page open in the panel,", () {
    testWidgets('when it tells that its ground is navy, '
        'then navy stands behind its view.', (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(), web);
      await openPageIn(tester);

      web.shown.ground.value = _navy;
      await tester.pump();

      expect(await _shownAtFoot(tester), _navy);
    });

    testWidgets('when it tells navy, and then cream as it changes theme, '
        'then cream stands behind its view.', (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(), web);
      await openPageIn(tester);

      web.shown.ground.value = _navy;
      await tester.pump();
      web.shown.ground.value = _cream;
      await tester.pump();

      expect(await _shownAtFoot(tester), _cream);
    });

    testWidgets('when it tells navy, and then that it has none, '
        "then the panel's own ground stands behind its view.", (tester) async {
      final web = FakePageWeb();
      await startWithPage(tester, PagesPage.backend(), web);
      await openPageIn(tester);

      web.shown.ground.value = _navy;
      await tester.pump();
      web.shown.ground.value = null;
      await tester.pump();

      expect(await _shownAtFoot(tester), _palette(tester).well);
    });
  });

  testWidgets(
    "Given Design pages' page on its way into the panel, the face that waits for it on show, "
    'when it tells that its ground is navy before it is in, '
    "then the panel's own ground still stands with the face.",
    (tester) async {
      final web = FakePageWeb()..loadTakes = const Duration(seconds: 5);
      await startWithPage(tester, PagesPage.backend(), web);
      await openPageIn(tester);
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);

      web.shown.ground.value = _navy;
      await tester.pump();
      final shown = await _shownAtFoot(tester);
      // Its load ends within the test.
      await tester.pump(const Duration(seconds: 5));
      await letPageSettle(tester);

      expect(shown, _palette(tester).well);
    },
  );

  testWidgets("Given the artifact's site open in Design pages' panel, "
      'when its ground is read as navy, '
      'then navy stands behind its view.', (tester) async {
    final web = siteWeb();
    await startWithPage(tester, artifactBackend(), web);
    await openLink(tester, ClaudeArtifact.url);

    web.shownSite.ground.value = _navy;
    await tester.pump();

    expect(await _shownAtFoot(tester), _navy);
  });

  testWidgets("Given a page's view on WebView2, "
      'when its script tells navy, '
      "then its surface's ground is navy.", (tester) async {
    final channels = WebViewChannels(wheelLines: 3)..answer(tester);
    late WebSurface view;
    await showPageView(
      tester,
      size: const Size(600, 400),
      zoom: 1,
      onSurface: (surface) => view = surface,
    );

    await channels.pageCalls(tester, 'ruddrGround', {
      'ground': [0x12, 0x34, 0x56],
    });

    expect(view.ground.value, _navy);
  });

  group("Given a site's view on WebView2, its page painted navy,", () {
    testWidgets('when its page has loaded, '
        "then its surface's ground is navy.", (tester) async {
      final (:channels, :view) = await _showSite(tester);

      await _loads(tester, channels);

      expect(view.ground.value, _navy);
    });

    testWidgets('when its page has loaded, and it takes the dark scheme, '
        'then its ground is read again, once the page has turned.', (
      tester,
    ) async {
      final (:channels, :view) = await _showSite(tester);
      await _loads(tester, channels);

      await view.scheme(Brightness.dark);
      await tester.pump();

      expect(channels.pageRunsOf(siteGround), [
        {'turned': false},
        {'turned': true},
      ]);
    });
  });
}

/// A site's view on WebView2, whose page answers that its ground is navy.
Future<({WebViewChannels channels, WebSurface view})> _showSite(
  WidgetTester tester,
) async {
  final channels = WebViewChannels(
    wheelLines: 3,
    page: (call) async => call.method == 'callAsyncJavaScript'
        ? '{"value":[18,52,86],"error":null}'
        : null,
  )..answer(tester);
  late WebSurface view;
  await showPageView(
    tester,
    size: const Size(600, 400),
    zoom: 1,
    site: true,
    onSurface: (surface) => view = surface,
  );
  return (channels: channels, view: view);
}

/// Has the view's page go to a site and load there, as WebView2 tells it.
Future<void> _loads(WidgetTester tester, WebViewChannels channels) async {
  const url = 'https://harbor.example/tides';
  await channels.tells(
    tester,
    const MethodCall('onUpdateVisitedHistory', {'url': url, 'isReload': false}),
  );
  await tester.pump();
  await channels.tells(tester, const MethodCall('onLoadStop', {'url': url}));
  await tester.pump();
}
