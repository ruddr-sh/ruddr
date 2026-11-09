import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/motion.dart';

const groundKey = ValueKey('ground');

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
            child: SizedBox(
              height: 40,
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Positioned.fill(
                    left: -past.left,
                    top: -past.top,
                    right: -past.right,
                    bottom: -past.bottom,
                    child: const ColoredBox(
                      key: groundKey,
                      color: Color(0xFF000000),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );

void main() {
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
