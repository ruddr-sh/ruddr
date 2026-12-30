import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_edits.dart';

import '../support/page_typing.dart';

// The marks of a Markdown page you type in never show (docs.md, *You type into the
// page*; type-try/p1 A; A757): what you see decides what a letter typed or taken
// out at a mark's edge does, and the file gets the marks that make it so.

void main() {
  test("Given the caret before a bold word's closing marks, "
      'when letters are typed, '
      "then they're bold, inside its marks.", () {
    final typing = typingIn('a **bold¦** c');

    typeIn(typing, 'er');

    expect(written(typing), 'a **bolder¦** c');
  });

  test(
    'Given the caret past the marks that close a bold word, as you typed them, '
    'when letters are typed, '
    "then they're plain.",
    () {
      final typing = typingIn('a **bold**¦ c');

      typeIn(typing, 'er');

      expect(written(typing), 'a **bold**er¦ c');
    },
  );

  test("Given the caret at a bold word's end, "
      'when a space is typed, '
      'then it stands outside the marks.', () {
    final typing = typingIn('a **bold¦** c');

    typeIn(typing, ' ');

    expect(written(typing), 'a **bold** ¦ c');
  });

  test("Given the caret at a bold word's end, "
      'when a space and two more words are typed, '
      'then they go on bold, inside its marks.', () {
    final typing = typingIn('a **bold¦**');

    typeIn(typing, ' one two');

    expect(written(typing), 'a **bold one two¦**');
  });

  test('Given the caret before a bold word, '
      'when a letter is typed, '
      'then it goes with the letter before it, plain.', () {
    final typing = typingIn('a ¦**bold** c');

    typeIn(typing, 'x');

    expect(written(typing), 'a x¦**bold** c');
  });

  test('Given the caret before the bold word a paragraph starts with, '
      'when a letter is typed, '
      "then it's bold.", () {
    final typing = typingIn('**¦bold** c');

    typeIn(typing, 'x');

    expect(written(typing), '**x¦bold** c');
  });

  test('Given the caret at the end of code, '
      'when a letter is typed, '
      "then it's code.", () {
    final typing = typingIn('a `code¦` c');

    typeIn(typing, 's');

    expect(written(typing), 'a `codes¦` c');
  });

  test('Given the caret at the end of code, '
      'when a space and a word are typed, '
      'then they leave the code.', () {
    final typing = typingIn('a `code¦`');

    typeIn(typing, ' then');

    expect(written(typing), 'a `code` then¦');
  });

  test("Given the caret at a link's end, "
      'when a letter is typed, '
      "then it's the link's.", () {
    final typing = typingIn('a [link¦](https://example.com) c');

    typeIn(typing, 's');

    expect(written(typing), 'a [links¦](https://example.com) c');
  });

  test("Given the caret at a link's end, "
      'when a space and a word are typed, '
      'then they leave the link.', () {
    final typing = typingIn('a [link¦](https://example.com)');

    typeIn(typing, ' then');

    expect(written(typing), 'a [link](https://example.com) then¦');
  });

  test(
    'Given the caret in a bold word, a full stop before its marks and a letter after them, '
    'when a letter is typed, '
    'then the page shows it there, plain or not.',
    () {
      final typing = typingIn('a **word.¦**x');

      typeIn(typing, 'y');

      expect(shown(typing), 'a word.yx');
    },
  );

  test('Given a paragraph, '
      'when a word is typed between two pairs of asterisks, '
      'then it turns bold as its last mark is typed.', () {
    final typing = typingIn('say ¦');

    typeIn(typing, '**now**');

    expect(written(typing), 'say **now**¦');
    expect(shown(typing), 'say now');
  });

  test('Given a paragraph, '
      'when a word is typed between two pairs of asterisks, then another, '
      'then the second is plain.', () {
    final typing = typingIn('say ¦ more');

    typeIn(typing, '**now** then');

    expect(written(typing), 'say **now** then¦ more');
  });

  test("Given the caret at a bold word's end, "
      'when Backspace is pressed, '
      'then the letter you see before it goes, and its marks stay.', () {
    final typing = typingIn('a **bold¦** c');

    typing.erase();

    expect(written(typing), 'a **bol¦** c');
  });

  test("Given the caret at a bold word's end, "
      'when Backspace is pressed as many times as it has letters, '
      'then its marks go with the last of them.', () {
    final typing = typingIn('a **bold¦** c');

    eraseIn(typing, 4);

    expect(written(typing), 'a ¦ c');
  });

  test('Given the caret past the space after a bold word, '
      'when Backspace is pressed twice, '
      "then the space goes, then the word's last letter.", () {
    final typing = typingIn('a **bold** ¦c');

    eraseIn(typing, 2);

    expect(written(typing), 'a **bol¦**c');
  });

  test("Given the caret at a struck word's end, "
      'when Backspace is pressed as many times as it has letters, '
      'then its marks go with the last of them.', () {
    final typing = typingIn('a ~~marks¦~~, b');

    eraseIn(typing, 5);

    expect(written(typing), 'a ¦, b');
  });

  test('Given the caret after the one letter of some code, '
      'when Backspace is pressed, '
      'then its backquotes go with it.', () {
    final typing = typingIn('a `x¦` b');

    typing.erase();

    expect(written(typing), 'a ¦ b');
  });

  test('Given the caret after the one letter of a link, '
      'when Backspace is pressed, '
      'then its address goes with it.', () {
    final typing = typingIn('a [x¦](https://example.com) b');

    typing.erase();

    expect(written(typing), 'a ¦ b');
  });

  test(
    'Given the caret after the one letter of the first of two links that touch, '
    'when Backspace is pressed, '
    'then the other stays.',
    () {
      final typing = typingIn(
        'a [x¦](https://example.com)[z](https://example.org) b',
      );

      typing.erase();

      expect(written(typing), 'a ¦[z](https://example.org) b');
    },
  );

  test('Given the caret after the one letter of a bold and italic word, '
      'when Backspace is pressed, '
      'then all its marks go with it.', () {
    final typing = typingIn('a ***x¦*** b');

    typing.erase();

    expect(written(typing), 'a ¦ b');
  });

  test('Given a letter between a bold one and an italic one, '
      "when it's taken out, "
      'then the two show side by side, with no mark.', () {
    final typing = typingIn('**a**x¦*b*');

    typing.erase();

    expect(shown(typing), 'ab');
  });

  test("Given two bold words, the caret after the first one's one letter, "
      'when Backspace is pressed, '
      'then the space left before the second stands outside its marks.', () {
    final typing = typingIn('**a¦ b**');

    typing.erase();

    expect(written(typing), '¦ **b**');
  });

  test("Given two bold words, the caret after the second one's one letter, "
      'when Backspace is pressed, '
      'then the space left after the first stands outside its marks.', () {
    final typing = typingIn('**a b¦**');

    typing.erase();

    expect(written(typing), '**a** ¦');
  });

  test('Given a bold word selected with its marks, '
      'when Backspace is pressed, '
      'then all of it goes.', () {
    final typing = typingIn('a ¦**bold¦** c');

    typing.erase();

    expect(written(typing), 'a ¦ c');
  });

  test('Given the first half of a bold word selected, '
      'when Backspace is pressed, '
      'then the rest stays bold.', () {
    final typing = typingIn('a **¦bo¦ld** c');

    typing.erase();

    expect(written(typing), 'a ¦**ld** c');
  });

  test('Given a selection from inside a bold word to past it, '
      'when Backspace is pressed, '
      "then what's left of the word stays bold.", () {
    final typing = typingIn('a **bo¦ld** c¦ d');

    typing.erase();

    expect(written(typing), 'a **bo¦** d');
  });

  test(
    'Given a selection from inside a bold word to inside an italic one of the next paragraph, '
    'when Backspace is pressed, '
    "then the two paragraphs are one, each word's rest as it was.",
    () {
      final typing = typingIn('one **bo¦ld**\n\ntwo *wo¦rd* on');

      typing.erase();

      expect(written(typing), 'one **bo¦***rd* on');
      expect(shown(typing), 'one bord on');
    },
  );

  test('Given a bold word selected, '
      'when another is typed over it, '
      "then it's bold too.", () {
    final typing = typingIn('a **¦bold¦** c');

    typing.type('new');

    expect(written(typing), 'a **new¦** c');
  });

  test('Given a word selected, '
      'when Ctrl+B is pressed, '
      "then it's bold, and still selected.", () {
    final typing = typingIn('one ¦two¦\n\nthree');

    final did = typing.mark(bold: true);

    expect(written(typing), 'one **¦two¦**\n\nthree');
    expect(did, PageDid.bold);
  });

  test('Given a bold word selected, '
      'when Ctrl+B is pressed, '
      "then it's plain.", () {
    final typing = typingIn('one **¦two¦**\n\nthree');

    final did = typing.mark(bold: true);

    expect(written(typing), 'one ¦two¦\n\nthree');
    expect(did, PageDid.notBold);
  });

  test('Given a bold word selected, '
      'when Ctrl+I is pressed, '
      "then it's bold and italic.", () {
    final typing = typingIn('one **¦two¦**\n\nthree');

    final did = typing.mark(bold: false);

    expect(written(typing), 'one ***¦two¦***\n\nthree');
    expect(did, PageDid.italic);
  });

  test('Given a bold and italic word selected, '
      'when Ctrl+I is pressed, '
      "then it's bold alone.", () {
    final typing = typingIn('one ***¦two¦***\n\nthree');

    final did = typing.mark(bold: false);

    expect(written(typing), 'one **¦two¦**\n\nthree');
    expect(did, PageDid.notItalic);
  });

  test('Given the second of two bold words selected, '
      'when Ctrl+B is pressed, '
      'then the first stays bold alone.', () {
    final typing = typingIn('**my ¦words¦** on');

    typing.mark(bold: true);

    expect(written(typing), '**my** ¦words¦ on');
  });

  test('Given a selection across two paragraphs, '
      'when Ctrl+B is pressed, '
      'then each has its part of it bold.', () {
    final typing = typingIn('on¦e\n\ntwo¦');

    typing.mark(bold: true);

    expect(written(typing), 'on**¦e**\n\n**two¦**');
  });

  test('Given nothing selected, '
      'when Ctrl+B is pressed and two words typed, '
      "then they're bold.", () {
    final typing = typingIn('a ¦ b');

    typing.mark(bold: true);
    typeIn(typing, 'new one');

    expect(written(typing), 'a **new one¦** b');
  });

  test('Given a bold word just typed after Ctrl+B, '
      'when Ctrl+B is pressed again and another typed, '
      'then that one is plain.', () {
    final typing = typingIn('a ¦ b');

    typing.mark(bold: true);
    typeIn(typing, 'new');
    typing.mark(bold: true);
    typeIn(typing, ' and');

    expect(written(typing), 'a **new** and¦ b');
  });

  test('Given the caret inside a bold word, '
      'when Enter is pressed, '
      'then each half is bold in a paragraph of its own.', () {
    final typing = typingIn('**wo¦rd** on');

    typing.enter();

    expect(written(typing), '**wo**\n\n**¦rd** on');
  });

  test("Given the caret at a bold word's end, "
      'when Enter is pressed and a letter typed, '
      'then that one is plain, in a paragraph of its own.', () {
    final typing = typingIn('a **word¦**');

    typing.enter();
    typeIn(typing, 'x');

    expect(written(typing), 'a **word**\n\nx¦');
  });

  test("Given the caret at the end of an item's bold word, "
      'when Enter is pressed, '
      'then the next item starts plain.', () {
    final typing = typingIn('- a **word¦**\n- b');

    typing.enter();

    expect(written(typing), '- a **word**\n- ¦\n- b');
  });

  test("Given a table's cell that ends in a bold word, "
      'when a bar is typed in the word, '
      "then it's written after a backslash, inside the marks.", () {
    final typing = typingIn('| a | b |\n| --- | --- |\n| c **d¦** | e |');

    typeIn(typing, '|e');

    expect(written(typing), '| a | b |\n| --- | --- |\n| c **d\\|e¦** | e |');
  });

  test("Given a table's cell that ends in a bold word with a bar in it, "
      'when Backspace is pressed as many times as the word has letters, '
      'then its marks go with the last of them.', () {
    final typing = typingIn('| a | b |\n| --- | --- |\n| c **d\\|e¦** | e |');

    eraseIn(typing, 3);

    expect(written(typing), '| a | b |\n| --- | --- |\n| c ¦ | e |');
  });

  test(
    "Given an accent on its way after a space at a bold word's end, the keyboard spelling it in two goes, "
    "when its letter takes the accent's place, "
    "then it's bold.",
    () {
      final typing = typingIn('a **bold¦**');

      typeIn(typing, ' ');
      typing.type('´');
      typing.retype(7, 8, 'á');

      expect(written(typing), 'a **bold á¦**');
    },
  );

  test('Given a picture drawn as its name among words, the caret after it, '
      'when Backspace is pressed, '
      "then all that's written of it goes.", () {
    final typing = typingIn('See ![](tide.png)¦ now');

    typing.erase();

    expect(written(typing), 'See ¦ now');
  });

  test('Given half a bold word selected, '
      "when it's copied, "
      "then the copy has the marks of what's selected.", () {
    final typing = typingIn('a **bo¦ld¦** c');

    final copied = typing.copied;

    expect(copied, '**ld**');
  });

  test(
    'Given a selection from inside a bold word to inside the next paragraph, '
    "when it's copied, "
    "then the copy has both ends' marks whole, and all between as the file has it.",
    () {
      final typing = typingIn('a **bo¦ld** c\n\ntwo *wo¦rd* on');

      final copied = typing.copied;

      expect(copied, '**ld** c\n\ntwo *wo*');
    },
  );
}
