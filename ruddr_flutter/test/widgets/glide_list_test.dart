import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/glide_list.dart';

import '../support/motion.dart';

// A GlideList moves what comes from past what it builds as it moves what
// goes there, and opens a run of new rows within the motion's time however
// they compare with what it holds (A161).

/// A scrolling GlideList of [rows] in order, each as tall as it says, row 4
/// labelled "Row 4".
Widget listOf(
  Iterable<({int row, double height})> rows, {
  bool glides = true,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: CustomScrollView(
      slivers: [
        GlideList(
          glides: glides,
          children: [
            for (final (:row, :height) in rows)
              SizedBox(
                key: ValueKey(row),
                height: height,
                child: Text('Row $row'),
              ),
          ],
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets('Given a list whose rows stand at once, of one 40 tall, '
      'when another as tall comes over it, '
      'then in the same frame it stands under that one, whole.', (
    tester,
  ) async {
    const last = (row: 1, height: 40.0);
    await tester.pumpWidget(listOf([last], glides: false));

    await tester.pumpWidget(
      listOf([(row: 0, height: 40.0), last], glides: false),
    );

    expect(tester.getRect(find.text('Row 1')).top, 40);
  });

  testWidgets('Given a list of 60 rows 50 tall, at its top, '
      'when row 40 moves to the top, '
      'then midway it is gliding up into its place from below.', (
    tester,
  ) async {
    final rows = [for (var row = 0; row < 60; row++) (row: row, height: 50.0)];
    await tester.pumpWidget(listOf(rows));

    await tester.pumpWidget(
      listOf([rows[40], ...rows.where((each) => each.row != 40)]),
    );
    await tester.pump();
    await tester.pump(midMotion);
    final midway = tester.getTopLeft(find.text('Row 40')).dy;
    await settle(tester);

    expect(midway, greaterThan(tester.getTopLeft(find.text('Row 40')).dy));
  });

  testWidgets('Given a list of one row 500 tall, '
      'when 60 rows 40 tall open under it, '
      "then once motion.md's limit has passed, nothing moves.", (tester) async {
    const tall = (row: 0, height: 500.0);
    await tester.pumpWidget(listOf([tall]));

    await tester.pumpWidget(
      listOf([
        tall,
        for (var row = 1; row <= 60; row++) (row: row, height: 40.0),
      ]),
    );
    await tester.pump();
    await tester.pump(motionLimit);

    expect(moving(tester), isFalse);
  });
}
