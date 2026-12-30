import 'dart:ui' show Brightness;

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';

import '../shell/files_markdown_test.dart' show paragraph, threadsDoc;
import '../support/captures.dart';
import '../support/files_fixtures.dart';
import '../support/page_field.dart';
import '../support/pages.dart';
import '../support/phone.dart' show phoneDrawing;
import '../support/phone_typing.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'files_markdown_test.dart' show docBackend;
import 'files_test.dart' show showFilesOnPhone;

// Captures of a Markdown file of Files' typed in on the phone: its pen, and typing
// (A769).

/// Opens threads.md from the tree of kestrel's Files on the phone.
Future<void> _openThreads(WidgetTester tester, Brightness brightness) async {
  setSystemBrightness(tester, brightness);
  await showFilesOnPhone(tester, docBackend([threadsDoc]));
  await openInTree(tester, ['docs', 'features', 'threads.md']);
}

/// Types at the end of its paragraph, the keyboard up.
Future<void> _write(WidgetTester tester) async {
  await writeWithPen(tester, paragraph, before: '.');
  await SystemKeyboard(tester).type(' again');
  await letPageSettle(tester);
}

void main() {
  readsSemantics();

  // A caret doesn't blink while it's captured.
  setUp(() => EditableText.debugDeterministicCursor = true);

  tearDown(() => EditableText.debugDeterministicCursor = false);

  testWidgets('Given threads.md open on the phone, in the light theme, '
      'when its pen is tapped and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await _openThreads(tester, Brightness.light);

    await tapInHead(tester, 'Edit');
    final size = await captureWindow(tester, 'a769/pen.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given threads.md open on the phone, in the dark theme, '
      'when its pen is tapped and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await _openThreads(tester, Brightness.dark);

    await tapInHead(tester, 'Edit');
    final size = await captureWindow(tester, 'a769/pen.dark');

    expect(size, phoneDrawing);
  });

  testWidgets('Given threads.md open on the phone, in the light theme, '
      'when you type in it and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await _openThreads(tester, Brightness.light);

    await _write(tester);
    final size = await captureWindow(tester, 'a769/type.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given threads.md open on the phone, in the dark theme, '
      'when you type in it and the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    await _openThreads(tester, Brightness.dark);

    await _write(tester);
    final size = await captureWindow(tester, 'a769/type.dark');

    expect(size, phoneDrawing);
  });
}
