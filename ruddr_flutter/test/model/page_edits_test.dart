import 'dart:math' as math;

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/markdown_file.dart'
    show MarkdownItem, MarkdownQuote;
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page_edits.dart';
import 'package:ruddr_flutter/src/model/page_text.dart'
    show PagePlace, TypedKind;
import 'package:ruddr_flutter/src/model/page_typing.dart';

import '../support/page_typing.dart';

// What Enter, Backspace, Delete, Tab and a click on a box do in each kind of block
// of a Markdown page you type in (docs.md, *You type into the page*; A757), and
// what each says it did.

/// A page's file, of a heading, two paragraphs and a list between them.
const _blocks = '# Tides\n\nHigh water comes late.\n\n- one\n- two\n\nThe end.';

/// Presses 400 keys, each at a place of [typing]'s page that a seed gives, for as long
/// as what's asked [holds]. Returns the file at the first after which it doesn't; null
/// for none.
String? _typesAllOver(PageTyping typing, bool Function() holds) {
  final random = math.Random(790);
  for (var key = 0; key < 400; key++) {
    final row = typing.rows[random.nextInt(typing.rows.length)];
    if (row.fields.isEmpty) continue;
    final field = row.fields[random.nextInt(row.fields.length)];
    typing.moveTo(field.placeAt(random.nextInt(field.length + 1)));
    switch (random.nextInt(6)) {
      case 0:
        typing.enter();
      case 1:
        typing.erase();
      case 2:
        typing.erase(forward: true);
      case _:
        typing.type(const ['a', ' ', 'b\n\nc', '`'][random.nextInt(4)]);
    }
    if (!holds()) return typing.value.text;
  }
  return null;
}

void main() {
  test('Given the caret in the middle of a paragraph, '
      'when Enter is pressed, '
      "then it's two, with no room left before the second.", () {
    final typing = typingIn('one¦ two');

    typing.enter();

    expect(written(typing), 'one\n\n¦two');
  });

  test("Given the caret at a paragraph's end, "
      'when Enter is pressed, '
      'then a row comes for what you type next.', () {
    final typing = typingIn('one¦\n\ntwo');

    typing.enter();

    expect(written(typing), 'one\n\n¦\n\ntwo');
    expect(shown(typing), 'one\n\ntwo');
  });

  test('Given a paragraph just begun by Enter, with nothing in it, '
      'when Backspace is pressed, '
      'then the file is as it was.', () {
    final typing = typingIn('one¦\n\ntwo');

    typing.enter();
    typing.erase();

    expect(written(typing), 'one¦\n\ntwo');
  });

  test('Given a file with three blank lines between two paragraphs, '
      "when it's read, "
      'then they take no row.', () {
    final typing = typingIn('one¦\n\n\n\ntwo');

    expect(shown(typing), 'one\ntwo');
  });

  test(
    'Given a file with three blank lines between two paragraphs, and one begun by Enter, '
    'when Backspace is pressed, '
    'then those of the file stay.',
    () {
      final typing = typingIn('one¦\n\n\n\ntwo');

      typing.enter();
      typing.erase();

      expect(written(typing), 'one¦\n\n\n\ntwo');
    },
  );

  test('Given a paragraph just begun by Enter, '
      "when a heading's mark and words are typed, "
      "then it's a heading.", () {
    final typing = typingIn('one¦\n\ntwo');

    typing.enter();
    typeIn(typing, '# Head');

    expect(written(typing), 'one\n\n# Head¦\n\ntwo');
    expect(shown(typing), 'one\nHead\ntwo');
  });

  test('Given the caret in the middle of a paragraph, '
      'when Shift+Enter is pressed, '
      'then the words go on under a line break.', () {
    final typing = typingIn('one¦ two');

    final did = typing.enter(soft: true);

    expect(written(typing), 'one\\\n¦two');
    expect(did, PageDid.lineBreak);
  });

  test("Given the caret before a heading's first letter, "
      'when Enter is pressed, '
      'then a row comes over it, and it stays a heading.', () {
    final typing = typingIn('# ¦Head\n\ntwo');

    typing.enter();

    expect(written(typing), '\n\n# ¦Head\n\ntwo');
    expect(shown(typing), '\nHead\ntwo');
  });

  test("Given the caret before a paragraph's first letter, "
      'when Enter is pressed, '
      'then a row comes over it.', () {
    final typing = typingIn('one\n\n¦two');

    typing.enter();

    expect(shown(typing), 'one\n\ntwo');
    expect(typing.caret.field.text, 'two');
  });

  test("Given the caret at an item's end, "
      'when Enter is pressed, '
      'then another item comes under it.', () {
    final typing = typingIn('- one¦\n- two');

    final did = typing.enter();

    expect(written(typing), '- one\n- ¦\n- two');
    expect(did, PageDid.item);
  });

  test("Given the caret at a numbered item's end, "
      'when Enter is pressed, '
      'then the next has the next number.', () {
    final typing = typingIn('1. one¦');

    typing.enter();

    expect(written(typing), '1. one\n2. ¦');
  });

  test("Given the caret at the end of a task that's done, "
      'when Enter is pressed, '
      'then the next has a box to tick.', () {
    final typing = typingIn('- [x] one¦');

    typing.enter();

    expect(written(typing), '- [x] one\n- [ ] ¦');
  });

  test('Given the caret in an item with no words, '
      'when Enter is pressed, '
      'then its list ends.', () {
    final typing = typingIn('- one\n- ¦');

    final did = typing.enter();

    expect(written(typing), '- one\n\n¦');
    expect(did, PageDid.listEnded);
  });

  test('Given the caret in an item with no words under another item, '
      'when Enter is pressed, '
      'then it goes a level out.', () {
    final typing = typingIn('- one\n  - two\n  - ¦');

    final did = typing.enter();

    expect(written(typing), '- one\n  - two\n- ¦');
    expect(did, PageDid.itemOut);
  });

  test("Given the caret in a list's second item, "
      'when Tab is pressed, '
      'then it goes under the first.', () {
    final typing = typingIn('- one\n- two¦');

    final did = typing.tab();

    expect(written(typing), '- one\n  - two¦');
    expect(did, PageDid.itemIn);
  });

  test('Given the caret in an item under another, '
      'when Shift+Tab is pressed, '
      'then it comes back beside it.', () {
    final typing = typingIn('- one\n  - two¦');

    final did = typing.tab(back: true);

    expect(written(typing), '- one\n- two¦');
    expect(did, PageDid.itemOut);
  });

  test("Given the caret in a list's first item, "
      'when Tab is pressed, '
      'then nothing changes.', () {
    final typing = typingIn('- one¦\n- two');

    final did = typing.tab();

    expect(written(typing), '- one¦\n- two');
    expect(did, null);
  });

  test("Given the caret at an item's start, "
      'when Backspace is pressed, '
      'then its mark goes, and its words are a paragraph.', () {
    final typing = typingIn('- one\n- ¦two');

    final did = typing.erase();

    expect(written(typing), '- one\n\n¦two');
    expect(did, PageDid.itemGone);
  });

  test(
    "Given the caret at a paragraph's start, a bold word ending the one over it, "
    'when Backspace is pressed, '
    'then the two are one, the marks kept.',
    () {
      final typing = typingIn('one **two**\n\n¦three');

      typing.erase();

      expect(written(typing), 'one **two¦**three');
    },
  );

  test("Given the caret at a paragraph's end, "
      'when Delete is pressed, '
      "then the next one's words join it, and the caret stays.", () {
    final typing = typingIn('one¦\n\ntwo');

    typing.erase(forward: true);

    expect(written(typing), 'one¦two');
  });

  test("Given the caret at a heading's start, "
      'when Backspace is pressed, '
      'then its mark goes, and its words stay.', () {
    final typing = typingIn('one\n\n## ¦Head');

    typing.erase();

    expect(written(typing), 'one\n\n¦Head');
  });

  test('Given the caret under a line across, '
      'when Backspace is pressed, '
      'then the line goes.', () {
    final typing = typingIn('one\n\n---\n\n¦two');

    typing.erase();

    expect(written(typing), 'one\n\n¦two');
  });

  test('Given the caret under a table, '
      'when Backspace is pressed, '
      'then it moves into the last cell, and nothing goes.', () {
    final typing = typingIn('| a | b |\n| --- | --- |\n| c | d |\n\n¦two');

    typing.erase();

    expect(written(typing), '| a | b |\n| --- | --- |\n| c | d¦ |\n\ntwo');
  });

  test('Given the caret under a code block, '
      'when Backspace is pressed, '
      "then it moves to the block's end, and nothing goes.", () {
    final typing = typingIn('```\none\n```\n\n¦two');

    typing.erase();

    expect(written(typing), '```\none¦\n```\n\ntwo');
  });

  test('Given the caret in a line of code with room before it, '
      'when Enter is pressed, '
      'then the next line stands as deep.', () {
    final typing = typingIn('```\n  one¦\n```');

    typing.enter();

    expect(written(typing), '```\n  one\n  ¦\n```');
  });

  test('Given the caret in a line of code, '
      'when Tab is pressed, '
      'then two spaces come.', () {
    final typing = typingIn('```\n¦one\n```');

    typing.tab();

    expect(written(typing), '```\n  ¦one\n```');
  });

  test('Given the caret in a line of code with room before it, '
      'when Shift+Tab is pressed, '
      'then two of its spaces go.', () {
    final typing = typingIn('```\n    one¦\n```');

    typing.tab(back: true);

    expect(written(typing), '```\n  one¦\n```');
  });

  test(
    "Given the caret after a line's second backquote, "
    'when a third is typed, '
    "then a code block starts, closed at once, and what's under it stays.",
    () {
      final typing = typingIn('``¦\n\ntwo');

      final did = typing.type('`');

      expect(written(typing), '```\n¦\n```\n\ntwo');
      expect(did, PageDid.code);
    },
  );

  test("Given the caret in a table's cell, "
      'when Enter is pressed, '
      'then it goes to the end of the cell under it.', () {
    final typing = typingIn('| a¦ | b |\n| --- | --- |\n| c | d |');

    final did = typing.enter();

    expect(written(typing), '| a | b |\n| --- | --- |\n| c¦ | d |');
    expect(did, null);
  });

  test("Given the caret in a table's last row, "
      'when Enter is pressed, '
      'then a row comes under it.', () {
    final typing = typingIn('| a | b |\n| --- | --- |\n| c | d¦ |');

    final did = typing.enter();

    expect(written(typing), '| a | b |\n| --- | --- |\n| c | d |\n|  | ¦ |');
    expect(did, PageDid.rowAdded);
  });

  test("Given the caret in a table's cell, "
      'when Tab is pressed, '
      "then the next cell's words are selected.", () {
    final typing = typingIn('| a¦ | b |\n| --- | --- |\n| c | d |');

    typing.tab();

    expect(written(typing), '| a | ¦b¦ |\n| --- | --- |\n| c | d |');
  });

  test("Given the caret in a table's last cell, "
      'when Tab is pressed, '
      'then a row comes under it, the caret in its first cell.', () {
    final typing = typingIn('| a | b |\n| --- | --- |\n| c | d¦ |');

    final did = typing.tab();

    expect(written(typing), '| a | b |\n| --- | --- |\n| c | d |\n| ¦ |  |');
    expect(did, PageDid.rowAdded);
  });

  test("Given the caret in a table's cell, "
      'when two lines are pasted, '
      'then they go in on one.', () {
    final typing = typingIn('| a¦ | b |\n| --- | --- |');

    typing.type('x\ny');

    expect(written(typing), '| ax y¦ | b |\n| --- | --- |');
  });

  test("Given the caret in a quote's words, "
      'when Enter is pressed and a letter typed, '
      'then the quote goes on.', () {
    final typing = typingIn('> one¦\n\ntwo');

    typing.enter();
    typeIn(typing, 'x');

    expect(written(typing), '> one\n>\n> x¦\n\ntwo');
  });

  test("Given a task that isn't done, the caret in the next paragraph, "
      'when its box is clicked, '
      "then it's done, and the caret stays.", () {
    final typing = typingIn('- [ ] one\n\ntwo¦');

    final did = typing.tick(typing.rows.first);

    expect(written(typing), '- [x] one\n\ntwo¦');
    expect(did, PageDid.ticked);
  });

  test("Given a task that's done, "
      'when its box is clicked, '
      "then it's to do again.", () {
    final typing = typingIn('- [x] one¦');

    final did = typing.tick(typing.rows.first);

    expect(written(typing), '- [ ] one¦');
    expect(did, PageDid.notTicked);
  });

  test('Given a sign of two code units before the caret, '
      'when Backspace is pressed, '
      'then all of it goes.', () {
    final typing = typingIn('one 🌊¦');

    typing.erase();

    expect(written(typing), 'one ¦');
  });

  test(
    'Given words under a table whose last row leaves out its last two cells, the caret at their start, '
    'when Backspace is pressed and a word typed, '
    'then the word stands in the last cell.',
    () {
      final typing = typingIn(
        '| a | b | c |\n| --- | --- | --- |\n| x |\n\n¦after',
      );

      typing.erase();
      typeIn(typing, 'six');

      expect(
        written(typing),
        '| a | b | c |\n| --- | --- | --- |\n| x |  | six¦ |\n\nafter',
      );
    },
  );

  test(
    "Given a row that leaves out its last two cells, the caret in the one it has, "
    'when Tab is pressed twice and a word typed, '
    'then the row has all three cells, the word in the last.',
    () {
      final typing = typingIn(
        '| a | b | c |\n| --- | --- | --- |\n| x¦ |\n\nafter',
      );

      typing
        ..tab()
        ..tab();
      typeIn(typing, 'one');

      expect(
        written(typing),
        '| a | b | c |\n| --- | --- | --- |\n| x |  | one¦ |\n\nafter',
      );
    },
  );

  test('Given a row that leaves out its last cells and ends with no bar, '
      'when Tab is pressed and a bar typed, '
      'then the second cell is written, the bar in it.', () {
    final typing = typingIn('| a | b | c |\n| --- | --- | --- |\n| x¦');

    typing.tab();
    typeIn(typing, '|');

    expect(written(typing), '| a | b | c |\n| --- | --- | --- |\n| x | \\|¦ |');
  });

  test('Given a row that leaves out its last two cells, '
      'when Tab goes through them and into the next row, '
      'then the file stays as it is.', () {
    const table = '| a | b | c |\n| --- | --- | --- |\n| x |\n| y | z | w |';
    final typing = typingIn(table.replaceFirst('x', 'x¦'));

    typing
      ..tab()
      ..tab()
      ..tab();

    expect(written(typing), table.replaceFirst('y', '¦y¦'));
  });

  test("Given code by its depth on an item's own line, the caret at its end, "
      'when Enter is pressed and a word typed, '
      'then the word is a line of the same code.', () {
    final typing = typingIn('-     one¦');

    typing.enter();
    typeIn(typing, 'two');

    expect(written(typing), '-     one\n      two¦');
    expect(
      [for (final row in typing.rows) (row.kind, row.fields.single.text)],
      [(TypedKind.code, 'one'), (TypedKind.code, 'two')],
    );
  });

  test("Given a line of code between fences that starts with a quote's mark, "
      'when Enter is pressed at its end, '
      'then the next line starts with none.', () {
    final typing = typingIn('```\n> one¦\n```');

    typing.enter();

    expect(written(typing), '```\n> one\n¦\n```');
  });

  test("Given a quote on an item's own line, the caret at its end, "
      'when Enter is pressed and a letter typed, '
      'then the quote goes on in the item.', () {
    final typing = typingIn('- > one¦');

    typing.enter();
    typeIn(typing, 'x');

    expect(shown(typing), 'one\nx');
    expect(typing.rows.last.within.map((holder) => holder.runtimeType), [
      MarkdownItem,
      MarkdownQuote,
    ]);
  });

  test(
    'Given two sections that read the same, a table in each, and an unrelated one, '
    'when that one is typed in and then Tab pressed in the last cell of the first table, '
    'then a row comes under it, and none in the other.',
    () {
      const notes = '# Notes\n\n| a |\n| --- |\n| b |\n\n';
      final typing = typingIn('$notes$notes# Other\n\none¦');

      typing
        ..type('s')
        ..moveTo(PagePlace.written(notes.indexOf('b |') + 1))
        ..tab();

      expect(
        written(typing),
        '${notes.replaceFirst('| b |', '| b |\n| ¦ |')}$notes# Other\n\nones',
      );
    },
  );

  test(
    'Given a code block that names its language and more, the caret in it, '
    'when it is coloured as another, '
    'then its fence names that one, the rest as it was, and the caret stays.',
    () {
      final typing = typingIn('```dart title="One"\none¦\n```');

      typing.colourAs(typing.rows.first, 'yaml');

      expect(written(typing), '```yaml title="One"\none¦\n```');
    },
  );

  test('Given a code block with no language in an item of a list, '
      'when it is coloured as one, '
      'then its fence names it.', () {
    final typing = typingIn('¦one\n\n- ```\n  two\n  ```');

    typing.colourAs(typing.rows.last, 'dart');

    expect(written(typing), '¦one\n\n- ```dart\n  two\n  ```');
  });

  test('Given a code block by its depth alone, '
      'when it is coloured as a language, '
      'then the file stays as it is.', () {
    final typing = typingIn('¦one\n\n    two');

    typing.colourAs(typing.rows.last, 'dart');

    expect(written(typing), '¦one\n\n    two');
  });

  test(
    "Given what's selected from a paragraph's end to the end of the one under it, "
    'when Backspace is pressed, '
    'then the first is as it was, and the other is gone.',
    () {
      final typing = typingIn('one¦\n\ntwo¦\n\nthree');

      typing.erase();

      expect(written(typing), 'one¦\n\nthree');
    },
  );

  test('Given a page of a few blocks, '
      'when letters are typed and taken out and Enter pressed all over it, '
      'then your changes stay those that its whole text makes.', () {
    final typing = typingIn('¦$_blocks');
    var whole = typing.edits;

    final wrong = _typesAllOver(typing, () {
      whole = whole.typed(typing.value.text);
      return listEquals(typing.edits.changes, whole.changes);
    });

    expect(wrong, isNull);
  });

  test('Given a page of a few blocks, '
      'when letters are typed and taken out and Enter pressed all over it, '
      'then each of its rows has a name of its own.', () {
    final typing = typingIn('¦$_blocks');

    final wrong = _typesAllOver(
      typing,
      () => typing.names.toSet().length == typing.rows.length,
    );

    expect(wrong, isNull);
  });

  test('Given a page with a word of yours in its second paragraph, '
      'when another version comes with a paragraph over the first, '
      'then your changes are those it came with.', () {
    final typing = typingIn('One.\n\nTwo¦.')..type(' more');

    typing.edits = MarkdownEdits.of(
      2,
      'Zero.\n\nOne.\n\nTwo.',
    ).typed('Zero.\n\nOne.\n\nTwo more.');

    expect(typing.edits.text, 'Zero.\n\nOne.\n\nTwo more.');
    expect(typing.edits.count, 1);
  });
}
