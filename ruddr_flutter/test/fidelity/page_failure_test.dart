import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;

import '../support/app.dart';
import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';

// L256's captures (loading.md, *Out of reach*): the decisions page, which
// can't open, its agent's face still in its place, docked in Design pages'
// panel on the desktop and full screen on the phone: gone, the server
// without its v2, saying so with no button; again, the server's read of it
// not answering in 20 s, its words the button that tries again.

/// The server without the decisions page's v2.
const gone = (
  status: 404,
  why: Refused('no design/decisions/index.html in v2'),
);

/// The server's read of the decisions page not answering in 20 s.
final noAnswer = (
  status: 502,
  why: TimeoutException('pages.file', const Duration(seconds: 20)),
);

/// The decisions page docked in Design pages' panel on the desktop, in
/// the light theme, its loads failing as [failing] says.
Future<void> showFailedDocked(
  WidgetTester tester,
  ({int status, Object? why}) failing,
) async {
  setSystemBrightness(tester, Brightness.light);
  final web = FakePageWeb()..failing = failing;
  await startWithPage(tester, KestrelPages.backend(), web, frame: FakeFrame());
  await openPageIn(tester);
}

/// The decisions page full screen on the phone, in the light theme, its
/// loads failing as [failing] says.
Future<void> showFailedOnPhone(
  WidgetTester tester,
  ({int status, Object? why}) failing,
) async {
  setSystemBrightness(tester, Brightness.light);
  final web = FakePageWeb()..failing = failing;
  await startPhoneWithPage(tester, KestrelPages.backend(), web);
  await openPageIn(tester, id: PagesPage.id);
}

void main() {
  testWidgets(
    "Given the decisions page docked in Design pages' panel, the server without its v2, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showFailedDocked(tester, gone);

      expect(
        await captureWindow(tester, 'l256/gone.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given the decisions page docked in Design pages' panel, the server's read of it not answering in 20 s, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the design pages' drawings.",
    (tester) async {
      await showFailedDocked(tester, noAnswer);

      expect(
        await captureWindow(tester, 'l256/again.1280.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    'Given the decisions page full screen on the phone, the server without its v2, in the light theme, '
    'when the window is captured, '
    "then the capture is the size of the phone's drawings.",
    (tester) async {
      await showFailedOnPhone(tester, gone);

      expect(await captureWindow(tester, 'l256/gone.412.light'), phoneDrawing);
    },
  );

  testWidgets(
    "Given the decisions page full screen on the phone, the server's read of it not answering in 20 s, in the light theme, "
    'when the window is captured, '
    "then the capture is the size of the phone's drawings.",
    (tester) async {
      await showFailedOnPhone(tester, noAnswer);

      expect(await captureWindow(tester, 'l256/again.412.light'), phoneDrawing);
    },
  );
}
