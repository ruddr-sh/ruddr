import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../phone/thread_on_file_test.dart' show openDesignPagesThreadsOnPhone;
import '../shell/thread_on_file_test.dart' show openDesignPagesThreads;
import '../support/captures.dart';
import '../support/phone.dart';
import '../support/system.dart';
import '../support/thread_on_file.dart';

// A thread on a file's lines in the chat's Threads (threads.md, *A thread
// on a file's lines says where it is*): its card names its file and lines,
// on the desktop and the phone, light and dark.

void main() {
  testWidgets(
    "Given Design pages' Threads open on the desktop, its note on picker.dart 92–93, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openDesignPagesThreads(tester, pickerNoteBackend());

      expect(
        await captureWindow(tester, 'l399/threads-file.light'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Design pages' Threads open on the desktop, its note on picker.dart 92–93, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openDesignPagesThreads(tester, pickerNoteBackend());

      expect(
        await captureWindow(tester, 'l399/threads-file.dark'),
        desktopDrawing,
      );
    },
  );

  testWidgets(
    "Given Design pages' Threads open on the phone, its note on picker.dart 92–93, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await openDesignPagesThreadsOnPhone(tester, pickerNoteBackend());

      expect(
        await captureWindow(tester, 'l399/phone-threads-file.light'),
        phoneDrawing,
      );
    },
  );

  testWidgets(
    "Given Design pages' Threads open on the phone, its note on picker.dart 92–93, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await openDesignPagesThreadsOnPhone(tester, pickerNoteBackend());

      expect(
        await captureWindow(tester, 'l399/phone-threads-file.dark'),
        phoneDrawing,
      );
    },
  );
}
