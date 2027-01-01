import 'dart:async' show Completer;
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page_edits.dart';
import 'package:ruddr_flutter/src/model/page_typing.dart';
import 'package:ruddr_flutter/src/shell/code_language.dart';
import 'package:ruddr_flutter/src/shell/diagram.dart' show DiagramRead;
import 'package:ruddr_flutter/src/shell/page_field.dart';
import 'package:ruddr_flutter/src/shell/page_rows.dart';
import 'package:ruddr_flutter/src/shell/page_texts.dart' show picturesBeside;

import '../support/app.dart' show turnWheel;
import '../support/diagrams.dart' show drawnDiagrams;
import '../support/images.dart';
import '../support/motion.dart';
import '../support/page_field.dart';
import '../support/page_typing.dart';
import '../support/readme_page.dart' show dial;

// The Markdown page you type in, by its keys and its pointer (docs.md, *You type
// into the page*; type-try/p1 A; A757): what a key does to the file is
// page_marks_test's and page_edits_test's.

/// A page with each kind of row that holds words, and a table's last.
const _harbor = '''
# Tides at the *old* harbor

High water comes **twelve minutes** later each day at the outer wall, and the `bar` shows an hour before it does at the inner one.

- Read the gauge at the slipway before the ferry leaves, and once more after it.
  - Write down the wind.

- [ ] Sound the bar

> The [chart](https://example.com/chart) is two years old, and the channel moved since then.

---

```dart
int minutes(int days) => days * 12; // later each day, whatever the wind does

// at the outer wall
```

| Day | High water |
| --- | --- |
| Monday | At nine |
''';

/// A table's row that left out its last two cells, once "six" is typed in the last.
const _sixInLast =
    '| Day | High | Low |\n| --- | --- | --- |\n| One |  | six¦ |';

/// Where each line of [typing]'s page is drawn down it, from its rows' own
/// places, in a window [width] wide: those a caret at the left goes through.
List<double> _linesOf(PageTyping typing, double width) {
  final across = math.min(PageRows.widest, width - 2 * PageRows.beside);
  final lines = <double>[];
  var top = PageRows.over;
  for (final row in typing.rows) {
    final drawn = drawnRow(row);
    final form = pageLook.formOf(drawn, diff: true);
    final letters = pageLook.lettersOf(drawn, across, form);
    if (letters.texts.firstOrNull case final words?) {
      for (var at = 0; at <= words.text.length; at++) {
        final line = top + words.caretAt((letter: at, ends: false)).top;
        if (lines.isEmpty || line > lines.last + 1) lines.add(line);
      }
    }
    letters.dispose();
    top += pageLook.heightOf(drawn, across);
  }
  return lines;
}

/// Presses [arrow] until the caret stays, and says which of [lines] it stood on
/// after each press.
Future<List<int>> _walk(
  WidgetTester tester,
  ScrollController scroll,
  LogicalKeyboardKey arrow,
  List<double> lines,
) async {
  int on() {
    final down = caretDrawn(tester).center.dy + scroll.offset;
    return lines.lastIndexWhere((line) => line <= down);
  }

  final stood = [on()];
  while (stood.length <= lines.length) {
    await tester.sendKeyEvent(arrow);
    await tester.pump();
    if (on() == stood.last) break;
    stood.add(on());
  }
  return stood;
}

final _iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

/// What an iPhone is told from now on that its own undo can do, in order.
List<Object?> _toldOfUndo(WidgetTester tester) {
  final told = <Object?>[];
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.undoManager, (call) async {
    if (call.method == 'UndoManager.setUndoState') told.add(call.arguments);
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.undoManager, null),
  );
  return told;
}

/// Three fingers' swipe, as an iPhone tells the app of one: an undo, or a redo.
Future<void> _swipe(WidgetTester tester, String direction) async {
  await tester.binding.defaultBinaryMessenger.handlePlatformMessage(
    SystemChannels.undoManager.name,
    SystemChannels.undoManager.codec.encodeMethodCall(
      MethodCall('UndoManagerClient.handleUndo', [direction]),
    ),
    (_) {},
  );
  await tester.pump();
}

void main() {
  testWidgets('Given a page in a window 1000 wide, the caret at its start, '
      'when ↓ is pressed down to its end, '
      'then each press goes one drawn line down.', (tester) async {
    final typing = typingIn('¦$_harbor');
    final scroll = await showPageField(tester, typing, width: 1000);
    final lines = _linesOf(typing, 1000);

    final stood = await _walk(
      tester,
      scroll,
      LogicalKeyboardKey.arrowDown,
      lines,
    );

    expect(stood, [for (var line = 0; line < lines.length; line++) line]);
  });

  testWidgets(
    'Given a page in a window 380 wide, its words, code and cells wrapping, the caret at its start, '
    'when ↓ is pressed down to its end, '
    'then each press goes one drawn line down.',
    (tester) async {
      final typing = typingIn('¦$_harbor');
      final scroll = await showPageField(tester, typing, width: 380);
      final lines = _linesOf(typing, 380);

      final stood = await _walk(
        tester,
        scroll,
        LogicalKeyboardKey.arrowDown,
        lines,
      );

      expect(stood, [for (var line = 0; line < lines.length; line++) line]);
    },
  );

  testWidgets(
    'Given a page in a window 380 wide, the caret at the start of its last row, '
    'when ↑ is pressed up to its start, '
    'then each press goes one drawn line up.',
    (tester) async {
      final typing = typingIn(_harbor.replaceFirst('| Monday', '| ¦Monday'));
      final scroll = await showPageField(tester, typing, width: 380);
      await tester.pump();
      final lines = _linesOf(typing, 380);

      final stood = await _walk(
        tester,
        scroll,
        LogicalKeyboardKey.arrowUp,
        lines,
      );

      expect(stood, [for (var line = stood.first; line >= 0; line--) line]);
    },
  );

  testWidgets('Given a page taller than its window, the caret at its start, '
      'when ↓ is pressed past the foot of the window, '
      'then the caret stays in sight.', (tester) async {
    final typing = typingIn('¦$_harbor');
    await showPageField(tester, typing, height: 200);

    for (var press = 0; press < 12; press++) {
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();
    }

    final caret = caretDrawn(tester);
    expect(caret.top >= 0 && caret.bottom <= 200, isTrue, reason: '$caret');
  });

  testWidgets('Given a page of 300 paragraphs, the caret at its start, '
      'when Ctrl+End is pressed, '
      'then the caret stands in sight after the last word.', (tester) async {
    final page = [for (var at = 0; at < 300; at++) 'Tide $at'].join('\n\n');
    final typing = typingIn('¦$page');
    await showPageField(tester, typing);

    await pressCtrl(tester, LogicalKeyboardKey.end);
    await tester.pump();
    await tester.pump();

    final last = letterDrawn(tester, 'Tide 299', 7);
    expect(caretDrawn(tester).left, moreOrLessEquals(last.right, epsilon: 1));
  });

  testWidgets(
    'Given a long line of words, the caret among them on a wrapped line, '
    'when Home then End are pressed, '
    'then the caret goes to that drawn line’s ends.',
    (tester) async {
      final typing = typingIn(
        'one two three four five six seven eight nine ten eleven ¦twelve thirteen fourteen',
      );
      await showPageField(tester, typing, width: 300);
      final line = caretDrawn(tester).top;

      await tester.sendKeyEvent(LogicalKeyboardKey.home);
      await tester.pump();
      final home = caretDrawn(tester);
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pump();
      final end = caretDrawn(tester);

      expect([home.top, end.top], [line, line]);
      expect(home.left, lessThan(end.left));
    },
  );

  testWidgets('Given a page with a bold word, '
      'when a letter of the word after it is clicked, '
      'then the caret stands before that letter.', (tester) async {
    final typing = typingIn('¦High **water** comes');
    await showPageField(tester, typing);

    await clickOn(tester, beforeLetter(tester, 'High water comes', 11));

    expect(written(typing), 'High **water** ¦comes');
  });

  testWidgets('Given a table, '
      'when a letter of its last cell is clicked, '
      'then the caret stands before that letter.', (tester) async {
    final typing = typingIn('| Day | High |\n| --- | --- |\n| ¦One | nine |');
    await showPageField(tester, typing);

    await clickOn(tester, beforeLetter(tester, 'nine', 2));

    expect(written(typing), '| Day | High |\n| --- | --- |\n| One | ni¦ne |');
  });

  // Every way a caret comes to a cell, or is kept in one: the file has nothing
  // for the two, which stand at one spot in it.
  group(
    'Given a row of a table that leaves out its last two cells, High and Low,',
    () {
      late PageTyping typing;

      setUp(
        () => typing = typingIn(
          '| Day | High | Low |\n| --- | --- | --- |\n| One¦ |',
        ),
      );

      /// The middle of the row's cell under [head].
      Offset cellUnder(WidgetTester tester, String head) => Offset(
        letterDrawn(tester, head, 0).center.dx,
        letterDrawn(tester, 'One', 0).center.dy,
      );

      testWidgets('when Low is clicked and a word typed, '
          'then the word stands in the last cell.', (tester) async {
        await showPageField(tester, typing);

        await clickOn(tester, cellUnder(tester, 'Low'));
        await SystemKeyboard(tester).type('six');

        expect(written(typing), _sixInLast);
      });

      testWidgets('when Low is clicked twice and a word typed, '
          'then the word stands in the last cell.', (tester) async {
        await showPageField(tester, typing);

        await clickOn(tester, cellUnder(tester, 'Low'), times: 2);
        await SystemKeyboard(tester).type('six');

        expect(written(typing), _sixInLast);
      });

      testWidgets('when Low is clicked with the other button and a word typed, '
          'then the word stands in the last cell.', (tester) async {
        await showPageField(tester, typing);

        await clickOn(
          tester,
          cellUnder(tester, 'Low'),
          button: kSecondaryButton,
        );
        await SystemKeyboard(tester).type('six');

        expect(written(typing), _sixInLast);
      });

      testWidgets(
        'when the pointer is dragged from High to Low and a word typed, '
        'then the word stands in the last cell.',
        (tester) async {
          await showPageField(tester, typing);

          final mouse = await dragAcross(
            tester,
            cellUnder(tester, 'High'),
            cellUnder(tester, 'Low'),
          );
          await mouse.up();
          await SystemKeyboard(tester).type('six');

          expect(written(typing), _sixInLast);
        },
      );

      testWidgets(
        'when → is pressed twice from the end of One and a word typed, '
        'then the word stands in the last cell.',
        (tester) async {
          await showPageField(tester, typing);

          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          await SystemKeyboard(tester).type('six');

          expect(written(typing), _sixInLast);
        },
      );

      testWidgets('when Tab is pressed twice from One and a word typed, '
          'then the word stands in the last cell.', (tester) async {
        await showPageField(tester, typing);

        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        await SystemKeyboard(tester).type('six');

        expect(written(typing), _sixInLast);
      });

      testWidgets(
        'when Low is clicked, all back to One selected, → pressed and a word typed, '
        'then the word stands in the last cell.',
        (tester) async {
          await showPageField(tester, typing);

          await clickOn(tester, cellUnder(tester, 'Low'));
          // Past what would make the next click a second one.
          await tester.pump(kDoubleTapTimeout);
          await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
          await clickOn(tester, beforeLetter(tester, 'One', 0));
          await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
          await tester.pump();
          await SystemKeyboard(tester).type('six');

          expect(written(typing), _sixInLast);
        },
      );

      testWidgets(
        'when Low is clicked, another version comes with a paragraph over the table and a word is typed, '
        'then the word stands in the last cell.',
        (tester) async {
          await showPageField(tester, typing);

          await clickOn(tester, cellUnder(tester, 'Low'));
          typing.edits = MarkdownEdits.of(
            2,
            'Tides\n\n| Day | High | Low |\n| --- | --- | --- |\n| One |',
          );
          await tester.pump();
          await SystemKeyboard(tester).type('six');

          expect(written(typing), 'Tides\n\n$_sixInLast');
        },
      );

      testWidgets('when Low is clicked and a word pasted, '
          'then the word stands in the last cell.', (tester) async {
        setClipboardText(tester, 'six');
        await showPageField(tester, typing);

        await clickOn(tester, cellUnder(tester, 'Low'));
        await pressCtrl(tester, LogicalKeyboardKey.keyV);
        await tester.pump();

        expect(written(typing), _sixInLast);
      });

      testWidgets(
        'when Low is clicked, a letter typed in it, a pause made, Ctrl+Z pressed and a word typed, '
        'then the word stands in the last cell.',
        (tester) async {
          await showPageField(tester, typing);
          await tester.pump(const Duration(seconds: 1));

          await clickOn(tester, cellUnder(tester, 'Low'));
          await SystemKeyboard(tester).type('x');
          await tester.pump(const Duration(seconds: 1));
          await pressCtrl(tester, LogicalKeyboardKey.keyZ);
          await SystemKeyboard(tester).type('six');

          expect(written(typing), _sixInLast);
        },
      );
    },
  );

  group(
    'Given a Mermaid drawing of two arrows between two paragraphs, the caret at the end of the first,',
    () {
      const drawing =
          '```mermaid\nflowchart LR\n  disk --> copy\n  copy --> shelf\n```';
      late PageTyping typing;

      setUp(
        () => typing = typingIn(
          'Before it¦\n\n$drawing\n\nAfter it',
          draws: DiagramRead.draws,
        ),
      );

      testWidgets('when → is pressed, '
          'then the caret stands at the start of the second.', (tester) async {
        await showPageField(tester, typing);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();

        expect(written(typing), 'Before it\n\n$drawing\n\n¦After it');
      });

      testWidgets('when ↓ is pressed, '
          'then the caret stands under the drawing.', (tester) async {
        await showPageField(tester, typing);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
        await tester.pump();

        expect(
          caretDrawn(tester).top,
          greaterThan(tester.getRect(drawnDiagrams).bottom),
        );
      });
    },
  );

  group(
    'Given the caret in the last line of a Mermaid block over a paragraph,',
    () {
      late PageTyping typing;

      setUp(
        () => typing = typingIn(
          '```mermaid\nflowchart LR\n  disk --> copy¦\n```\n\nAfter it',
          draws: DiagramRead.draws,
        ),
      );

      testWidgets('when a letter is typed, '
          'then the block still stands as its lines.', (tester) async {
        await showPageField(tester, typing);
        final keyboard = SystemKeyboard(tester);

        await keyboard.type('x');

        expect(drawnDiagrams, findsNothing);
        expect(wordsDrawn(tester, '  disk --> copyx').hasSize, isTrue);
      });

      testWidgets('when → is pressed, '
          'then the block is drawn.', (tester) async {
        await showPageField(tester, typing);

        await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
        await tester.pump();

        expect(drawnDiagrams, findsOneWidget);
      });
    },
  );

  testWidgets(
    'Given a dial between two words of a paragraph, its file slow to come, and the caret before the last word, '
    'when the dial comes, '
    'then the caret still stands before that word.',
    (tester) async {
      // A picture stands for the letters of its name.
      const drawn = 'The gauge \uFFFC\u200B\u200B\u200B reads the tide';
      final comes = Completer<void>();
      final pictures = picturesBeside(
        'README.md',
        at: '1',
        read: (_) => comes.future.then((_) => dial),
      );
      addTearDown(pictures.dispose);
      final typing = typingIn('The gauge ![dial](dial.png) reads the ¦tide');
      await showPageField(tester, typing, pictures: pictures);
      final stood = caretDrawn(tester).left;

      comes.complete();
      await tester.pump();
      await tester.pump();

      final caret = caretDrawn(tester).left;
      expect(caret, greaterThan(stood));
      expect(
        caret,
        moreOrLessEquals(
          letterDrawn(tester, drawn, drawn.indexOf('tide')).left,
          epsilon: 1,
        ),
      );
    },
  );

  testWidgets(
    'Given a Mermaid block with an arrow to nowhere under a paragraph, the caret at its end, '
    'when → is pressed, '
    "then the caret stands at the start of the block's first line.",
    (tester) async {
      const block = 'flowchart LR\n  chat -->\n```';
      final typing = typingIn(
        'Before it¦\n\n```mermaid\n$block',
        draws: DiagramRead.draws,
      );
      await showPageField(tester, typing);

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
      await tester.pump();

      expect(written(typing), 'Before it\n\n```mermaid\n¦$block');
    },
  );

  testWidgets('Given a page with a bold word, '
      'when it is clicked twice, '
      'then all of it is selected.', (tester) async {
    final typing = typingIn('¦High **water** comes');
    await showPageField(tester, typing);

    await clickOn(
      tester,
      beforeLetter(tester, 'High water comes', 7),
      times: 2,
    );

    expect(written(typing), 'High **¦water¦** comes');
  });

  testWidgets('Given two paragraphs, '
      'when a word of the first is clicked three times, '
      'then all of that paragraph is selected.', (tester) async {
    final typing = typingIn('High **water** comes\n\nagain¦');
    await showPageField(tester, typing);

    await clickOn(
      tester,
      beforeLetter(tester, 'High water comes', 7),
      times: 3,
    );

    expect(written(typing), '¦High **water** comes¦\n\nagain');
  });

  testWidgets('Given the caret in a paragraph, '
      'when a letter of the next one is clicked with Shift held, '
      'then all between the two is selected.', (tester) async {
    final typing = typingIn('High wa¦ter\n\ncomes again');
    await showPageField(tester, typing);

    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await clickOn(tester, beforeLetter(tester, 'comes again', 6));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);

    expect(written(typing), 'High wa¦ter\n\ncomes ¦again');
  });

  testWidgets('Given a paragraph over a list, '
      'when the pointer is dragged from a word of the first into an item of the other, and Ctrl+C pressed, '
      'then the Markdown between the two is on the clipboard.', (tester) async {
    final typing = typingIn('¦High **water** comes\n\n- one\n- two');
    await showPageField(tester, typing);
    final copied = <String?>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      SystemChannels.platform,
      (call) async {
        if (call.method == 'Clipboard.setData') {
          copied.add((call.arguments as Map)['text'] as String?);
        }
        return null;
      },
    );
    addTearDown(
      () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        null,
      ),
    );

    final mouse = await dragAcross(
      tester,
      beforeLetter(tester, 'High water comes', 11),
      beforeLetter(tester, 'two', 2),
    );
    await mouse.up();
    await pressCtrl(tester, LogicalKeyboardKey.keyC);

    expect(copied, ['comes\n\n- one\n- tw']);
  });

  testWidgets(
    'Given a page taller than its window, '
    'when the pointer is dragged past the foot of the window and held there, '
    'then the page scrolls on under it, and what is selected goes on with it.',
    (tester) async {
      final page = [for (var at = 0; at < 60; at++) 'Tide $at'].join('\n\n');
      final typing = typingIn('¦$page');
      final scroll = await showPageField(tester, typing, height: 300);

      final mouse = await dragAcross(
        tester,
        beforeLetter(tester, 'Tide 0', 0),
        const Offset(100, 340),
      );
      final first = typing.selected.to.offset;
      for (var frame = 0; frame < 30; frame++) {
        await tester.pump(const Duration(milliseconds: 16));
      }
      final then = (
        scrolled: scroll.offset,
        selected: typing.selected.to.offset,
      );
      await mouse.up();

      expect(then.scrolled, greaterThan(0));
      expect(then.selected, greaterThan(first));
    },
  );

  testWidgets('Given a page taller than its window, '
      'when the wheel turns a notch down over it, '
      "then it's on its way midway, and there by motion.md's limit.", (
    tester,
  ) async {
    final page = [for (var at = 0; at < 60; at++) 'Tide $at'].join('\n\n');
    final scroll = await showPageField(tester, typingIn('¦$page'), height: 300);

    await turnWheel(tester, beforeLetter(tester, 'Tide 1', 0), 100);
    await tester.pump(midMotion);
    final midway = scroll.offset;
    await tester.pump(motionLimit);

    expect(midway, inExclusiveRange(0, 100));
    expect(scroll.offset, 100);
  });

  testWidgets("Given a task's box, the caret in the paragraph over it, "
      'when the box is clicked, '
      'then the task is done, and neither the caret nor the page moved.', (
    tester,
  ) async {
    final said = <PageDid>[];
    final typing = typingIn('High wa¦ter\n\n- [ ] Sound the bar');
    final scroll = await showPageField(tester, typing, said: said);
    final caret = caretDrawn(tester);
    final words = letterDrawn(tester, 'Sound the bar', 0);

    await clickOn(tester, words.centerLeft - const Offset(12, 0));

    expect(written(typing), 'High wa¦ter\n\n- [x] Sound the bar');
    expect(
      (caretDrawn(tester), scroll.offset, said.single),
      (caret, 0.0, PageDid.ticked),
    );
  });

  testWidgets('Given the caret in a bold word, '
      "when a letter is typed on the system's keyboard, "
      'then the page shows it there, and the file has it.', (tester) async {
    final typing = typingIn('High **wat¦er** comes');
    await showPageField(tester, typing);

    await SystemKeyboard(tester).type('t');

    expect(written(typing), 'High **watt¦er** comes');
    expect(wordsDrawn(tester, 'High watter comes'), isNotNull);
  });

  testWidgets('Given the caret in a block of Dart, '
      "when a letter is typed on the system's keyboard, "
      'then the next frame shows it there, and the file has it.', (
    tester,
  ) async {
    final typing = typingIn('```dart\nfinal day¦ = 1;\n```');
    await showPageField(tester, typing);

    await SystemKeyboard(tester).type('s');

    expect(wordsDrawn(tester, 'final days = 1;'), isNotNull);
    expect(written(typing), '```dart\nfinal days¦ = 1;\n```');
  });

  testWidgets("Given the caret in a table's cell, "
      "when a letter is typed on the system's keyboard, "
      'then the next frame shows it there, and the file has it.', (
    tester,
  ) async {
    final typing = typingIn('| Day | High |\n| --- | --- |\n| One | nine¦ |');
    await showPageField(tester, typing);

    await SystemKeyboard(tester).type('s');

    expect(wordsDrawn(tester, 'nines'), isNotNull);
    expect(written(typing), '| Day | High |\n| --- | --- |\n| One | nines¦ |');
  });

  testWidgets(
    'Given a page with math among its words and on a line of its own, '
    'when a letter is typed in those words, '
    'then the math stands as its text, on the page and in the file.',
    (tester) async {
      const among = r'$h = a_1 + b_1$';
      const alone = r'$$h = \sum_{i=1}^{n} a_i \cos(w_i t)$$';
      final typing = typingIn('High¦ is $among\n\n$alone');
      await showPageField(tester, typing);

      await SystemKeyboard(tester).type('s');

      expect(wordsDrawn(tester, 'Highs is $among'), isNotNull);
      expect(wordsDrawn(tester, alone), isNotNull);
      expect(written(typing), 'Highs¦ is $among\n\n$alone');
    },
  );

  testWidgets('Given a selection over two paragraphs, '
      "when a letter is typed on the system's keyboard, "
      'then it takes its place.', (tester) async {
    final typing = typingIn('High wa¦ter\n\ncomes a¦gain');
    await showPageField(tester, typing);

    await SystemKeyboard(tester).type('x');

    expect(written(typing), 'High wax¦gain');
  });

  testWidgets(
    "Given a bold word typed on the system's keyboard, its marks with it, "
    'when two more words are typed, '
    'then they are plain, and stand after it.',
    (tester) async {
      final typing = typingIn('High ¦');
      await showPageField(tester, typing);
      final keyboard = SystemKeyboard(tester);
      await keyboard.type('**water**');

      await keyboard.type(' comes again');

      expect(written(typing), 'High **water** comes again¦');
      expect(wordsDrawn(tester, 'High water comes again'), isNotNull);
    },
  );

  testWidgets('Given a space typed at the end of a bold word, '
      'when a dead key spells á there, '
      'then the letter stands after the space, bold.', (tester) async {
    final typing = typingIn('a **bold¦**');
    await showPageField(tester, typing);
    final keyboard = SystemKeyboard(tester);
    await keyboard.type(' ');

    await keyboard.spell('´');
    await keyboard.spell('á', done: true);

    expect(written(typing), 'a **bold á¦**');
  });

  testWidgets('Given a letter still being spelled, '
      'when Enter is pressed, '
      "then the key is the keyboard's, and the page stays as it is.", (
    tester,
  ) async {
    final typing = typingIn('ka¦');
    await showPageField(tester, typing);
    await SystemKeyboard(tester).spell('n');

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();

    expect(written(typing), 'kan¦');
  });

  testWidgets('Given the caret in a paragraph over a list, '
      'when Enter is pressed, '
      'then in the same frame the list stands a row lower, whole.', (
    tester,
  ) async {
    final typing = typingIn('High¦ water\n\n- one\n- two');
    await showPageField(tester, typing);
    final before = letterDrawn(tester, 'one', 0).top;

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    final then = letterDrawn(tester, 'one', 0).top;
    await tester.pump(const Duration(seconds: 1));

    expect(then, greaterThan(before));
    expect(letterDrawn(tester, 'one', 0).top, then);
  });

  testWidgets(
    "Given the caret at a paragraph's end, "
    'when Shift+Enter is pressed, '
    'then a line break is told, and the caret stands on a line of the same words.',
    (tester) async {
      final said = <PageDid>[];
      final typing = typingIn('High water¦ comes');
      await showPageField(tester, typing, said: said);
      final line = caretDrawn(tester).top;

      await pressShift(tester, LogicalKeyboardKey.enter);

      expect(said, [PageDid.lineBreak]);
      expect(caretDrawn(tester).top, greaterThan(line));
    },
  );

  testWidgets(
    "Given the caret in a list's second item, "
    'when Tab is pressed, '
    'then the item goes under the first, further in, and the keys stay in the page.',
    (tester) async {
      final said = <PageDid>[];
      final typing = typingIn('- one\n- two¦');
      await showPageField(tester, typing, said: said);
      final before = letterDrawn(tester, 'two', 0).left;

      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pump();

      expect(said, [PageDid.itemIn]);
      expect(letterDrawn(tester, 'two', 0).left, greaterThan(before));
    },
  );

  group('Given the caret in the first cell of a table of two columns,', () {
    const table = '| Day¦ | High |\n| --- | --- |\n| One | nine |\n\nagain';

    testWidgets('when a long word is typed there, '
        'then the second column stands where it did.', (tester) async {
      await showPageField(tester, typingIn(table));
      final before = letterDrawn(tester, 'nine', 0).left;

      await SystemKeyboard(tester).type('lightandnight');

      expect(letterDrawn(tester, 'nine', 0).left, before);
    });

    testWidgets(
      'when a long word is typed there, and the caret leaves the table, '
      'then the second column makes room for it.',
      (tester) async {
        await showPageField(tester, typingIn(table));
        final before = letterDrawn(tester, 'nine', 0).left;
        await SystemKeyboard(tester).type('lightandnight');

        await clickOn(tester, beforeLetter(tester, 'again', 2));

        expect(letterDrawn(tester, 'nine', 0).left, greaterThan(before));
      },
    );
  });

  testWidgets('Given a long word typed in a table, and a line of Dart under it, '
      'when the caret leaves the table, '
      'then that line keeps its colours.', (tester) async {
    await showPageField(
      tester,
      typingIn(
        '| Day¦ | High |\n| --- | --- |\n\n```dart\nfinal day = 1;\n```\n\nagain',
      ),
    );
    await SystemKeyboard(tester).type('lightandnight');

    await clickOn(tester, beforeLetter(tester, 'again', 2));

    final word = inkDrawn(tester, 'final day = 1;', 0);
    expect(word, isNot(inkDrawn(tester, 'final day = 1;', 6)));
  });

  testWidgets(
    'Given the caret in words, and a block of Dart far under them, never on the screen, '
    'when a letter is typed in the words, '
    'then that block is still to be read.',
    (tester) async {
      final typing = typingIn(
        'High¦\n\n${'water\n\n' * 200}```dart\nfinal day = 1;\n```',
      );
      await showPageField(tester, typing);

      await SystemKeyboard(tester).type('s');

      expect(typing.rows.last.colours!.isRead, isFalse);
    },
  );

  testWidgets(
    'Given words over a block of Dart far under them, its lines too long for the page, never on the screen, '
    'when a heading is pasted between the two, '
    'then that block is still to be read.',
    (tester) async {
      final typing = typingIn(
        'High¦\n\n${'water\n\n' * 200}```dart\n${'final day = 1; ' * 12}\n```',
      );
      await showPageField(tester, typing);
      setClipboardText(tester, '\n\n# Low\n\n');

      await pressCtrl(tester, LogicalKeyboardKey.keyV);
      await tester.pump();

      expect(find.text('Low', findRichText: true), findsOne);
      expect(typing.rows.last.colours!.isRead, isFalse);
    },
  );

  testWidgets("Given the caret in a table's last row, "
      'when Enter is pressed and a long word typed in the row it adds, '
      'then the columns stand where they did.', (tester) async {
    final typing = typingIn('| Day | High |\n| --- | --- |\n| One¦ | nine |');
    await showPageField(tester, typing);
    final before = letterDrawn(tester, 'nine', 0).left;

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pump();
    await SystemKeyboard(tester).type('lightandnight');

    expect(letterDrawn(tester, 'nine', 0).left, before);
  });

  group('Given the caret at the end of the longest line of a block of Dart, '
      'and a block of YAML with a line wider than the page,', () {
    const file =
        '```dart\n// The tides\nfinal minutes = days.map((day) => day.minutes).toList();¦\n```\n\n'
        '```yaml\ntides:\n  - high water at the outer wall, then at the inner wall, then at the slipway, then at the market, then at the bar\n```\n\n'
        'again';

    testWidgets('when thirty letters are typed there, '
        "then the block's ground widens once, to as wide as the page.", (
      tester,
    ) async {
      await showPageField(tester, typingIn(file));
      final keyboard = SystemKeyboard(tester);
      final edges = [groundEdge(tester, 'dart')];

      for (final letter in '// then sorted by their hours.'.split('')) {
        await keyboard.type(letter);
        edges.add(groundEdge(tester, 'dart'));
      }

      final page = groundEdge(tester, 'yaml');
      expect(edges.first, lessThan(page));
      expect(edges.skip(1), everyElement(page));
    });

    testWidgets('when its last words are deleted, '
        "then the block's ground stands as it did.", (tester) async {
      await showPageField(tester, typingIn(file));
      final before = groundEdge(tester, 'dart');

      await pressCtrl(tester, LogicalKeyboardKey.backspace);

      expect(groundEdge(tester, 'dart'), before);
    });

    testWidgets(
      'when a letter is typed there and taken back, and the caret leaves the block, '
      "then the block's ground is as wide as it was.",
      (tester) async {
        await showPageField(tester, typingIn(file));
        final before = groundEdge(tester, 'dart');
        await SystemKeyboard(tester).type('x');
        await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
        await tester.pump();

        await clickOn(tester, beforeLetter(tester, 'again', 2));

        expect(groundEdge(tester, 'dart'), before);
      },
    );
  });

  testWidgets(
    "Given the caret after the first words of a code block's only line, and a block of YAML with a line as long, "
    'when Enter is pressed, '
    "then the block's ground stands as wide as that line was.",
    (tester) async {
      await showPageField(
        tester,
        typingIn(
          '```dart\nfinal day¦ = days.map((day) => day.minutes).toList();\n```\n\n'
          '```yaml\ntides:\n  - high water at the outer wall, then at the gauge.\n```',
        ),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(groundEdge(tester, 'dart'), groundEdge(tester, 'yaml'));
    },
  );

  testWidgets('Given a word selected, '
      'when Ctrl+B is pressed, '
      'then it is bold in the file, and still selected.', (tester) async {
    final typing = typingIn('High ¦water¦ comes');
    await showPageField(tester, typing);

    await pressCtrl(tester, LogicalKeyboardKey.keyB);

    expect(written(typing), 'High **¦water¦** comes');
  });

  testWidgets('Given a word selected, '
      'when Ctrl+I is pressed, '
      'then it is italic in the file, and still selected.', (tester) async {
    final typing = typingIn('High ¦water¦ comes');
    await showPageField(tester, typing);

    await pressCtrl(tester, LogicalKeyboardKey.keyI);

    expect(written(typing), 'High *¦water¦* comes');
  });

  testWidgets('Given the caret after a word, '
      'when Ctrl+Backspace is pressed, '
      'then that word goes.', (tester) async {
    final typing = typingIn('High water¦ comes');
    await showPageField(tester, typing);

    await pressCtrl(tester, LogicalKeyboardKey.backspace);

    expect(written(typing), 'High ¦ comes');
  });

  testWidgets('Given the caret at the end of a paragraph, '
      'when Ctrl+→ is pressed twice, '
      'then it goes to the next one, then past its first word.', (
    tester,
  ) async {
    final typing = typingIn('High¦\n\nwater comes');
    await showPageField(tester, typing);

    await pressCtrl(tester, LogicalKeyboardKey.arrowRight);
    await pressCtrl(tester, LogicalKeyboardKey.arrowRight);

    expect(written(typing), 'High\n\nwater¦ comes');
  });

  testWidgets('Given two words selected, '
      'when ← is pressed, '
      'then nothing is, and the caret stands where they start.', (
    tester,
  ) async {
    final typing = typingIn('High ¦water comes¦ again');
    await showPageField(tester, typing);

    await tester.sendKeyEvent(LogicalKeyboardKey.arrowLeft);
    await tester.pump();

    expect(written(typing), 'High ¦water comes again');
  });

  group(
    'Given two paragraphs, a word typed at the end of each and a pause after it,',
    () {
      late PageTyping typing;

      Future<void> typeInBoth(WidgetTester tester) async {
        await showPageField(tester, typing);
        await tester.pump(const Duration(seconds: 1));
        final keyboard = SystemKeyboard(tester);
        await keyboard.type(' tide');
        await tester.pump(const Duration(seconds: 1));
        await clickOn(tester, letterDrawn(tester, 'Low', 2).centerRight);
        await keyboard.type(' water');
        await tester.pump(const Duration(seconds: 1));
      }

      setUp(() => typing = typingIn('High¦\n\nLow'));

      testWidgets('when Ctrl+Z is pressed, '
          'then the last word goes, the caret where it was typed.', (
        tester,
      ) async {
        await typeInBoth(tester);

        await pressCtrl(tester, LogicalKeyboardKey.keyZ);

        expect(written(typing), 'High tide\n\nLow¦');
      });

      testWidgets('when Ctrl+Z is pressed twice and Ctrl+Shift+Z once, '
          'then the first word is back, the caret after it.', (tester) async {
        await typeInBoth(tester);

        await pressCtrl(tester, LogicalKeyboardKey.keyZ);
        await pressCtrl(tester, LogicalKeyboardKey.keyZ);
        await pressCtrl(tester, LogicalKeyboardKey.keyZ, shift: true);

        expect(written(typing), 'High tide¦\n\nLow');
      });
    },
  );

  group('Given a word typed and a pause after it,', () {
    testWidgets('when Ctrl+Z is pressed, '
        'then the page is as it was before that word.', (tester) async {
      final typing = typingIn('High¦');
      await showPageField(tester, typing);
      await tester.pump(const Duration(seconds: 1));
      await SystemKeyboard(tester).type(' water');
      await tester.pump(const Duration(seconds: 1));

      await pressCtrl(tester, LogicalKeyboardKey.keyZ);

      expect(written(typing), 'High¦');
    });

    testWidgets('when Ctrl+Z then Ctrl+Shift+Z are pressed, '
        'then the word is back.', (tester) async {
      final typing = typingIn('High¦');
      await showPageField(tester, typing);
      await tester.pump(const Duration(seconds: 1));
      await SystemKeyboard(tester).type(' water');
      await tester.pump(const Duration(seconds: 1));

      await pressCtrl(tester, LogicalKeyboardKey.keyZ);
      await pressCtrl(tester, LogicalKeyboardKey.keyZ, shift: true);

      expect(written(typing), 'High water¦');
    });
  });

  group(
    'Given a page on an iPhone, a word typed in it and a pause after it,',
    () {
      late PageTyping typing;
      late List<Object?> told;

      Future<void> type(WidgetTester tester) async {
        told = _toldOfUndo(tester);
        typing = typingIn('High¦');
        await showPageField(tester, typing);
        await SystemKeyboard(tester).type(' water');
        await tester.pump(const Duration(seconds: 1));
      }

      testWidgets('when the phone is asked what it can do, '
          'then it can undo, and redo nothing.', (tester) async {
        await type(tester);

        final now = told.last;

        expect(now, {'canUndo': true, 'canRedo': false});
      }, variant: _iPhone);

      testWidgets('when three fingers undo, '
          'then the word goes, and the phone can redo it, and undo nothing.', (
        tester,
      ) async {
        await type(tester);

        await _swipe(tester, 'undo');

        expect(written(typing), 'High¦');
        expect(told.last, {'canUndo': false, 'canRedo': true});
      }, variant: _iPhone);

      testWidgets(
        'when three fingers undo and then redo, '
        'then the word is back, and the phone can undo it, and redo nothing.',
        (tester) async {
          await type(tester);

          await _swipe(tester, 'undo');
          await _swipe(tester, 'redo');

          expect(written(typing), 'High water¦');
          expect(told.last, {'canUndo': true, 'canRedo': false});
        },
        variant: _iPhone,
      );
    },
  );

  testWidgets(
    'Given a page on an iPhone, three words typed in it and a pause after each, '
    'when three fingers undo twice, '
    'then after the second the phone is told again that it can undo and redo.',
    (tester) async {
      final told = _toldOfUndo(tester);
      final typing = typingIn('High¦');
      await showPageField(tester, typing);
      final keyboard = SystemKeyboard(tester);
      await keyboard.type(' water');
      await tester.pump(const Duration(seconds: 1));
      await keyboard.type(' comes');
      await tester.pump(const Duration(seconds: 1));
      await keyboard.type(' late');
      await tester.pump(const Duration(seconds: 1));

      await _swipe(tester, 'undo');
      told.clear();
      await _swipe(tester, 'undo');

      expect(written(typing), 'High water¦');
      expect(told, [
        {'canUndo': true, 'canRedo': true},
      ]);
    },
    variant: _iPhone,
  );

  testWidgets(
    'Given a letter spelled, then taken as it stands by the keyboard, and a pause, '
    'when Ctrl+Z is pressed, '
    'then the letter goes.',
    (tester) async {
      final typing = typingIn('High¦');
      await showPageField(tester, typing);
      await tester.pump(const Duration(seconds: 1));
      final keyboard = SystemKeyboard(tester);
      await keyboard.spell('n');
      await tester.pump(const Duration(seconds: 1));
      await keyboard.takeSpelled();
      await tester.pump(const Duration(seconds: 1));

      await pressCtrl(tester, LogicalKeyboardKey.keyZ);

      expect(written(typing), 'High¦');
    },
  );

  testWidgets(
    'Given a letter spelled in the first of two paragraphs and taken back, then one typed in the second and a pause, '
    'when Ctrl+Z is pressed, '
    'then the letter goes, the caret where it was typed.',
    (tester) async {
      final typing = typingIn('High¦\n\nLow');
      await showPageField(tester, typing);
      await tester.pump(const Duration(seconds: 1));
      final keyboard = SystemKeyboard(tester);
      await keyboard.spell('n');
      await keyboard.spell('', done: true);
      await clickOn(tester, letterDrawn(tester, 'Low', 2).centerRight);
      await keyboard.type('s');
      await tester.pump(const Duration(seconds: 1));

      await pressCtrl(tester, LogicalKeyboardKey.keyZ);

      expect(written(typing), 'High\n\nLow¦');
    },
  );

  testWidgets('Given two lines on the clipboard, copied on Windows, '
      'when Ctrl+V is pressed in a code block, '
      "then they're two of its lines, each ended as the page's are.", (
    tester,
  ) async {
    setClipboardText(tester, 'one\r\ntwo');
    final typing = typingIn('```\n¦\nthree\n```');
    await showPageField(tester, typing);

    await pressCtrl(tester, LogicalKeyboardKey.keyV);
    await tester.pump();

    expect(written(typing), '```\none\ntwo¦\nthree\n```');
  });

  testWidgets('Given words selected, '
      'when they are clicked with the right button, '
      'then a menu opens to cut, copy and paste, and they stay selected.', (
    tester,
  ) async {
    setClipboardText(tester, 'tide');
    final typing = typingIn('High ¦water¦ comes');
    await showPageField(tester, typing);

    await clickOn(
      tester,
      letterDrawn(tester, 'High water comes', 7).center,
      button: kSecondaryButton,
    );
    await tester.pumpAndSettle(
      const Duration(milliseconds: 20),
      EnginePhase.sendSemanticsUpdate,
      const Duration(seconds: 1),
    );

    expect(
      [
        for (final item in ['Cut', 'Copy', 'Paste', 'Select all'])
          find.text(item).evaluate().length,
      ],
      [1, 1, 1, 1],
    );
    expect(written(typing), 'High ¦water¦ comes');
  });

  testWidgets('Given a paragraph whose letters have no place that can be told, '
      "when a letter is typed at its end on the system's keyboard, "
      'then neither the page nor the keyboard has it.', (tester) async {
    // A table that starts on its task's own line.
    final typing = typingIn('- [ ] | Near | Deep |¦\n  |---|---|');
    await showPageField(tester, typing);
    final keyboard = SystemKeyboard(tester);
    final had = (typing.value.text, keyboard.value.text);

    await keyboard.type('x');

    expect((typing.value.text, keyboard.value.text), had);
  });

  group('Given a code block of Dart, the caret in the words over it,', () {
    const file = 'on¦e\n\n```dart\nfinal day = 1;\n```';

    testWidgets(
      'when its language is clicked in its corner and YAML picked, '
      'then its fence names it, and the next letter goes where the caret was.',
      (tester) async {
        final typing = typingIn(file);
        await showPageField(tester, typing);

        await clickOn(tester, tester.getCenter(find.text('dart')));
        await settle(tester);
        await tester.ensureVisible(find.text('YAML'));
        await tester.pump();
        await clickOn(tester, tester.getCenter(find.text('YAML')));
        await settle(tester);
        await SystemKeyboard(tester).type('x');

        expect(written(typing), 'onx¦e\n\n```yaml\nfinal day = 1;\n```');
      },
    );

    testWidgets(
      'when its language is clicked, a language with no colours typed and Enter pressed, '
      'then its fence names what was typed.',
      (tester) async {
        final typing = typingIn(file);
        await showPageField(tester, typing);

        await clickOn(tester, tester.getCenter(find.text('dart')));
        await settle(tester);
        await tester.enterText(find.byType(EditableText), 'brainwave');
        await settle(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await settle(tester);

        expect(written(typing), 'on¦e\n\n```brainwave\nfinal day = 1;\n```');
      },
    );

    testWidgets(
      'when its language is clicked, some of a name typed and Escape pressed, '
      'then the page is as it was, and the next letter goes where the caret was.',
      (tester) async {
        final typing = typingIn(file);
        await showPageField(tester, typing);

        await clickOn(tester, tester.getCenter(find.text('dart')));
        await settle(tester);
        await tester.enterText(find.byType(EditableText), 'ya');
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await settle(tester);
        await SystemKeyboard(tester).type('x');

        expect(written(typing), 'onx¦e\n\n```dart\nfinal day = 1;\n```');
      },
    );
  });

  testWidgets('Given a code block between lines of three tildes, '
      'when its language is clicked, a word that begins with a tilde typed and Enter pressed, '
      'then its fence is as it was.', (tester) async {
    const file = 'on¦e\n\n~~~dart\nfinal day = 1;\n~~~';
    final typing = typingIn(file);
    await showPageField(tester, typing);

    await clickOn(tester, tester.getCenter(find.text('dart')));
    await settle(tester);
    await tester.enterText(find.byType(EditableText), '~tide');
    await settle(tester);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await settle(tester);

    expect(written(typing), file);
  });

  testWidgets(
    'Given a page with a line of two backquotes, '
    'when a third is typed after them, '
    "then the block it starts says Language in its corner, for one to be picked.",
    (tester) async {
      await showPageField(tester, typingIn('``¦'));

      await SystemKeyboard(tester).type('`');
      await settle(tester);

      expect(find.text(CodeLanguage.none).hitTestable(), findsOneWidget);
    },
  );

  group('Given a page in which "ten" was made "nine", the caret after it,', () {
    late PageTyping typing;
    late ValueNotifier<bool> changes;

    setUp(() {
      typing = typingIn('High water comes at ten¦.\n\nIt leaves at noon.');
      eraseIn(typing, 'ten'.length);
      typeIn(typing, 'nine');
      changes = ValueNotifier(false);
      addTearDown(changes.dispose);
    });

    testWidgets('when its changes are asked for, '
        'then both words are drawn in their paragraph, and no caret.', (
      tester,
    ) async {
      await showPageField(tester, typing, changes: changes);

      changes.value = true;
      await settle(tester);

      expect(find.textContaining('ten', findRichText: true), findsOne);
      expect(find.textContaining('nine', findRichText: true), findsOne);
      expect(find.byKey(PageField.caret), findsNothing);
    });

    testWidgets(
      'when its changes are shown and a letter is typed, '
      'then the page reads as you type in it again, the letter after the word.',
      (tester) async {
        await showPageField(tester, typing, changes: changes);
        changes.value = true;
        await settle(tester);

        await SystemKeyboard(tester).type('s');
        await settle(tester);

        expect(
          written(typing),
          'High water comes at nines¦.\n\nIt leaves at noon.',
        );
        expect(find.textContaining('ten', findRichText: true), findsNothing);
        expect(changes.value, isFalse);
      },
    );

    testWidgets(
      'when its changes are shown and the other paragraph is clicked, '
      'then the page reads as you type in it again, the caret where it was.',
      (tester) async {
        await showPageField(tester, typing, changes: changes);
        changes.value = true;
        await settle(tester);

        await clickOn(tester, beforeLetter(tester, 'It leaves at noon.', 3));
        await settle(tester);

        expect(
          written(typing),
          'High water comes at nine¦.\n\nIt leaves at noon.',
        );
        expect(find.byKey(PageField.caret), findsOne);
      },
    );
  });
}
