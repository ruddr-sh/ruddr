import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/rail_state.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/pictured_fixtures.dart';
import '../support/system.dart';
import 'doors_test.dart' show navigationDrawing;

// A project's Pages (L121) in the three styles of a list of pages, beside
// the chat's Pages' (pages_styles_test.dart): kestrel's every page, Design
// pages' and Brief's, in the chat area on the desktop and on its own screen
// on the phone, light and dark.

/// kestrel's Pages in [brightness], in a desktop window as wide as page 15
/// draws it, in [style], the server's.
Future<void> showOnDesktop(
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
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);
  await letPageSettle(tester);
  await decodePictures(tester);
}

/// kestrel's Pages on the phone in [brightness], in [style], the server's for
/// the phone.
Future<void> showOnPhone(
  WidgetTester tester,
  Brightness brightness,
  PagesStyle style,
) async {
  setSystemBrightness(tester, brightness);
  final backend = Pictured.backend();
  backend.pagesStyles[true] = style;
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showProject(tester, Projects.kestrel.id, page: ProjectPage.pages);
  await letPageSettle(tester);
  await decodePictures(tester);
}

void main() {
  testWidgets("Given kestrel's Pages in the light theme, a list, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showOnDesktop(tester, Brightness.light, PagesStyle.list);

    final size = await captureWindow(tester, 'project-pages-list.light');

    expect(size, navigationDrawing);
  });

  testWidgets("Given kestrel's Pages in the dark theme, a list, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showOnDesktop(tester, Brightness.dark, PagesStyle.list);

    final size = await captureWindow(tester, 'project-pages-list.dark');

    expect(size, navigationDrawing);
  });

  testWidgets("Given kestrel's Pages in the light theme, pictures, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showOnDesktop(tester, Brightness.light, PagesStyle.pictures);

    final size = await captureWindow(tester, 'project-pages-pictures.light');

    expect(size, navigationDrawing);
  });

  testWidgets("Given kestrel's Pages in the dark theme, pictures, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showOnDesktop(tester, Brightness.dark, PagesStyle.pictures);

    final size = await captureWindow(tester, 'project-pages-pictures.dark');

    expect(size, navigationDrawing);
  });

  testWidgets("Given kestrel's Pages in the light theme, a gallery, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showOnDesktop(tester, Brightness.light, PagesStyle.gallery);

    final size = await captureWindow(tester, 'project-pages-gallery.light');

    expect(size, navigationDrawing);
  });

  testWidgets("Given kestrel's Pages in the dark theme, a gallery, "
      'when the window is captured, '
      "then the capture is the size of page 15's drawing.", (tester) async {
    await showOnDesktop(tester, Brightness.dark, PagesStyle.gallery);

    final size = await captureWindow(tester, 'project-pages-gallery.dark');

    expect(size, navigationDrawing);
  });

  testWidgets("Given kestrel's Pages on the phone in the light theme, a list, "
      'when the window is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showOnPhone(tester, Brightness.light, PagesStyle.list);

    final size = await captureWindow(tester, 'project-pages-phone-list.light');

    expect(size, phoneDrawing);
  });

  testWidgets("Given kestrel's Pages on the phone in the dark theme, a list, "
      'when the window is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showOnPhone(tester, Brightness.dark, PagesStyle.list);

    final size = await captureWindow(tester, 'project-pages-phone-list.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given kestrel's Pages on the phone in the light theme, pictures, "
    'when the window is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.light, PagesStyle.pictures);

      final size = await captureWindow(
        tester,
        'project-pages-phone-pictures.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets("Given kestrel's Pages on the phone in the dark theme, pictures, "
      'when the window is captured, '
      "then the capture is the size of a phone's drawing.", (tester) async {
    await showOnPhone(tester, Brightness.dark, PagesStyle.pictures);

    final size = await captureWindow(
      tester,
      'project-pages-phone-pictures.dark',
    );

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given kestrel's Pages on the phone in the light theme, a gallery, "
    'when the window is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.light, PagesStyle.gallery);

      final size = await captureWindow(
        tester,
        'project-pages-phone-gallery.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Pages on the phone in the dark theme, a gallery, "
    'when the window is captured, '
    "then the capture is the size of a phone's drawing.",
    (tester) async {
      await showOnPhone(tester, Brightness.dark, PagesStyle.gallery);

      final size = await captureWindow(
        tester,
        'project-pages-phone-gallery.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
