import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../shell/markdown_page_changes_test.dart' show markdownPage;
import '../support/app.dart' show showChat;
import '../support/captures.dart';
import '../support/harbor_page.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/readme_page.dart' show putBesidePage, readme;
import '../support/system.dart';

// Captures of a chat's Markdown page as you read it on the phone, drawn by the app
// (docs.md, *You type into the page*; A756), beside the desktop's a756/read.

Future<void> _openHarbor(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await startPhoneWithPage(tester, markdownPage(v1: harborPage), FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
}

/// Opens a gauge's README, its pictures beside it.
Future<void> _openReadme(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  final backend = markdownPage(v1: readme);
  putBesidePage(backend);
  await startPhoneWithPage(tester, backend, FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await openPageIn(tester);
  await decodePictures(tester);
}

void main() {
  testWidgets(
    "Given a harbor's Markdown page open on the phone, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _openHarbor(tester, Brightness.light);

      final size = await captureWindow(tester, 'a756/phone-read.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a harbor's Markdown page open on the phone, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _openHarbor(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a756/phone-read.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a gauge's README open on the phone, its pictures beside it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _openReadme(tester, Brightness.light);

      final size = await captureWindow(tester, 'a764/phone-readme.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a gauge's README open on the phone, its pictures beside it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      await _openReadme(tester, Brightness.dark);

      final size = await captureWindow(tester, 'a764/phone-readme.dark');

      expect(size, phoneDrawing);
    },
  );
}
