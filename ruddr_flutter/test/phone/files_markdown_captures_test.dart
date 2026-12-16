import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';

import '../shell/files_markdown_test.dart' show threadsDoc;
import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/system.dart';
import 'files_markdown_test.dart' show docBackend;
import 'files_test.dart' show showFilesOnPhone;

// Captures of a Markdown file in Files on the phone (A302), for the
// coordinator to hold beside the desktop's a269/files-b: kestrel's threads.md
// open as it reads, alone, its bar with no wrap button. The page itself is
// the stand-in's, which draws none of it, as A269's captures have it.

void main() {
  testWidgets(
    "Given kestrel's Files on the phone, threads.md tapped in its tree, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFilesOnPhone(
        tester,
        docBackend([threadsDoc]),
        web: FakePageWeb(),
      );
      await openInTree(tester, ['docs', 'features', 'threads.md']);

      final size = await captureWindow(tester, 'a302/file-drawn.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given kestrel's Files on the phone, threads.md tapped in its tree, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFilesOnPhone(
        tester,
        docBackend([threadsDoc]),
        web: FakePageWeb(),
      );
      await openInTree(tester, ['docs', 'features', 'threads.md']);

      final size = await captureWindow(tester, 'a302/file-drawn.dark');

      expect(size, phoneDrawing);
    },
  );
}
