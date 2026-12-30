import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/captures.dart';
import '../support/card_comes.dart'
    show openDesignPages, openDesignPagesOnPhone;
import '../support/pages.dart' show goThrough;
import '../support/phone.dart' show phoneDrawing;
import '../support/review_named.dart';
import '../support/system.dart';

// Two reviews of one branch name and one title, captured (L752), for the
// coordinator to tell apart: their cards on the desktop and the phone, light
// and dark, and the chat's Code with both.

void main() {
  testWidgets(
    "Given Design pages holding harbor#481's review and harbor_docs#73's, and the light theme, "
    'when its Code is opened and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openDesignPages(tester, TwinReviews.both());

      await goThrough(tester, PanelKind.code);
      final size = await captureWindow(tester, 'review-named');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages holding harbor#481's review and harbor_docs#73's, and the dark theme, "
    'when its Code is opened and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openDesignPages(tester, TwinReviews.both());

      await goThrough(tester, PanelKind.code);
      final size = await captureWindow(tester, 'review-named.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone holding harbor#481's review and harbor_docs#73's, and the light theme, "
    'when it opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openDesignPagesOnPhone(tester, TwinReviews.both());

      final size = await captureWindow(tester, 'review-named-phone');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Design pages on the phone holding harbor#481's review and harbor_docs#73's, and the dark theme, "
    'when it opens and the screen is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openDesignPagesOnPhone(tester, TwinReviews.both());

      final size = await captureWindow(tester, 'review-named-phone.dark');

      expect(size, phoneDrawing);
    },
  );
}
