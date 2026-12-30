import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_flutter/src/model/markdown_edits.dart';
import 'package:ruddr_flutter/src/model/page_work.dart' show PageWork;
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/shell/files_view.dart' show filesFindPause;
import 'package:ruddr_flutter/src/shell/find_through.dart' show Finding;
import 'package:ruddr_flutter/src/shell/page_blocks.dart' show PageBody;
import 'package:ruddr_flutter/src/shell/page_find.dart' show PageFindOver;
import 'package:ruddr_flutter/src/shell/page_reading.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/builds.dart' show buildsOf;
import '../support/page_field.dart';
import '../support/page_work.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/read_page.dart';
import '../support/type_in_page.dart';

// What a letter you type in a page asks of it: its own row, however long the page and
// whatever is on the others (docs.md, *You type into the page*, 29; A790).

const _main = 'html > body:nth-child(2) > main:nth-child(1)';

/// A note on the [n]th berth of [berthsTo], or on [words] of it.
LayerNote _noteOn(int n, {QuotedWords? words}) => LayerNote(
  id: 'n$n',
  path: '$_main > p:nth-child($n)',
  text: berth(n),
  words: words,
);

/// The same, whose berth's words are asked of it only to look it up: it's in [asked]
/// once for each time.
class _AskedNote extends LayerNote {
  _AskedNote(int n, this.asked)
    : super(id: 'n$n', path: '$_main > p:nth-child($n)', text: berth(n));

  final List<String> asked;

  @override
  String get text {
    asked.add(id);
    return super.text;
  }
}

/// What stands where the page told last that the note [id] does: all that its blocks
/// there say; null where it told of no place.
String? _under(WidgetTester tester, ReadPage page, String id) {
  final at = page.told.whereType<PagePlaces>().last.notes[id];
  if (at == null) return null;
  return [
    for (final body in find.byType(PageBody).evaluate())
      if (tester.getRect(find.byWidget(body.widget)).contains(at.center))
        [
          for (final words in (body.widget as PageBody).row.part.block.words)
            words.text,
        ].join(' '),
  ].join(' / ');
}

/// Whether the page told last that the note [id] stands round [words], of the block
/// that reads [block].
bool _isRound(
  WidgetTester tester,
  ReadPage page,
  String id, {
  required String block,
  required String words,
}) {
  final at = page.told.whereType<PagePlaces>().last.notes[id];
  final first = letterDrawn(tester, block, block.indexOf(words));
  final last = letterDrawn(
    tester,
    block,
    block.indexOf(words) + words.length - 1,
  );
  return at != null &&
      (at.left - first.left).abs() < 1 &&
      (at.right - last.right).abs() < 1 &&
      at.contains(first.center);
}

void main() {
  testWidgets('Given a page of twelve berths with a note on each, '
      'when a letter is typed in the fifth, '
      'then none of the other notes is looked up.', (tester) async {
    final asked = <String>[];
    final (:surface, told: _) = await readPage(tester, berthsTo(12));
    await editRead(tester, surface);
    await surface.layer(
      PageLayer(
        notes: [for (var n = 1; n <= 12; n++) _AskedNote(n, asked)],
        follows: true,
      ),
    );
    await caretInRead(tester, berth(5));
    asked.clear();

    await SystemKeyboard(tester).type('x');
    await letPageSettle(tester);

    expect(asked.toSet().difference({'n5'}), isEmpty);
    expect(readBlock('${berth(5)}x'), findsOneWidget);
  });

  testWidgets(
    'Given a page of 5,000 lines that you type in, '
    'when a letter is typed in its first paragraph, '
    'then that paragraph alone is built, and every other row is the one it was.',
    (tester) async {
      final (:surface, told: _) = await readPage(tester, berthsTo(2500));
      await editRead(tester, surface);
      await caretInRead(tester, berth(1));
      final before = [...surface.rows];

      final built = await buildsOf<PageBody>(() async {
        await SystemKeyboard(tester).type('x');
        await letPageSettle(tester);
      });

      final others = [
        for (final (at, row) in surface.rows.indexed)
          if (!identical(row, before[at])) at,
      ];
      expect((built: built, others: others.join(' ')), (built: 1, others: '0'));
    },
  );

  group(
    'Given a page of 5,000 lines with twelve notes, its Find open on a word that every row says,',
    () {
      const berths = 2500;

      /// How many rows its Find holds once the letter is typed.
      late int? found;

      /// What the page goes through as a letter is typed in its third berth, which has
      /// no note.
      Future<Map<PageWork, int>> type(WidgetTester tester) async {
        final (:surface, told: _) = await readPage(
          tester,
          berthsTo(berths),
          finds: true,
        );
        await editRead(tester, surface);
        await surface.layer(
          PageLayer(
            notes: [for (var each = 1; each <= 12; each++) _noteOn(each * 200)],
            follows: true,
          ),
        );
        await caretInRead(tester, berth(3));
        final finder = pageFindProvider(surface.reading);
        final container = ProviderScope.containerOf(
          tester.element(find.byType(PageFindOver)),
        );
        container.read(finder.notifier)
          ..ask()
          ..look('boat');
        await tester.pump(filesFindPause);
        await letPageSettle(tester);
        surface.takesKeys();
        await letPageSettle(tester);

        final gone = await workOf(() async {
          await SystemKeyboard(tester).type('x');
          await letPageSettle(tester);
        });
        found = container.read(finder).found?.all;
        return gone;
      }

      testWidgets('when a letter is typed in a row with no note, '
          'then it reads the words of at most a row a note.', (tester) async {
        final gone = await type(tester);

        expect(readBlock('${berth(3)}x'), findsOneWidget);
        expect(gone[PageWork.rows], lessThanOrEqualTo(12));
      });

      testWidgets('when a letter is typed in a row with no note, '
          "then it goes through the file's lines twice at most.", (
        tester,
      ) async {
        final gone = await type(tester);

        expect(readBlock('${berth(3)}x'), findsOneWidget);
        expect(gone[PageWork.lines], lessThanOrEqualTo(2 * (2 * berths - 1)));
      });

      testWidgets('when a letter is typed in a row with no note, '
          'then it goes through what its Find holds three times at most.', (
        tester,
      ) async {
        final gone = await type(tester);

        expect(found, berths);
        expect(gone[PageWork.found], lessThanOrEqualTo(3 * berths));
      });
    },
  );

  group(
    'Given a page of berths with a note on the sixth, the caret in the fifth,',
    () {
      late ReadPage page;

      Future<void> open(WidgetTester tester) async {
        page = await readPage(tester, berthsTo(12));
        await editRead(tester, page.surface);
        await page.surface.layer(PageLayer(notes: [_noteOn(6)], follows: true));
        await caretInRead(tester, berth(5));
      }

      testWidgets('when Enter is pressed and a word typed, '
          'then the note is on the sixth.', (tester) async {
        await open(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await SystemKeyboard(tester).type('Mind the bar.');
        await letPageSettle(tester);

        expect(_under(tester, page, 'n6'), berth(6));
      });

      testWidgets('when Enter is pressed and then a letter typed in the sixth, '
          'then the note is on the sixth.', (tester) async {
        await open(tester);

        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await typeInRead(tester, berth(6), 'x');

        expect(_under(tester, page, 'n6'), '${berth(6)}x');
      });

      testWidgets('when Enter is pressed before the first letter of the sixth, '
          'then the note goes down with its words.', (tester) async {
        await open(tester);

        await caretInRead(tester, berth(6), before: 'B');
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await letPageSettle(tester);

        expect(_under(tester, page, 'n6'), berth(6));
      });

      testWidgets('when three paragraphs are typed over the sixth at once, '
          'then the note is on the sixth.', (tester) async {
        await open(tester);

        page.surface.typing!.type('\n\nOne.\n\nTwo.\n\nThree.');
        await letPageSettle(tester);

        expect(readBlock('Two.'), findsOneWidget);
        expect(_under(tester, page, 'n6'), berth(6));
      });

      testWidgets(
        "when all from the fifth's end to the sixth's is taken out, and that is undone, "
        'then the note is on the sixth.',
        (tester) async {
          await open(tester);
          final text = page.surface.text;
          final typing = page.surface.typing!;

          typing.eraseTo(
            typing.page
                .placeOf(text.indexOf(berth(6)) + berth(6).length)!
                .$2
                .placeAt(berth(6).length),
          );
          await letPageSettle(tester);
          final gone = readBlock(berth(6)).evaluate().isEmpty;
          await pressCtrl(tester, LogicalKeyboardKey.keyZ);
          await letPageSettle(tester);

          expect(
            (gone: gone, under: _under(tester, page, 'n6')),
            (gone: true, under: berth(6)),
          );
        },
      );

      testWidgets(
        'when another version comes, with a paragraph over the first and another in the place of the last, '
        'then the note is on the sixth.',
        (tester) async {
          await open(tester);

          page.surface.typing!.edits = MarkdownEdits.of(
            2,
            [
              'The quay is new.',
              for (var n = 1; n <= 11; n++) berth(n),
              'The bar is not.',
            ].join('\n\n'),
          );
          await letPageSettle(tester);

          expect(_under(tester, page, 'n6'), berth(6));
        },
      );
    },
  );

  group('Given a page of berths with a note on "ten meters" in the sixth,', () {
    late ReadPage page;

    Future<void> open(WidgetTester tester) async {
      page = await readPage(tester, berthsTo(12));
      await editRead(tester, page.surface);
      await page.surface.layer(
        PageLayer(
          notes: [
            _noteOn(
              6,
              words: QuotedWords(
                text: 'ten meters',
                start: berth(6).indexOf('ten meters'),
              ),
            ),
          ],
          follows: true,
        ),
      );
      await letPageSettle(tester);
    }

    testWidgets('when a word is typed before them, '
        'then the note stands round them.', (tester) async {
      await open(tester);

      await typeInRead(tester, berth(6), 'long ', before: 'boat');

      expect(
        _isRound(
          tester,
          page,
          'n6',
          block: 'Berth 6 takes a long boat of ten meters at high water.',
          words: 'ten meters',
        ),
        isTrue,
      );
    });

    testWidgets('when Enter is pressed before them, '
        'then the note stands round them, in the paragraph that came.', (
      tester,
    ) async {
      await open(tester);

      await caretInRead(tester, berth(6), before: 'of ten');
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await letPageSettle(tester);

      expect(
        _isRound(
          tester,
          page,
          'n6',
          block: 'of ten meters at high water.',
          words: 'ten meters',
        ),
        isTrue,
      );
    });
  });

  testWidgets('Given a page with a note on its list of two berths, '
      'when Enter is pressed at the end of the second and a word typed, '
      'then the note stands round all three.', (tester) async {
    final page = await readPage(tester, 'Berths.\n\n- One\n- Two\n\nThe end.');
    await editRead(tester, page.surface);
    await page.surface.layer(
      const PageLayer(
        notes: [
          LayerNote(
            id: 'n1',
            path: '$_main > ul:nth-child(2)',
            text: 'One Two',
          ),
        ],
        follows: true,
      ),
    );

    await caretInRead(tester, 'Two');
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await SystemKeyboard(tester).type('Three');
    await letPageSettle(tester);

    final at = page.told.whereType<PagePlaces>().last.notes['n1']!;
    expect(
      [
        for (final item in ['One', 'Two', 'Three'])
          at.contains(tester.getCenter(textOfRead(item))),
      ],
      [true, true, true],
    );
    expect(at.contains(tester.getCenter(textOfRead('The end.'))), isFalse);
  });

  group('Given a Find that found "keel" in the first of four rows,', () {
    // What each row says, and which of them it asked.
    late List<String> page;
    late List<int> asked;
    late ProviderContainer container;
    late NotifierProvider<PageFind, Finding> finder;

    Future<void> look(WidgetTester tester) async {
      page = ['A keel.', 'A hull.', 'A mast.', 'A bar.'];
      asked = [];
      container = ProviderContainer();
      addTearDown(container.dispose);
      final reading = PageReading();
      addTearDown(reading.dispose);
      finder = pageFindProvider(reading);
      container.listen(finder, (_, _) {});
      container.read(finder.notifier)
        ..ask()
        ..looksIn(page, (at) {
          asked.add(at);
          return page[at];
        })
        ..look('keel');
      await tester.pump(filesFindPause);
      asked.clear();
    }

    testWidgets('when you type the word in the third, '
        'then it looks in that one alone, before it is drawn.', (tester) async {
      await look(tester);

      page[2] = 'A mast and a keel.';
      container.read(finder.notifier).typed(page, [2], null);

      expect(asked, [2]);
      expect(container.read(finder).found!.lines, [0, 2]);
    });

    testWidgets('when three rows with the word come over the first, '
        'then it looks in those alone, once they are drawn.', (tester) async {
      await look(tester);

      page = ['One keel.', 'Two keels.', 'Three keels.', ...page];
      container.read(finder.notifier).typed(page, const [], (
        from: 0,
        to: 3,
        was: 0,
      ));
      final before = [...asked];
      final moved = container.read(finder).found!.lines;
      await tester.pump();

      expect(before, isEmpty);
      expect(moved, [3]);
      expect(asked, [0, 1, 2]);
      expect(container.read(finder).found!.lines, [0, 1, 2, 3]);
    });
  });
}
