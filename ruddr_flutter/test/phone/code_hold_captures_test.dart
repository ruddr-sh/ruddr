import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../shell/files_test.dart' show socketPathRows;
import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/phone.dart';
import '../support/reviews.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import 'code_hold_test.dart' show dragOnTo, holdOn, lift;
import 'files_test.dart' show inFileScreen, showFilesOnPhone;

// Captures of a note's lines taken by a finger on the phone, beside design
// page 127's states (A530): held on socket_path.dart's line 8 and dragged to
// its line 12, and lifted there.

/// A finger held on socket_path.dart's line 8 in Files and dragged down to
/// its line 12, still down.
Future<TestGesture> holdToLine12(WidgetTester tester) async {
  await showFilesOnPhone(
    tester,
    CodeFiles.backend(
      chats: CodeWork.chats,
      worktrees: CodeFiles.worktrees,
      files: CodeFiles.files,
    ),
  );
  await openInTree(tester, socketPathRows);
  final finger = await holdOn(
    tester,
    inFileScreen(lineTextReading('if (runtime == null || runtime.isEmpty) {')),
  );
  await dragOnTo(tester, finger, inFileScreen(lineTextReading(');')));
  return finger;
}

void main() {
  testWidgets(
    'Given a finger held on line 8 and dragged down to line 12 on the phone, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await holdToLine12(tester);

      final size = await captureWindow(tester, 'a530/held.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a finger held on line 8 and dragged down to line 12 on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await holdToLine12(tester);

      final size = await captureWindow(tester, 'a530/held.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a finger held on line 8, dragged down to line 12 and lifted on the phone, in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await lift(tester, await holdToLine12(tester));

      final size = await captureWindow(tester, 'a530/lifted.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a finger held on line 8, dragged down to line 12 and lifted on the phone, in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a phone drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await lift(tester, await holdToLine12(tester));

      final size = await captureWindow(tester, 'a530/lifted.dark');

      expect(size, phoneDrawing);
    },
  );
}
