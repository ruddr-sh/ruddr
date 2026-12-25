import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'files_tree_fold_test.dart'
    show clickTreeButton, dragPanel, openDoorsFiles, toSocketPath, wideWindow;

// Captures of a file open in a chat's Code door (L623; page 127's
// `#desk-open`): its code with the panel, Files' tree folded into its
// button; the tree shown in the code's place, under its path; and both
// where the panel holds both.

/// socket_path.dart open in Design pages' Code door beside the chat, in
/// [theme], in a [size] window.
Future<void> showSocketPath(
  WidgetTester tester,
  Brightness theme, {
  Size? size,
}) async {
  setSystemBrightness(tester, theme);
  await openDoorsFiles(
    tester,
    CodeWork.backend(worktrees: CodeFiles.worktrees, files: CodeFiles.files),
    rows: toSocketPath,
    size: size,
  );
}

void main() {
  testWidgets(
    "Given socket_path.dart open in Design pages' Code door, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showSocketPath(tester, Brightness.light);

      final size = await captureWindow(tester, 'files-door-file.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given socket_path.dart open in Design pages' Code door, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showSocketPath(tester, Brightness.dark);

      final size = await captureWindow(tester, 'files-door-file.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given socket_path.dart open in Design pages' Code door, the tree shown in its place, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showSocketPath(tester, Brightness.light);
      await clickTreeButton(tester);

      final size = await captureWindow(tester, 'files-door-tree.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given socket_path.dart open in Design pages' Code door, the tree shown in its place, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await showSocketPath(tester, Brightness.dark);
      await clickTreeButton(tester);

      final size = await captureWindow(tester, 'files-door-tree.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given socket_path.dart open in Design pages' Code door in a 1920 window, its panel dragged as wide as it goes, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      await showSocketPath(tester, Brightness.light, size: wideWindow);
      await dragPanel(tester, -wideWindow.width / 2);

      final size = await captureWindow(tester, 'files-door-beside.light');

      expect(size, wideWindow);
    },
  );
}
