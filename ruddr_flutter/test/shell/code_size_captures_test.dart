import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/captures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'code_size_test.dart'
    show longFileBackend, openInFilesInWindow, openPickerInWindow;
import 'code_wrap_test.dart'
    show
        hcSocketPathInWideRows,
        openHcSocketPath,
        peekLineNumbered,
        wideBackend,
        wrapButton;
import 'review_language_test.dart' show line42;

// Captures of L204, for the coordinator: the review's code and Files' at
// the first design's size, at real size in a desktop window at its 1.1, and the
// definition's peek under its line; and of L216, a definition's card with
// lines wider than the code, wrapped, and unwrapped scrolled across.

void main() {
  readsSemantics();

  testWidgets(
    "Given the review given a desktop window at its 1.1, the picker's code shown, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openPickerInWindow(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );

      final size = await captureWindow(tester, 'code-size.review.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given a desktop window at its 1.1, the picker's code shown, in the light theme, "
    'when model on line 42 is clicked with Ctrl held and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openPickerInWindow(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf().withCode(
            ReviewPage.picker,
            ReviewPage.pickerCode,
          ),
        ),
      );
      await ctrlClickWord(tester, line42, 'model');

      final size = await captureWindow(tester, 'code-size.peek.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Files in a desktop window at its 1.1, gateway.dart open, hcSocketPath defined on wide_rows.dart's line 5, its lines wider than the code, in the light theme, "
    'when hcSocketPath is clicked with Ctrl held and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInFilesInWindow(
        tester,
        wideBackend(definitions: hcSocketPathInWideRows),
        ['ruddr_server', 'lib', 'hc', 'gateway.dart'],
      );
      await openHcSocketPath(tester);

      final size = await captureWindow(tester, 'code-wrap.peek.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Files in a desktop window at its 1.1, gateway.dart open, hcSocketPath defined on wide_rows.dart's line 5, its lines wider than the code, in the light theme, "
    "when Wrap is clicked, hcSocketPath is clicked with Ctrl held, the definition's line 5 is scrolled 300 across, and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInFilesInWindow(
        tester,
        wideBackend(definitions: hcSocketPathInWideRows),
        ['ruddr_server', 'lib', 'hc', 'gateway.dart'],
      );
      await tester.tap(wrapButton);
      await letPageSettle(tester);
      await openHcSocketPath(tester);
      final trackpad = TestPointer(2, PointerDeviceKind.trackpad);
      await tester.sendEventToBinding(
        trackpad.hover(tester.getCenter(peekLineNumbered(5))),
      );
      await tester.sendEventToBinding(trackpad.scroll(const Offset(300, 0)));
      await letPageSettle(tester);

      final size = await captureWindow(tester, 'code-wrap.peek-across.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Files in a desktop window at its 1.1, long.dart open, 300 lines, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInFilesInWindow(tester, longFileBackend(), [
        'ruddr_server',
        'lib',
        'hc',
        'long.dart',
      ]);

      final size = await captureWindow(tester, 'code-size.files.light');

      expect(size, desktopDrawing);
    },
  );
}
