import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/read_selection.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';

import '../support/app.dart' show FakeFrame;
import '../support/motion.dart';
import '../support/selection.dart' show dragAcross;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'copy_test.dart' show pressCopy;
import 'team_lines_test.dart' show clipboardOf;

// ↑ and ↓ in a box that stands in what you read, as a thread's does in its
// card: they move the box's caret, not the selection of the words round it
// (A379; Flutter 3.50 hands them to those, and throws).

/// Presses [key], with Shift where it's [held].
Future<void> press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool held = false,
}) async {
  if (held) await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  await tester.sendKeyEvent(key);
  if (held) await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  await tester.pump();
}

/// What's selected in [field]: from where, and where its caret stands.
({int from, int caret}) selectionIn(WidgetTester tester, Finder field) {
  final selection = tester.widget<EditableText>(field).controller.selection;
  return (from: selection.baseOffset, caret: selection.extentOffset);
}

void main() {
  group(
    "Given Design pages open on the desktop, A context with no window's card open, and two lines in its box, each At noon., the caret at their end,",
    () {
      const line = 'At noon.';
      const lines = '$line\n$line';

      Future<void> writeLines(WidgetTester tester) async {
        await startThreaded(tester, Threaded.backend(), frame: FakeFrame());
        await openContextCard(tester);
        await tester.enterText(contextBoxField, lines);
        await tester.pump();
      }

      testWidgets('when you press ↑, '
          'then the caret stands at the end of the first.', (tester) async {
        await writeLines(tester);

        await press(tester, LogicalKeyboardKey.arrowUp);

        expect(selectionIn(tester, contextBoxField), (
          from: line.length,
          caret: line.length,
        ));
      });

      testWidgets('when you press ↑ and then ↓, '
          'then the caret is back at the end of the second.', (tester) async {
        await writeLines(tester);

        await press(tester, LogicalKeyboardKey.arrowUp);
        await press(tester, LogicalKeyboardKey.arrowDown);

        expect(selectionIn(tester, contextBoxField), (
          from: lines.length,
          caret: lines.length,
        ));
      });

      testWidgets('when you press Shift and ↑, '
          'then the second is selected.', (tester) async {
        await writeLines(tester);

        await press(tester, LogicalKeyboardKey.arrowUp, held: true);

        expect(selectionIn(tester, contextBoxField), (
          from: lines.length,
          caret: line.length,
        ));
      });
    },
  );

  testWidgets(
    'Given two lines you read on the desktop, the first selected with the mouse, and the keys on a button beside them, '
    'when you press Shift and ↓ and then copy, '
    'then the clipboard holds both.',
    (tester) async {
      final button = FocusNode();
      addTearDown(button.dispose);
      final copied = clipboardOf(tester);
      await tester.pumpWidget(
        ProviderScope(
          child: MaterialApp(
            theme: AppTheme.light,
            home: Material(
              child: ReadSelection(
                child: Column(
                  children: [
                    const Text('At noon.'),
                    const Text('By dusk.'),
                    Focus(focusNode: button, child: const SizedBox.square()),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
      await dragAcross(
        tester,
        from: find.text('At noon.'),
        to: find.text('At noon.'),
      );
      button.requestFocus();
      await settle(tester);

      await press(tester, LogicalKeyboardKey.arrowDown, held: true);
      await pressCopy(tester);

      // With no break between them, as Flutter joins two texts.
      expect(copied, ['At noon.By dusk.']);
    },
  );
}
