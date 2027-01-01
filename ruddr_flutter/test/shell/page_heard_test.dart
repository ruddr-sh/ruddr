import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show ThreadCard;
import 'package:ruddr_flutter/src/shell/page_pane.dart' show NoteCard;
import 'package:ruddr_flutter/src/shell/page_web.dart';

import '../support/files_fixtures.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import '../support/readme_page.dart';
import '../support/semantics.dart';
import 'files_markdown_test.dart'
    show docNote, filesBackend, paragraph, threadsDoc, threadsToggle;
import 'markdown_page_changes_test.dart' show markdownPage;

// What a screen reader hears of a Markdown page as you read it (docs.md, *You type
// into the page*; A761): each block by its kind and its words, a link as a link, and
// each note as its thread's door. As you type, it's page_field_heard_test's.

/// A page with each kind of block.
const _tides = '''
## Tides

The harbor fills twice a day, by the [chart](https://tides.example) of the year.

> [!WARNING]
> The bar breaks at low water.

> The old wall holds.

- Moor at the quay
- Sound the bar
  - With the lead line

First of all:

- [x] Check the lines
- [ ] Log the time

| Berth | Depth |
| --- | --- |
| North | 4 m |
| South | 6 m |

```dart
final tide = now();
log(tide);
```
''';

/// Of Design pages' Markdown page: its paragraph, and how its list's second item
/// begins.
const _card = "A decision opens from its chat's card.";
const _blocks = 'Needs you is what blocks';

/// The switch in the head that [within] looks in, as a screen reader finds it:
/// each of its three by its node.
Map<int, String> _switchOf(
  WidgetTester tester,
  Finder Function(Finder) within,
) => {
  for (final mode in ['Read', 'Edit', 'Markdown'])
    tester.getSemantics(within(find.text(mode))).id: mode,
};

/// What a screen reader comes on, in its order, of [switched], a switch's own
/// nodes, and of all that says one of [words].
List<String> _comesOn(
  WidgetTester tester,
  Map<int, String> switched,
  List<String> words,
) => [
  for (final node in tester.semantics.simulatedAccessibilityTraversal())
    if (switched[node.id] case final mode?)
      mode
    else if (words.any(node.label.contains))
      node.label,
];

void main() {
  readsSemantics();

  group('Given a page with each kind of block, when it opens,', () {
    testWidgets('then its heading is one of its level.', (tester) async {
      await readPage(tester, _tides, height: 1400);

      final heading = heardNamed('Heading 2\nTides');
      expect(
        (
          isHeading: heading.flagsCollection.isHeader,
          level: heading.headingLevel,
        ),
        (isHeading: true, level: 2),
      );
    });

    testWidgets(
      "then an item is heard by its place in its list, one under another by its own list's too.",
      (tester) async {
        await readPage(tester, _tides, height: 1400);

        expect(
          screenReaderLabels(),
          containsAllInOrder([
            'Item 1 of 2\nMoor at the quay',
            'Item 2 of 2\nSound the bar',
            'Item 1 of 1, level 2\nWith the lead line',
          ]),
        );
      },
    );

    testWidgets("then a task is heard by its place, and whether it's ticked.", (
      tester,
    ) async {
      await readPage(tester, _tides, height: 1400);

      expect(
        screenReaderLabels(),
        containsAllInOrder([
          'Task 1 of 2, ticked\nCheck the lines',
          'Task 2 of 2, not ticked\nLog the time',
        ]),
      );
    });

    testWidgets("then a table's cell is heard by its column and its row.", (
      tester,
    ) async {
      await readPage(tester, _tides, height: 1400);

      expect(
        screenReaderLabels(),
        containsAllInOrder([
          'Column 1 of 2\nBerth',
          'Column 2 of 2\nDepth',
          'Berth, row 1 of 2\nNorth',
          'Depth, row 1 of 2\n4 m',
          'Berth, row 2 of 2\nSouth',
          'Depth, row 2 of 2\n6 m',
        ]),
      );
    });

    testWidgets(
      'then a line of code is heard by its place, the first by its language too.',
      (tester) async {
        await readPage(tester, _tides, height: 1400);

        expect(
          screenReaderLabels(),
          containsAllInOrder([
            'Dart code, line 1 of 2\nfinal tide = now();',
            'Code, line 2 of 2\nlog(tide);',
          ]),
        );
      },
    );

    testWidgets("then a quote is heard as one, and an alert by its name.", (
      tester,
    ) async {
      await readPage(tester, _tides, height: 1400);

      expect(
        screenReaderLabels(),
        containsAllInOrder([
          'Warning\nThe bar breaks at low water.',
          'Quote\nThe old wall holds.',
        ]),
      );
    });

    testWidgets('then a link among its words is heard as one.', (tester) async {
      await readPage(tester, _tides, height: 1400);

      expect(
        heardNamed('chart'),
        isSemantics(isLink: true, hasTapAction: true),
      );
    });
  });

  testWidgets(
    'Given a paragraph with one picture from the web twice, each by words of its own, '
    'when it opens, '
    'then a screen reader hears each by its own words.',
    (tester) async {
      await readPage(
        tester,
        'From ![the pier](https://harbor.example/wall.png) to '
        '![the slipway](https://harbor.example/wall.png) at noon.\n',
      );

      expect(
        screenReaderLabels(),
        containsAllInOrder(['the pier', 'the slipway']),
      );
    },
  );

  testWidgets(
    "Given a harbor's README, its badges, a picture between two words and a Mermaid drawing, "
    'when it opens in the panel, '
    "then a screen reader hears each picture by its own words, a badge that's a link as one, and the drawing as a diagram.",
    (tester) async {
      final backend = markdownPage(v1: readme);
      putBesidePage(backend);

      await startWithPage(tester, backend, FakePageWeb());
      await openPageExpanded(tester);
      await letPageSettle(tester);

      expect(
        heardNamed('build passing'),
        isSemantics(isImage: true, isLink: true),
      );
      expect(heardNamed('coverage 98%'), isSemantics(isImage: true));
      expect(heardNamed('dial'), isSemantics(isImage: true));
      expect(heardNamed('Diagram'), isSemantics(isImage: true));
    },
  );

  testWidgets("Given a page with your note on its list's second item, "
      'when a screen reader opens the note from that item, '
      'then the page asks for its thread.', (tester) async {
    final (:surface, :told) = await readPage(tester, _tides, height: 1400);
    await surface.layer(
      const PageLayer(
        notes: [
          LayerNote(
            id: 'n1',
            path: 'main > ul:nth-child(5) > li:nth-child(2)',
            text: 'Sound the bar With the lead line',
            called: 'Your note on the bar',
          ),
        ],
      ),
    );
    await letPageSettle(tester);

    await doByName(tester, 'Your note on the bar');

    expect(told.whereType<PageDoor>().map((door) => door.id), ['n1']);
  });

  testWidgets("Given Design pages' Markdown page with your note on an item, "
      'when a screen reader opens the note from that item, '
      'then its card opens in the margin beside the page.', (tester) async {
    await startWithPage(
      tester,
      MarkdownPage.backend(view: MarkdownPage.v1WithNote),
      FakePageWeb(),
    );
    await openPageIn(tester);
    final door = screenReaderLabels().singleWhere(
      (label) => label.startsWith('Your note on '),
    );

    await doByName(tester, door);
    await letPageSettle(tester);

    expect(tester.widget<NoteCard>(find.byType(NoteCard)).focused, isTrue);
  });

  testWidgets(
    "Given threads.md in kestrel's Files, as it reads, with your note on its line 3, its margin put away, "
    'when a screen reader opens the note from its paragraph, '
    "then the margin stands again, the note's card focused in it.",
    (tester) async {
      await showFilesOn(
        tester,
        filesBackend([threadsDoc], notes: [docNote]),
        FakePageWeb(),
      );
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      await tester.tap(threadsToggle);
      await letPageSettle(tester);

      await doByName(tester, docNote.called);
      await letPageSettle(tester);

      expect(
        (
          margin: filesMargin.evaluate().length,
          focused: tester.widget<ThreadCard>(noteCard).focused,
        ),
        (margin: 1, focused: true),
      );
    },
  );

  testWidgets(
    "Given threads.md in kestrel's Files, as it reads, "
    'when a screen reader presses Markdown in its head, '
    "then after the same switch it hears its file's lines alone, each once.",
    (tester) async {
      await showFilesOn(tester, filesBackend([threadsDoc]), FakePageWeb());
      await openFileInFiles(tester, CodeFiles.threadsDoc);
      final switched = _switchOf(tester, inFilesCode);

      await doByName(tester, 'Markdown');
      await letPageSettle(tester);

      expect(_comesOn(tester, switched, ["A chat's threads", paragraph]), [
        'Read',
        'Edit',
        'Markdown',
        "1\n# A chat's threads",
        '3\n$paragraph',
      ]);
    },
  );

  testWidgets("Given threads.md in kestrel's Files, its Markdown shown, "
      'when a screen reader presses Read in its head, '
      'then after the same switch it hears its page alone, each block once.', (
    tester,
  ) async {
    await showFilesOn(tester, filesBackend([threadsDoc]), FakePageWeb());
    await openFileInFiles(tester, CodeFiles.threadsDoc);
    await chooseMode(tester, 'Markdown');
    final switched = _switchOf(tester, inFilesCode);

    await doByName(tester, 'Read');
    await letPageSettle(tester);

    expect(_comesOn(tester, switched, ["A chat's threads", paragraph]), [
      'Read',
      'Edit',
      'Markdown',
      "Heading 1\nA chat's threads",
      paragraph,
    ]);
  });

  testWidgets("Given Design pages' Markdown page, as it reads, "
      'when a screen reader presses Markdown in its head, '
      'then after the same switch it hears its lines alone, each once.', (
    tester,
  ) async {
    await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());
    await openPageIn(tester);
    final switched = _switchOf(tester, inLiveHead);

    await doByName(tester, 'Markdown');
    await letPageSettle(tester);

    expect(_comesOn(tester, switched, [_card, _blocks]), [
      'Read',
      'Edit',
      'Markdown',
      '3\n$_card',
      '6\n- **$_blocks**: waiting decisions sit there.',
    ]);
  });

  testWidgets("Given Design pages' Markdown page, its Markdown shown, "
      'when a screen reader presses Read in its head, '
      'then after the same switch it hears its page alone, each block once.', (
    tester,
  ) async {
    await startWithPage(tester, MarkdownPage.backend(), FakePageWeb());
    await openPageIn(tester);
    await tester.tap(inLiveHead(find.text('Markdown')));
    await letPageSettle(tester);
    final switched = _switchOf(tester, inLiveHead);

    await doByName(tester, 'Read');
    await letPageSettle(tester);

    expect(_comesOn(tester, switched, [_card, _blocks]), [
      'Read',
      'Edit',
      'Markdown',
      _card,
      'Item 2 of 2\n$_blocks: waiting decisions sit there.',
    ]);
  });
}
