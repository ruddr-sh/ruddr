import 'dart:convert' show utf8;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/page.dart';

import '../support/files_fixtures.dart'
    show CodeFiles, noteCard, openFileInFiles, showFilesOn;
import '../support/keys.dart' show pressKey;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/read_page.dart';
import 'files_markdown_test.dart' show berthNote, berthsDoc, filesBackend;
import 'markdown_page_changes_test.dart'
    show markdownDrawn, markdownFile, markdownPage;

// How large a page's words are where you read it (docs.md, *You type into the
// page*; A756): by the wheel with Ctrl held and by Ctrl+plus, minus and 0 on the
// desktop, by a pinch on the phone, the words wrapped anew each time.

/// A page of the harbor's ferry, a line short enough to stand on one at any size.
const _ferry = 'It is in.';
const _harbor = '# Ferry\n\n$_ferry\n';

/// A page of [text], read from its top in a window, how tall its [line] stands,
/// and how many times as tall it stands since.
Future<({double Function() grown})> _read(
  WidgetTester tester,
  String text, {
  required String line,
}) async {
  await readPage(tester, text);
  final stood = tallOfRead(tester, line);
  return (grown: () => tallOfRead(tester, line) / stood);
}

void main() {
  testWidgets('Given a page, '
      'when the wheel goes up a notch over it with Ctrl held, '
      'then its words are larger.', (tester) async {
    final (:grown) = await _read(tester, _harbor, line: _ferry);

    await wheelRead(tester, -100, held: LogicalKeyboardKey.controlLeft);

    expect(grown(), greaterThan(1));
  });

  testWidgets('Given a page, '
      'when the wheel goes down a notch over it with Ctrl held, '
      'then its words are smaller.', (tester) async {
    final (:grown) = await _read(tester, _harbor, line: _ferry);

    await wheelRead(tester, 100, held: LogicalKeyboardKey.controlLeft);

    expect(grown(), lessThan(1));
  });

  group('Given a page of 120 berths, read some way down,', () {
    testWidgets('when the wheel goes up a notch over it with Ctrl held, '
        'then the berth read first stays so.', (tester) async {
      await _read(tester, berthsTo(120), line: berth(1));
      await readDownTo(tester, endOfRead(tester) / 2);
      final read = firstRead(tester);

      await wheelRead(tester, -100, held: LogicalKeyboardKey.controlLeft);

      expect(firstRead(tester), read);
    });

    testWidgets('when the wheel goes down a notch over it, '
        'then it scrolls on, its words as large as they were.', (tester) async {
      final (:grown) = await _read(tester, berthsTo(120), line: berth(1));
      await readDownTo(tester, 10);

      await wheelRead(tester, 20);

      expect(
        (down: depthOfRead(tester), grown: grown()),
        (down: 30, grown: 1.0),
      );
    });
  });

  testWidgets('Given a page of 120 berths, its words three times their size, '
      'when the wheel goes down a notch over it, '
      'then it goes down the window as far as at 100%.', (tester) async {
    final (surface: page, told: _) = await readPage(tester, berthsTo(120));
    page.reading.step(100);
    await letPageSettle(tester);
    final top = tester.getTopLeft(textOfRead(berth(2))).dy;

    await wheelRead(tester, 60);

    expect(
      tester.getTopLeft(textOfRead(berth(2))).dy,
      moreOrLessEquals(top - 60, epsilon: 1),
    );
  });

  testWidgets('Given a page of a long paragraph, '
      'when its words are taken to three times their size, '
      'then they wrap within the page.', (tester) async {
    final (surface: page, told: _) = await readPage(tester, berth(1));

    page.reading.step(100);
    await letPageSettle(tester);

    expect(
      tester.getRect(textOfRead(berth(1))).right,
      lessThanOrEqualTo(tester.getRect(drawnPage).right),
    );
  });

  group('Given a page clicked last,', () {
    testWidgets('when Ctrl and plus are pressed, '
        'then its words are larger.', (tester) async {
      final (:grown) = await _read(tester, _harbor, line: _ferry);
      await clickRead(tester, _ferry, 'in');

      await pressKey(tester, LogicalKeyboardKey.equal, ctrl: true);
      await letPageSettle(tester);

      expect(grown(), greaterThan(1));
    });

    testWidgets('when Ctrl and minus are pressed, '
        'then its words are smaller.', (tester) async {
      final (:grown) = await _read(tester, _harbor, line: _ferry);
      await clickRead(tester, _ferry, 'in');

      await pressKey(tester, LogicalKeyboardKey.minus, ctrl: true);
      await letPageSettle(tester);

      expect(grown(), lessThan(1));
    });

    testWidgets('when Ctrl and plus are pressed twice, then Ctrl and 0, '
        'then its words are as they were.', (tester) async {
      final (:grown) = await _read(tester, _harbor, line: _ferry);
      await clickRead(tester, _ferry, 'in');
      await pressKey(tester, LogicalKeyboardKey.equal, ctrl: true);
      await pressKey(tester, LogicalKeyboardKey.equal, ctrl: true);

      await pressKey(tester, LogicalKeyboardKey.digit0, ctrl: true);
      await letPageSettle(tester);

      expect(grown(), 1);
    });
  });

  testWidgets(
    "Given threads.md, a page of 120 berths, in kestrel's Files, your note on the 6th, its card beside it, "
    'when the wheel goes up a notch over it with Ctrl held, '
    'then the card is level with its berth still.',
    (tester) async {
      await showFilesOn(
        tester,
        filesBackend([berthsDoc], notes: [berthNote(6)]),
        FakePageWeb(),
      );
      await openFileInFiles(tester, CodeFiles.threadsDoc);

      await wheelRead(tester, -100, held: LogicalKeyboardKey.controlLeft);

      expect(underRead(tester, noteCard, berth(6)), 0);
    },
  );

  testWidgets('Given a page beside its chat, its words taken a step larger, '
      'when its next version is published, '
      'then they are as large in it.', (tester) async {
    final backend = markdownPage(v1: _harbor);
    await startWithPage(tester, backend, FakePageWeb());
    await openPageIn(tester);
    await wheelRead(tester, -100, held: LogicalKeyboardKey.controlLeft);
    final larger = tallOfRead(tester, _ferry);

    backend
      ..setPageFile(
        PagesPage.id,
        2,
        markdownFile,
        utf8.encode('$_harbor\nThe next is at noon.\n'),
      )
      ..publishPage(
        PagesPage.id,
        const AgentPageView(
          page: PagesPage.id,
          version: 2,
          file: markdownDrawn,
        ),
      );
    await letPageSettle(tester);

    expect(textOfRead('The next is at noon.'), findsOneWidget);
    expect(tallOfRead(tester, _ferry), larger);
  });
}
