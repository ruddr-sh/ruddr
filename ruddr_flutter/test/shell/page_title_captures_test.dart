import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart' show Brightness;

import '../support/captures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/system.dart';
import 'page_title_test.dart' show markdownBackend, openOnPhone;

// Captures of a page's bar naming it (L259), for the coordinator to hold
// to the pages' drawings: an HTML page titled by its own page, and a
// Markdown page, its heading, path and version, on the desktop and the
// phone, light and dark.

/// The decisions page, its page titled Decisions, round 2 at v1.
FakePageWeb get titledWeb => FakePageWeb()..titles[1] = 'Decisions, round 2';

/// The threads page, docs/features/threads.md, its first heading Threads.
FakeBackend get threadsBackend => markdownBackend(
  file: 'docs/features/threads.md',
  drawn: 'docs/features/threads.md.html',
  heading: 'Threads',
);

void main() {
  testWidgets(
    'Given the decisions page titled Decisions, round 2 by its page, in the light theme, '
    'when it opens in the panel and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(tester, PagesPage.backend(), titledWeb);
      await openPageIn(tester);

      final size = await captureWindow(tester, 'page-title.html.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page titled Decisions, round 2 by its page, in the dark theme, '
    'when it opens in the panel and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithPage(tester, PagesPage.backend(), titledWeb);
      await openPageIn(tester);

      final size = await captureWindow(tester, 'page-title.html.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the threads page, a Markdown page headed Threads, in the light theme, '
    'when it opens in the panel and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithPage(tester, threadsBackend, FakePageWeb());
      await openPageIn(tester);

      final size = await captureWindow(tester, 'page-title.markdown.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the threads page, a Markdown page headed Threads, in the dark theme, '
    'when it opens in the panel and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithPage(tester, threadsBackend, FakePageWeb());
      await openPageIn(tester);

      final size = await captureWindow(tester, 'page-title.markdown.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the decisions page titled Decisions, round 2 by its page, on the phone in the light theme, '
    'when it opens from its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneWithPage(tester, PagesPage.backend(), titledWeb);
      await openOnPhone(tester);

      final size = await captureWindow(tester, 'page-title.html.phone.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the decisions page titled Decisions, round 2 by its page, on the phone in the dark theme, '
    'when it opens from its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneWithPage(tester, PagesPage.backend(), titledWeb);
      await openOnPhone(tester);

      final size = await captureWindow(tester, 'page-title.html.phone.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the threads page, a Markdown page headed Threads, on the phone in the light theme, '
    'when it opens from its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startPhoneWithPage(tester, threadsBackend, FakePageWeb());
      await openOnPhone(tester);

      final size = await captureWindow(
        tester,
        'page-title.markdown.phone.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given the threads page, a Markdown page headed Threads, on the phone in the dark theme, '
    'when it opens from its card and the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startPhoneWithPage(tester, threadsBackend, FakePageWeb());
      await openOnPhone(tester);

      final size = await captureWindow(
        tester,
        'page-title.markdown.phone.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
