import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/alerts.dart' show fiveAlerts;
import '../support/captures.dart';
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_note_card_test.dart' show writeInNewNote;

// A review's Markdown file as design page 143 draws it (A705), captured for the
// coordinator to hold to the page: `#doc-a`, its page with what changed in it,
// `#doc-note`, a note on one of its blocks, and `#doc-b`, its lines.

/// kestrel's review given a desktop's window in [theme], docs/backups.md as the
/// page has it.
Future<void> _opened(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  await startWithReview(
    tester,
    markdownReview((
      path: BackupsPage.path,
      from: null,
      was: BackupsPage.was,
      now: BackupsPage.now,
    )),
  );
  await openReviewExpanded(tester);
}

/// The same change in a pull request's review, with a note begun on the quote it
/// adds, line 13, and [words] written in its box.
Future<void> _noted(
  WidgetTester tester,
  Brightness theme, {
  required String words,
}) async {
  setSystemBrightness(tester, theme);
  await startWithReview(
    tester,
    markdownReview((
      path: BackupsPage.path,
      from: null,
      was: BackupsPage.was,
      now: BackupsPage.now,
    ), onGitHub: const []),
  );
  await openReviewOnFile(tester, 'backups.md');
  await ctrlClickBlock(
    tester,
    'A restore signs every device out. Each one signs in again with its own code.',
  );
  await writeInNewNote(tester, words);
  await letFootOpen(tester);
}

/// kestrel's review given a desktop's window in [theme], docs/backups.md with
/// GitHub's five alerts, a word of one changed.
Future<void> _alertsOpened(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  await startWithReview(
    tester,
    markdownReview((
      path: BackupsPage.path,
      from: null,
      was: '# Backups\n\n${fiveAlerts.replaceFirst('slack', 'low')}',
      now: '# Backups\n\n$fiveAlerts',
    )),
  );
  await openReviewExpanded(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given kestrel's review in the light theme, docs/backups.md with GitHub's five alerts, a word of one changed, "
    'when it opens as its page and the window is captured, '
    "then the capture is the window's size (A714).",
    (tester) async {
      await _alertsOpened(tester, Brightness.light);

      final size = await captureWindow(tester, 'doc-change-alerts.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's review in the dark theme, docs/backups.md with GitHub's five alerts, a word of one changed, "
    'when it opens as its page and the window is captured, '
    "then the capture is the window's size (A714).",
    (tester) async {
      await _alertsOpened(tester, Brightness.dark);

      final size = await captureWindow(tester, 'doc-change-alerts.dark');

      expect(size, desktopDrawing);
    },
  );
  testWidgets(
    "Given kestrel's review in the light theme, docs/backups.md rewritten in part, "
    'when it opens as its page and the window is captured, '
    "then the capture is the window's size (A705).",
    (tester) async {
      await _opened(tester, Brightness.light);

      final size = await captureWindow(tester, 'doc-change-a.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's review in the dark theme, docs/backups.md rewritten in part, "
    'when it opens as its page and the window is captured, '
    "then the capture is the window's size (A705).",
    (tester) async {
      await _opened(tester, Brightness.dark);

      final size = await captureWindow(tester, 'doc-change-a.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a pull request's review in the light theme, a note written on the quote docs/backups.md gains, "
    'when the window is captured, '
    "then the capture is the window's size (A705).",
    (tester) async {
      await _noted(
        tester,
        Brightness.light,
        words: 'Say it before the command, not after.',
      );

      final size = await captureWindow(tester, 'doc-change-note.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a pull request's review in the dark theme, a note written on the quote docs/backups.md gains, "
    'when the window is captured, '
    "then the capture is the window's size (A705).",
    (tester) async {
      await _noted(
        tester,
        Brightness.dark,
        words: 'Say it before the command, not after.',
      );

      final size = await captureWindow(tester, 'doc-change-note.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's review in the light theme, docs/backups.md rewritten in part, "
    'when Markdown is clicked and the window is captured, '
    "then the capture is the window's size (A705).",
    (tester) async {
      await _opened(tester, Brightness.light);
      await tester.tap(readsAsTab('Markdown'));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'doc-change-b.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's review in the dark theme, docs/backups.md rewritten in part, "
    'when Markdown is clicked and the window is captured, '
    "then the capture is the window's size (A705).",
    (tester) async {
      await _opened(tester, Brightness.dark);
      await tester.tap(readsAsTab('Markdown'));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'doc-change-b.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's review in the light theme, the picture on line 3 of docs/backups.md now another's, "
    'when it opens as its page and the window is captured, '
    "then the capture is the window's size (A706).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, photographedReview());
      await openReviewExpanded(tester);
      await decodePictures(tester);

      final size = await captureWindow(tester, 'doc-change-picture.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's review in the dark theme, the picture on line 3 of docs/backups.md now another's, "
    'when it opens as its page and the window is captured, '
    "then the capture is the window's size (A706).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, photographedReview());
      await openReviewExpanded(tester);
      await decodePictures(tester);

      final size = await captureWindow(tester, 'doc-change-picture.dark');

      expect(size, desktopDrawing);
    },
  );
}
