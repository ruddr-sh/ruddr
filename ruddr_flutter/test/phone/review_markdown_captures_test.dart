import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_reads.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import '../support/captures.dart';
import '../support/markdown_review.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/pictured_fixtures.dart' show decodePictures;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_note_card_test.dart' show inSheetNote;

// A review's Markdown file on the phone, as design page 143 draws it on the
// desktop (A705), captured for the coordinator to hold to the page: `#doc-a`,
// `#doc-note` and `#doc-b`, at the phone's width.

/// A pull request's review on the phone in [theme], docs/backups.md open as the
/// page has it.
Future<void> _opened(WidgetTester tester, Brightness theme) async {
  setSystemBrightness(tester, theme);
  await openReviewOnPhone(
    tester,
    markdownReview((
      path: BackupsPage.path,
      from: null,
      was: BackupsPage.was,
      now: BackupsPage.now,
    ), onGitHub: const []),
  );
  await openOnPhone(tester, 'backups.md');
}

/// Holds the paragraph the change writes until a new note opens on it, and
/// writes [words] in its box.
Future<void> _note(WidgetTester tester, String words) async {
  await tester.longPress(
    pageBlock(
      'Kestrel keeps a copy of your data every hour. Copies stay on the server that made them, so a lost server takes them with it.',
    ),
  );
  await letPageSettle(tester);
  await tester.enterText(inSheetNote(find.byType(EditableText)), words);
  await letFootOpen(tester);
}

/// Taps the head's button to the file's lines.
Future<void> _asMarkdown(WidgetTester tester) async {
  await tester.tap(
    inReview(
      find.byWidgetPredicate(
        (widget) =>
            widget is IconButtonGhost &&
            widget.tip == ReviewPageSwitch.showsMarkdown,
      ),
    ),
  );
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given a pull request's review on the phone in the light theme, docs/backups.md rewritten in part, "
    'when it opens as its page and the window is captured, '
    'then the capture is the size of a phone drawing (A705).',
    (tester) async {
      await _opened(tester, Brightness.light);

      final size = await captureWindow(tester, 'doc-change-phone-a.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a pull request's review on the phone in the dark theme, docs/backups.md rewritten in part, "
    'when it opens as its page and the window is captured, '
    'then the capture is the size of a phone drawing (A705).',
    (tester) async {
      await _opened(tester, Brightness.dark);

      final size = await captureWindow(tester, 'doc-change-phone-a.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a pull request's review on the phone in the light theme, a note written on a paragraph of docs/backups.md, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing (A705).',
    (tester) async {
      await _opened(tester, Brightness.light);
      await _note(tester, 'Say how long a copy is kept.');

      final size = await captureWindow(tester, 'doc-change-phone-note.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a pull request's review on the phone in the dark theme, a note written on a paragraph of docs/backups.md, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing (A705).',
    (tester) async {
      await _opened(tester, Brightness.dark);
      await _note(tester, 'Say how long a copy is kept.');

      final size = await captureWindow(tester, 'doc-change-phone-note.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a pull request's review on the phone in the light theme, docs/backups.md rewritten in part, "
    "when Markdown's button is tapped and the window is captured, "
    'then the capture is the size of a phone drawing (A705).',
    (tester) async {
      await _opened(tester, Brightness.light);
      await _asMarkdown(tester);

      final size = await captureWindow(tester, 'doc-change-phone-b.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a pull request's review on the phone in the dark theme, docs/backups.md rewritten in part, "
    "when Markdown's button is tapped and the window is captured, "
    'then the capture is the size of a phone drawing (A705).',
    (tester) async {
      await _opened(tester, Brightness.dark);
      await _asMarkdown(tester);

      final size = await captureWindow(tester, 'doc-change-phone-b.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given kestrel's review on the phone in the light theme, the picture on line 3 of docs/backups.md now another's, "
    'when it opens as its page and the window is captured, '
    'then the capture is the size of a phone drawing (A706).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, photographedReview());
      await openOnPhone(tester, 'backups.md');
      await decodePictures(tester);

      final size = await captureWindow(
        tester,
        'doc-change-phone-picture.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given kestrel's review on the phone in the dark theme, the picture on line 3 of docs/backups.md now another's, "
    'when it opens as its page and the window is captured, '
    'then the capture is the size of a phone drawing (A706).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, photographedReview());
      await openOnPhone(tester, 'backups.md');
      await decodePictures(tester);

      final size = await captureWindow(tester, 'doc-change-phone-picture.dark');

      expect(size, phoneDrawing);
    },
  );
}
