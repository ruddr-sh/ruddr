import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/toggle_switch.dart';

import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';

/// Compact when idle, [on] or off, which turns as it is tapped.
Widget turning({required bool on}) {
  var value = on;
  return MaterialApp(
    theme: AppTheme.light,
    home: Center(
      child: StatefulBuilder(
        builder: (context, setState) => ToggleSwitch(
          on: value,
          label: 'Compact when idle',
          onChanged: (next) => setState(() => value = next),
        ),
      ),
    ),
  );
}

/// Where the switch's knob is drawn: the innermost box on its track.
Rect knobOf(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byType(AnimatedContainer),
        matching: find.byType(Container),
      )
      .last,
);

/// Where the switch's track is drawn.
Rect trackOf(WidgetTester tester) =>
    tester.getRect(find.byType(AnimatedContainer));

void main() {
  readsSemantics();

  testWidgets(
    'Given Compact when idle off, '
    'when it is tapped, '
    "then its knob slides to the track's other end within the motion limit.",
    (tester) async {
      await tester.pumpWidget(turning(on: false));
      final start = knobOf(tester);

      await tester.tap(find.byType(ToggleSwitch));
      await tester.pump();
      await tester.pump(midMotion);
      final sliding = knobOf(tester);
      final remaining = await settle(tester);
      final end = knobOf(tester);

      expect(start.center.dx, lessThan(trackOf(tester).center.dx));
      expect(
        sliding.center.dx,
        inExclusiveRange(start.center.dx, end.center.dx),
      );
      expect(end.center.dx, greaterThan(trackOf(tester).center.dx));
      expect(midMotion + remaining, lessThanOrEqualTo(motionLimit));
    },
  );

  testWidgets('Given reduced motion and Compact when idle off, '
      'when it is tapped, '
      "then its knob is at the track's other end on the next frame.", (
    tester,
  ) async {
    setReducedMotion(tester);
    await tester.pumpWidget(turning(on: false));

    await tester.tap(find.byType(ToggleSwitch));
    await tester.pump();
    final next = knobOf(tester);
    final moving = tester.hasRunningAnimations;

    expect(moving, isFalse);
    expect(next.center.dx, greaterThan(trackOf(tester).center.dx));
  });

  testWidgets('Given Compact when idle off, '
      'when a screen reader taps it, '
      'then it reads as on, by its words.', (tester) async {
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(turning(on: false));

    tester.semantics.tap(find.semantics.byLabel('Compact when idle'));
    await tester.pump();
    final read = find.semantics.byLabel('Compact when idle').evaluate().single;
    semantics.dispose();

    expect(
      read,
      isSemantics(
        label: 'Compact when idle',
        hasToggledState: true,
        isToggled: true,
        hasTapAction: true,
      ),
    );
  });
}
