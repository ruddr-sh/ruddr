import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';
import 'package:ruddr_flutter/src/widgets/checks_ring.dart';
import 'package:ruddr_flutter/src/widgets/kept_paint.dart';

// The rings around a face as they're painted: a pull request's checks'
// ([ChecksRing]), and the dashed one of a working agent that says nothing new
// ([Avatar.quiet]).

/// How many of its checks a ring paints as passed, in green, as failed, in red,
/// and as to go, faint.
typedef PaintedRing = ({int passed, int failed, int toGo});

/// What the [ChecksRing] that [ring] finds paints now, each part as so many of the
/// checks it's given; null where it paints nothing.
PaintedRing? paintedRing(WidgetTester tester, Finder ring) {
  final paint = find
      .descendant(of: ring, matching: find.byType(CustomPaint))
      .first;
  final arcs = arcsOf(
    tester.widget<CustomPaint>(paint).painter!,
    tester.getSize(paint),
  );
  if (arcs.isEmpty) return null;
  final palette = Palette.of(tester.element(ring));
  final inks = [
    for (final ink in [palette.positive, palette.negative, palette.line2])
      ink.toARGB32(),
  ];
  if (arcs.any((arc) => !inks.contains(arc.ink))) {
    throw TestFailure('A ring in none of its three colours: $arcs');
  }
  final all = tester.widget<ChecksRing>(ring).checks?.checks ?? 0;
  final [passed, failed, toGo] = [
    for (final ink in inks)
      arcs
          .where((arc) => arc.ink == ink)
          .fold(0.0, (sum, arc) => sum + arc.part),
  ];
  return (
    passed: (passed * all).round(),
    failed: (failed * all).round(),
    toGo: (toGo * all).round(),
  );
}

/// Whether each avatar in what [within] finds paints the dashed ring, in their
/// order.
List<bool> dashedIn(WidgetTester tester, Finder within) {
  final avatars = find.descendant(of: within, matching: find.byType(Avatar));
  return [
    for (var i = 0; i < avatars.evaluate().length; i++)
      if (find
              .descendant(of: avatars.at(i), matching: find.byType(KeptPaint))
              .first
          case final face)
        // Its dashes are arcs, and nothing else of a face is.
        arcsOf(
          tester.widget<KeptPaint>(face).painter,
          tester.getSize(face),
        ).isNotEmpty,
  ];
}

/// An arc that's painted: its [ink], as a screen has it, of 8 bits a channel, and
/// the [part] of its circle it takes, of 1.
typedef PaintedArc = ({int ink, double part});

/// The arcs that [painter] paints in [size], in the order it paints them.
List<PaintedArc> arcsOf(CustomPainter painter, Size size) {
  final canvas = TestRecordingCanvas();
  painter.paint(canvas, size);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawArc)
        switch (call.invocation.positionalArguments) {
          [_, _, final double sweep, _, final Paint paint] => (
            ink: paint.color.toARGB32(),
            part: sweep / (2 * math.pi),
          ),
          _ => throw TestFailure('An arc with no sweep'),
        },
  ];
}
