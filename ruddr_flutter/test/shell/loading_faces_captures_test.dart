import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, onItsWayAfter;

import '../support/calls.dart' show containerOf;
import '../support/captures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';

// Captures of the wait L308 adds (loading.md, *A view with nothing yet
// shows its face in its middle*), for the coordinator to hold to design
// page 26: the decisions page's view loading it beside Design pages.

/// [text] in the face that stands in a view's middle.
Finder inFace(String text) =>
    find.descendant(of: find.byType(OnItsWayFace), matching: find.text(text));

void main() {
  testWidgets(
    'Given Design pages holding the decisions page, its view taking 2 s to load it, in the light theme, '
    'when the page opens beside the chat, its wait holds 500 ms and the window is captured, '
    'then the capture holds Design pages\' face over "Reading the page…".',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(
        tester,
        PagesPage.backend(),
        FakePageWeb()..loadTakes = const Duration(seconds: 2),
      );
      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).openPage(PagesPage.id);
      await tester.pump();
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);

      await captureWindow(tester, 'page-load-face.light');
      final says = inFace('Reading the page…').evaluate().length;
      // Lets its load end, so that the test leaves no load waiting.
      await tester.pump(const Duration(seconds: 2));

      expect(says, 1);
    },
  );

  testWidgets(
    'Given Design pages holding the decisions page, its view taking 2 s to load it, in the dark theme, '
    'when the page opens beside the chat, its wait holds 500 ms and the window is captured, '
    'then the capture holds Design pages\' face over "Reading the page…".',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithPage(
        tester,
        PagesPage.backend(),
        FakePageWeb()..loadTakes = const Duration(seconds: 2),
      );
      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).openPage(PagesPage.id);
      await tester.pump();
      await tester.pump(onItsWayAfter);
      await tester.pump(motionLimit);

      await captureWindow(tester, 'page-load-face.dark');
      final says = inFace('Reading the page…').evaluate().length;
      // Lets its load end, so that the test leaves no load waiting.
      await tester.pump(const Duration(seconds: 2));

      expect(says, 1);
    },
  );
}
