import 'dart:ui' show Brightness;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';

// Captures of a Markdown file in Files (A269), for the coordinator to hold
// beside design page 73's #files-b, #files-c and #files-d, as A129's
// a129/dart stands beside #files-a: herdr's threads.md read as its page,
// its lines in Markdown, and its paragraph changed in Edit, open again, the
// head counting 1 change. The page itself is the stand-in's, which draws
// none of it, as A268's captures have it.

/// threads.md's paragraph as you write it.
const yourParagraph =
    'A thread starts from a message, or from nothing, its title optional.';

/// herdr's Files holding threads.md beside its code.
FakeBackend docBackend() => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [
    ...CodeFiles.files,
    CodeFiles.markdown(CodeFiles.threadsDoc, CodeFiles.threadsDocText),
  ],
);

/// threads.md's paragraph, line 3, changed in Edit on [web]'s page, and
/// clicked open again.
Future<void> changedAndOpen(WidgetTester tester, FakePageWeb web) async {
  await chooseMode(tester, 'Edit');
  web.shown.clickBlock(3, 3);
  await letPageSettle(tester);
  web.shown
    ..typeInBlock(yourParagraph)
    ..escapeBlock();
  await letPageSettle(tester);
  web.shown.clickBlock(3, 3);
  await letPageSettle(tester);
}

void main() {
  testWidgets(
    "Given herdr's Files on the desktop, threads.md open as it reads, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size (#files-b).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFilesOn(tester, docBackend(), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      final size = await captureWindow(tester, 'a269/files-b.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop, threads.md open as it reads, in the dark theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size (#files-b).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFilesOn(tester, docBackend(), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      final size = await captureWindow(tester, 'a269/files-b.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop, threads.md open in Markdown, in the light theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size (#files-c).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFilesOn(tester, docBackend(), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await chooseMode(tester, 'Markdown');

      final size = await captureWindow(tester, 'a269/files-c.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop, threads.md open in Markdown, in the dark theme, "
    'when the window is captured, '
    "then the capture is a desktop drawing's size (#files-c).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFilesOn(tester, docBackend(), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await chooseMode(tester, 'Markdown');

      final size = await captureWindow(tester, 'a269/files-c.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop, threads.md's paragraph changed in Edit and open again, in the light theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the head counting 1 change (#files-d).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      final web = FakePageWeb();
      await showFilesOn(tester, docBackend(), web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changedAndOpen(tester, web);

      final size = await captureWindow(tester, 'a269/files-d.light');

      expect(
        (size, inFilesCode(find.text('1 change')).evaluate().length),
        (desktopDrawing, 1),
      );
    },
  );

  testWidgets(
    "Given herdr's Files on the desktop, threads.md's paragraph changed in Edit and open again, in the dark theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the head counting 1 change (#files-d).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      final web = FakePageWeb();
      await showFilesOn(tester, docBackend(), web);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changedAndOpen(tester, web);

      final size = await captureWindow(tester, 'a269/files-d.dark');

      expect(
        (size, inFilesCode(find.text('1 change')).evaluate().length),
        (desktopDrawing, 1),
      );
    },
  );
}
