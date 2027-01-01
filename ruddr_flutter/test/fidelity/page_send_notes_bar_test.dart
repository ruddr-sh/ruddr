import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/phone.dart';
import '../support/phone_send_notes.dart';
import '../support/system.dart';

// The phone's bar of a page while your notes on it wait (L608), for the
// coordinator's look.

void main() {
  testWidgets(
    'Given the decisions page open on the phone with one of your notes waiting, in the light theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openPageOnPhone(
        tester,
        PagesPage.backend(row: PagesPage.together, view: pageWithNotes(1)),
      );

      final size = await captureWindow(tester, 'page-send-notes-1.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the decisions page open on the phone with one of your notes waiting, in the dark theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openPageOnPhone(
        tester,
        PagesPage.backend(row: PagesPage.together, view: pageWithNotes(1)),
      );

      final size = await captureWindow(tester, 'page-send-notes-1.phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the decisions page open on a phone 360 points wide with twelve of your notes waiting, in the light theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openPageOnPhone(
        tester,
        PagesPage.backend(row: PagesPage.together, view: pageWithNotes(12)),
        size: const Size(360, 800),
      );

      final size = await captureWindow(tester, 'page-send-notes-12.360.light');

      expect(size, const Size(360, 800));
    },
  );

  testWidgets(
    'Given the decisions page open on a phone 360 points wide with twelve of your notes waiting, in the dark theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openPageOnPhone(
        tester,
        PagesPage.backend(row: PagesPage.together, view: pageWithNotes(12)),
        size: const Size(360, 800),
      );

      final size = await captureWindow(tester, 'page-send-notes-12.360.dark');

      expect(size, const Size(360, 800));
    },
  );
}
