import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_column.dart';

import '../support/builds.dart';
import '../support/motion.dart';

// A323: a glide column builds again only the slots whose child, fold or
// room changed, so that its selection moving, as opening a chat moves the
// rail's, builds nothing of the children that stay.

/// A row of 40 px, keyed by [name], reading [words].
Widget row(String name, {String? words}) =>
    SizedBox(key: ValueKey(name), height: 40, child: Text(words ?? name));

/// A column of [rows], in their order, the one keyed by [selected] marked.
Widget column(List<Widget> rows, {required String selected}) => Directionality(
  textDirection: TextDirection.ltr,
  child: Align(
    alignment: Alignment.topLeft,
    child: SizedBox(
      width: 200,
      child: GlideColumn(
        selected: ValueKey(selected),
        selection: const ColoredBox(color: Color(0xFFDDDDDD)),
        children: rows,
      ),
    ),
  ),
);

/// The row named [name] itself, not the slot the column holds it in.
Finder rowOf(String name) => find.byWidgetPredicate(
  (widget) => widget is SizedBox && widget.key == ValueKey(name),
);

void main() {
  testWidgets('Given a column of Alpha, Beta and Gamma, Alpha selected, '
      'when the selection moves to Beta, '
      'then nothing that holds Gamma in the column builds.', (tester) async {
    final rows = [row('Alpha'), row('Beta'), row('Gamma')];
    await tester.pumpWidget(column(rows, selected: 'Alpha'));

    final builds = await buildsHolding<GlideColumn>(rowOf('Gamma'), () async {
      await tester.pumpWidget(column(rows, selected: 'Beta'));
      await tester.pump(motionLimit);
    });

    expect(builds, 0);
  });

  testWidgets('Given a column of Alpha, Beta and Gamma, Alpha selected, '
      'when the selection moves to Beta as Gamma comes reading Gamma again, '
      'then the column reads Gamma again.', (tester) async {
    final alpha = row('Alpha');
    final beta = row('Beta');
    await tester.pumpWidget(
      column([alpha, beta, row('Gamma')], selected: 'Alpha'),
    );

    await tester.pumpWidget(
      column([
        alpha,
        beta,
        row('Gamma', words: 'Gamma again'),
      ], selected: 'Beta'),
    );
    await tester.pump(motionLimit);

    expect(find.text('Gamma again'), findsOneWidget);
  });
}
