import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/files.dart' show FilesFile;
import 'package:ruddr_flutter/src/widgets/side_roll.dart' show EdgeFades;

import '../support/app.dart' show turnWheel;
import '../support/code_cursor.dart' show pathSegment, thePathBar;
import '../support/files_fixtures.dart';
import '../support/nested_code.dart' show oneChangeBackend;
import '../support/motion.dart' show midMotion;
import '../support/pages.dart' show letPageSettle;
import '../support/reviews.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showKestrelFiles;

// The path rolls under the wheel (A272; review.md, *Round 5*, *The path*):
// where it's wider than its bar, it stands at its end, the file in sight
// and a fade on its start; the wheel over it rolls it to its start, its
// counts and buttons staying put; in a review's code and in Files' alike.

/// A path wider than the code's path bar, given the window: its first
/// folder ruddr_flutter, its file view_swap.dart.
const longPath =
    'ruddr_flutter/lib/src/widgets/transitions/views/swaps/rising/fading/'
    'sliding/kept/view_swap.dart';

/// A binary image's path wider than the code's path bar, given the window.
const longImagePath =
    'ruddr_flutter/assets/transitions/views/swaps/rising/fading/sliding/'
    'kept/view_swap.png';

/// The review given the window, its one file at [path], one line added.
Future<void> showReviewOfOne(WidgetTester tester, String path) async {
  await startWithReview(
    tester,
    oneChangeBackend(
      path: path,
      lines: const ['void swap() {}'],
      first: 1,
      last: 1,
    ),
  );
  await openReviewExpanded(tester);
}

/// kestrel's Files given the window, a file of its at [path] open.
Future<void> showFileAt(WidgetTester tester, String path) async {
  await showKestrelFiles(
    tester,
    CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: [...CodeFiles.files, CodeFiles.dart(path, 'void swap() {}\n')],
    ),
  );
  await openFileInFiles(tester, path);
}

/// Turns the wheel up over the path, as far as it rolls, the pointer then
/// leaving for the window's corner, and waits out its glide.
Future<void> rollPathToStart(WidgetTester tester) async {
  await turnWheel(tester, tester.getCenter(thePathBar), -2000);
  await tester.sendEventToBinding(
    TestPointer(1, PointerDeviceKind.mouse).hover(Offset.zero),
  );
  await letPageSettle(tester);
}

/// Whether the path's [segment] stands whole inside its bar, its left and
/// its right within the bar's.
bool insideBar(WidgetTester tester, String segment) {
  final bar = tester.getRect(thePathBar);
  final shown = tester.getRect(pathSegment(segment));
  return shown.left >= bar.left - .5 && shown.right <= bar.right + .5;
}

/// How far the path is rolled from its start.
double pathRolled(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: thePathBar, matching: find.byType(Scrollable)),
    )
    .position
    .pixels;

/// The fades on the path's sides: whether its left fades, and its right.
({bool left, bool right}) pathFades(WidgetTester tester) {
  final fades = tester.widget<EdgeFades>(
    find.descendant(of: thePathBar, matching: find.byType(EdgeFades)),
  );
  return (left: fades.left > 0, right: fades.right > 0);
}

void main() {
  group(
    'Given the review given the window, its one file at a path wider than its path bar,',
    () {
      testWidgets(
        'when it opens, '
        'then the path stands at its end, view_swap.dart in sight, ruddr_flutter cut and a fade on its start alone.',
        (tester) async {
          await showReviewOfOne(tester, longPath);

          expect(
            (
              file: insideBar(tester, 'view_swap.dart'),
              first: insideBar(tester, 'ruddr_flutter'),
              fades: pathFades(tester),
            ),
            (file: true, first: false, fades: (left: true, right: false)),
          );
        },
      );

      testWidgets(
        'when the wheel turns up over the path, '
        'then the path rolls to its start, ruddr_flutter in sight and a fade on its end alone.',
        (tester) async {
          await showReviewOfOne(tester, longPath);

          await rollPathToStart(tester);

          expect(
            (
              first: insideBar(tester, 'ruddr_flutter'),
              fades: pathFades(tester),
            ),
            (first: true, fades: (left: false, right: true)),
          );
        },
      );

      testWidgets('when the wheel turns up over the path, '
          'then midway the path has rolled part of the way to its start.', (
        tester,
      ) async {
        await showReviewOfOne(tester, longPath);
        final end = pathRolled(tester);

        await turnWheel(tester, tester.getCenter(thePathBar), -2000);
        await tester.pump(midMotion);

        expect(pathRolled(tester), inExclusiveRange(0, end));
      });

      testWidgets(
        'when the wheel turns up over the path, '
        'then 1 change, 1 left and Mark file reviewed stand where they stood.',
        (tester) async {
          await showReviewOfOne(tester, longPath);
          Rect at(String text) => tester.getRect(find.text(text));
          final before = (
            counts: at('1 change, 1 left'),
            mark: at('Mark file reviewed'),
          );

          await rollPathToStart(tester);

          expect((
            counts: at('1 change, 1 left'),
            mark: at('Mark file reviewed'),
          ), before);
        },
      );
    },
  );

  group(
    "Given kestrel's Files given the window, a file open at a path wider than its path bar,",
    () {
      testWidgets(
        'when it opens, '
        'then the path stands at its end, view_swap.dart in sight, ruddr_flutter cut and a fade on its start alone.',
        (tester) async {
          await showFileAt(tester, longPath);

          expect(
            (
              file: insideBar(tester, 'view_swap.dart'),
              first: insideBar(tester, 'ruddr_flutter'),
              fades: pathFades(tester),
            ),
            (file: true, first: false, fades: (left: true, right: false)),
          );
        },
      );

      testWidgets(
        'when the wheel turns up over the path, '
        'then the path rolls to its start, ruddr_flutter in sight and a fade on its end alone.',
        (tester) async {
          await showFileAt(tester, longPath);

          await rollPathToStart(tester);

          expect(
            (
              first: insideBar(tester, 'ruddr_flutter'),
              fades: pathFades(tester),
            ),
            (first: true, fades: (left: false, right: true)),
          );
        },
      );

      testWidgets('when the wheel turns up over the path, '
          'then midway the path has rolled part of the way to its start.', (
        tester,
      ) async {
        await showFileAt(tester, longPath);
        final end = pathRolled(tester);

        await turnWheel(tester, tester.getCenter(thePathBar), -2000);
        await tester.pump(midMotion);

        expect(pathRolled(tester), inExclusiveRange(0, end));
      });
    },
  );

  testWidgets(
    "Given kestrel's Files with a binary image open at a path wider than its path bar, "
    'when the wheel turns up over the path, '
    'then Binary stands where it stood.',
    (tester) async {
      await showKestrelFiles(
        tester,
        CodeFiles.backend(
          chats: CodeWork.chats,
          worktrees: CodeFiles.worktrees,
          files: [
            ...CodeFiles.files,
            const FilesFile(
              worktree: CodeFiles.kestrel,
              path: longImagePath,
              full: '${CodeFiles.kestrel}/$longImagePath',
              size: 2048,
            ),
          ],
        ),
      );
      await openFileInFiles(tester, longImagePath);
      final before = (
        rolled: pathRolled(tester),
        binary: tester.getRect(find.text('Binary')),
      );

      await rollPathToStart(tester);

      // The path stood rolled to its end, and now stands at its start.
      expect(
        (
          rolled: before.rolled > 0 && pathRolled(tester) == 0,
          binary: tester.getRect(find.text('Binary')),
        ),
        (rolled: true, binary: before.binary),
      );
    },
  );
}
