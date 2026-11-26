import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/files_fixtures.dart' show CodeFiles;
import '../support/go_to.dart';
import '../support/review_fixtures.dart';
import '../support/system.dart';
import 'review_go_to_test.dart' show openInCode;

// Captures of Go to as review.md's *Round 4* draws it (A155): pick typed,
// its symbols, files and thread with pick's letters in the app's gold; #
// keep typed, the line that holds it; and ? typed, every key.

void main() {
  testWidgets(
    "Given Go to open over the picker's review with pick typed, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInCode(
        tester,
        ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
          symbols: const [ReviewPage.pickSymbol, ReviewPage.modelPickerSymbol],
        ),
      );
      await pressCtrlK(tester);
      await typeInGoTo(tester, 'pick');

      final size = await captureWindow(tester, 'review-go-to-names.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Go to open over the picker's review with pick typed, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openInCode(
        tester,
        ReviewPage.backend(
          view: ReviewPage.viewOf([ReviewPage.note]),
          symbols: const [ReviewPage.pickSymbol, ReviewPage.modelPickerSymbol],
        ),
      );
      await pressCtrlK(tester);
      await typeInGoTo(tester, 'pick');

      final size = await captureWindow(tester, 'review-go-to-names.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Go to open over the picker's review with #keep typed, its code on disk, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInCode(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(path: ReviewPage.folder),
          worktreeFiles: [
            CodeFiles.dart(
              ReviewPage.picker,
              ReviewPage.pickerAtHead.join('\n'),
              worktree: ReviewPage.folder,
            ),
          ],
        ),
      );
      await pressCtrlK(tester);
      await typeInGoTo(tester, '#keep');

      final size = await captureWindow(tester, 'review-go-to-words.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Go to open over the picker's review with ? typed, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openInCode(tester, ReviewPage.backend());
      await pressCtrlK(tester);
      await typeInGoTo(tester, '?');

      final size = await captureWindow(tester, 'review-go-to-keys.light');

      expect(size, desktopDrawing);
    },
  );
}
