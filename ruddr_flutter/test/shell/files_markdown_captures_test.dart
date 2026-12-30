import 'dart:ui' show Brightness, Size;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/pages.dart';
import '../support/system.dart';
import '../support/work_fixtures.dart';
import '../support/phone.dart' show setWindowSize;
import 'files_markdown_test.dart'
    show changeBlock, docNote, itemNote, paragraph, yourParagraph;

// Captures of a Markdown file in Files (A269), for the coordinator to hold
// beside design page 73's #files-b, #files-c and #files-d, as A129's
// a129/dart stands beside #files-a: kestrel's threads.md read as its page,
// its lines in Markdown, and its paragraph changed in Edit, the head counting 1
// change. The app draws the page, as it reads and as you type in it (A756, A758).

/// kestrel's Files holding threads.md beside its code.
FakeBackend docBackend() => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [
    ...CodeFiles.files,
    CodeFiles.markdown(CodeFiles.threadsDoc, CodeFiles.threadsDocText),
  ],
);

/// kestrel's Files holding threads.md with your notes on its paragraph, line
/// 3, and its list's second item, line 6 (A301).
FakeBackend notedDocBackend() => CodeFiles.backend(
  chats: CodeWork.chats,
  worktrees: CodeFiles.worktrees,
  files: [
    ...CodeFiles.files,
    CodeFiles.markdown(CodeFiles.threadsDoc, CodeFiles.threadsDocText),
  ],
  notes: [docNote, itemNote],
);

/// The owner's window, in the app's points: 1280 × 800 at its zoom.
const ownersWindow = Size(1163.6, 727.3);

/// Whether [size], a capture's, in pixels, is [ownersWindow]'s, to a pixel.
bool ownersWindowSized(Size size) =>
    (size.width - ownersWindow.width).abs() < 1 &&
    (size.height - ownersWindow.height).abs() < 1;

/// threads.md's paragraph, line 3, changed in Edit.
Future<void> changedInEdit(WidgetTester tester) =>
    changeBlock(tester, paragraph, yourParagraph);

void main() {
  testWidgets(
    "Given kestrel's Files on the desktop, threads.md open as it reads, in the light theme, "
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
    "Given kestrel's Files on the desktop, threads.md open as it reads, in the dark theme, "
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
    "Given kestrel's Files on the desktop, threads.md open in Markdown, in the light theme, "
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
    "Given kestrel's Files on the desktop, threads.md open in Markdown, in the dark theme, "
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
    "Given kestrel's Files on the desktop, threads.md's paragraph changed in Edit, in the light theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the head counting 1 change (#files-d).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFilesOn(tester, docBackend(), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changedInEdit(tester);

      final size = await captureWindow(tester, 'a269/files-d.light');

      expect(
        (size, inFilesCode(find.text('1 change')).evaluate().length),
        (desktopDrawing, 1),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop, threads.md's paragraph changed in Edit, in the dark theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows the head counting 1 change (#files-d).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFilesOn(tester, docBackend(), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changedInEdit(tester);

      final size = await captureWindow(tester, 'a269/files-d.dark');

      expect(
        (size, inFilesCode(find.text('1 change')).evaluate().length),
        (desktopDrawing, 1),
      );
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop, threads.md open as it reads with your notes on its paragraph and its list's second item, in the light theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows both cards in the margin beside its page (A301; #doc-a's margin).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFilesOn(tester, notedDocBackend(), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      final size = await captureWindow(tester, 'a301/files-read-notes.light');

      expect((size, noteCard.evaluate().length), (desktopDrawing, 2));
    },
  );

  testWidgets(
    "Given kestrel's Files on the desktop, threads.md open as it reads with your notes on its paragraph and its list's second item, in the dark theme, "
    'when the window is captured, '
    "then the capture, a desktop drawing's size, shows both cards in the margin beside its page (A301; #doc-a's margin).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFilesOn(tester, notedDocBackend(), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      final size = await captureWindow(tester, 'a301/files-read-notes.dark');

      expect((size, noteCard.evaluate().length), (desktopDrawing, 2));
    },
  );

  testWidgets(
    "Given kestrel's Files in the owner's window, threads.md with your notes, its paragraph changed in Edit, in the light theme, "
    'when the window is captured, '
    "then the capture is the owner's window's size, the head over its page and its margin (A301's answer 3).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFilesOn(tester, notedDocBackend(), FakePageWeb());
      setWindowSize(tester, ownersWindow);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changedInEdit(tester);

      final size = await captureWindow(tester, 'a301/files-edit-head.light');

      expect(ownersWindowSized(size), true);
    },
  );

  testWidgets(
    "Given kestrel's Files in the owner's window, threads.md with your notes, its paragraph changed in Edit, in the dark theme, "
    'when the window is captured, '
    "then the capture is the owner's window's size, the head over its page and its margin (A301's answer 3).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFilesOn(tester, notedDocBackend(), FakePageWeb());
      setWindowSize(tester, ownersWindow);
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await changedInEdit(tester);

      final size = await captureWindow(tester, 'a301/files-edit-head.dark');

      expect(ownersWindowSized(size), true);
    },
  );
}
