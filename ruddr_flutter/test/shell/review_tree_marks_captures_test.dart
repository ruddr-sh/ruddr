import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/app.dart' show mouseIn;
import '../support/captures.dart';
import '../support/pages.dart';
import '../support/review_fixtures.dart';
import '../support/review_lists.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Captures of the tree's marks beside page 93's #tree (A363): a folder
// under the pointer, its lines and its check (#tree-b); a file's dot grown
// into its check under the pointer (#tree-c); and a file and its folder
// marked (#tree-d).

/// The review given the window, its list on Files, the picker shown,
/// the changes [marked] reviewed, as page 93's #tree draws it.
Future<void> showTree(WidgetTester tester, Set<String> marked) async {
  final FakeBackend backend = ReviewPage.backend(
    review: ReviewPage.reviewOf(state: ReviewPage.stateOf(marked: marked)),
  );
  await startWithReview(tester, backend);
  await openReviewExpanded(tester);
  await tester.tap(inReviewList(find.text('Files')));
  await letPageSettle(tester);
  await tester.tap(inReviewList(find.text('picker.dart')));
  await letPageSettle(tester);
}

/// The same, the picker's first change reviewed, the pointer on
/// lib/src/shell's row, as #tree-b draws it.
Future<void> showFolderUnderPointer(WidgetTester tester) async {
  await showTree(tester, {'c1'});
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(treeRowOf('lib/src/shell')));
  await letPageSettle(tester);
}

/// The same, the pointer on picker_test.dart's dot, as #tree-c draws it.
Future<void> showDotUnderPointer(WidgetTester tester) async {
  await showTree(tester, {'c1'});
  final mouse = await mouseIn(tester);
  await mouse.moveTo(tester.getCenter(fileMarkOf('picker_test.dart')));
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, the pointer on lib/src/shell's row, as page 93's #tree-b draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFolderUnderPointer(tester);

      final size = await captureWindow(tester, 'review-tree-folder.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, the pointer on lib/src/shell's row, as page 93's #tree-b draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFolderUnderPointer(tester);

      final size = await captureWindow(tester, 'review-tree-folder.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, the pointer on picker_test.dart's dot, as page 93's #tree-c draws it, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDotUnderPointer(tester);

      final size = await captureWindow(tester, 'review-tree-dot.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change reviewed, the pointer on picker_test.dart's dot, as page 93's #tree-c draws it, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showDotUnderPointer(tester);

      final size = await captureWindow(tester, 'review-tree-dot.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change and picker_test.dart's reviewed, as page 93's #tree-d draws them marked, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showTree(tester, {'c1', 'c3'});

      final size = await captureWindow(tester, 'review-tree-marked.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the review given the window, the picker's first change and picker_test.dart's reviewed, as page 93's #tree-d draws them marked, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showTree(tester, {'c1', 'c3'});

      final size = await captureWindow(tester, 'review-tree-marked.dark');

      expect(size, desktopDrawing);
    },
  );
}
