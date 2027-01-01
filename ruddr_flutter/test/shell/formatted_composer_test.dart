import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// A way a composer draws its characters.
enum Look { bold, italic, struck, code, underlined, marks }

/// A character drawn, and the style it is drawn in.
typedef Drawn = (String, TextStyle?);

/// Where [chars] are drawn in each look: each run of them drawn in it, as
/// the place in the text it starts at and its characters. A mark is drawn in
/// [muted], and is a mark only.
Map<Look, List<(int, String)>> looksOf(List<Drawn> chars, {Color? muted}) {
  bool drawsIn(Look look, Drawn char) {
    final style = char.$2;
    final mark = muted != null && style?.color == muted;
    final code = !mark && style?.fontFamily == Fonts.code;
    final decoration = style?.decoration ?? TextDecoration.none;
    return switch (look) {
      Look.marks => mark,
      Look.code => code,
      Look.bold => !mark && !code && style?.fontWeight == FontWeight.w600,
      Look.italic => !mark && !code && style?.fontStyle == FontStyle.italic,
      Look.struck => decoration.contains(TextDecoration.lineThrough),
      Look.underlined => decoration.contains(TextDecoration.underline),
    };
  }

  final looks = <Look, List<(int, String)>>{};
  for (final look in Look.values) {
    final runs = <(int, String)>[];
    var start = 0;
    while (start < chars.length) {
      if (!drawsIn(look, chars[start])) {
        start++;
        continue;
      }
      var end = start;
      while (end < chars.length && drawsIn(look, chars[end])) {
        end++;
      }
      runs.add((
        start,
        [for (final (char, _) in chars.sublist(start, end)) char].join(),
      ));
      start = end;
    }
    if (runs.isNotEmpty) looks[look] = runs;
  }
  return looks;
}

/// The characters [span] draws, each in its style under its parents'.
List<Drawn> charsOfSpan(InlineSpan span) {
  final chars = <Drawn>[];
  void visit(InlineSpan span, TextStyle? outer) {
    final style = outer?.merge(span.style) ?? span.style;
    if (span is! TextSpan) return;
    for (final char in (span.text ?? '').split('')) {
      chars.add((char, style));
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      visit(child, style);
    }
  }

  visit(span, null);
  return chars;
}

/// What the open chat's composer draws its text as.
InlineSpan composerSpan(WidgetTester tester) =>
    tester.state<EditableTextState>(composerField).renderEditable.text!;

/// Where the open chat's composer draws each look, its marks in its theme's
/// muted ink.
Map<Look, List<(int, String)>> composerDraws(WidgetTester tester) => looksOf(
  charsOfSpan(composerSpan(tester)),
  muted: Palette.of(tester.element(composerField)).ink4,
);

/// The characters the open chat's composer draws in a style other than its
/// field's own.
List<Drawn> composerStyled(WidgetTester tester) {
  final span = composerSpan(tester);
  return [
    for (final char in charsOfSpan(span))
      if (char.$2 != span.style) char,
  ];
}

void main() {
  testWidgets(
    'Given Search\'s chat open, '
    'when you write "Go with **B**, and keep `SearchBar.bottom` where it is." in its composer, '
    'then the composer draws "B" bold, "SearchBar.bottom" as code, and their marks muted.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        'Go with **B**, and keep `SearchBar.bottom` where it is.',
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(10, 'B')],
        Look.code: [(25, 'SearchBar.bottom')],
        Look.marks: [(8, '**'), (11, '**'), (24, '`'), (41, '`')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "Keep it *short* and _plain_." in its composer, '
    'then the composer draws "short" and "plain" in italics, and their marks muted.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(tester, 'Keep it *short* and _plain_.');
      await tester.pump();

      expect(composerDraws(tester), {
        Look.italic: [(9, 'short'), (21, 'plain')],
        Look.marks: [(8, '*'), (14, '*'), (20, '_'), (26, '_')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "Rename user_id and team_id, then _this_ one." in its composer, '
    'then the composer draws only "this" in italics, as snake_case\'s underscores are no marks, and only its marks muted.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        'Rename user_id and team_id, then _this_ one.',
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.italic: [(34, 'this')],
        Look.marks: [(33, '_'), (38, '_')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "Rename 𐐀_one and 𐐁_two, then 𝟙_000 and 𝟚_000." in its composer, '
    'then the composer draws it all plain, as underscores between letters or digits of two UTF-16 units are no marks either.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        'Rename 𐐀_one and 𐐁_two, then 𝟙_000 and 𝟚_000.',
      );
      await tester.pump();

      expect(composerStyled(tester), isEmpty);
    },
  );

  testWidgets('Given Search\'s chat open, '
      'when you write "Ship it ~~today~~ tomorrow." in its composer, '
      'then the composer strikes "today" through, and mutes its marks.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);

    await writeInComposer(tester, 'Ship it ~~today~~ tomorrow.');
    await tester.pump();

    expect(composerDraws(tester), {
      Look.struck: [(10, 'today')],
      Look.marks: [(8, '~~'), (15, '~~')],
    });
  });

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "See [the page](https://example.com/page) first." in its composer, '
    'then the composer underlines "the page" as a link, and mutes its brackets and address.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        'See [the page](https://example.com/page) first.',
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.underlined: [(5, 'the page')],
        Look.marks: [(4, '['), (13, '](https://example.com/page)')],
      });
    },
  );

  testWidgets('Given Search\'s chat open, '
      'when you write "Note ++this++ well." in its composer, '
      'then the composer draws it all plain, as underlining isn\'t Markdown.', (
    tester,
  ) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);

    await writeInComposer(tester, 'Note ++this++ well.');
    await tester.pump();

    expect(composerStyled(tester), isEmpty);
  });

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "Note ==this== well." in its composer, '
    'then the composer draws it all plain, as highlighting isn\'t Markdown.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(tester, 'Note ==this== well.');
      await tester.pump();

      expect(composerStyled(tester), isEmpty);
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "It grows as n^2^ does." in its composer, '
    'then the composer draws it all plain, as a superscript isn\'t Markdown.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(tester, 'It grows as n^2^ does.');
      await tester.pump();

      expect(composerStyled(tester), isEmpty);
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "H~2~O, then ~~old~~ new." in its composer, '
    'then the composer leaves "H~2~O" plain, as a subscript isn\'t Markdown, and strikes "old" through.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(tester, 'H~2~O, then ~~old~~ new.');
      await tester.pump();

      expect(composerDraws(tester), {
        Look.struck: [(14, 'old')],
        Look.marks: [(12, '~~'), (17, '~~')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write a fenced code block of "x = a**2 + b**2", then "Then **ship** it." after its fence, in its composer, '
    'then the composer leaves the block plain and draws "ship" bold, and only its marks muted.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        '```\nx = a**2 + b**2\n```\nThen **ship** it.',
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(31, 'ship')],
        Look.marks: [(29, '**'), (35, '**')],
      });
    },
  );

  testWidgets('Given Search\'s chat open, '
      'when you write an opening fence and "x = a**2 + b**2" under it, the block not yet closed, in its composer, '
      'then the composer draws it all plain.', (tester) async {
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    await showChat(tester, ChatState.search.id);

    await writeInComposer(tester, '```python\nx = a**2 + b**2');
    await tester.pump();

    expect(composerStyled(tester), isEmpty);
  });

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "Try **this**:" and a fenced code block of "x = a**2 + b**2" under it in its composer, '
    'then the composer draws "this" bold and leaves the block plain, and only its marks muted.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(tester, 'Try **this**:\n```\nx = a**2 + b**2\n```');
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(6, 'this')],
        Look.marks: [(4, '**'), (10, '**')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write a quote of a fenced code block of "x = a**2 + b**2", then "Then **ship** it." under the quote, in its composer, '
    'then the composer leaves the quoted block plain and draws "ship" bold, and only its marks muted.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        '> ```\n> x = a**2 + b**2\n> ```\nThen **ship** it.',
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(37, 'ship')],
        Look.marks: [(35, '**'), (41, '**')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write a block fenced by four backticks holding a line of three, then "Then **ship** it." after its fence, in its composer, '
    'then the composer leaves the whole block plain, as a shorter fence doesn\'t close it, and draws "ship" bold.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        '````\nx = a**2 + b**2\n```\ny = c**2 + d**2\n````\nThen **ship** it.',
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(53, 'ship')],
        Look.marks: [(51, '**'), (57, '**')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write a block fenced by tildes holding a line of three backticks, then "Then **ship** it." after its fence, in its composer, '
    'then the composer leaves the whole block plain, as the other mark\'s fence doesn\'t close it, and draws "ship" bold.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        '~~~\nx = a**2 + b**2\n```\ny = c**2 + d**2\n~~~\nThen **ship** it.',
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(51, 'ship')],
        Look.marks: [(49, '**'), (55, '**')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write a fenced block holding "``` not yet", then "Then **ship** it." after its fence, in its composer, '
    'then the composer leaves the whole block plain, as a fence with words after it doesn\'t close one, and draws "ship" bold.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(
        tester,
        '```\nx = a**2 + b**2\n``` not yet\ny = c**2 + d**2\n```\nThen **ship** it.',
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(59, 'ship')],
        Look.marks: [(57, '**'), (63, '**')],
      });
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you write "```a``` is inline." and "Then **ship** it." on the line under it in its composer, '
    'then the composer draws "ship" bold, as three backticks with more after them open no fence.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);

      await writeInComposer(tester, '```a``` is inline.\nThen **ship** it.');
      await tester.pump();

      expect(composerDraws(tester)[Look.bold], [(26, 'ship')]);
    },
  );

  testWidgets(
    'Given Search\'s chat open, '
    'when you send "    **literal stars**\\n" from its composer, '
    'then what is sent is the text as you typed it, its indent and line break kept.',
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await sendFromComposer(tester, '    **literal stars**\n');
      await deliver(tester);

      expect(backend.sent, [(ChatState.search.id, '    **literal stars**\n')]);
    },
  );

  testWidgets(
    'Given "**A *Bee* B" written in Search\'s composer, '
    'when the keyboard closes its bold with a selection running back over "Be", '
    'then the composer keeps the keyboard\'s value and draws every character of it.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await writeInComposer(tester, '**A *Bee* B');
      await tester.pump();

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '**A *Bee* B**',
          selection: TextSelection(baseOffset: 7, extentOffset: 5),
        ),
      );
      await tester.pump();

      expect(
        (
          tester.widget<EditableText>(composerField).controller.value,
          composerSpan(tester).toPlainText(),
        ),
        (
          const TextEditingValue(
            text: '**A *Bee* B**',
            selection: TextSelection(baseOffset: 7, extentOffset: 5),
          ),
          '**A *Bee* B**',
        ),
      );
    },
  );

  testWidgets(
    'Given "**A *Bee* B" written in Search\'s composer, '
    'when the keyboard closes its bold with a selection running back over "Be", '
    'then the composer draws "A Bee B" bold, "Bee" in italics too, and their marks muted.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await writeInComposer(tester, '**A *Bee* B');
      await tester.pump();

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '**A *Bee* B**',
          selection: TextSelection(baseOffset: 7, extentOffset: 5),
        ),
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(2, 'A '), (5, 'Bee'), (9, ' B')],
        Look.italic: [(5, 'Bee')],
        Look.marks: [(0, '**'), (4, '*'), (8, '*'), (11, '**')],
      });
    },
  );

  testWidgets(
    'Given "**Bee" written in Search\'s composer, '
    'when the keyboard closes its bold while composing "Bee", its caret inside it, '
    'then the composer keeps the keyboard\'s value and draws every character of it.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await writeInComposer(tester, '**Bee');
      await tester.pump();

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '**Bee**',
          selection: TextSelection.collapsed(offset: 4),
          composing: TextRange(start: 2, end: 5),
        ),
      );
      await tester.pump();

      expect(
        (
          tester.widget<EditableText>(composerField).controller.value,
          composerSpan(tester).toPlainText(),
        ),
        (
          const TextEditingValue(
            text: '**Bee**',
            selection: TextSelection.collapsed(offset: 4),
            composing: TextRange(start: 2, end: 5),
          ),
          '**Bee**',
        ),
      );
    },
  );

  testWidgets(
    'Given "**Bee" written in Search\'s composer, '
    'when the keyboard closes its bold while composing "Bee", its caret inside it, '
    'then the composer underlines "Bee", still bold, and mutes its marks.',
    (tester) async {
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await writeInComposer(tester, '**Bee');
      await tester.pump();

      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: '**Bee**',
          selection: TextSelection.collapsed(offset: 4),
          composing: TextRange(start: 2, end: 5),
        ),
      );
      await tester.pump();

      expect(composerDraws(tester), {
        Look.bold: [(2, 'Bee')],
        Look.underlined: [(2, 'Bee')],
        Look.marks: [(0, '**'), (5, '**')],
      });
    },
  );

  testWidgets(
    'Given "Go with **B**, and keep `SearchBar.bottom` where it is." written in Search\'s composer in the light theme, '
    'when the system turns dark, '
    'then the composer draws its marks in the dark theme\'s muted ink.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
      await showChat(tester, ChatState.search.id);
      await writeInComposer(
        tester,
        'Go with **B**, and keep `SearchBar.bottom` where it is.',
      );
      await tester.pump();

      setSystemBrightness(tester, Brightness.dark);
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        looksOf(
          charsOfSpan(composerSpan(tester)),
          muted: Palette.dark.ink4,
        )[Look.marks],
        [(8, '**'), (11, '**'), (24, '`'), (41, '`')],
      );
    },
  );
}
