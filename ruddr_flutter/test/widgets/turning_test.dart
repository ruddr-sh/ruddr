import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/turning.dart';

// An icon that asked for work turns until the work is done (motion.md,
// *Nothing else moves*; design page 79's `.si-spin`), on the loops' clock,
// and stands still under reduced motion.

/// How far the ring has turned, in radians, from upright.
double turnOf(WidgetTester tester) {
  final turn = tester
      .widget<Transform>(
        find.descendant(
          of: find.byType(Turning),
          matching: find.byType(Transform),
        ),
      )
      .transform;
  return math.atan2(turn.entry(1, 0), turn.entry(0, 0));
}

/// A ring 12 across, turning, with motion as [reduced] says.
Widget ring({required bool reduced}) => MediaQuery(
  data: MediaQueryData(disableAnimations: reduced),
  child: const Center(
    child: TurningRing(
      size: 12,
      ring: Color(0xFFD9DADF),
      lead: Color(0xFF5C5F66),
    ),
  ),
);

/// Lets [time] pass, a loop's step at a time.
Future<void> pass(WidgetTester tester, Duration time) async {
  const step = Duration(milliseconds: 50);
  for (var passed = Duration.zero; passed < time; passed += step) {
    await tester.pump(step);
  }
}

void main() {
  testWidgets('Given a turning ring, '
      'when a quarter of a second passes, '
      'then it has turned from upright.', (tester) async {
    await tester.pumpWidget(ring(reduced: false));

    await pass(tester, const Duration(milliseconds: 250));

    expect(turnOf(tester).abs(), greaterThan(0));
  });

  testWidgets('Given a turning ring under reduced motion, '
      'when a quarter of a second passes, '
      'then it stands upright.', (tester) async {
    await tester.pumpWidget(ring(reduced: true));

    await pass(tester, const Duration(milliseconds: 250));

    expect(turnOf(tester), 0);
  });
}
