import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'code_colours_test.dart' show showWatchSaying;
import 'code_door_test.dart' show openCodeDoor, showDoorsFiles;
import 'path_roll_test.dart' show longPath, rollPathToStart, showReviewOfOne;

// Captures of review.md's *Round 5* as A272 builds it (design page 72):
// the path at rest at its end, a fade on its start (#path-b), and rolled to
// its start (#path-c); a hover's signature and example in their file's
// colours (#colour-d); and Code's switch in a band of its own in a chat's
// Code door (#switch-b); each in the light theme and the dark.

/// What the picker's language says of watch in the hover's captures: its
/// signature, a line of its documentation, and an example.
const watchSaidWhole =
    '```dart\nT watch<T>(ProviderListenable<T> provider)\n```\n\n'
    'Declared in `WidgetRef` in `flutter_riverpod`.\n\n'
    'Returns the value of a provider, and rebuilds as it changes.\n\n'
    '```dart\nfinal picked = ref.watch(pickedProvider);\n'
    "if (picked == null) return const Text('None picked');\n```";

void main() {
  testWidgets(
    'Given the review given the window, its one file at a path wider than its path bar, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showReviewOfOne(tester, longPath);

      final size = await captureWindow(tester, 'path-at-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review given the window, its one file at a path wider than its path bar, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showReviewOfOne(tester, longPath);

      final size = await captureWindow(tester, 'path-at-rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review given the window, its one file at a path wider than its path bar rolled to its start, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showReviewOfOne(tester, longPath);
      await rollPathToStart(tester);

      final size = await captureWindow(tester, 'path-rolled.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given the review given the window, its one file at a path wider than its path bar rolled to its start, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showReviewOfOne(tester, longPath);
      await rollPathToStart(tester);

      final size = await captureWindow(tester, 'path-rolled.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Optimizer's Code door showing its Files, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await startOnKestrel(
        tester,
        CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );
      await openCodeDoor(tester, CodeWork.optimizer.id);
      await showDoorsFiles(tester);

      final size = await captureWindow(tester, 'code-switch-band.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Optimizer's Code door showing its Files, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await startOnKestrel(
        tester,
        CodeWork.backend(
          worktrees: CodeFiles.worktrees,
          files: CodeFiles.files,
        ),
      );
      await openCodeDoor(tester, CodeWork.optimizer.id);
      await showDoorsFiles(tester);

      final size = await captureWindow(tester, 'code-switch-band.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its language saying watch's signature and an example, the pointer resting on watch on line 12, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final mouse = await showWatchSaying(tester, watchSaidWhole);

      final size = await captureWindow(tester, 'hover-coloured.light');
      await mouse.removePointer();

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given the picker's review given the window, its language saying watch's signature and an example, the pointer resting on watch on line 12, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final mouse = await showWatchSaying(tester, watchSaidWhole);

      final size = await captureWindow(tester, 'hover-coloured.dark');
      await mouse.removePointer();

      expect(size, desktopDrawing);
    },
  );
}
