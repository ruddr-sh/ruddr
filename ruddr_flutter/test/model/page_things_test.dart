import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page_text.dart' show PagePlace;
import 'package:ruddr_flutter/src/model/page_typing.dart';

import '../support/page_typing.dart';

// A picture and a Mermaid drawing in a Markdown page you type in, each one thing to
// the caret, and the lines the file writes it on, which you open to type in them
// (docs.md, *You type into the page*; A760).

/// Opens the lines of the first picture or drawing of [typing]'s page.
void _open(PageTyping typing) {
  final at = typing.rows.indexWhere(
    (row) => typing.page.thingsOf(row).isNotEmpty,
  );
  typing.open(at, typing.page.thingsOf(typing.rows[at]).first);
}

void main() {
  test('Given a picture alone between two paragraphs, selected whole, '
      'when Backspace is pressed, '
      'then it goes, and the caret stands on a line between the two.', () {
    final typing = typingIn('one\n\n¦![dial](dial.png)¦\n\ntwo');

    typing.erase();

    expect(written(typing), 'one\n\n¦\n\ntwo');
    expect(shown(typing), 'one\n\ntwo');
  });

  test('Given a Mermaid drawing between two paragraphs, selected whole, '
      'when Delete is pressed, '
      'then it goes, its fences too.', () {
    final typing = typingIn(
      'one\n\n¦```mermaid\nflowchart LR\n  disk --> copy\n```¦\n\ntwo',
      draws: (_) => true,
    );

    typing.erase(forward: true);

    expect(written(typing), 'one\n\n¦\n\ntwo');
  });

  test("Given a list's item that is a picture, selected whole, "
      'when Backspace is pressed, '
      'then its item stays, with nothing in it.', () {
    final typing = typingIn('- one\n- ¦![dial](dial.png)¦\n- two');

    typing.erase();

    expect(written(typing), '- one\n- ¦\n- two');
  });

  test('Given a picture alone between two paragraphs, selected whole, '
      'when a letter is typed, '
      'then it stands in the place of the picture.', () {
    final typing = typingIn('one\n\n¦![dial](dial.png)¦\n\ntwo');

    typing.type('x');

    expect(written(typing), 'one\n\nx¦\n\ntwo');
  });

  test('Given a picture alone between two paragraphs, selected whole, '
      'when Enter is pressed, '
      'then a line comes under it for what you type next.', () {
    final typing = typingIn('one\n\n¦![dial](dial.png)¦\n\ntwo');

    typing.enter();

    expect(written(typing), 'one\n\n![dial](dial.png)\n\n¦\n\ntwo');
  });

  test('Given a Mermaid drawing, selected whole, '
      "when it's copied, "
      'then the copy is its lines, as the file has them.', () {
    const drawing = '```mermaid\nflowchart LR\n  disk --> copy\n```';
    final typing = typingIn('one\n\n¦$drawing¦\n\ntwo', draws: (_) => true);

    final copied = typing.copied;

    expect(copied, drawing);
  });

  group('Given a picture among the words of a paragraph,', () {
    test('when Backspace is pressed right after it, '
        'then it goes whole, as a letter does.', () {
      final typing = typingIn('The gauge ![dial](dial.png)¦ reads.');

      typing.erase();

      expect(written(typing), 'The gauge ¦ reads.');
    });

    test('when Delete is pressed right before it, '
        'then it goes whole, as a letter does.', () {
      final typing = typingIn('The gauge ¦![dial](dial.png) reads.');

      typing.erase(forward: true);

      expect(written(typing), 'The gauge ¦ reads.');
    });
  });

  group('Given a picture alone between two paragraphs,', () {
    test('when Backspace is pressed at the start of the one under it, '
        "then it's selected whole, and nothing goes.", () {
      final typing = typingIn('one\n\n![dial](dial.png)\n\n¦two');

      typing.erase();

      expect(written(typing), 'one\n\n¦![dial](dial.png)¦\n\ntwo');
    });

    test('when Delete is pressed at the end of the one over it, '
        "then it's selected whole, and nothing goes.", () {
      final typing = typingIn('one¦\n\n![dial](dial.png)\n\ntwo');

      typing.erase(forward: true);

      expect(written(typing), 'one\n\n¦![dial](dial.png)¦\n\ntwo');
    });
  });

  group('Given two pictures one under the other between two paragraphs,', () {
    const before = 'one\n\n';
    const after = '\n\ntwo';
    const tide = '![tide](tide.png)';
    const dial = '![dial](dial.png)';

    test('when → is pressed with the first selected, '
        'then the second is, whole.', () {
      final typing = typingIn('$before¦$tide¦\n\n$dial$after');

      typing.moveTo(typing.beside(back: false));

      expect(written(typing), '$before$tide\n\n¦$dial¦$after');
    });

    test('when ← is pressed with the second selected, '
        'then the first is, whole.', () {
      final typing = typingIn('$before$tide\n\n¦$dial¦$after');

      typing.moveTo(typing.beside(back: true));

      expect(written(typing), '$before¦$tide¦\n\n$dial$after');
    });

    test('when → is pressed at the end of the words over them, '
        'then it goes past the first alone, and the second is selected.', () {
      final typing = typingIn('one¦\n\n$tide\n\n$dial$after');

      typing.moveTo(typing.beside(back: false));

      expect(written(typing), '$before$tide\n\n¦$dial¦$after');
    });

    test('when ← is pressed at the start of the words under them, '
        'then it goes past the second alone, and the first is selected.', () {
      final typing = typingIn('$before$tide\n\n$dial\n\n¦two');

      typing.moveTo(typing.beside(back: true));

      expect(written(typing), '$before¦$tide¦\n\n$dial$after');
    });

    test('when Shift+→ is pressed twice at the end of the words over them, '
        "then what's selected goes past the two, to the words under them.", () {
      final typing = typingIn('one¦\n\n$tide\n\n$dial$after');

      typing.moveTo(typing.beside(back: false, extend: true), extend: true);
      typing.moveTo(typing.beside(back: false, extend: true), extend: true);

      expect(written(typing), 'one¦\n\n$tide\n\n$dial\n\n¦two');
    });

    test(
      "when Shift+→ is pressed at the end of the words over them, and Shift+←, "
      'then nothing is selected, the caret where it was.',
      () {
        final typing = typingIn('one¦\n\n$tide\n\n$dial$after');

        typing.moveTo(typing.beside(back: false, extend: true), extend: true);
        typing.moveTo(typing.beside(back: true, extend: true), extend: true);

        expect(written(typing), 'one¦\n\n$tide\n\n$dial$after');
      },
    );
  });

  test("Given a page's last block a picture, the caret in the words over it, "
      'when → is pressed at their end, '
      'then the picture is selected whole.', () {
    final typing = typingIn('one¦\n\n![dial](dial.png)');

    typing.moveTo(typing.beside(back: false));

    expect(written(typing), 'one\n\n¦![dial](dial.png)¦');
  });

  test('Given a picture alone between two paragraphs, '
      'when a word is erased back from the start of the one under it, '
      "then it's selected whole, and nothing goes.", () {
    final typing = typingIn('one\n\n![dial](dial.png)\n\n¦two');

    typing.eraseTo(typing.beside(back: true));

    expect(written(typing), 'one\n\n¦![dial](dial.png)¦\n\ntwo');
  });

  test('Given a line begun under a picture, with nothing in it, '
      'when Backspace is pressed, '
      'then that line goes, and the picture is selected whole.', () {
    final typing = typingIn('one\n\n¦![dial](dial.png)¦\n\ntwo');
    typing.enter();

    typing.erase();

    expect(written(typing), 'one\n\n¦![dial](dial.png)¦\n\ntwo');
  });

  test('Given a line begun over a picture, with nothing in it, '
      'when Delete is pressed, '
      'then that line goes, and the picture is selected whole.', () {
    final typing = typingIn('one¦\n\n![dial](dial.png)\n\ntwo');
    typing.enter();

    typing.erase(forward: true);

    expect(written(typing), 'one\n\n¦![dial](dial.png)¦\n\ntwo');
  });

  group('Given a picture among the words of the second of three paragraphs,', () {
    late PageTyping typing;

    setUp(() {
      typing = typingIn(
        '¦one\n\nThe **gauge** ![dial](dial.png) reads.\n\ntwo',
      );
    });

    test(
      'when its lines are opened, '
      'then its paragraph stands as the file has it, the caret before the picture.',
      () {
        _open(typing);

        expect(
          shown(typing),
          'one\nThe **gauge** ![dial](dial.png) reads.\ntwo',
        );
        expect(
          written(typing),
          'one\n\nThe **gauge** ¦![dial](dial.png) reads.\n\ntwo',
        );
      },
    );

    test('when its lines are opened and the caret goes to another paragraph, '
        "then its paragraph's marks are gone again.", () {
      _open(typing);
      typing.moveTo(const PagePlace.written(0));

      expect(shown(typing).split('\n')[1], startsWith('The gauge '));
    });

    test('when its lines are opened and the letters `**` typed there, '
        'then the file has them as they are.', () {
      _open(typing);
      typeIn(typing, '**');

      expect(
        written(typing),
        'one\n\nThe **gauge** **¦![dial](dial.png) reads.\n\ntwo',
      );
    });

    test('when its lines are opened and Backspace is pressed, '
        'then the one letter over the caret goes, no mark with it.', () {
      _open(typing);
      eraseIn(typing, 2);

      expect(
        written(typing),
        'one\n\nThe **gauge*¦![dial](dial.png) reads.\n\ntwo',
      );
    });

    test(
      'when its lines are opened and Escape is pressed, '
      "then the picture is selected whole, its paragraph's marks gone again.",
      () {
        _open(typing);
        typing.leave();

        expect(shown(typing).split('\n')[1], startsWith('The gauge '));
        expect(
          written(typing),
          'one\n\nThe **gauge** ¦![dial](dial.png)¦ reads.\n\ntwo',
        );
      },
    );
  });

  test(
    "Given a paragraph's lines opened for its picture, the caret in a link's address there, "
    'when Escape is pressed and a letter typed, '
    "then it goes on from the link's words.",
    () {
      const at = 'See [the map](';
      final typing = typingIn(
        '¦$at'
        'map.md) and ![dial](dial.png).',
      );
      _open(typing);
      typing.moveTo(const PagePlace.written(at.length + 'ma'.length));

      typing.leave();
      typing.type('s');

      expect(written(typing), 'See [the maps¦](map.md) and ![dial](dial.png).');
    },
  );

  group('Given a picture alone between two paragraphs, its lines opened,', () {
    late PageTyping typing;

    setUp(() {
      typing = typingIn('¦one\n\n![dial](dial.png)\n\ntwo');
      _open(typing);
    });

    test('when Enter is pressed at the end of its line, '
        'then the next of its lines has the caret, no blank one between.', () {
      typing.moveTo(const PagePlace.written('one\n\n![dial](dial.png)'.length));
      typing.enter();

      expect(written(typing), 'one\n\n![dial](dial.png)\n¦\n\ntwo');
      expect(shown(typing), 'one\n![dial](dial.png)\n\ntwo');
    });

    test('when all of its line is erased and Escape is pressed, '
        'then an empty line stands there, the caret on it.', () {
      final from = 'one\n\n'.length;
      typing.select(
        PagePlace.written(from),
        PagePlace.written(from + '![dial](dial.png)'.length),
      );
      typing.erase();
      typing.leave();

      expect(written(typing), 'one\n\n¦\n\ntwo');
      expect(shown(typing), 'one\n\ntwo');
    });

    test('when Backspace is pressed at the start of its line, '
        'then nothing goes.', () {
      typing.erase();

      expect(written(typing), 'one\n\n¦![dial](dial.png)\n\ntwo');
    });

    test('when a word is erased back from the start of its line, '
        'then nothing goes.', () {
      typing.eraseTo(typing.beside(back: true));

      expect(written(typing), 'one\n\n¦![dial](dial.png)\n\ntwo');
    });

    test('when the caret goes into its name and Edit is turned off, '
        'then the picture is drawn, selected whole.', () {
      typing.moveTo(const PagePlace.written('one\n\n![di'.length));
      typing.shut();

      expect(shown(typing), 'one\n\ntwo');
      expect(written(typing), 'one\n\n¦![dial](dial.png)¦\n\ntwo');
    });

    test(
      'when a letter is typed in its name, Escape is pressed and that letter undone, '
      'then its line is open again, the caret where it was typed.',
      () {
        typing.moveTo(const PagePlace.written('one\n\n![di'.length));
        final was = typing.value;
        typing.type('x');
        typing.leave();
        typing.value = was;

        expect(shown(typing), 'one\n![dial](dial.png)\ntwo');
        expect(written(typing), 'one\n\n![di¦al](dial.png)\n\ntwo');
      },
    );
  });

  test('Given a Mermaid drawing between two paragraphs, its lines opened, '
      'when Escape is pressed, '
      "then it's drawn again, and selected whole.", () {
    const drawing = '```mermaid\nflowchart LR\n  disk --> copy\n```';
    final typing = typingIn('¦one\n\n$drawing\n\ntwo', draws: (_) => true);
    _open(typing);

    typing.leave();

    expect(written(typing), 'one\n\n¦$drawing¦\n\ntwo');
    expect(typing.taken?.thing.to, 'one\n\n$drawing'.length);
  });

  test(
    "Given a Mermaid block that can't be drawn between two paragraphs, the caret in its lines, "
    'when Escape is pressed, '
    'then the caret goes on to the paragraph under it.',
    () {
      final typing = typingIn(
        'one\n\n```mermaid\nflowchart LR\n  disk -->¦\n```\n\ntwo',
        draws: (_) => false,
      );

      typing.leave();

      expect(
        written(typing),
        'one\n\n```mermaid\nflowchart LR\n  disk -->\n```\n\n¦two',
      );
    },
  );
}
