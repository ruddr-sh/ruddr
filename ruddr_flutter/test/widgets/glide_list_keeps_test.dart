import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import '../support/motion.dart';

// A421: a list that builds only what shows keeps the rows that leave it as a
// column does (A181): one it built stays, once folded away, built and out of
// sight, and opens as it stood when it comes back.

/// A row 40 tall, keyed by [name].
Widget _row(String name) =>
    SizedBox(key: ValueKey(name), height: 40, child: Text(name));

/// A scrolling list of [rows] that keeps those of [keeps] once they leave.
Widget _list(
  List<String> rows, {
  required Set<String> keeps,
  ScrollController? scroll,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: CustomScrollView(
      controller: scroll,
      slivers: [
        GlideList(
          keeps: (key) => key is ValueKey<String> && keeps.contains(key.value),
          children: [for (final name in rows) _row(name)],
        ),
      ],
    ),
  ),
);

/// Rows named "Row 1" on, a hundred of them, far more than the window shows.
final _hundred = [for (var row = 1; row <= 100; row++) 'Row $row'];

void main() {
  group('Given a list of Alpha, Beta and Gamma that keeps Beta,', () {
    testWidgets('when Beta leaves and folds away, '
        'then it stays built, out of sight, and Gamma stands under Alpha.', (
      tester,
    ) async {
      await tester.pumpWidget(
        _list(['Alpha', 'Beta', 'Gamma'], keeps: {'Beta'}),
      );

      await tester.pumpWidget(_list(['Alpha', 'Gamma'], keeps: {'Beta'}));
      await tester.pump(motionLimit);
      await tester.pump();

      expect(
        (
          find.text('Beta').evaluate().length,
          find.text('Beta', skipOffstage: false).evaluate().length,
          tester.getTopLeft(find.text('Gamma')).dy,
        ),
        (0, 1, tester.getTopLeft(find.text('Alpha')).dy + 40),
      );
    });

    testWidgets('when Beta leaves, folds away and comes back, '
        'then it opens as the same element it was.', (tester) async {
      await tester.pumpWidget(
        _list(['Alpha', 'Beta', 'Gamma'], keeps: {'Beta'}),
      );
      final was = tester.element(find.text('Beta'));
      await tester.pumpWidget(_list(['Alpha', 'Gamma'], keeps: {'Beta'}));
      await tester.pump(motionLimit);

      await tester.pumpWidget(
        _list(['Alpha', 'Beta', 'Gamma'], keeps: {'Beta'}),
      );
      await tester.pump(motionLimit);

      expect(identical(tester.element(find.text('Beta')), was), isTrue);
    });
  });

  testWidgets(
    'Given a list of Alpha, Beta, Gamma and Delta that keeps Beta, Beta gone and folded away, '
    'when Beta comes back under Delta, '
    "then it opens in at its place, at Delta's foot, rather than gliding down from where it stood.",
    (tester) async {
      await tester.pumpWidget(
        _list(['Alpha', 'Beta', 'Gamma', 'Delta'], keeps: {'Beta'}),
      );
      await tester.pumpWidget(
        _list(['Alpha', 'Gamma', 'Delta'], keeps: {'Beta'}),
      );
      await tester.pump(motionLimit);
      await tester.pump();

      await tester.pumpWidget(
        _list(['Alpha', 'Gamma', 'Delta', 'Beta'], keeps: {'Beta'}),
      );
      await tester.pump(midMotion);

      expect(
        tester.getTopLeft(find.text('Beta')).dy,
        moreOrLessEquals(tester.getBottomLeft(find.text('Delta')).dy),
      );
    },
  );

  testWidgets(
    'Given a list of a hundred rows that keeps each, Row 1 gone and folded away, scrolled to its end, where it builds Row 1 no more, '
    'when Row 1 comes back over them, '
    'then it comes whole at once, as a new row does where the list builds nothing, and nothing moves.',
    (tester) async {
      final scroll = ScrollController();
      addTearDown(scroll.dispose);
      await tester.pumpWidget(_list(_hundred, keeps: {..._hundred}));
      await tester.pumpWidget(
        _list([..._hundred.skip(1)], keeps: {..._hundred}, scroll: scroll),
      );
      await tester.pump(motionLimit);
      for (var each = 0; each < 4; each++) {
        scroll.jumpTo(scroll.position.maxScrollExtent);
        await tester.pump();
      }
      final built = find.text('Row 1', skipOffstage: false).evaluate().length;

      await tester.pumpWidget(
        _list(_hundred, keeps: {..._hundred}, scroll: scroll),
      );
      await tester.pump();

      expect((built, tester.hasRunningAnimations), (0, false));
    },
  );

  testWidgets('Given a list of a hundred rows, at its top, that keeps each, '
      'when all but the last leave, '
      'then it holds none of those it had not built.', (tester) async {
    await tester.pumpWidget(_list(_hundred, keeps: {..._hundred}));
    final built = {
      for (final row in find.byType(Text, skipOffstage: false).evaluate())
        (row.widget as Text).data!,
    };

    await tester.pumpWidget(_list(['Row 100'], keeps: {..._hundred}));
    await tester.pump(motionLimit);
    await tester.pump();

    expect(
      {
        for (final row in find.byType(Text, skipOffstage: false).evaluate())
          (row.widget as Text).data!,
      },
      {...built, 'Row 100'},
    );
    expect(built.length, lessThan(100));
  });
}
