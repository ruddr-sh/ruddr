import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';
import 'package:ruddr_flutter/src/widgets/still_list.dart' show StillRow;
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart'
    show WheelGlideController;

import '../support/motion.dart';
import 'glide_list_large_test.dart' show inSight, row, rowsUpTo;

// A GlideList that holds what's in sight (A475): what comes, goes or opens
// above it, out of sight, moves none of the rows you read, in no frame.

/// A GlideList of [rows] that holds what's in sight, scrolled by [scroll],
/// told that each stands 50 tall unless [told] is false, its rows staying
/// built as they ask to; or one that holds nothing where [holds] is false, or
/// the row [held] names, or what's under the one [holdsUnder] does.
Widget listOf(
  List<Widget> rows,
  ScrollController scroll, {
  bool told = true,
  bool holds = true,
  Key? held,
  Key? holdsUnder,
  ScrollPhysics? physics,
  double head = 0,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: CustomScrollView(
      controller: scroll,
      physics: physics,
      slivers: [
        if (head > 0) SliverToBoxAdapter(child: SizedBox(height: head)),
        GlideList(
          holdsSight: holds,
          held: held,
          holdsUnder: holdsUnder,
          keepsAlive: true,
          extentOf: told ? (_) => 50 : null,
          children: rows,
        ),
      ],
    ),
  ),
);

/// Row [n], from 30 to 110 tall by its number, labelled "Row 4" for 4.
Widget uneven(int n) => SizedBox(
  key: ValueKey(n),
  height: 30.0 + 20 * (n * 7 % 5),
  child: Text('Row $n'),
);

/// Row [n], 50 tall and labelled "Row 4" for 4, which asks to stay built, as
/// a field with the focus does.
class StayingRow extends StatefulWidget {
  StayingRow(this.n) : super(key: ValueKey(n));

  final int n;

  @override
  State<StayingRow> createState() => _StayingRowState();
}

class _StayingRowState extends State<StayingRow>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SizedBox(height: 50, child: Text('Row ${widget.n}'));
  }
}

/// A row labelled "Box", as tall as [height] says, which grows by itself, as a
/// note's box does as you type: nothing builds its list again.
Widget box(ValueListenable<double> height) => ValueListenableBuilder(
  key: const ValueKey('box'),
  valueListenable: height,
  builder: (context, height, _) =>
      SizedBox(height: height, child: const Text('Box')),
);

/// Rows 0 to 2, then one row that holds [blocks], read as one of its own each,
/// then rows 200 to 219.
List<Widget> rowsRound(List<Widget> blocks) => [
  ...rowsUpTo(3),
  StillRow(
    key: const ValueKey('blocks'),
    child: GlideColumn(still: true, children: blocks),
  ),
  for (var n = 200; n < 220; n++) row(n),
];

/// What's in sight as the list becomes one of [rows]: at once, midway and
/// once it's still.
Future<List<List<String>>> framesTo(
  WidgetTester tester,
  List<Widget> rows,
  ScrollController scroll, {
  bool told = true,
}) async {
  await tester.pumpWidget(listOf(rows, scroll, told: told));
  final first = inSight(tester);
  await tester.pump(midMotion);
  final midway = inSight(tester);
  await settle(tester);
  return [first, midway, inSight(tester)];
}

void main() {
  group(
    'Given a list whose first row, 200 tall, is the one it holds what is under, scrolled by 150,',
    () {
      late ScrollController scroll;
      late ValueNotifier<double> height;

      setUp(() {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        height = ValueNotifier(200);
        addTearDown(height.dispose);
      });

      /// Where Row 1, the first under it, stands in the view.
      double under(WidgetTester tester) =>
          tester.getTopLeft(find.text('Row 1')).dy;

      Future<void> open(WidgetTester tester) async {
        await tester.pumpWidget(
          listOf(
            [box(height), for (var n = 1; n <= 40; n++) row(n)],
            scroll,
            told: false,
            holdsUnder: const ValueKey('box'),
          ),
        );
        scroll.jumpTo(150);
        await tester.pump();
      }

      testWidgets('when that row folds to 80, '
          'then the one under it stands where it stood (A662).', (
        tester,
      ) async {
        await open(tester);
        final stood = under(tester);

        height.value = 80;
        await settle(tester);

        expect(
          (stood: stood, stands: under(tester)),
          (stood: 50.0, stands: 50.0),
        );
      });

      testWidgets(
        'when that row folds to 20, further than the list has scrolled, '
        'then the one under it rises by the rest alone (A662).',
        (tester) async {
          await open(tester);

          height.value = 20;
          await settle(tester);

          expect(
            (scrolled: scroll.offset, stands: under(tester)),
            (scrolled: 0.0, stands: 20.0),
          );
        },
      );
    },
  );

  group(
    'Given a list that holds what is in sight, whose fourth row holds rows 100 to 139 as blocks, scrolled so that row 120 is the first in sight,',
    () {
      late ScrollController scroll;
      late List<Widget> blocks;

      Future<List<String>> opened(WidgetTester tester) async {
        await tester.pumpWidget(listOf(rowsRound(blocks), scroll, told: false));
        scroll.jumpTo(1160);
        await settle(tester);
        return inSight(tester);
      }

      setUp(() {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        blocks = [for (var n = 100; n < 140; n++) row(n)];
      });

      testWidgets(
        'when a block comes third among them, '
        'then the rows in sight stand where they stood in every frame (A749).',
        (tester) async {
          final stood = await opened(tester);

          final frames = await framesTo(
            tester,
            rowsRound([...blocks.take(2), row(999), ...blocks.skip(2)]),
            scroll,
            told: false,
          );

          expect(stood.first, 'Row 120 at -10.00');
          expect(frames, [stood, stood, stood]);
        },
      );

      testWidgets(
        'when the first five blocks leave, '
        'then the rows in sight stand where they stood in every frame (A749).',
        (tester) async {
          final stood = await opened(tester);

          final frames = await framesTo(
            tester,
            rowsRound([...blocks.skip(5)]),
            scroll,
            told: false,
          );

          expect(frames, [stood, stood, stood]);
        },
      );
    },
  );

  group(
    'Given a list of 200 rows that holds what is in sight, scrolled so that row 40 is the first in sight,',
    () {
      late ScrollController scroll;
      late List<Widget> rows;

      Future<List<String>> opened(WidgetTester tester) async {
        await tester.pumpWidget(listOf(rows, scroll));
        scroll.jumpTo(2010);
        await settle(tester);
        return inSight(tester);
      }

      setUp(() {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        rows = rowsUpTo(200);
      });

      testWidgets('when a row comes sixth, '
          'then the rows in sight stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(5),
          row(999),
          ...rows.skip(5),
        ], scroll);

        expect(stood.first, 'Row 40 at -10.00');
        expect(frames, [stood, stood, stood]);
      });

      testWidgets('when a row comes just above those in sight, '
          'then the rows in sight stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(39),
          row(999),
          ...rows.skip(39),
        ], scroll);

        expect(frames, [stood, stood, stood]);
      });

      testWidgets('when the eight rows above those in sight leave, '
          'then the rows in sight stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(32),
          ...rows.skip(40),
        ], scroll);

        expect(frames, [stood, stood, stood]);
      });

      // More than the list builds past what's in sight, which it then lays out
      // anew around the row it holds (A475's review, round 2).
      testWidgets('when 40 rows come sixth, '
          'then the rows in sight stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(5),
          for (var n = 900; n < 940; n++) row(n),
          ...rows.skip(5),
        ], scroll);

        expect(frames, [stood, stood, stood]);
      });

      testWidgets('when the 30 rows after the fifth leave, '
          'then the rows in sight stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(5),
          ...rows.skip(35),
        ], scroll);

        expect(frames, [stood, stood, stood]);
      });

      testWidgets(
        'when 40 rows come just above those in sight, and the next frame comes once they are open, '
        'then the rows in sight stand where they stood in both.',
        (tester) async {
          final stood = await opened(tester);

          await tester.pumpWidget(
            listOf([
              ...rows.take(39),
              for (var n = 900; n < 940; n++) row(n),
              ...rows.skip(39),
            ], scroll),
          );
          final first = inSight(tester);
          await tester.pump(const Duration(seconds: 1));

          expect([first, inSight(tester)], [stood, stood]);
        },
      );

      testWidgets('when a row comes sixth, and the list then scrolls 100 down, '
          'then it scrolls by as much.', (tester) async {
        await opened(tester);
        await framesTo(tester, [
          ...rows.take(5),
          row(999),
          ...rows.skip(5),
        ], scroll);

        scroll.jumpTo(scroll.offset + 100);
        await settle(tester);

        expect(inSight(tester).first, 'Row 42 at -10.00');
      });
    },
  );

  group(
    'Given a list of 200 rows that holds what is in sight, scrolled so that row 40 is the first in sight, with rows 41, 42 and 43 under it,',
    () {
      late ScrollController scroll;
      late List<Widget> rows;

      Future<List<String>> opened(WidgetTester tester) async {
        await tester.pumpWidget(listOf(rows, scroll));
        scroll.jumpTo(2010);
        await settle(tester);
        return inSight(tester);
      }

      /// Where rows 41, 42 and 43 stand in [frame].
      List<String> under(List<String> frame) => [
        for (final row in frame)
          if (RegExp('^Row 4[123] ').hasMatch(row)) row,
      ];

      setUp(() {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        rows = rowsUpTo(200);
      });

      testWidgets('when row 40 moves under row 43, '
          'then rows 41 to 43 stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(40),
          ...rows.skip(41).take(3),
          rows[40],
          ...rows.skip(44),
        ], scroll);

        expect(under(stood), [
          'Row 41 at 40.00',
          'Row 42 at 90.00',
          'Row 43 at 140.00',
        ]);
        expect(frames.map(under), everyElement(under(stood)));
      });

      testWidgets('when row 40 moves up to the third place, '
          'then rows 41 to 43 stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(2),
          rows[40],
          ...rows.skip(2).take(38),
          ...rows.skip(41),
        ], scroll);

        expect(frames.map(under), everyElement(under(stood)));
      });

      testWidgets("when row 40 moves to the list's foot, "
          'then rows 41 to 43 stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(40),
          ...rows.skip(41),
          rows[40],
        ], scroll);

        expect(frames.map(under), everyElement(under(stood)));
      });

      testWidgets('when row 40 leaves, '
          'then rows 41 to 43 stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, [
          ...rows.take(40),
          ...rows.skip(41),
        ], scroll);

        expect(frames.map(under), everyElement(under(stood)));
      });
    },
  );

  group(
    'Given a list of 200 rows that holds what is in sight, with a box 50 tall after row 35,',
    () {
      late ScrollController scroll;
      late ValueNotifier<double> height;
      late List<Widget> rows;

      setUp(() {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        height = ValueNotifier(50);
        addTearDown(height.dispose);
        final all = rowsUpTo(200);
        rows = [...all.take(36), box(height), ...all.skip(36)];
      });

      testWidgets(
        'when a row comes at its foot with row 40 the first in sight, and the box grows to 110 once the list is scrolled back up to row 34, '
        'then the box stands where it stood and what is under it goes down.',
        (tester) async {
          await tester.pumpWidget(listOf(rows, scroll));
          scroll.jumpTo(2060);
          await settle(tester);
          final read = inSight(tester).first;
          await framesTo(tester, [...rows, row(999)], scroll);
          scroll.jumpTo(1710);
          await settle(tester);
          final stood = inSight(tester);

          height.value = 110;
          await settle(tester);
          await tester.pump();

          expect(read, 'Row 40 at -10.00');
          expect(stood.take(4), [
            'Row 34 at -10.00',
            'Row 35 at 40.00',
            'Box at 90.00',
            'Row 36 at 140.00',
          ]);
          expect(inSight(tester).take(4), [
            'Row 34 at -10.00',
            'Row 35 at 40.00',
            'Box at 90.00',
            'Row 36 at 200.00',
          ]);
        },
      );

      testWidgets('when the box is the first in sight, and grows to 110, '
          'then it stands where it stood and what is under it goes down.', (
        tester,
      ) async {
        await tester.pumpWidget(listOf(rows, scroll));
        scroll.jumpTo(1810);
        await settle(tester);
        final stood = inSight(tester);

        height.value = 110;
        await tester.pump();

        expect(stood.take(2), ['Box at -10.00', 'Row 36 at 40.00']);
        expect(tester.getTopLeft(find.text('Box')).dy, -10);
        expect(inSight(tester), contains('Row 36 at 100.00'));
      });

      testWidgets('when the box grows to 110 above row 38, the first in sight, '
          'then the rows in sight stand where they stood.', (tester) async {
        await tester.pumpWidget(listOf(rows, scroll));
        scroll.jumpTo(1960);
        await settle(tester);
        final stood = inSight(tester);

        height.value = 110;
        await tester.pump();

        expect(stood.first, 'Row 38 at -10.00');
        expect(inSight(tester), stood);
      });
    },
  );

  group(
    'Given a list of 200 rows from 30 to 110 tall, not told how tall, that holds what is in sight, scrolled 5,000 down,',
    () {
      late ScrollController scroll;
      late List<Widget> rows;

      Future<List<String>> opened(WidgetTester tester) async {
        await tester.pumpWidget(listOf(rows, scroll, told: false));
        scroll.jumpTo(5000);
        await settle(tester);
        return inSight(tester);
      }

      setUp(() {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        rows = [for (var n = 0; n < 200; n++) uneven(n)];
      });

      testWidgets('when 40 rows come sixth, '
          'then the rows in sight stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, told: false, [
          ...rows.take(5),
          for (var n = 900; n < 940; n++) uneven(n),
          ...rows.skip(5),
        ], scroll);

        expect(stood, isNotEmpty);
        expect(frames, [stood, stood, stood]);
      });

      testWidgets('when the 30 rows after the fifth leave, '
          'then the rows in sight stand where they stood in every frame.', (
        tester,
      ) async {
        final stood = await opened(tester);

        final frames = await framesTo(tester, told: false, [
          ...rows.take(5),
          ...rows.skip(35),
        ], scroll);

        expect(stood, isNotEmpty);
        expect(frames, [stood, stood, stood]);
      });

      testWidgets('when it is scrolled 3,000 back up at once, '
          'then it shows what a list that holds nothing shows.', (
        tester,
      ) async {
        await opened(tester);
        scroll.jumpTo(2000);
        await settle(tester);
        final shown = inSight(tester);

        final other = ScrollController();
        addTearDown(other.dispose);
        await tester.pumpWidget(const SizedBox());
        await tester.pumpWidget(listOf(rows, other, told: false, holds: false));
        other.jumpTo(5000);
        await settle(tester);
        other.jumpTo(2000);
        await settle(tester);

        expect(shown, isNotEmpty);
        expect(shown, inSight(tester));
      });
    },
  );

  group(
    'Given a list of 200 rows that holds row 42, scrolled so that row 40 is the first in sight,',
    () {
      late ScrollController scroll;
      late List<Widget> rows;

      Future<List<String>> opened(WidgetTester tester) async {
        await tester.pumpWidget(
          listOf(rows, scroll, holds: false, held: const ValueKey(42)),
        );
        scroll.jumpTo(2010);
        await settle(tester);
        return inSight(tester);
      }

      setUp(() {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        rows = rowsUpTo(200);
      });

      testWidgets('when 40 rows come sixth, '
          'then the rows in sight stand where they stood.', (tester) async {
        final stood = await opened(tester);

        await tester.pumpWidget(
          listOf(
            [
              ...rows.take(5),
              for (var n = 900; n < 940; n++) row(n),
              ...rows.skip(5),
            ],
            scroll,
            holds: false,
            held: const ValueKey(42),
          ),
        );
        await settle(tester);

        expect(stood.first, 'Row 40 at -10.00');
        expect(inSight(tester), stood);
      });

      testWidgets('when it is scrolled 5,000 down at once, '
          'then row 140 is the first in sight.', (tester) async {
        await opened(tester);

        scroll.jumpTo(7010);
        await settle(tester);

        expect(inSight(tester).first, 'Row 140 at -10.00');
      });
    },
  );

  group(
    'Given a list that holds what is in sight, scrolled so that a box 200 tall is the first in sight,',
    () {
      late ScrollController scroll;
      late ValueNotifier<double> height;

      setUp(() {
        scroll = ScrollController();
        addTearDown(scroll.dispose);
        height = ValueNotifier(200);
        addTearDown(height.dispose);
      });

      /// The list, holding [held], with [sixth] after its fifth row.
      Widget list({required Key? held, List<Widget> sixth = const []}) =>
          listOf(
            [
              for (var n = 1; n <= 5; n++) row(n),
              ...sixth,
              for (var n = 6; n <= 10; n++) row(n),
              box(height),
              for (var n = 11; n <= 60; n++) row(n),
            ],
            scroll,
            held: held,
          );

      Future<void> open(WidgetTester tester) async {
        await tester.pumpWidget(list(held: null));
        scroll.jumpTo(550);
        await settle(tester);
      }

      double topOf(WidgetTester tester, String words) =>
          tester.getTopLeft(find.text(words)).dy;

      testWidgets('when row 12 under it is held as the box folds to 50, '
          'then row 12 stands where it stood (A719).', (tester) async {
        await open(tester);
        final stood = topOf(tester, 'Row 12');

        await tester.pumpWidget(list(held: const ValueKey(12)));
        height.value = 50;
        await settle(tester);

        expect(
          (stood: stood, stands: topOf(tester, 'Row 12')),
          (stood: 200.0, stands: 200.0),
        );
      });

      testWidgets(
        'when row 12 is held, the list is scrolled until row 30 is the first in sight, and a row comes sixth, '
        'then row 30 stands where it stood (A719).',
        (tester) async {
          await open(tester);
          await tester.pumpWidget(list(held: const ValueKey(12)));
          scroll.jumpTo(1660);
          await settle(tester);
          final stood = topOf(tester, 'Row 30');

          await tester.pumpWidget(
            list(held: const ValueKey(12), sixth: [row(999)]),
          );
          await settle(tester);

          expect(
            (stood: stood, stands: topOf(tester, 'Row 30')),
            (stood: -10.0, stands: -10.0),
          );
        },
      );
    },
  );

  testWidgets(
    'Given a list of 200 rows that holds what is in sight, scrolled so that row 40 is the first in sight, row 42 staying built as a field with the focus does, '
    'when 40 rows come sixth, '
    'then the rows in sight stand where they stood in every frame.',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final all = rowsUpTo(200);
      final rows = [...all.take(42), StayingRow(42), ...all.skip(43)];
      await tester.pumpWidget(listOf(rows, scroll));
      scroll.jumpTo(2010);
      await settle(tester);
      final stood = inSight(tester);

      final frames = await framesTo(tester, [
        ...rows.take(5),
        for (var n = 900; n < 940; n++) row(n),
        ...rows.skip(5),
      ], scroll);

      expect(stood.take(3), [
        'Row 40 at -10.00',
        'Row 41 at 40.00',
        'Row 42 at 90.00',
      ]);
      expect(frames, [stood, stood, stood]);
    },
  );

  testWidgets(
    'Given a list of 200 rows that holds what is in sight, at its top, '
    'when a row comes first, '
    'then it stands first in sight.',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      final rows = rowsUpTo(200);
      await tester.pumpWidget(listOf(rows, scroll));

      final frames = await framesTo(tester, [row(999), ...rows], scroll);

      expect(frames.last.take(2), ['Row 999 at 0.00', 'Row 0 at 50.00']);
    },
  );

  testWidgets(
    'Given two lists standing at once with the same GlideRows, one of rows 1 to 3 and one of rows 4 to 6 that came over it, '
    'when the second goes, '
    'then it tells where the first has its rows (A660).',
    (tester) async {
      final rows = GlideRows();
      Widget both({required bool over}) => Directionality(
        textDirection: TextDirection.ltr,
        child: MediaQuery(
          data: const MediaQueryData(),
          child: Stack(
            children: [
              CustomScrollView(
                slivers: [
                  GlideList(rows: rows, children: [row(1), row(2), row(3)]),
                ],
              ),
              if (over)
                CustomScrollView(
                  slivers: [
                    GlideList(rows: rows, children: [row(4), row(5), row(6)]),
                  ],
                ),
            ],
          ),
        ),
      );
      List<Key> told() => [for (final each in rows.laidOut) each.id];
      await tester.pumpWidget(both(over: false));
      await tester.pumpWidget(both(over: true));
      final second = told();

      await tester.pumpWidget(both(over: false));

      expect(
        [...second, ...told()],
        [
          row(4).key,
          row(5).key,
          row(6).key,
          row(1).key,
          row(2).key,
          row(3).key,
        ],
      );
    },
  );

  group(
    'Given a list of one row 50 tall and a field you write in under it, in a view 600 tall,',
    () {
      late ScrollController scroll;
      late FocusNode keys;

      setUp(() {
        scroll = WheelGlideController();
        addTearDown(scroll.dispose);
        keys = FocusNode();
        addTearDown(keys.dispose);
      });

      Widget field() => SizedBox(
        key: const ValueKey('field'),
        height: 50,
        child: EditableText(
          controller: TextEditingController(text: 'Both.'),
          focusNode: keys,
          style: const TextStyle(fontSize: 14, color: Color(0xFF000000)),
          cursorColor: const Color(0xFF000000),
          backgroundCursorColor: const Color(0xFF000000),
        ),
      );

      double fieldTop(WidgetTester tester) =>
          tester.getTopLeft(find.byType(EditableText)).dy;

      /// The list with your field under its one row, then with a row [tall]
      /// between the two; and where the field stood before that came.
      /// All of it is under a head [head] tall in the same scroll.
      Future<double> comes(
        WidgetTester tester, {
        required double tall,
        double head = 0,
      }) async {
        await tester.pumpWidget(
          listOf([row(1), field()], scroll, told: false, head: head),
        );
        keys.requestFocus();
        await tester.pump();
        final stood = fieldTop(tester);
        await tester.pumpWidget(
          listOf(
            [
              row(1),
              SizedBox(key: const ValueKey('comment'), height: tall),
              field(),
            ],
            scroll,
            told: false,
            head: head,
          ),
        );
        await settle(tester);
        return stood;
      }

      testWidgets(
        'when a row 200 tall comes between them, less than the view has room for, '
        'then the field stands where it stood (A721).',
        (tester) async {
          final stood = await comes(tester, tall: 200);

          expect(fieldTop(tester), moreOrLessEquals(stood, epsilon: .5));
        },
      );

      testWidgets('when a row 900 tall comes between them, '
          'then the field stands where it stood (A721).', (tester) async {
        final stood = await comes(tester, tall: 900);

        expect(fieldTop(tester), moreOrLessEquals(stood, epsilon: .5));
      });

      testWidgets(
        'when a row 900 tall comes between them, all under a head 80 tall that scrolls away with them, '
        'then the field stands where it stood (A721).',
        (tester) async {
          final stood = await comes(tester, tall: 900, head: 80);

          expect(fieldTop(tester), moreOrLessEquals(stood, epsilon: .5));
        },
      );

      testWidgets(
        'when a row 200 tall comes between them, then another over that, out of sight, '
        'then the field stands where it stood (A721).',
        (tester) async {
          final stood = await comes(tester, tall: 200);

          await tester.pumpWidget(
            listOf(
              [
                row(1),
                const SizedBox(key: ValueKey('earlier'), height: 200),
                const SizedBox(key: ValueKey('comment'), height: 200),
                field(),
              ],
              scroll,
              told: false,
            ),
          );
          await settle(tester);

          expect(fieldTop(tester), moreOrLessEquals(stood, epsilon: .5));
        },
      );

      testWidgets(
        'when a row 200 tall comes between them, and you leave the field, '
        'then its row stands where it stood, as what you clicked does (A721).',
        (tester) async {
          final stood = await comes(tester, tall: 200);

          keys.unfocus();
          await settle(tester);

          expect(fieldTop(tester), moreOrLessEquals(stood, epsilon: .5));
        },
      );

      testWidgets(
        'when a row 200 tall comes between them while a drag holds the list past its end, and the drag ends, '
        'then the field stands where it stood before the drag (A721).',
        (tester) async {
          const bounces = BouncingScrollPhysics(
            parent: AlwaysScrollableScrollPhysics(),
          );
          await tester.pumpWidget(
            listOf([row(1), field()], scroll, told: false, physics: bounces),
          );
          keys.requestFocus();
          await tester.pump();
          final stood = fieldTop(tester);

          final drag = await tester.startGesture(const Offset(400, 500));
          await drag.moveBy(const Offset(0, -40));
          await drag.moveBy(const Offset(0, -60));
          await tester.pump();
          final held = fieldTop(tester);
          await tester.pumpWidget(
            listOf(
              [
                row(1),
                const SizedBox(key: ValueKey('comment'), height: 200),
                field(),
              ],
              scroll,
              told: false,
              physics: bounces,
            ),
          );
          await tester.pump(motionLimit);
          await drag.up();
          await settle(tester);

          expect(
            (past: held < stood, back: (fieldTop(tester) - stood).abs() < .5),
            (past: true, back: true),
          );
        },
      );

      testWidgets(
        'when your cursor is in no field and a row 200 tall comes between them, '
        'then the field goes down by it, and the list has nothing to scroll (A721).',
        (tester) async {
          await tester.pumpWidget(
            listOf([row(1), field()], scroll, told: false),
          );
          final stood = fieldTop(tester);

          await tester.pumpWidget(
            listOf(
              [
                row(1),
                const SizedBox(key: ValueKey('comment'), height: 200),
                field(),
              ],
              scroll,
              told: false,
            ),
          );
          await settle(tester);

          expect(
            (
              down: fieldTop(tester) - stood,
              most: scroll.position.maxScrollExtent,
            ),
            (down: 200, most: 0),
          );
        },
      );

      testWidgets(
        'when a row 900 tall comes between them, and you scroll to its top and back to its end, '
        "then the field's row ends at the view's foot (A721).",
        (tester) async {
          await comes(tester, tall: 900);

          scroll.jumpTo(0);
          await tester.pump();
          scroll.jumpTo(scroll.position.maxScrollExtent);
          await tester.pump();

          expect(fieldTop(tester), moreOrLessEquals(600 - 50, epsilon: .5));
        },
      );
    },
  );
}
