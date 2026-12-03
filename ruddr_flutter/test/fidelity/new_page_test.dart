import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../shell/copy_test.dart' show selectWithMouse;
import '../shell/new_page_test.dart'
    show brief, ctrlTInComposer, newPageField, plusInPages, said, withSaid;
import '../support/app.dart';
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/system.dart';
import 'live_pages_test.dart' show drawLive, twoKept;

// A new page as design page 19 draws it (L119): its field in the head with
// words typed, the search under it and how it takes them; the engine's
// menu; the title's list with New page; + at the strip's end; and Search
// beside Copy on words selected in the chat. Made-up sites, each a still.
// Then as Ctrl+T asks for one in a chat with no page, its field alone, and
// + in the head of the chat's Pages, its tip showing (A109).

/// Draws Design pages in [brightness] with a live page open, its new
/// page's field holding words.
Future<void> drawNewPage(WidgetTester tester, Brightness brightness) async {
  final web = await drawLive(tester, brightness);
  web.shownSite.press(SiteKey.newPage);
  await letPageSettle(tester);
  await tester.enterText(newPageField, 'drift transaction isolation');
  await tester.pump();
}

/// Draws Brief in [brightness], a chat with no page, after Ctrl+T in its
/// composer: the panel open on a new page's field alone, holding words.
Future<void> drawAlone(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, withSaid(), siteWeb(), frame: FakeFrame());
  await showChat(tester, brief);
  await ctrlTInComposer(tester);
  await letPageSettle(tester);
  await tester.enterText(newPageField, 'drift transaction isolation');
  await tester.pump();
}

/// Draws Design pages in [brightness] with its Pages in the panel, the
/// pointer resting on + in their head, its tip showing.
Future<void> drawPlus(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, withSaid(), siteWeb(), frame: FakeFrame());
  await goThrough(tester, PanelKind.pages);
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(plusInPages));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump(motionLimit);
}

/// Draws Design pages in [brightness] with its agent's line selected and
/// its menu open, Search beside Copy.
Future<void> drawSelected(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, withSaid(), siteWeb(), frame: FakeFrame());
  await selectWithMouse(tester, from: find.text(said), to: find.text(said));
  final mouse = await tester.startGesture(
    tester.getCenter(find.text(said)),
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await mouse.up();
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets("Given a new page's field holding words, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNewPage(tester, Brightness.light);

    expect(await captureWindow(tester, 'l119-new.light'), desktopDrawing);
  });

  testWidgets("Given a new page's field holding words, in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNewPage(tester, Brightness.dark);

    expect(await captureWindow(tester, 'l119-new.dark'), desktopDrawing);
  });

  testWidgets("Given a new page's engine menu open, in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    await drawNewPage(tester, Brightness.light);
    await tester.tap(inNewPageOptions(find.text('your search engine')));
    await letPageSettle(tester);

    expect(await captureWindow(tester, 'l119-engine.light'), desktopDrawing);
  });

  testWidgets(
    "Given a live page's title list open, New page in it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLive(tester, Brightness.light);
      await tester.tap(inLiveHead(find.text('Search flow map')));
      await letPageSettle(tester);

      expect(await captureWindow(tester, 'l119-list.light'), desktopDrawing);
    },
  );

  testWidgets(
    'Given three live pages in the strip, + at its end, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawLive(tester, Brightness.light, pages: twoKept);

      expect(await captureWindow(tester, 'l119-strip.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given words selected in the chat, its menu open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSelected(tester, Brightness.light);

      expect(await captureWindow(tester, 'l119-select.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given words selected in the chat, its menu open, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawSelected(tester, Brightness.dark);

      expect(await captureWindow(tester, 'l119-select.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given a new page's field alone in Brief's panel, holding words, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawAlone(tester, Brightness.light);

      expect(await captureWindow(tester, 'a109-alone.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given a new page's field alone in Brief's panel, holding words, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawAlone(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a109-alone.dark'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' Pages in the panel, the pointer on + in their head, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPlus(tester, Brightness.light);

      expect(await captureWindow(tester, 'a109-plus.light'), desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages' Pages in the panel, the pointer on + in their head, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await drawPlus(tester, Brightness.dark);

      expect(await captureWindow(tester, 'a109-plus.dark'), desktopDrawing);
    },
  );
}
