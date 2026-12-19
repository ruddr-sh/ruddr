import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import 'package:ruddr_flutter/src/phone/live_page_screen.dart';

import '../shell/live_pages_test.dart' show fromMore, leaveAndComeBack;
import 'pages_test.dart' show decodeStill;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Live pages as design page 19 draws them (L105): the head at rest and its
// ⋯, its address, the tabs, many of them, the line after a sleep, and the
// chat's Pages with its open pages; on the phone (A93), a live page's
// screen, its open pages' sheet and its ⋯. Made-up sites, each a still.

/// A page Design pages kept open, asleep, from the window before: its
/// address and title, pinned when [pinned].
LivePage kept(int id, String address, String title, {bool pinned = false}) =>
    LivePage(
      id: id,
      chat: PagesPage.chat.id,
      url: Uri.parse(address),
      title: title,
      pinned: pinned,
      asleep: true,
    );

/// The two pages Design pages kept: the sync demo, pinned, and a pull
/// request.
List<LivePage> get twoKept => [
  kept(1, 'http://localhost:5173/#/uploads', 'Sync demo', pinned: true),
  kept(
    2,
    'https://github.com/acme/pebble_sync/pull/203',
    'Retry the chip on the last error · #203',
  ),
];

/// Draws Design pages in [brightness], on [backend], else with the
/// artifact's line alone, the pages in [pages] kept from the window
/// before, then the artifact opened from its line, titled Search flow map.
Future<FakePageWeb> drawLive(
  WidgetTester tester,
  Brightness brightness, {
  List<LivePage> pages = const [],
  FakeBackend? backend,
}) async {
  final web = siteWeb()..siteTitles[ClaudeArtifact.url] = 'Search flow map';
  final keeps = KeptLivePages()
    ..kept = LivePagesFile.encode(LivePages(pages: pages));
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: backend ?? artifactBackend(),
    frame: FakeFrame(),
    clock: drawingClock(PagesPage.v2Entry.at.add(const Duration(minutes: 4))),
    overrides: [pageWebProvider.overrideWithValue(web), ...keeps.startsWith],
  );
  await readDecisions(tester);
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(artifactLine);
  await letPageSettle(tester);
  await decodeStill(tester);
  return web;
}

/// Draws Design pages on the phone in [brightness], on [backend], else with
/// the artifact's line alone, the pages in [pages] kept from the window before,
/// then the artifact opened from its line on its own screen, titled Search
/// flow map (A93).
Future<FakePageWeb> drawLivePhone(
  WidgetTester tester,
  Brightness brightness, {
  List<LivePage> pages = const [],
  FakeBackend? backend,
}) async {
  final web = FakePageWeb()
    ..siteStill = siteStill(
      width: phoneDrawing.width.round(),
      height: phoneDrawing.height.round(),
    )
    ..siteTitles[ClaudeArtifact.url] = 'Search flow map';
  final keeps = KeptLivePages()
    ..kept = LivePagesFile.encode(LivePages(pages: pages));
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(
    tester,
    backend ?? artifactBackend(),
    web,
    overrides: keeps.startsWith,
  );
  await showChat(tester, PagesPage.chat.id);
  await tester.tap(artifactLine);
  await letPageSettle(tester);
  await decodeStill(tester);
  return web;
}

/// The many pages Design pages kept: two pinned, then six more.
List<LivePage> get manyKept => [
  kept(1, 'http://localhost:5173/#/uploads', 'Sync demo', pinned: true),
  kept(2, 'http://localhost:5174/#/batches', 'Batch sizes', pinned: true),
  for (var i = 3; i <= 8; i++)
    kept(i, 'https://example.com/notes/$i', 'Notes $i'),
];

void main() {
  readsSemantics();

  testWidgets("Given a live page's ⋯ open in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.light);
    await tester.tap(inLiveHead(find.bySemanticsLabel('More')));
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-menu.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a live page's ⋯ open in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.dark);
    await tester.tap(inLiveHead(find.bySemanticsLabel('More')));
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-menu.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a live page's address in its head in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.light);
    await fromMore(tester, 'Address…');

    final size = await captureWindow(tester, 'plive-address.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given a live page's address in its head in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.dark);
    await fromMore(tester, 'Address…');

    final size = await captureWindow(tester, 'plive-address.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given three live pages as tabs, one pinned and one asleep, '
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.light, pages: twoKept);

    final size = await captureWindow(tester, 'plive-tabs.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given three live pages as tabs, one pinned and one asleep, '
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.dark, pages: twoKept);

    final size = await captureWindow(tester, 'plive-tabs.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given nine live pages, the rest under N more, open, '
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.light, pages: manyKept);
    await tester.tap(inLiveHead(find.textContaining('more')));
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-more.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given nine live pages, the rest under N more, open, '
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.dark, pages: manyKept);
    await tester.tap(inLiveHead(find.textContaining('more')));
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-more.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a live page that slept 30 minutes away, come back to, '
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.light);
    await leaveAndComeBack(tester, away: LiveLimits.away);
    await decodeStill(tester);

    final size = await captureWindow(tester, 'plive-slept.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given a live page that slept 30 minutes away, come back to, '
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.dark);
    await leaveAndComeBack(tester, away: LiveLimits.away);
    await decodeStill(tester);

    final size = await captureWindow(tester, 'plive-slept.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Design pages' Pages with three pages open, "
      'in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.light, pages: twoKept);
    await tester.tap(pagesButton);
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-open.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Design pages' Pages with three pages open, "
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.dark, pages: twoKept);
    await tester.tap(pagesButton);
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-open.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given a live page on its own screen on the phone, two more open in its chat, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawLivePhone(tester, Brightness.light, pages: twoKept);

      final size = await captureWindow(tester, 'plive-phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a live page on its own screen on the phone, two more open in its chat, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawLivePhone(tester, Brightness.dark, pages: twoKept);

      final size = await captureWindow(tester, 'plive-phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a live page's open pages in their sheet on the phone, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawLivePhone(tester, Brightness.light, pages: twoKept);
      await tester.tap(find.byType(LiveOpenPages));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'plive-phone-open.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a live page's open pages in their sheet on the phone, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await drawLivePhone(tester, Brightness.dark, pages: twoKept);
      await tester.tap(find.byType(LiveOpenPages));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'plive-phone-open.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given a live page's ⋯ open on the phone, in the light theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawLivePhone(tester, Brightness.light, pages: twoKept);
    await tester.tap(
      find.descendant(
        of: find.byType(LivePageScreen),
        matching: find.bySemanticsLabel('More'),
      ),
    );
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-phone-menu.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given a live page's ⋯ open on the phone, in the dark theme, "
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    await drawLivePhone(tester, Brightness.dark, pages: twoKept);
    await tester.tap(
      find.descendant(
        of: find.byType(LivePageScreen),
        matching: find.bySemanticsLabel('More'),
      ),
    );
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-phone-menu.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given the sync demo at localhost:5173 opened from Design pages on the phone, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      final web = await drawLivePhone(tester, Brightness.light);
      web.siteTitles[Uri.parse('http://localhost:5173/#/uploads')] =
          'Sync demo';
      await openLink(tester, Uri.parse('http://localhost:5173/#/uploads'));
      await decodeStill(tester);

      final size = await captureWindow(tester, 'plive-phone-localhost.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the sync demo at localhost:5173 opened from Design pages on the phone, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      final web = await drawLivePhone(tester, Brightness.dark);
      web.siteTitles[Uri.parse('http://localhost:5173/#/uploads')] =
          'Sync demo';
      await openLink(tester, Uri.parse('http://localhost:5173/#/uploads'));
      await decodeStill(tester);

      final size = await captureWindow(tester, 'plive-phone-localhost.dark');

      expect(size, phoneDrawing);
    },
  );
}
