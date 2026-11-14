import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/links.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../phone/page_screen_test.dart' show listPagesFromAppBar;
import '../shell/chat_links_test.dart' show artifacts, linkRow, links;
import '../shell/new_page_test.dart' show newPageField;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;
import 'live_pages_test.dart' show drawLive, twoKept;

// The chat's links in its Pages as design page 19's `links` draws them
// (L118): its open pages, its artifacts and its links, each group's first
// five and the rest under "N more"; a link rested on, its × with its tip;
// a new page's field with this chat's links that match under it; and the
// phone's Pages. Made-up sites and artifacts, each a still.

/// Design pages with the artifact's line, seven artifacts published and
/// seven links gone by, two of them local.
FakeBackend linksBackend() => artifactBackend()
  ..chatLinks[PagesPage.chat.id] = ChatLinks(
    artifacts: artifacts,
    links: links,
  );

/// Draws Design pages' Pages in [brightness], the sync demo and the pull
/// request kept open beside the artifact, with its artifacts and links.
Future<void> drawLinks(WidgetTester tester, Brightness brightness) async {
  await drawLive(tester, brightness, pages: twoKept, backend: linksBackend());
  await tester.tap(inLiveHead(find.bySemanticsLabel('Back to Pages')));
  await letPageSettle(tester);
}

/// Scrolls the chat's Pages down to its links' fold.
Future<void> scrollToLinks(WidgetTester tester) async {
  await tester.ensureVisible(
    find.descendant(of: pagesList, matching: find.text('2 more')).last,
  );
  await letPageSettle(tester);
}

/// Draws Design pages in [brightness] with a live page open, its new
/// page's field holding drift, two of the chat's links under it.
Future<void> drawMatches(WidgetTester tester, Brightness brightness) async {
  final web = await drawLive(tester, brightness, backend: linksBackend());
  web.shownSite.press(SiteKey.newPage);
  await letPageSettle(tester);
  await tester.enterText(newPageField, 'drift');
  await tester.pump();
}

/// Draws Design pages' Pages on the phone in [brightness], with its
/// artifacts and links.
Future<void> drawPhoneLinks(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(tester, linksBackend(), siteWeb());
  await showChat(tester, PagesPage.chat.id);
  await listPagesFromAppBar(tester);
}

void main() {
  testWidgets(
    "Given Design pages' Pages with its open pages, artifacts and links, "
    'in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLinks(tester, Brightness.light);

      expect(await captureWindow(tester, 'plinks.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' Pages with its open pages, artifacts and links, "
    'in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLinks(tester, Brightness.dark);

      expect(await captureWindow(tester, 'plinks.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' Pages, the pointer resting on the pull request's link, "
    'in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLinks(tester, Brightness.light);
      await scrollToLinks(tester);
      final mouse = await restOn(
        tester,
        linkRow('github.com/acme/pebble_sync/pull/203'),
      );
      await mouse.moveTo(tester.getCenter(find.byTooltip('Remove from Pages')));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);

      expect(
        await captureWindow(tester, 'plinks-remove.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Design pages' Pages, the pointer resting on the pull request's link, "
    'in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLinks(tester, Brightness.dark);
      await scrollToLinks(tester);
      final mouse = await restOn(
        tester,
        linkRow('github.com/acme/pebble_sync/pull/203'),
      );
      await mouse.moveTo(tester.getCenter(find.byTooltip('Remove from Pages')));
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);

      expect(await captureWindow(tester, 'plinks-remove.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given a new page's field holding drift, the chat's links under it, "
    'in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMatches(tester, Brightness.light);

      expect(await captureWindow(tester, 'plinks-new.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given a new page's field holding drift, the chat's links under it, "
    'in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawMatches(tester, Brightness.dark);

      expect(await captureWindow(tester, 'plinks-new.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' Pages on the phone with its artifacts and links, "
    'in the light theme, '
    'when the window is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await drawPhoneLinks(tester, Brightness.light);

      expect(await captureWindow(tester, 'plinks-phone.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages' Pages on the phone with its artifacts and links, "
    'in the dark theme, '
    'when the window is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await drawPhoneLinks(tester, Brightness.dark);

      expect(await captureWindow(tester, 'plinks-phone.dark'), phoneDrawing);
    },
  );
}
