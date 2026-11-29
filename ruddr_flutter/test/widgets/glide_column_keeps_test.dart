import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';

import '../support/motion.dart';

// A181: a column that keeps the rows that leave it holds each, once folded
// away, built and out of sight, and one that comes back opens as it stood.

/// A row of [height], keyed by [name].
Widget row(String name, {double height = 40}) =>
    SizedBox(key: ValueKey(name), height: height, child: Text(name));

/// A column of [rows] that keeps those of [keeps] once they leave it.
Widget column(List<String> rows, {required Set<String> keeps}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Align(
        alignment: Alignment.topLeft,
        child: SizedBox(
          width: 200,
          child: GlideColumn(
            keeps: (key) =>
                key is ValueKey<String> && keeps.contains(key.value),
            children: [for (final name in rows) row(name)],
          ),
        ),
      ),
    );

void main() {
  group('Given a column of Alpha, Beta and Gamma that keeps Beta,', () {
    testWidgets('when Beta leaves and folds away, '
        'then it stays built, out of sight, and Gamma stands under Alpha.', (
      tester,
    ) async {
      await tester.pumpWidget(
        column(['Alpha', 'Beta', 'Gamma'], keeps: {'Beta'}),
      );

      await tester.pumpWidget(column(['Alpha', 'Gamma'], keeps: {'Beta'}));
      await tester.pump(motionLimit);

      expect(
        (
          find.text('Beta').evaluate().length,
          find.text('Beta', skipOffstage: false).evaluate().length,
          tester.getTopLeft(find.text('Gamma')).dy,
        ),
        (0, 1, tester.getBottomLeft(find.text('Alpha')).dy),
      );
    });

    testWidgets('when Beta leaves, folds away and comes back, '
        'then it opens as the same element it was.', (tester) async {
      await tester.pumpWidget(
        column(['Alpha', 'Beta', 'Gamma'], keeps: {'Beta'}),
      );
      final was = tester.element(find.text('Beta'));
      await tester.pumpWidget(column(['Alpha', 'Gamma'], keeps: {'Beta'}));
      await tester.pump(motionLimit);

      await tester.pumpWidget(
        column(['Alpha', 'Beta', 'Gamma'], keeps: {'Beta'}),
      );
      await tester.pump(motionLimit);

      expect(identical(tester.element(find.text('Beta')), was), isTrue);
    });

    testWidgets(
      'when Beta leaves, folds away, and the column keeps it no more, '
      'then it goes, kept until then.',
      (tester) async {
        await tester.pumpWidget(
          column(['Alpha', 'Beta', 'Gamma'], keeps: {'Beta'}),
        );
        await tester.pumpWidget(column(['Alpha', 'Gamma'], keeps: {'Beta'}));
        await tester.pump(motionLimit);
        final kept = find.text('Beta', skipOffstage: false).evaluate().length;

        await tester.pumpWidget(column(['Alpha', 'Gamma'], keeps: {}));

        expect(
          (kept, find.text('Beta', skipOffstage: false).evaluate().length),
          (1, 0),
        );
      },
    );
  });
}
