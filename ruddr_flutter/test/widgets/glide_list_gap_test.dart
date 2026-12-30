import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import '../support/motion.dart';

// A421: a list that builds only what shows can start as a column does, its
// first child at its top, the gap over it standing outside the list.

/// A row 40 tall and as wide as the list, keyed by [name], which tells [onTap]
/// of a click on it.
Widget _row(String name, {ValueChanged<String>? onTap}) => GestureDetector(
  key: ValueKey(name),
  behavior: HitTestBehavior.opaque,
  onTap: onTap == null ? null : () => onTap(name),
  child: SizedBox(width: double.infinity, height: 40, child: Text(name)),
);

/// A scrolling list of [rows], 10 between one and the next and none over the
/// first, and a foot under it.
Widget _list(
  List<String> rows, {
  ScrollController? scroll,
  ValueChanged<String>? onTap,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: CustomScrollView(
      controller: scroll,
      slivers: [
        GlideList(
          gap: 10,
          gapOverFirst: false,
          children: [for (final name in rows) _row(name, onTap: onTap)],
        ),
        SliverToBoxAdapter(child: _row('Foot')),
      ],
    ),
  ),
);

/// Where each of [names] stands down the window.
List<double> _topsOf(WidgetTester tester, List<String> names) => [
  for (final name in names) tester.getTopLeft(find.text(name)).dy,
];

void main() {
  testWidgets('Given a list of Alpha and Beta, 40 tall and 10 apart, '
      'when it shows, '
      "then Alpha stands at its top, and the foot right under Beta.", (
    tester,
  ) async {
    await tester.pumpWidget(_list(['Alpha', 'Beta']));

    expect(_topsOf(tester, ['Alpha', 'Beta', 'Foot']), [0, 50, 90]);
  });

  testWidgets('Given a list of Alpha and Beta, 40 tall and 10 apart, '
      'when Gamma comes over them, '
      "then it opens at the list's top, those under it 10 apart.", (
    tester,
  ) async {
    await tester.pumpWidget(_list(['Alpha', 'Beta']));

    await tester.pumpWidget(_list(['Gamma', 'Alpha', 'Beta']));
    await tester.pump(motionLimit);
    await tester.pump();

    expect(_topsOf(tester, ['Gamma', 'Alpha', 'Beta', 'Foot']), [
      0,
      50,
      100,
      140,
    ]);
  });

  testWidgets('Given a list with no row yet, '
      'when Alpha comes, '
      'then it opens at its top, the foot gliding down under it.', (
    tester,
  ) async {
    await tester.pumpWidget(_list([]));

    await tester.pumpWidget(_list(['Alpha']));
    await tester.pump(midMotion);
    final midway = _topsOf(tester, ['Foot']).single;
    await tester.pump(motionLimit);
    await tester.pump();

    expect(midway, inExclusiveRange(0, 40));
    expect(_topsOf(tester, ['Alpha', 'Foot']), [0, 40]);
  });

  testWidgets(
    'Given a list of a hundred rows, 40 tall and 10 apart, '
    'when it shows, at its top, '
    'then its rows run past the end of the window, and the foot is out of sight.',
    (tester) async {
      await tester.pumpWidget(
        _list([for (var row = 1; row <= 100; row++) 'Row $row']),
      );

      final window = tester.getRect(find.byType(CustomScrollView));
      expect(
        [
          for (final row in find.byType(Text).evaluate())
            (row.widget as Text).data!,
        ],
        [for (var row = 1; (row - 1) * 50 < window.height; row++) 'Row $row'],
      );
    },
  );

  testWidgets('Given a list of a hundred rows, 40 tall and 10 apart, '
      'when it is scrolled to its end, '
      "then its last row and the foot end at the window's foot.", (
    tester,
  ) async {
    final scroll = ScrollController();
    addTearDown(scroll.dispose);
    await tester.pumpWidget(
      _list([for (var row = 1; row <= 100; row++) 'Row $row'], scroll: scroll),
    );

    for (var each = 0; each < 4; each++) {
      scroll.jumpTo(scroll.position.maxScrollExtent);
      await tester.pump();
    }

    final foot = tester.getSize(find.byType(CustomScrollView)).height;
    expect(_topsOf(tester, ['Row 100', 'Foot']), [foot - 80, foot - 40]);
  });

  testWidgets(
    'Given a list of a hundred rows, 40 tall and 10 apart, none over the first, scrolled down by 20 in a window 600 tall, '
    'when the last point of the window is clicked, '
    'then the row drawn there, Row 13, takes the click.',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final clicked = <String>[];
      await tester.pumpWidget(
        _list(
          [for (var row = 1; row <= 100; row++) 'Row $row'],
          scroll: scroll,
          onTap: clicked.add,
        ),
      );
      scroll.jumpTo(20);
      await tester.pump();

      await tester.tapAt(const Offset(400, 599));

      expect(clicked, ['Row 13']);
    },
  );
}
