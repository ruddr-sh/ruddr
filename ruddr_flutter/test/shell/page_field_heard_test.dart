import 'dart:ui' show Tristate;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/diagram.dart' show DiagramRead;
import 'package:ruddr_flutter/src/shell/page_field.dart' show PageField;
import 'package:ruddr_flutter/src/shell/page_texts.dart' show picturesBeside;

import '../support/motion.dart' show settle;
import '../support/page_field.dart';
import '../support/page_typing.dart';
import '../support/readme_page.dart' show dial;
import '../support/semantics.dart';

// What a screen reader hears of a Markdown page as you type in it (docs.md, *You type
// into the page*; A761): each block a field named by what it is, the caret's the one
// with the keys, and what a key did where its field doesn't say it.

/// What was said aloud since it was last asked.
List<String> _said(WidgetTester tester) => [
  for (final each in tester.takeAnnouncements()) each.message,
];

/// The names of what a screen reader hears has the keys.
List<String> _withKeys() => [
  for (final node in screenReaderNodes())
    if (node.getSemanticsData() case SemanticsData(
      :final label,
      :final flagsCollection,
    ) when flagsCollection.isFocused == Tristate.isTrue)
      label,
];

/// Has a screen reader do [action], with [args], on the field that has the keys.
Future<void> _inField(
  WidgetTester tester,
  SemanticsAction action, [
  Object? args,
]) async {
  final node = screenReaderNodes().singleWhere(
    (node) =>
        node.flagsCollection.isTextField && node.label == heardField().name,
  );
  node.owner!.performAction(node.id, action, args);
  await tester.pump();
}

void main() {
  readsSemantics();

  testWidgets(
    "Given the caret at the end of a list's first item of three, "
    'when ↓ is pressed, '
    'then the second is the field with the keys, by its place and its words, the caret in it.',
    (tester) async {
      await showPageField(
        tester,
        typingIn('- Moor¦\n- Sound the bar\n- Log the time'),
      );

      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pump();

      final heard = heardField();
      expect(
        (name: heard.name, holds: heard.holds, isIn: heard.at != null),
        (name: 'Item 2 of 3', holds: 'Sound the bar', isIn: true),
      );
    },
  );

  testWidgets('Given the caret at the end of a paragraph, '
      'when a letter is typed, '
      'then its field holds the letter, the caret after it.', (tester) async {
    await showPageField(tester, typingIn('# Tides\n\nHigh¦'));

    await SystemKeyboard(tester).type('t');
    await tester.pump();

    expect(heardField(), (
      name: '',
      holds: 'Hight',
      at: const TextSelection.collapsed(offset: 5),
    ));
  });

  testWidgets('Given a word selected, '
      'when Ctrl+B is pressed, '
      'then Bold on is said.', (tester) async {
    await showPageField(tester, typingIn('The ¦bar¦ breaks.'));
    _said(tester);

    await pressCtrl(tester, LogicalKeyboardKey.keyB);

    expect(_said(tester), ['Bold on']);
  });

  testWidgets("Given the caret in a list's second item, "
      'when Tab is pressed, '
      'then its place under the first is said.', (tester) async {
    await showPageField(tester, typingIn('- Moor\n- Sound¦ the bar'));
    _said(tester);

    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pump();

    expect(_said(tester), ['Item 1 of 1, level 2']);
  });

  group("Given the caret at the end of a list's last item of two,", () {
    testWidgets('when Enter is pressed, '
        'then the new item is the field with the keys, by its place.', (
      tester,
    ) async {
      await showPageField(tester, typingIn('- Moor\n- Sound the bar¦'));

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(heardField(), (
        name: 'Item 3 of 3',
        holds: '',
        at: const TextSelection.collapsed(offset: 0),
      ));
    });

    testWidgets('when Enter is pressed twice, '
        'then List ended is said.', (tester) async {
      await showPageField(tester, typingIn('- Moor\n- Sound the bar¦'));
      _said(tester);

      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();

      expect(_said(tester), ['List ended']);
    });
  });

  testWidgets("Given the caret in a page's heading, "
      "when a screen reader presses a table's cell, "
      'then what you type goes in that cell.', (tester) async {
    final typing = typingIn(
      '# Ti¦des\n\n| Berth | Depth |\n| --- | --- |\n| North | 4 m |',
    );
    await showPageField(tester, typing);

    await doByName(tester, 'Depth, row 1 of 1');
    await SystemKeyboard(tester).type('1');
    await tester.pump();

    expect(shown(typing), 'Tides\nBerth / Depth\nNorth / 14 m');
  });

  group('Given a page of a task not ticked, the caret in its heading,', () {
    testWidgets("when a screen reader presses the task's box, "
        'then the task is ticked in the file, the caret where it was.', (
      tester,
    ) async {
      final typing = typingIn('# Ti¦des\n\n- [ ] Log the time');
      await showPageField(tester, typing);

      await doByName(tester, 'Log the time');

      expect(written(typing), '# Ti¦des\n\n- [x] Log the time');
    });

    testWidgets("when a screen reader presses the task's box, "
        'then Ticked is said.', (tester) async {
      await showPageField(tester, typingIn('# Ti¦des\n\n- [ ] Log the time'));
      _said(tester);

      await doByName(tester, 'Log the time');

      expect(_said(tester), ['Ticked']);
    });
  });

  group(
    'Given a paragraph with a badge from the web among its words, the caret at its end,',
    () {
      const paragraph =
          'Its state is ![build passing](https://ci.example/build.svg) today¦\n';

      testWidgets(
        'when a screen reader reads it, '
        'then the badge is heard by its own words, the caret after the last.',
        (tester) async {
          await showPageField(tester, typingIn(paragraph));

          final heard = heardField();

          expect(heard, (
            name: '',
            holds: 'Its state is build passing today',
            at: const TextSelection.collapsed(offset: 32),
          ));
        },
      );

      testWidgets('when a screen reader puts the caret before its last word, '
          'then what you type goes there.', (tester) async {
        final typing = typingIn(paragraph);
        await showPageField(tester, typing);

        await _inField(tester, SemanticsAction.setSelection, {
          'base': 27,
          'extent': 27,
        });
        await SystemKeyboard(tester).type('x');

        expect(
          written(typing),
          'Its state is ![build passing](https://ci.example/build.svg) x¦today',
        );
      });
    },
  );

  group(
    'Given a paragraph with a badge from the web among its words, and the caret in it,',
    () {
      const badge = '![build passing](https://ci.example/build.svg)';

      testWidgets('when a screen reader writes it with its last word changed, '
          'then that word alone changes in the file, the badge as it was.', (
        tester,
      ) async {
        final typing = typingIn('Its state¦ is $badge today');
        await showPageField(tester, typing);

        await _inField(
          tester,
          SemanticsAction.setText,
          'Its state is build passing tomorrow',
        );

        expect(written(typing), 'Its state is $badge tomorrow¦');
      });

      testWidgets('when a screen reader writes it as it is, '
          'then nothing changes in the file, the caret where it was.', (
        tester,
      ) async {
        final typing = typingIn('Its state¦ is $badge today');
        await showPageField(tester, typing);

        await _inField(
          tester,
          SemanticsAction.setText,
          'Its state is build passing today',
        );

        expect(written(typing), 'Its state¦ is $badge today');
      });

      testWidgets(
        "when a screen reader writes a b before the badge's own first, "
        'then the b comes before the badge, the badge as it was.',
        (tester) async {
          final typing = typingIn('$badge today¦');
          await showPageField(tester, typing);

          await _inField(
            tester,
            SemanticsAction.setText,
            'bbuild passing today',
          );

          expect(written(typing), 'b¦$badge today');
        },
      );
    },
  );

  testWidgets(
    'Given a paragraph with one picture twice, each by words of its own, the caret at its end, '
    'when a screen reader reads it, '
    'then each is heard by its own words.',
    (tester) async {
      await showPageField(
        tester,
        typingIn(
          'From ![the pier](https://harbor.example/wall.png) to '
          '![the slipway](https://harbor.example/wall.png) at noon¦',
        ),
      );

      final heard = heardField();

      expect(heard.holds, 'From the pier to the slipway at noon');
    },
  );

  group(
    'Given a page with a link in its paragraph, the caret in its heading,',
    () {
      const page =
          '# Ti¦des\n\nThe harbor fills by the **old** [**chart** of the year](https://tides.example).\n';

      testWidgets('when a screen reader reads the paragraph, '
          'then the link is heard as one, by all its words.', (tester) async {
        await showPageField(tester, typingIn(page));

        final heard = heardNamed('chart of the year');

        expect(heard.flagsCollection.isLink, isTrue);
      });

      testWidgets('when a screen reader presses the link, '
          'then what you type goes at its start.', (tester) async {
        final typing = typingIn(page);
        await showPageField(tester, typing);

        await doByName(tester, 'chart of the year');
        await SystemKeyboard(tester).type('x');
        await tester.pump();

        expect(
          shown(typing),
          'Tides\nThe harbor fills by the old xchart of the year.',
        );
      });
    },
  );

  testWidgets(
    "Given a page on Windows that hasn't the keys, the caret in its heading, "
    'when it takes them and a screen reader then comes to its paragraph, '
    'then the caret stays in the heading.',
    (tester) async {
      final typing = typingIn('# Ti¦des\n\nHigh water at noon.');
      await showPageField(tester, typing);
      final keys = tester.widget<PageField>(find.byType(PageField)).focus;
      keys.unfocus();
      await tester.pump();
      final paragraph = screenReaderNodes().singleWhere(
        (node) => node.getSemanticsData().value == 'High water at noon.',
      );

      // Before a frame tells the reader that the page has them.
      keys.requestFocus();
      await tester.idle();
      paragraph.owner!.performAction(
        paragraph.id,
        SemanticsAction.didGainAccessibilityFocus,
      );
      await tester.pump();

      expect(written(typing), '# Ti¦des\n\nHigh water at noon.');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    'Given the caret at the start of the words under a Mermaid drawing, '
    'when Backspace is pressed, which selects it, '
    'then the drawing is the one thing with the keys, heard as a diagram.',
    (tester) async {
      final typing = typingIn(
        'one\n\n```mermaid\nflowchart LR\n  disk --> copy\n```\n\n¦two',
        draws: DiagramRead.draws,
      );
      await showPageField(tester, typing);

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();

      expect(_withKeys(), ['Diagram']);
    },
  );

  testWidgets(
    "Given the caret at the start of the words under a picture, "
    'when Backspace is pressed, which selects it, '
    'then the picture is the one thing with the keys, heard by its own words.',
    (tester) async {
      final typing = typingIn('one\n\n![The tide at noon](tide.png)\n\n¦two');
      final pictures = picturesBeside(
        'README.md',
        at: '1',
        read: (_) async => dial,
      );
      addTearDown(pictures.dispose);
      await showPageField(tester, typing, pictures: pictures);
      await tester.pump();

      await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
      await tester.pump();

      expect(_withKeys(), ['The tide at noon']);
    },
  );

  testWidgets('Given a page whose paragraph you changed and a line you added, '
      'when it shows your changes, '
      'then each is heard as what you did.', (tester) async {
    final typing = typingIn('High water comes at noon¦.\n\nLow.');
    final changes = ValueNotifier(false);
    addTearDown(changes.dispose);
    await showPageField(tester, typing, changes: changes);
    await SystemKeyboard(tester).type(' today');
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await SystemKeyboard(tester).type('Mind the wall');
    await tester.pump();

    changes.value = true;
    await settle(tester);

    expect(
      screenReaderLabels(),
      containsAllInOrder([
        startsWith('Changed\nHigh water comes at noon'),
        'Added\nMind the wall',
      ]),
    );
  });
}
