import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/live_pages.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/live_pages_test.dart' show fromMore, leaveAndComeBack;
import 'pages_test.dart' show decodeStill;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';

// Live pages as design page 19 draws them (L105): the head at rest and its
// ⋯, its address, the tabs, many of them, the line after a sleep, and the
// chat's Pages with its open pages. Made-up sites, each a still.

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

/// Draws Design pages in [brightness], the pages in [pages] kept from the
/// window before, then the artifact opened from its line, titled
/// Search flow map.
Future<FakePageWeb> drawLive(
  WidgetTester tester,
  Brightness brightness, {
  List<LivePage> pages = const [],
}) async {
  final web = siteWeb()..siteTitles[ClaudeArtifact.url] = 'Search flow map';
  final keeps = KeptLivePages()
    ..kept = LivePagesFile.encode(LivePages(pages: pages));
  setDesktopDrawingSize(tester);
  setSystemBrightness(tester, brightness);
  await pumpApp(
    tester,
    backend: artifactBackend(),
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

/// The many pages Design pages kept: two pinned, then six more.
List<LivePage> get manyKept => [
  kept(1, 'http://localhost:5173/#/uploads', 'Sync demo', pinned: true),
  kept(2, 'http://localhost:5174/#/batches', 'Batch sizes', pinned: true),
  for (var i = 3; i <= 8; i++)
    kept(i, 'https://example.com/notes/$i', 'Notes $i'),
];

void main() {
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
    await tester.tap(inLiveHead(find.bySemanticsLabel('Back to Pages')));
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-open.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given Design pages' Pages with three pages open, "
      'in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawLive(tester, Brightness.dark, pages: twoKept);
    await tester.tap(inLiveHead(find.bySemanticsLabel('Back to Pages')));
    await letPageSettle(tester);

    final size = await captureWindow(tester, 'plive-open.dark');

    expect(size, desktopDrawing);
  });
}
