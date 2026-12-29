import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import '../support/long_lists.dart' show eachScreenDown, takeListToFoot;
import '../support/motion.dart';

// A GlideList of thousands of rows glides as one of twenty does: a change
// arranges the rows from the first that changed to the last, and nothing of
// those before and after (A464).

/// A scrolling GlideList of [rows], in their order.
Widget listOf(List<Widget> rows) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: CustomScrollView(slivers: [GlideList(children: rows)]),
  ),
);

/// Row [n], 50 tall and labelled "Row 4" for 4.
Widget row(int n) =>
    SizedBox(key: ValueKey(n), height: 50, child: Text('Row $n'));

/// Rows 0 up to [count].
List<Widget> rowsUpTo(int count) => [for (var n = 0; n < count; n++) row(n)];

/// The rows in sight, from the top down, each as `Row 4 at 200`.
List<String> inSight(WidgetTester tester) {
  final shown = [
    for (final element in find.byType(Text).evaluate())
      (
        name: (element.widget as Text).data!,
        top: (element.renderObject! as RenderBox).localToGlobal(Offset.zero).dy,
      ),
  ]..sort((a, b) => a.top.compareTo(b.top));
  return [
    for (final (:name, :top) in shown)
      if (top > -50 && top < 600) '$name at ${top.toStringAsFixed(2)}',
  ];
}

/// The names of the rows in sight, in the list's order.
List<String> namesIn(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(find.byType(Text))) text.data!,
];

/// What's in sight midway once a list of [before] holds [after].
Future<List<String>> midwayFrom(
  WidgetTester tester,
  List<Widget> before,
  List<Widget> after,
) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pumpWidget(listOf(before));
  await tester.pumpWidget(listOf(after));
  await tester.pump();
  await tester.pump(midMotion);
  return inSight(tester);
}

/// A key that tells [read] each time a list reads it, to look its row up or
/// to tell it from another.
class ReadKey extends LocalKey {
  const ReadKey(this.n, this.read);

  final int n;
  final void Function(int n) read;

  @override
  bool operator ==(Object other) {
    read(n);
    return other is ReadKey && other.n == n;
  }

  @override
  int get hashCode {
    read(n);
    return n.hashCode;
  }
}

/// A row 50 tall that tells [laidOut] each time it's laid out.
class CountedRow extends SingleChildRenderObjectWidget {
  const CountedRow({required super.key, required this.laidOut})
    : super(child: const SizedBox(height: 50));

  final VoidCallback laidOut;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderCounted(laidOut);
}

class _RenderCounted extends RenderProxyBox {
  _RenderCounted(this.laidOut);

  final VoidCallback laidOut;

  @override
  void performLayout() {
    laidOut();
    super.performLayout();
  }
}

void main() {
  group('Given a list of 20 rows and one of 6,000, each at its top,', () {
    testWidgets('when a row comes third in each, '
        'then midway the rows in sight stand in both at the same places.', (
      tester,
    ) async {
      final short = rowsUpTo(20);
      final long = rowsUpTo(6000);

      final inShort = await midwayFrom(tester, short, [
        ...short.take(2),
        row(9999),
        ...short.skip(2),
      ]);
      final inLong = await midwayFrom(tester, long, [
        ...long.take(2),
        row(9999),
        ...long.skip(2),
      ]);

      expect(inLong, inShort);
    });

    testWidgets('when the third row leaves each, '
        'then midway the rows in sight stand in both at the same places.', (
      tester,
    ) async {
      final short = rowsUpTo(20);
      final long = rowsUpTo(6000);

      final inShort = await midwayFrom(tester, short, [
        ...short.take(2),
        ...short.skip(3),
      ]);
      final inLong = await midwayFrom(tester, long, [
        ...long.take(2),
        ...long.skip(3),
      ]);

      expect(inLong, inShort);
    });

    testWidgets('when the third row goes last in each, '
        'then midway the rows in sight stand in both at the same places.', (
      tester,
    ) async {
      final short = rowsUpTo(20);
      final long = rowsUpTo(6000);

      final inShort = await midwayFrom(tester, short, [
        ...short.take(2),
        ...short.skip(3),
        short[2],
      ]);
      final inLong = await midwayFrom(tester, long, [
        ...long.take(2),
        ...long.skip(3),
        long[2],
      ]);

      expect(inLong, inShort);
    });

    testWidgets('when a row comes third in each as its last but one leaves, '
        'then midway the rows in sight stand in both at the same places.', (
      tester,
    ) async {
      final short = rowsUpTo(20);
      final long = rowsUpTo(6000);

      final inShort = await midwayFrom(tester, short, [
        ...short.take(2),
        row(9999),
        ...short.getRange(2, 18),
        short.last,
      ]);
      final inLong = await midwayFrom(tester, long, [
        ...long.take(2),
        row(9999),
        ...long.getRange(2, 5998),
        long.last,
      ]);

      expect(inLong, inShort);
    });
  });

  group('Given a list of 6,000 rows, at its top,', () {
    testWidgets('when a row comes third, '
        'then it reads none of the rows past those it builds.', (tester) async {
      final read = <int>{};
      final rows = [
        for (var n = 0; n < 6000; n++)
          SizedBox(key: ReadKey(n, read.add), height: 50),
      ];
      final comes = SizedBox(key: ReadKey(9999, read.add), height: 50);
      await tester.pumpWidget(listOf(rows));
      final built = tester.allWidgets
          .map((widget) => widget.key)
          .whereType<ReadKey>()
          .map((key) => key.n)
          .toSet();
      read.clear();

      await tester.pumpWidget(
        listOf([...rows.take(2), comes, ...rows.skip(2)]),
      );

      expect(read.difference({...built, 9999}), isEmpty);
    });

    testWidgets('when the third row goes eighth, '
        'then no row is laid out again.', (tester) async {
      final laidOut = <int>[];
      final rows = [
        for (var n = 0; n < 6000; n++)
          CountedRow(key: ValueKey(n), laidOut: () => laidOut.add(n)),
      ];
      await tester.pumpWidget(listOf(rows));
      // The rows it keeps past its view come in the frame after (A601).
      await tester.pump();
      laidOut.clear();

      await tester.pumpWidget(
        listOf([
          ...rows.take(2),
          ...rows.getRange(3, 8),
          rows[2],
          ...rows.skip(8),
        ]),
      );
      await settle(tester);

      expect(laidOut, isEmpty);
    });

    testWidgets('when a row comes third as the one before the last leaves, '
        'then the list ends with those before that one, then the last.', (
      tester,
    ) async {
      final rows = rowsUpTo(6000);
      await tester.pumpWidget(listOf(rows));

      await tester.pumpWidget(
        listOf([
          ...rows.take(2),
          row(9999),
          ...rows.getRange(2, 5998),
          rows.last,
        ]),
      );
      await settle(tester);
      await takeListToFoot(tester, find.byType(CustomScrollView));

      expect(inSight(tester).skip(9), [
        'Row 5996 at 450.00',
        'Row 5997 at 500.00',
        'Row 5999 at 550.00',
      ]);
    });
  });

  group('Given a list of 60 rows, at its top,', () {
    testWidgets('when its ninth row leaves while its third folds away, '
        'then the third folds on from where it stood.', (tester) async {
      final rows = rowsUpTo(60);
      await tester.pumpWidget(listOf(rows));

      await tester.pumpWidget(listOf([...rows.take(2), ...rows.skip(3)]));
      await tester.pump();
      await tester.pump(midMotion);
      final before = tester.getTopLeft(find.text('Row 3')).dy;
      await tester.pumpWidget(
        listOf([...rows.take(2), ...rows.getRange(3, 8), ...rows.skip(9)]),
      );
      final then = tester.getTopLeft(find.text('Row 3')).dy;

      expect(then, before);
    });

    testWidgets('when its ninth row leaves while its third glides to its end, '
        'then the rows come to stand in their order.', (tester) async {
      final rows = rowsUpTo(60);
      await tester.pumpWidget(listOf(rows));

      await tester.pumpWidget(
        listOf([...rows.take(2), ...rows.skip(3), rows[2]]),
      );
      await tester.pump();
      await tester.pump(midMotion);
      await tester.pumpWidget(
        listOf([
          ...rows.take(2),
          ...rows.getRange(3, 8),
          ...rows.skip(9),
          rows[2],
        ]),
      );
      await settle(tester);

      expect(inSight(tester), [
        for (final (at, n) in [0, 1, 3, 4, 5, 6, 7, 9, 10, 11, 12, 13].indexed)
          'Row $n at ${(at * 50).toStringAsFixed(2)}',
      ]);
    });

    testWidgets('when 40 rows open under its first as its second leaves, '
        'then all 40 come to stand under it, over its third.', (tester) async {
      final rows = rowsUpTo(60);
      final come = [for (var n = 100; n < 140; n++) row(n)];
      await tester.pumpWidget(listOf(rows));

      await tester.pumpWidget(listOf([rows.first, ...come, ...rows.skip(1)]));
      await tester.pump();
      await tester.pump(midMotion);
      await tester.pumpWidget(listOf([rows.first, ...come, ...rows.skip(2)]));
      await settle(tester);
      final list = find.byType(CustomScrollView);
      final top = namesIn(tester);
      final below = await eachScreenDown(tester, list, () => namesIn(tester));

      expect({...top, for (final names in below) ...names}.toList(), [
        for (final n in [0, for (var n = 100; n < 140; n++) n]) 'Row $n',
        for (var n = 2; n < 60; n++) 'Row $n',
      ]);
    });
  });

  testWidgets('Given a list of three rows, at its top, '
      "when its first leaves as another of its second row's key comes, "
      'then both of that key come to stand over the third.', (tester) async {
    await tester.pumpWidget(listOf(rowsUpTo(3)));

    await tester.pumpWidget(listOf([row(1), row(1), row(2)]));
    await settle(tester);

    expect(inSight(tester), [
      'Row 1 at 0.00',
      'Row 1 at 50.00',
      'Row 2 at 100.00',
    ]);
  });
}
