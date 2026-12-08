import 'dart:io';

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/selection.dart';
import 'copy_test.dart' show openFormatted, selectWithMouse;
import 'selection_drag_test.dart' show pressMouseAt;

// A selection paints the selected text's own width on every line, its line
// end included, never to the box's edge (the owner, 2026-12-07: "Selecting
// to the end of the line paints until the end of the box, even when there
// is no text there."; L367).

/// The box's field as it draws its text and its selection.
RenderEditable boxDrawing(WidgetTester tester) =>
    tester.state<EditableTextState>(composerField).renderEditable;

/// Where the box's text cursor stands at [offset], across its field.
double caretAt(WidgetTester tester, int offset) =>
    boxDrawing(tester).getLocalRectForCaret(TextPosition(offset: offset)).left;

/// How far right the box paints its selection on each line, from the top.
List<double> paintedRights(WidgetTester tester) {
  final field = boxDrawing(tester);
  final lines = <double, double>{};
  for (final rect in selectionPaintedBy(field, field.selectionColor!)) {
    final top = rect.top.roundToDouble();
    lines[top] = rect.right > (lines[top] ?? 0) ? rect.right : lines[top]!;
  }
  return [for (final top in lines.keys.toList()..sort()) lines[top]!];
}

/// Drags a mouse in the box from its text's start to just inside its
/// right edge, on its first line.
Future<void> dragToBoxEdge(WidgetTester tester) async {
  final drawing = boxDrawing(tester);
  final start = drawing.localToGlobal(
    drawing.getLocalRectForCaret(const TextPosition(offset: 0)).centerRight,
  );
  final mouse = await pressMouseAt(tester, start);
  await mouse.moveTo(Offset(tester.getRect(composerField).right - 2, start.dy));
  await tester.pump();
  await mouse.up();
  await tester.pump();
}

/// Presses Ctrl+A, which selects all the box holds.
Future<void> pressSelectAll(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  testWidgets(
    'Given Search open on the desktop, its box holding "Run the tests." over "Then commit them all, and push.", '
    "when a mouse drags along the first line to the box's right edge, "
    'then the selection paints up to its last character.',
    (tester) async {
      await openFormatted(tester, FakeBackend(chats: ChatState.atRest));
      await writeInComposer(
        tester,
        'Run the tests.\nThen commit them all, and push.',
      );
      await settle(tester);

      await dragToBoxEdge(tester);

      expect(paintedRights(tester), [
        moreOrLessEquals(caretAt(tester, 14), epsilon: 1),
      ]);
    },
  );

  testWidgets(
    'Given Search open on the desktop, its box holding "Run the tests." over "Then commit them all, and push.", '
    'when Ctrl+A selects them, '
    "then the selection paints each line's text only.",
    (tester) async {
      await openFormatted(tester, FakeBackend(chats: ChatState.atRest));
      await writeInComposer(
        tester,
        'Run the tests.\nThen commit them all, and push.',
      );
      await settle(tester);

      await pressSelectAll(tester);

      expect(paintedRights(tester), [
        moreOrLessEquals(caretAt(tester, 14), epsilon: 1),
        moreOrLessEquals(caretAt(tester, 46), epsilon: 1),
      ]);
    },
  );

  testWidgets(
    'Given Search open on the desktop, your message "Run the tests." in its thread, '
    "when a mouse drags from its start to the thread's right edge, "
    'then the selection paints up to its last character.',
    (tester) async {
      await openFormatted(
        tester,
        FakeBackend(
          chats: ChatState.atRest,
          threads: {
            ChatState.search.id: [
              YourMessage(
                id: 'run',
                at: DateTime(2026, 11, 6, 14, 10),
                text: 'Run the tests.',
              ),
            ],
          },
        ),
      );
      final message = find.text('Run the tests.');

      await selectWithMouse(tester, from: message, to: message);

      final words = paragraphOf(tester, message);
      final painted = selectionPaintedBy(words, words.selectionColor!);
      expect(painted, isNotEmpty);
      expect(
        painted.map((rect) => rect.right),
        everyElement(
          moreOrLessEquals(
            words
                .getOffsetForCaret(const TextPosition(offset: 14), Rect.zero)
                .dx,
            epsilon: 1,
          ),
        ),
      );
    },
  );

  test(
    'Given the app\'s code, '
    'when its text fields are read, '
    "then every field paints its selection to its text's own width (L367).",
    () {
      final field = RegExp(
        r'\b(?:TextField|EditableText)\(\s*$',
        multiLine: true,
      );
      const tight = 'selectionWidthStyle: BoxWidthStyle.tight,';

      final keepingMax = [
        for (final file in Directory('lib').listSync(recursive: true))
          if (file is File && file.path.endsWith('.dart'))
            if (file.readAsStringSync() case final source
                when field.allMatches(source).length >
                    tight.allMatches(source).length)
              file.path,
      ];

      expect(keepingMax, isEmpty);
    },
  );
}
