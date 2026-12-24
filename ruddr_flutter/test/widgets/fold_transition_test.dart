import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/motion.dart';

/// A line in a fold that [opening] opens, whose ground reaches [past] it, as
/// a line's ground under the pointer does.
Widget foldAround(Animation<double> opening, {required EdgeInsets past}) =>
    Directionality(
      textDirection: TextDirection.ltr,
      child: Center(
        child: SizedBox(
          width: 200,
          child: FoldTransition(
            sizeFactor: opening,
            alignment: Alignment.topLeft,
            child: lineReaching(past),
          ),
        ),
      ),
    );

/// A [Fold] that cuts what it shows once open or not, as [cutsOpen] says,
/// opening [line] as it comes, or folding it away as it goes for null, down or
/// across a row, as [axis] says.
Widget foldOf(
  Widget? line, {
  required bool cutsOpen,
  Axis axis = Axis.vertical,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: const MediaQueryData(),
    child: Center(
      child: SizedBox(
        width: 200,
        child: Fold(axis: axis, cutsOpen: cutsOpen, child: line),
      ),
    ),
  ),
);

void main() {
  testWidgets("Given an empty fold that doesn't cut what it shows once open, "
      'when it opens a line whose ground reaches 6 px past its sides and 2 px above and below it, '
      'then once open, the ground shows whole.', (tester) async {
    await tester.pumpWidget(foldOf(null, cutsOpen: false));

    await tester.pumpWidget(
      foldOf(
        lineReaching(const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
        cutsOpen: false,
      ),
    );
    await tester.pump(motionLimit);

    final ground = tester.getRect(find.byKey(groundKey));
    expect(uncutOf(tester, find.byKey(groundKey)).intersect(ground), ground);
  });

  testWidgets(
    "Given an empty fold across a row that doesn't cut what it shows once open, "
    'when it opens a line whose ground reaches 6 px past its sides and 2 px above and below it, '
    'then once open, the ground shows whole.',
    (tester) async {
      await tester.pumpWidget(
        foldOf(null, cutsOpen: false, axis: Axis.horizontal),
      );

      await tester.pumpWidget(
        foldOf(
          lineReaching(const EdgeInsets.symmetric(horizontal: 6, vertical: 2)),
          cutsOpen: false,
          axis: Axis.horizontal,
        ),
      );
      await tester.pump(motionLimit);

      final ground = tester.getRect(find.byKey(groundKey));
      expect(uncutOf(tester, find.byKey(groundKey)).intersect(ground), ground);
    },
  );

  testWidgets('Given an open fold around a line whose ground reaches 6 px '
      'past its sides and 2 px above and below it, '
      'when it folds halfway, '
      'then the ground shows only within the fold.', (tester) async {
    final opening = AnimationController(vsync: const TestVSync(), value: 1);
    addTearDown(opening.dispose);
    await tester.pumpWidget(
      foldAround(
        opening,
        past: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
    );

    opening.value = 0.5;
    await tester.pump();

    expect(
      uncutOf(tester, find.byKey(groundKey)),
      tester.getRect(find.byType(FoldTransition)),
    );
  });
}
