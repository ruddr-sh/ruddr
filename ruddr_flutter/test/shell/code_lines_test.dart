import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_flutter/src/shell/code_wrap.dart';
import 'package:ruddr_flutter/src/widgets/found_words.dart';

import '../support/chat_find.dart' show litIn;
import '../support/motion.dart';
import '../support/wide_blocks.dart';

// A block of code by itself (A773; wide/p1 A; scroll.md, *What's wider than
// its room*): as it comes in letter by letter, what a Find lights where a row
// cuts it, and how far in a row that goes on stands.

/// A row of the code's type, wrapped at [columns] of it, one that goes on
/// [hangs] letters past its line's indent.
CodeWrap _at(int columns, {int hangs = 0}) =>
    CodeWrap(wraps: true, width: columns * 7.0, advance: 7, hangs: hangs);

void main() {
  group('Given a block of code, its one line shorter than its room,', () {
    testWidgets(
      'when the line grows past its room, '
      'then it goes on in rows inside the block, two letters in (wide/p1 A).',
      (tester) async {
        await showInRoom(tester, blockOf('flutter test'), width: 400);

        await showInRoom(tester, blockOf(wideCommand), width: 400);

        expect(standsIn(tester, codeBlock(wideCommand)), (
          goesOn: true,
          inside: true,
          after: 2,
        ));
      },
    );

    testWidgets(
      'when a line drawn with letters comes in under it, longer than its room, '
      'then each line stands on one row (wide/p1 A).',
      (tester) async {
        await showInRoom(tester, blockOf('lib/src/search'), width: 400);

        await showInRoom(tester, blockOf(wideTree), width: 400);

        expect(
          [
            for (final row in rowsIn(tester, codeBlock(wideTree))) row.words,
          ].join('\n'),
          wideTree,
        );
      },
    );
  });

  testWidgets('Given a block of code wider than its room, its Wrap turned off, '
      'when more comes in at its end, '
      'then its lines stay whole (wide/p1 A).', (tester) async {
    await showInRoom(tester, blockOf(wideCommand), width: 400);
    final mouse = await pointAt(tester, codeBlock(wideCommand));
    await clickOn(tester, mouse, wrapOf(codeBlock(wideCommand)));

    await showInRoom(tester, blockOf('$wideCommand\n$wideFormat'), width: 400);

    expect(
      [for (final row in rowsIn(tester, codeBlock(wideCommand))) row.words],
      [wideCommand, wideFormat],
    );
  });

  testWidgets('Given a block of code whose line goes on in rows, '
      'when a Find looks for words that a row cuts in two, '
      'then they are lit whole (wide/p1 A).', (tester) async {
    final looked = FindWords.of('"$wideCommand"');

    await showInRoom(
      tester,
      FoundWords.of(looked, child: blockOf(wideCommand)),
      width: 400,
    );
    await settle(tester);

    expect(litIn(tester, find.byType(FoundWords)), [wideCommand]);
  });

  group('Given a line of code indented 4 letters, its words 6 letters each,', () {
    const line = '    alpha1 bravo2 charl3 delta4';

    test('when it wraps at 20 letters, a row that goes on two past its indent, '
        'then its rows after the first stand 6 letters in (wide/p1 A).', () {
      final rows = lineRowsOf(line, _at(20, hangs: 2));

      expect((rows.starts.length, rows.hang), (1, 6 * 7.0));
    });

    test(
      'when it wraps at 11 letters, a row that goes on two past its indent, more than half of them, '
      'then its rows after the first stand 2 letters in (wide/p1 A).',
      () {
        final rows = lineRowsOf(line, _at(11, hangs: 2));

        expect(rows.hang, 2 * 7.0);
      },
    );
  });

  test(
    'Given a line of code indented 20 letters, '
    'when it wraps at 32 letters, fewer than twice its indent, '
    'then its rows after the first start at the left, as in the code of a review (wide/p1 A).',
    () {
      final rows = lineRowsOf(
        '${' ' * 20}alpha1 bravo2 charl3 delta4',
        _at(32),
      );

      expect(
        (goesOn: rows.count > 1, hang: rows.hang),
        (goesOn: true, hang: 0.0),
      );
    },
  );
}
