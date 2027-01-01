import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';

import '../support/motion.dart';

const control = ValueKey('control');

/// How tall the system's bar at the window's top is, when it has one.
const bar = 40.0;

/// A window with a control at its foot, [lift] over it, whose popover
/// floats over it and holds [held] px.
Widget overTheFoot({
  required ValueNotifier<double> lift,
  required double held,
}) => MaterialApp(
  theme: AppTheme.light,
  home: ValueListenableBuilder<double>(
    valueListenable: lift,
    builder: (context, lift, child) => Padding(
      padding: EdgeInsets.only(bottom: lift),
      child: child,
    ),
    child: Align(
      alignment: Alignment.bottomRight,
      child: Popover(
        over: true,
        anchor: (context, toggle) => GestureDetector(
          key: control,
          behavior: HitTestBehavior.opaque,
          onTap: toggle,
          child: const SizedBox(width: 60, height: 24),
        ),
        panel: (context, close) =>
            PopPanel(width: 200, children: [SizedBox(height: held)]),
      ),
    ),
  ),
);

/// Sizes the window [size] logical px, under a system bar [top] px tall,
/// until the test ends.
void setWindow(WidgetTester tester, Size size, {double top = 0}) {
  tester.view.physicalSize = size;
  tester.view.devicePixelRatio = 1;
  tester.view.padding = FakeViewPadding(top: top);
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets(
    'Given a control at the foot of a window with a bar at its top, and a popover over it holding more than the room above it, '
    'when it opens, '
    'then it stays under the bar, its foot over the control, and what it holds scrolls.',
    (tester) async {
      setWindow(tester, const Size(800, 480), top: bar);
      final lift = ValueNotifier(0.0);
      addTearDown(lift.dispose);
      await tester.pumpWidget(overTheFoot(lift: lift, held: 600));

      await tester.tap(find.byKey(control));
      await tester.pump();
      await tester.pump(motionLimit);

      final panel = tester.getRect(find.byType(PopPanel));
      final scroll = tester.state<ScrollableState>(
        find.descendant(
          of: find.byType(PopPanel),
          matching: find.byType(Scrollable),
        ),
      );
      expect(panel.top, greaterThan(bar));
      expect(panel.bottom, lessThan(tester.getRect(find.byKey(control)).top));
      expect(scroll.position.maxScrollExtent, greaterThan(0));
    },
  );

  testWidgets("Given a popover open over a control at the window's foot, "
      'when the control moves up, '
      'then the popover follows it in the same frame, as far over it.', (
    tester,
  ) async {
    setWindow(tester, const Size(800, 600));
    final lift = ValueNotifier(0.0);
    addTearDown(lift.dispose);
    await tester.pumpWidget(overTheFoot(lift: lift, held: 100));
    await tester.tap(find.byKey(control));
    await tester.pump();
    await tester.pump(motionLimit);
    final before =
        tester.getRect(find.byKey(control)).top -
        tester.getRect(find.byType(PopPanel)).bottom;

    lift.value = 120;
    await tester.pump();

    final after =
        tester.getRect(find.byKey(control)).top -
        tester.getRect(find.byType(PopPanel)).bottom;
    expect(after, moreOrLessEquals(before));
  });
}
