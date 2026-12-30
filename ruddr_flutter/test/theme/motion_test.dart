import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/system.dart';

void main() {
  testWidgets('Given the system leaves animations on, '
      'when a widget reads its motion, '
      'then every duration lies within motion.md\'s 120 to 280 ms.', (
    tester,
  ) async {
    late Motion motion;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          motion = Motion.of(context);
          return const SizedBox();
        },
      ),
    );

    expect(
      [motion.short, motion.medium, motion.long].map((d) => d.inMilliseconds),
      everyElement(inInclusiveRange(120, 280)),
    );
  });

  testWidgets('Given the system asks for no animations, '
      'when a widget reads its motion, '
      'then every duration is zero.', (tester) async {
    setReducedMotion(tester);
    late Motion motion;
    await tester.pumpWidget(
      Builder(
        builder: (context) {
          motion = Motion.of(context);
          return const SizedBox();
        },
      ),
    );

    expect([
      motion.leastFade,
      motion.short,
      motion.medium,
      motion.long,
    ], everyElement(Duration.zero));
  });
}
