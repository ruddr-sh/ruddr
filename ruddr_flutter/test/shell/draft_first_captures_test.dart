import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/draft_first.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Captures of a review's note that holds a draft for GitHub, the draft first
// (L736), as page 141's `#card-a` draws it, for the coordinator to hold beside
// the page.

void main() {
  readsSemantics();

  testWidgets(
    "Given a review's note given the window holding a draft for GitHub as you edited it, your words in its box, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, asPage141(byYou: true));
      await openReviewOnFile(tester, 'picker.dart');
      await tester.enterText(
        find.descendant(
          of: noteCardOf('n1'),
          matching: find.byType(EditableText),
        ),
        writing141,
      );
      await letFootOpen(tester);

      final size = await captureWindow(tester, 'draft-first-edited.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review's note given the window holding a draft for GitHub as its agent wrote it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startWithReview(tester, asPage141(byYou: false));
      await openReviewOnFile(tester, 'picker.dart');

      final size = await captureWindow(tester, 'draft-first-drafted.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review's note given the window holding a draft for GitHub as you edited it, your words in its box, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, asPage141(byYou: true));
      await openReviewOnFile(tester, 'picker.dart');
      await tester.enterText(
        find.descendant(
          of: noteCardOf('n1'),
          matching: find.byType(EditableText),
        ),
        writing141,
      );
      await letFootOpen(tester);

      final size = await captureWindow(tester, 'draft-first-edited.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given a review's note given the window holding a draft for GitHub as its agent wrote it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startWithReview(tester, asPage141(byYou: false));
      await openReviewOnFile(tester, 'picker.dart');

      final size = await captureWindow(tester, 'draft-first-drafted.dark');

      expect(size, desktopDrawing);
    },
  );
}
