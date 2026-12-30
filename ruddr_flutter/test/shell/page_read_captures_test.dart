import 'dart:ui' show Brightness;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/harbor_page.dart';
import '../support/keys.dart' show pressKey;
import '../support/page_find.dart';
import '../support/pages.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/read_page.dart';
import '../support/readme_page.dart' show putBesidePage, readme;
import '../support/system.dart';
import 'markdown_page_changes_test.dart' show markdownPage;

// Captures of a chat's Markdown page as you read it, drawn by the app (docs.md,
// *You type into the page*; A756): as it opens, its Find on the second of what it
// found, and its words three steps larger; and a README, with what a page draws
// among its words (A764).

const _takesNoBoat = 'The far quay takes no boat of more than ten meters.';

/// Opens the harbor's page beside Design pages, given the window, in the theme of
/// [brightness].
Future<void> _openHarbor(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startWithPage(tester, markdownPage(v1: harborPage), FakePageWeb());
  await openPageExpanded(tester);
}

/// Opens a gauge's README, its pictures beside it, given the window, in the theme
/// of [brightness].
Future<void> _openReadme(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = markdownPage(v1: readme);
  putBesidePage(backend);
  await startWithPage(tester, backend, FakePageWeb());
  await openPageExpanded(tester);
  await decodePictures(tester);
}

/// Has its Find look for the far quay, and go on to the second it found.
Future<void> _findQuay(WidgetTester tester) async {
  await clickRead(tester, 'Tell the harbor master', 'harbor');
  await pressKey(tester, LogicalKeyboardKey.keyF, ctrl: true);
  await letPageSettle(tester);
  await findOnPage(tester, 'far quay');
  await pressKey(tester, LogicalKeyboardKey.arrowDown);
  await letPageSettle(tester);
}

/// Turns the wheel three notches up over it with Ctrl held.
Future<void> _enlarge(WidgetTester tester) async {
  for (var notch = 0; notch < 3; notch++) {
    await wheelRead(tester, -100, held: LogicalKeyboardKey.controlLeft);
  }
}

void main() {
  testWidgets(
    "Given a harbor's Markdown page given the window, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      await _openHarbor(tester, Brightness.light);

      final size = await captureWindow(tester, 'a756/read.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a harbor's Markdown page given the window, in the dark theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      await _openHarbor(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a756/read.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given that page, its Find on the second far quay, in the light theme, '
    'when the window is captured, '
    'then the capture shows the Find, on its last paragraph.',
    (tester) async {
      await _openHarbor(tester, Brightness.light);
      await _findQuay(tester);

      await captureWindow(tester, 'a756/find.light');

      expect(
        (says: pageFindSays(tester), on: foundOnPage(tester)),
        (says: '2 of 2', on: _takesNoBoat),
      );
    },
  );

  testWidgets(
    'Given that page, its Find on the second far quay, in the dark theme, '
    'when the window is captured, '
    'then the capture shows the Find, on its last paragraph.',
    (tester) async {
      await _openHarbor(tester, Brightness.dark);
      await _findQuay(tester);

      await captureWindow(tester, 'a756/find.dark');

      expect(
        (says: pageFindSays(tester), on: foundOnPage(tester)),
        (says: '2 of 2', on: _takesNoBoat),
      );
    },
  );

  testWidgets(
    'Given that page, its words three steps larger, in the light theme, '
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      await _openHarbor(tester, Brightness.light);
      await _enlarge(tester);

      final size = await captureWindow(tester, 'a756/larger.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given that page, its words three steps larger, in the dark theme, '
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      await _openHarbor(tester, Brightness.dark);
      await _enlarge(tester);

      final size = await captureWindow(tester, 'a756/larger.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a gauge's README given the window, its pictures beside it, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      await _openReadme(tester, Brightness.light);

      final size = await captureWindow(tester, 'a764/readme.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a gauge's README given the window, its pictures beside it, in the dark theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size.",
    (tester) async {
      await _openReadme(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a764/readme.dark');

      expect(size, desktopDrawing);
    },
  );
}
