import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/page_rows.dart';

import '../support/motion.dart';
import '../support/page_rows.dart';

// The list a Markdown page's rows stand in ([PageRows]; docs.md, *You type into
// the page*; A756): the page at its real size in one column, what's told of where
// its rows stand, and what you read staying where it stands.

/// The [n]th berth's paragraph.
String _berth(int n) => 'Berth $n takes a boat of ten meters at high water.';

/// A page of [count] berths, the first [from].
String _berths(int count, {int from = 1}) =>
    [for (var n = from; n < from + count; n++) _berth(n)].join('\n\n');

void main() {
  testWidgets(
    'Given a page in a window 1000 wide, the app drawn a tenth larger, '
    'when it shows, '
    'then its words are drawn at their own size, in a column down the middle.',
    (tester) async {
      final places = PageRowPlaces();

      await showPageRows(tester, _berths(3), places: places, zoom: 1.1);

      final words = tester.renderObject<RenderParagraph>(
        find.text(_berth(1), findRichText: true),
      );
      final drawn = rowDrawn(tester, _berth(1));
      expect(words.getTransformTo(null).getMaxScaleOnAxis(), closeTo(1, .001));
      expect(drawn.width, closeTo(PageRows.widest, .5));
      expect(drawn.center.dx, closeTo(500, 1));
    },
  );

  testWidgets('Given a page in a window 400 wide, '
      'when it shows, '
      'then its column stands inside it, with its room at each side.', (
    tester,
  ) async {
    await showPageRows(tester, _berths(3), places: PageRowPlaces(), width: 400);

    final drawn = rowDrawn(tester, _berth(1));
    expect(drawn.left, PageRows.beside);
    expect(drawn.right, 400 - PageRows.beside);
  });

  group('Given a page of 120 berths, read from its top,', () {
    late PageRowPlaces places;

    setUp(() => places = PageRowPlaces());

    testWidgets('when it shows, '
        'then each row on the screen stands where its places tell it.', (
      tester,
    ) async {
      await showPageRows(tester, _berths(120), places: places);

      for (final n in [1, 2, 10]) {
        expect(
          places.placeOf(rowReading(_berth(n))),
          rectMoreOrLessEquals(rowDrawn(tester, _berth(n)), epsilon: .01),
        );
      }
    });

    testWidgets(
      'when it is taken to berth 100, 40 px down its view, '
      'then berth 100 stands there, as far down the page as was told before it was drawn.',
      (tester) async {
        final scroll = await showPageRows(tester, _berths(120), places: places);
        final told = places.placeOf(rowReading(_berth(100)))!.top;

        final gone = places.goTo(rowReading(_berth(100)), under: 40);
        await settle(tester);
        await gone;

        expect(rowDrawn(tester, _berth(100)).top, closeTo(40, 1));
        expect(scroll.offset, closeTo(told - 40, 1));
      },
    );
  });

  group('Given a page of three berths, shorter than its window,', () {
    late PageRowPlaces places;

    setUp(() => places = PageRowPlaces());

    testWidgets('when what stands 5 px into the second is asked for, '
        'then it is the second, and that place in it.', (tester) async {
      await showPageRows(tester, _berths(3), places: places);
      final second = rowDrawn(tester, _berth(2));

      final found = places.rowAt(second.topLeft + const Offset(30, 5))!;

      expect(found.row.id, rowReading(_berth(2)));
      expect(found.at, offsetMoreOrLessEquals(const Offset(30, 5)));
    });

    testWidgets('when what stands over the first is asked for, '
        'then it is the first.', (tester) async {
      await showPageRows(tester, _berths(3), places: places);

      final found = places.rowAt(const Offset(500, 2))!;

      expect(found.row.id, rowReading(_berth(1)));
      expect(found.at.dy, isNegative);
    });

    testWidgets('when what stands under the last is asked for, '
        'then it is the last.', (tester) async {
      await showPageRows(tester, _berths(3), places: places);
      final last = rowDrawn(tester, _berth(3));

      final found = places.rowAt(const Offset(500, 690))!;

      expect(found.row.id, rowReading(_berth(3)));
      expect(found.at.dy, greaterThan(last.height));
    });
  });

  testWidgets('Given a page of 60 berths, read from berth 30 on, '
      'when four paragraphs are written over its first, '
      'then berth 31 stands where it stood.', (tester) async {
    final places = PageRowPlaces();
    final scroll = await showPageRows(tester, _berths(60), places: places);
    scroll.jumpTo(scroll.offset + places.placeOf(rowReading(_berth(30)))!.top);
    await settle(tester);
    final stood = rowDrawn(tester, _berth(31));

    await changePageRows(
      tester,
      '${_berths(4, from: 901)}\n\n${_berths(60)}',
      places: places,
      scroll: scroll,
    );

    expect(
      rowDrawn(tester, _berth(31)),
      rectMoreOrLessEquals(stood, epsilon: .01),
    );
  });
}
