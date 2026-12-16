import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';

import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/pictured_fixtures.dart';
import '../support/system.dart';
import '../shell/chat_pages_test.dart' show kestrelsOtherPages;
import 'doors_test.dart' show navigationDrawing;

// A list of pages in its three styles, beside design page 15's v2: Design
// pages' pages docked, as a list, pictures on the rows and a gallery; given
// the window, kestrel's other pages open; and the phone's three.

/// Design pages open in [brightness] in a desktop window as wide as page 15
/// draws it, its Pages open in [style], the server's.
Future<void> showDocked(
  WidgetTester tester,
  Brightness brightness,
  PagesStyle style,
) async {
  setSystemBrightness(tester, brightness);
  final backend = Pictured.backend();
  backend.pagesStyles[false] = style;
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

/// [showDocked], then Pages given the window and kestrel's other pages open,
/// as page 15 draws it.
Future<void> showGiven(
  WidgetTester tester,
  Brightness brightness,
  PagesStyle style,
) async {
  await showDocked(tester, brightness, style);
  containerOf(tester).read(sidePanelProvider.notifier).expand();
  await letPageSettle(tester);
  await tester.tap(kestrelsOtherPages);
  await letPageSettle(tester);
  await decodePictures(tester);
}

/// Design pages on the phone in [brightness], its Pages open in [style],
/// the server's for the phone.
Future<void> showOnPhone(
  WidgetTester tester,
  Brightness brightness,
  PagesStyle style,
) async {
  setSystemBrightness(tester, brightness);
  final backend = Pictured.backend();
  backend.pagesStyles[true] = style;
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await goThrough(tester, PanelKind.pages);
  await decodePictures(tester);
}

void main() {
  testWidgets('Given Design pages in the light theme, its Pages a list, '
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showDocked(tester, Brightness.light, PagesStyle.list);

    final size = await captureWindow(tester, 'pages-list.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, its Pages a list, '
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showDocked(tester, Brightness.dark, PagesStyle.list);

    final size = await captureWindow(tester, 'pages-list.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the light theme, its Pages pictures, '
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showDocked(tester, Brightness.light, PagesStyle.pictures);

    final size = await captureWindow(tester, 'pages-pictures.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, its Pages pictures, '
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showDocked(tester, Brightness.dark, PagesStyle.pictures);

    final size = await captureWindow(tester, 'pages-pictures.dark');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the light theme, its Pages a gallery, '
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showDocked(tester, Brightness.light, PagesStyle.gallery);

    final size = await captureWindow(tester, 'pages-gallery.light');

    expect(size, navigationDrawing);
  });

  testWidgets('Given Design pages in the dark theme, its Pages a gallery, '
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showDocked(tester, Brightness.dark, PagesStyle.gallery);

    final size = await captureWindow(tester, 'pages-gallery.dark');

    expect(size, navigationDrawing);
  });

  testWidgets(
    'Given Design pages in the light theme, its Pages a list given the window, '
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showGiven(tester, Brightness.light, PagesStyle.list);

      final size = await captureWindow(tester, 'pages-window-list.light');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the dark theme, its Pages a list given the window, '
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showGiven(tester, Brightness.dark, PagesStyle.list);

      final size = await captureWindow(tester, 'pages-window-list.dark');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the light theme, its Pages pictures given the window, '
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showGiven(tester, Brightness.light, PagesStyle.pictures);

      final size = await captureWindow(tester, 'pages-window-pictures.light');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the dark theme, its Pages pictures given the window, '
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showGiven(tester, Brightness.dark, PagesStyle.pictures);

      final size = await captureWindow(tester, 'pages-window-pictures.dark');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the light theme, its Pages a gallery given the window, '
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showGiven(tester, Brightness.light, PagesStyle.gallery);

      final size = await captureWindow(tester, 'pages-window-gallery.light');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given Design pages in the dark theme, its Pages a gallery given the window, '
    'when the window is captured, '
    "then the capture is the size of page 15's drawing.",
    (tester) async {
      await showGiven(tester, Brightness.dark, PagesStyle.gallery);

      final size = await captureWindow(tester, 'pages-window-gallery.dark');

      expect(size, navigationDrawing);
    },
  );

  testWidgets(
    'Given Design pages on the phone in the light theme, its Pages a list, '
    'when the screen is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.light, PagesStyle.list);

      final size = await captureWindow(tester, 'pages-phone-list.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages on the phone in the dark theme, its Pages a list, '
    'when the screen is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.dark, PagesStyle.list);

      final size = await captureWindow(tester, 'pages-phone-list.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages on the phone in the light theme, its Pages pictures, '
    'when the screen is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.light, PagesStyle.pictures);

      final size = await captureWindow(tester, 'pages-phone-pictures.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages on the phone in the dark theme, its Pages pictures, '
    'when the screen is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.dark, PagesStyle.pictures);

      final size = await captureWindow(tester, 'pages-phone-pictures.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages on the phone in the light theme, its Pages a gallery, '
    'when the screen is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.light, PagesStyle.gallery);

      final size = await captureWindow(tester, 'pages-phone-gallery.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Design pages on the phone in the dark theme, its Pages a gallery, '
    'when the screen is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.dark, PagesStyle.gallery);

      final size = await captureWindow(tester, 'pages-phone-gallery.dark');

      expect(size, phoneDrawing);
    },
  );
}
