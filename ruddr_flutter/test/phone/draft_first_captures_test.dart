import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/draft_first.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_github_comment_test.dart' show openSheetOn;

// Captures of a review's note that holds a draft for GitHub, the draft first
// (L736), as page 141's `#card-a` draws it, for the coordinator to hold beside
// the page.

void main() {
  readsSemantics();

  testWidgets(
    "Given a review's note on the phone holding a draft for GitHub as you edited it, your words in its box, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, asPage141(byYou: true));
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await tester.enterText(
        inReviewSheet(find.byType(EditableText)),
        writing141,
      );
      await letFootOpen(tester);

      final size = await captureWindow(
        tester,
        'draft-first-phone-edited.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review's note on the phone holding a draft for GitHub as its agent wrote it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openReviewOnPhone(tester, asPage141(byYou: false));
      await openSheetOn(tester, 'Lines 42–43  picker.dart');

      final size = await captureWindow(
        tester,
        'draft-first-phone-drafted.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review's note on the phone holding a draft for GitHub as you edited it, your words in its box, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, asPage141(byYou: true));
      await openSheetOn(tester, 'Lines 42–43  picker.dart');
      await tester.enterText(
        inReviewSheet(find.byType(EditableText)),
        writing141,
      );
      await letFootOpen(tester);

      final size = await captureWindow(tester, 'draft-first-phone-edited.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given a review's note on the phone holding a draft for GitHub as its agent wrote it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openReviewOnPhone(tester, asPage141(byYou: false));
      await openSheetOn(tester, 'Lines 42–43  picker.dart');

      final size = await captureWindow(
        tester,
        'draft-first-phone-drafted.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
