import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/table_columns.dart';

// How a table's columns share the room (A773; wide/p1 A; scroll.md, *What's
// wider than its room*): one rule for a page's table, a message's, a note's
// and a decision's.

/// The widths of the columns of the one table drawn.
List<double> _columns(WidgetTester tester) => [
  for (final cell in find.byType(SizedBox).evaluate())
    (cell.renderObject! as RenderBox).size.width,
];

/// A table of one row in a room [width] wide, a cell for each of [cells]: as
/// wide as its words would be, and as its longest word is.
Widget _table(
  List<({double wide, double least})> cells, {
  required double width,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Center(
    child: ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: Table(
        defaultColumnWidth: const SharedColumnWidth(),
        children: [
          TableRow(
            children: [
              for (final (:wide, :least) in cells)
                _Words(wide: wide, least: least),
            ],
          ),
        ],
      ),
    ),
  ),
);

/// A cell that would stand [wide], and can stand as narrow as [least].
class _Words extends SingleChildRenderObjectWidget {
  const _Words({required this.wide, required this.least})
    : super(child: const SizedBox(height: 10));

  final double wide;
  final double least;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWords(wide, least);
}

class _RenderWords extends RenderProxyBox {
  _RenderWords(this.wide, this.least);

  final double wide;
  final double least;

  @override
  double computeMinIntrinsicWidth(double height) => least;

  @override
  double computeMaxIntrinsicWidth(double height) => wide;
}

void main() {
  test('Given columns as wide as 40, 60 and 100, '
      'when they share a room of 300, '
      'then each keeps its own width (wide/p1 A).', () {
    expect(sharedWidths([40, 60, 100], 300), [40, 60, 100]);
  });

  test(
    'Given columns as wide as 40, 300 and 500, '
    'when they share a room of 340, '
    'then the narrow one keeps its own and the others share the rest alike (wide/p1 A).',
    () {
      expect(sharedWidths([40, 300, 500], 340), [40, 150, 150]);
    },
  );

  test(
    'Given columns as wide as 160, 50 and 900, the first with a word of 160, '
    'when they share a room of 350, '
    'then the first keeps its word whole, and the last takes the rest (wide/p1 A).',
    () {
      expect(sharedWidths([160, 50, 900], 350, least: [160, 30, 60]), [
        160,
        50,
        140,
      ]);
    },
  );

  test(
    'Given columns as wide as 100, 400 and 400, the last with a word of 300, '
    'when they share a room of 450, '
    'then the last keeps its word, and the others share what it leaves (wide/p1 A).',
    () {
      expect(sharedWidths([100, 400, 400], 450, least: [20, 20, 300]), [
        75,
        75,
        300,
      ]);
    },
  );

  test('Given columns whose longest words are 200 and 300, '
      'when they share a room of 400, '
      'then each stands as narrow as its word, past the room (wide/p1 A).', () {
    expect(sharedWidths([500, 500], 400, least: [200, 300]), [200, 300]);
  });

  testWidgets('Given a table with cells as wide as 40, 300 and 500, '
      'when it is drawn in a room of 340, '
      'then its columns stand as their share is (wide/p1 A).', (tester) async {
    await tester.pumpWidget(
      _table(const [
        (wide: 40, least: 20),
        (wide: 300, least: 50),
        (wide: 500, least: 60),
      ], width: 340),
    );

    expect(_columns(tester), [40, 150, 150]);
  });
}
