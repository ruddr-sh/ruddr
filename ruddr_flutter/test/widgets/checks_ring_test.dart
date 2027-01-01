import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/review_checks.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/checks_ring.dart';

import '../support/chat_on.dart' show ChartDepths;
import '../support/motion.dart';
import '../support/painted_ring.dart';

// The ring of a pull request's checks (A801; review.md, *The door says how its
// chat's pull request goes*): green for what passed, red for what failed, faint for
// what's to go, from the top around, and none with no checks.

const _across = 28.0;

/// Draws the ring of [checks], with motion as [reduced] says.
Future<void> _draws(
  WidgetTester tester,
  PullChecks? checks, {
  bool reduced = false,
}) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: MediaQuery(
      data: MediaQueryData(disableAnimations: reduced),
      child: Center(
        child: ChecksRing(checks: checks, across: _across, stroke: 2),
      ),
    ),
  ),
);

/// The ring's arcs, in the order it paints them now, from the top around.
List<PaintedArc> _painted(WidgetTester tester) {
  final paint = find.descendant(
    of: find.byType(ChecksRing),
    matching: find.byType(CustomPaint),
  );
  return arcsOf(
    tester.widget<CustomPaint>(paint).painter!,
    tester.getSize(paint),
  );
}

/// The part of the ring that [ink] takes, none where it isn't painted.
double _partOf(WidgetTester tester, Color ink) => _painted(tester)
    .where((arc) => arc.ink == ink.toARGB32())
    .fold(0, (sum, arc) => sum + arc.part);

void main() {
  final palette = Palette.light;

  testWidgets(
    'Given 45 checks of 48 that passed and 3 that failed, '
    'when their ring is drawn, '
    'then it is green for the 45 and red for the 3, in that order from the top.',
    (tester) async {
      await _draws(tester, ChartDepths.checks(passed: 45, failed: 3));

      final [passed, failed] = _painted(tester);
      expect(passed.ink, palette.positive.toARGB32());
      expect(passed.part, closeTo(45 / 48, .001));
      expect(failed.ink, palette.negative.toARGB32());
      expect(failed.part, closeTo(3 / 48, .001));
    },
  );

  testWidgets('Given 31 checks of 48 that passed and 17 that still run, '
      'when their ring is drawn, '
      'then it is green for the 31 and faint for the rest.', (tester) async {
    await _draws(tester, ChartDepths.checks(passed: 31, toGo: 17));

    final [passed, toGo] = _painted(tester);
    expect(passed.ink, palette.positive.toARGB32());
    expect(passed.part, closeTo(31 / 48, .001));
    expect(toGo.ink, palette.line2.toARGB32());
    expect(toGo.part, closeTo(17 / 48, .001));
  });

  testWidgets('Given 163 checks of 164 that passed and one that failed, '
      'when their ring is drawn, '
      "then the red is as long as the ring's line is wide at the least.", (
    tester,
  ) async {
    await _draws(tester, ChartDepths.checks(passed: 163, failed: 1));

    final long = _partOf(tester, palette.negative) * math.pi * (_across - 2);
    expect(long, greaterThanOrEqualTo(2 - .001));
    expect(
      _painted(tester).fold<double>(0, (sum, part) => sum + part.part),
      closeTo(1, .001),
    );
  });

  testWidgets('Given a pull request with no checks, '
      'when its ring is drawn, '
      'then nothing is painted, in the same room.', (tester) async {
    await _draws(tester, ChartDepths.checks());

    expect(_painted(tester), isEmpty);
    expect(tester.getSize(find.byType(ChecksRing)), const Size.square(_across));
  });

  testWidgets(
    'Given a ring of 12 checks of 48 that passed, the rest to go, '
    'when 36 have passed, '
    'then midway its green is on its way from one to the other, and it ends there within the motion limit.',
    (tester) async {
      await _draws(tester, ChartDepths.checks(passed: 12, toGo: 36));

      await _draws(tester, ChartDepths.checks(passed: 36, toGo: 12));
      await tester.pump(midMotion);
      final midway = _partOf(tester, palette.positive);
      await tester.pump(motionLimit);

      expect(midway, inExclusiveRange(12 / 48, 36 / 48));
      expect(_partOf(tester, palette.positive), closeTo(36 / 48, .001));
    },
  );

  testWidgets(
    'Given a pull request whose checks are not known, '
    'when they come, 24 of 48 passed, '
    'then midway the ring fades in where it stands, its green as long as it ends.',
    (tester) async {
      await _draws(tester, null);

      await _draws(tester, ChartDepths.checks(passed: 24, toGo: 24));
      await tester.pump();
      await tester.pump(midMotion);

      final [passed, _] = _painted(tester);
      expect(Color(passed.ink).a, inExclusiveRange(0, palette.positive.a));
      expect(passed.part, closeTo(24 / 48, .001));
    },
  );

  testWidgets(
    'Given a ring of 12 checks of 48 that passed, under reduced motion, '
    'when 36 have passed, '
    'then its green stands at the 36 in the next frame.',
    (tester) async {
      await _draws(
        tester,
        ChartDepths.checks(passed: 12, toGo: 36),
        reduced: true,
      );

      await _draws(
        tester,
        ChartDepths.checks(passed: 36, toGo: 12),
        reduced: true,
      );
      await tester.pump();

      expect(_partOf(tester, palette.positive), closeTo(36 / 48, .001));
    },
  );
}
