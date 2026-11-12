import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// A frame of a screen that draws sixty a second.
const frame = Duration(microseconds: 16667);

/// Pumps each frame of what moves until motion.md's limit, and returns what
/// each one threw, such as an overflow, in order.
Future<List<Object>> thrownFrameByFrame(WidgetTester tester) async {
  final thrown = <Object>[];
  for (var at = Duration.zero; at <= motionLimit; at += frame) {
    await tester.pump(frame);
    if (tester.takeException() case final error?) thrown.add(error);
  }
  return thrown;
}

void main() {
  testWidgets('Given the panel closed in a window of 1600 by 900, '
      'when P3 opens expanded over the window, '
      'then no frame of its opening overflows.', (tester) async {
    setWindowSize(tester, const Size(1600, 900));
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);

    openDecision(tester, DecisionsPage.p3.id, expanded: true);
    final thrown = await thrownFrameByFrame(tester);

    expect(thrown, isEmpty);
  });

  testWidgets('Given the panel closed in a window of 1280 by 800, '
      'when P3 opens expanded over the window, '
      'then no frame of its opening overflows.', (tester) async {
    setWindowSize(tester, const Size(1280, 800));
    await pumpApp(tester, backend: DecisionsPage.backend());
    await readDecisions(tester);

    openDecision(tester, DecisionsPage.p3.id, expanded: true);
    final thrown = await thrownFrameByFrame(tester);

    expect(thrown, isEmpty);
  });
}
