import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';

import '../support/builds.dart';
import '../support/motion.dart';

// A210: each child of a glide column is a layer of its own, which the glide
// places again as the child moves, painting none of it.

/// A row of [height], keyed by [name].
Widget row(String name, {double height = 40}) =>
    SizedBox(key: ValueKey(name), height: height, child: Text(name));

/// A column of [rows], in their order.
Widget column(List<String> rows) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 200,
      child: GlideColumn(children: [for (final name in rows) row(name)]),
    ),
  ),
);

/// The row named [name] itself, not the slot the column holds it in.
Finder rowOf(String name) => find.byWidgetPredicate(
  (widget) => widget is SizedBox && widget.key == ValueKey(name),
);

void main() {
  testWidgets('Given a column of Alpha, Beta and Gamma, '
      'when Gamma moves to the top and the column glides, '
      'then Alpha glides down, painting nothing.', (tester) async {
    await tester.pumpWidget(column(['Alpha', 'Beta', 'Gamma']));
    final stood = tester.getTopLeft(rowOf('Alpha')).dy;

    final work = await workUnder(rowOf('Alpha'), () async {
      await tester.pumpWidget(column(['Gamma', 'Alpha', 'Beta']));
      await tester.pump(midMotion);
    });

    expect(
      (tester.getTopLeft(rowOf('Alpha')).dy > stood, work.painted),
      (true, 0),
    );
  });
}
