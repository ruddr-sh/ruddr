import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../shell/artifacts_in_pages_test.dart' show pebbleSyncsOthers;
import '../support/app.dart';
import '../support/artifact_fixtures.dart';
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/pictured_fixtures.dart';
import '../support/system.dart';
import 'doors_test.dart' show navigationDrawing;

// Artifacts in Pages, beside design page 15's round 2
// (design/gallery/round2.html), each under the page's state and lane, by
// its width: chat, Design pages' Pages with its seven artifacts; project,
// Sync performance's, its artifacts alone, pebble_sync's others opened;
// list, Sync performance's on the phone; each as a list (a), pictures on
// the rows (b) and a gallery (c).

/// Design pages open in [brightness] in a desktop window as wide as page
/// 15 draws it, its Pages open in [style], the server's.
Future<void> showChatState(
  WidgetTester tester,
  Brightness brightness,
  PagesStyle style,
) async {
  setSystemBrightness(tester, brightness);
  final backend = Artifacts.backend()..pagesStyles[false] = style;
  await startWithPage(
    tester,
    backend,
    FakePageWeb(),
    frame: FakeFrame(),
    size: navigationDrawing,
  );
  await openPages(tester);
  await decodePictures(tester);
}

/// Sync performance open in [brightness] in a desktop window as wide as
/// page 15 draws it, its Pages open in [style], the server's, and
/// pebble_sync's other pages and artifacts opened.
Future<void> showProjectState(
  WidgetTester tester,
  Brightness brightness,
  PagesStyle style,
) async {
  setSystemBrightness(tester, brightness);
  final backend = Artifacts.backend()..pagesStyles[false] = style;
  await startWithPage(
    tester,
    backend,
    FakePageWeb(),
    frame: FakeFrame(),
    size: navigationDrawing,
  );
  await showChat(tester, Artifacts.syncPerformance.id);
  await openPages(tester);
  await tester.tap(pebbleSyncsOthers);
  await letPageSettle(tester);
  await decodePictures(tester);
}

/// Sync performance on the phone in [brightness], its Pages open in
/// [style], the server's for the phone.
Future<void> showListState(
  WidgetTester tester,
  Brightness brightness,
  PagesStyle style,
) async {
  setSystemBrightness(tester, brightness);
  final backend = Artifacts.backend()..pagesStyles[true] = style;
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showChat(tester, Artifacts.syncPerformance.id);
  await goThrough(tester, PanelKind.pages);
  await decodePictures(tester);
}

void main() {
  testWidgets("Given Design pages' Pages a list in the light theme, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showChatState(tester, Brightness.light, PagesStyle.list);

    expect(
      await captureWindow(tester, 'a99/chat.a.1600.light'),
      navigationDrawing,
    );
  });

  testWidgets("Given Design pages' Pages a list in the dark theme, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showChatState(tester, Brightness.dark, PagesStyle.list);

    expect(
      await captureWindow(tester, 'a99/chat.a.1600.dark'),
      navigationDrawing,
    );
  });

  testWidgets("Given Design pages' Pages in pictures in the light theme, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showChatState(tester, Brightness.light, PagesStyle.pictures);

    expect(
      await captureWindow(tester, 'a99/chat.b.1600.light'),
      navigationDrawing,
    );
  });

  testWidgets("Given Design pages' Pages in pictures in the dark theme, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showChatState(tester, Brightness.dark, PagesStyle.pictures);

    expect(
      await captureWindow(tester, 'a99/chat.b.1600.dark'),
      navigationDrawing,
    );
  });

  testWidgets("Given Design pages' Pages a gallery in the light theme, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showChatState(tester, Brightness.light, PagesStyle.gallery);

    expect(
      await captureWindow(tester, 'a99/chat.c.1600.light'),
      navigationDrawing,
    );
  });

  testWidgets("Given Design pages' Pages a gallery in the dark theme, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showChatState(tester, Brightness.dark, PagesStyle.gallery);

    expect(
      await captureWindow(tester, 'a99/chat.c.1600.dark'),
      navigationDrawing,
    );
  });

  testWidgets(
    "Given Sync performance's Pages a list, pebble_sync's others opened, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showProjectState(tester, Brightness.light, PagesStyle.list);

      expect(
        await captureWindow(tester, 'a99/project.a.1600.light'),
        navigationDrawing,
      );
    },
  );

  testWidgets(
    "Given Sync performance's Pages a list, pebble_sync's others opened, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showProjectState(tester, Brightness.dark, PagesStyle.list);

      expect(
        await captureWindow(tester, 'a99/project.a.1600.dark'),
        navigationDrawing,
      );
    },
  );

  testWidgets(
    "Given Sync performance's Pages in pictures, pebble_sync's others opened, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showProjectState(tester, Brightness.light, PagesStyle.pictures);

      expect(
        await captureWindow(tester, 'a99/project.b.1600.light'),
        navigationDrawing,
      );
    },
  );

  testWidgets(
    "Given Sync performance's Pages in pictures, pebble_sync's others opened, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showProjectState(tester, Brightness.dark, PagesStyle.pictures);

      expect(
        await captureWindow(tester, 'a99/project.b.1600.dark'),
        navigationDrawing,
      );
    },
  );

  testWidgets(
    "Given Sync performance's Pages a gallery, pebble_sync's others opened, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showProjectState(tester, Brightness.light, PagesStyle.gallery);

      expect(
        await captureWindow(tester, 'a99/project.c.1600.light'),
        navigationDrawing,
      );
    },
  );

  testWidgets(
    "Given Sync performance's Pages a gallery, pebble_sync's others opened, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showProjectState(tester, Brightness.dark, PagesStyle.gallery);

      expect(
        await captureWindow(tester, 'a99/project.c.1600.dark'),
        navigationDrawing,
      );
    },
  );

  testWidgets(
    "Given Sync performance's Pages a list on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showListState(tester, Brightness.light, PagesStyle.list);

      expect(await captureWindow(tester, 'a99/list.a.412.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync performance's Pages a list on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showListState(tester, Brightness.dark, PagesStyle.list);

      expect(await captureWindow(tester, 'a99/list.a.412.dark'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync performance's Pages in pictures on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showListState(tester, Brightness.light, PagesStyle.pictures);

      expect(await captureWindow(tester, 'a99/list.b.412.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync performance's Pages in pictures on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showListState(tester, Brightness.dark, PagesStyle.pictures);

      expect(await captureWindow(tester, 'a99/list.b.412.dark'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync performance's Pages a gallery on the phone, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showListState(tester, Brightness.light, PagesStyle.gallery);

      expect(await captureWindow(tester, 'a99/list.c.412.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given Sync performance's Pages a gallery on the phone, in the dark theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      await showListState(tester, Brightness.dark, PagesStyle.gallery);

      expect(await captureWindow(tester, 'a99/list.c.412.dark'), phoneDrawing);
    },
  );
}
