import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/long_turn.dart';
import '../support/motion.dart';

// A thread's scrollbar on the desktop says there's more above while the
// chat has history older than what's drawn, even when what's drawn fits the
// window, and nothing at the chat's start (L104; the owner, 2026-11-13: "my
// message and your first answer fit on the chat; then I can't scroll back
// because there is not scrollbar"). Each test runs on Windows, whose
// scrollbar the app's theme draws from its first build in this file.

/// The desktop the scrollbar shows on.
final desktop = TargetPlatformVariant.only(TargetPlatform.windows);

/// How much of its edge the thread's scrollbar's thumb covers, from 0 when
/// it shows none to 1 when it covers all of it.
double thumbShare(WidgetTester tester) {
  final bar = find.descendant(
    of: find.byType(ThreadView),
    matching: find.byWidgetPredicate(
      (widget) =>
          widget is CustomPaint && widget.foregroundPainter is ScrollbarPainter,
    ),
  );
  final paint = tester.renderObject<RenderCustomPaint>(bar);
  final painter = paint.foregroundPainter! as ScrollbarPainter;
  const steps = 100;
  var covered = 0;
  for (var step = 0; step <= steps; step++) {
    final y = paint.size.height * step / steps;
    final across = [
      for (var x = 0.5; x < 16; x++) Offset(paint.size.width - x, y),
    ];
    if (across.any(
      (at) => painter.hitTestOnlyThumbInteractive(at, PointerDeviceKind.mouse),
    )) {
      covered++;
    }
  }
  return covered / (steps + 1);
}

void main() {
  testWidgets(
    'Given Retry fix in a turn of yours whose calls fill 25 pages before your '
    'message that began it, open and read as far as it reads, what it draws '
    'fitting the window, the 21st page before the newest on its way, '
    'when you turn the wheel up over the thread, '
    "then the thread's scrollbar shows its thumb, shorter than its edge.",
    (tester) async {
      final api = longTurn(pages: 25, lead: inYourTurn)
        ..heldPages.add((1, 'p21'));
      await openRetryFix(tester, api);
      await readOn(tester);

      await turnWheel(tester, tester.getCenter(find.byType(ThreadView)), -120);
      await tester.pump(midMotion);
      await tester.pump(motionLimit);

      expect(thumbShare(tester), inExclusiveRange(0, 1));
    },
    variant: desktop,
  );

  testWidgets(
    'Given Retry fix in a turn of yours whose calls fill one page after your '
    "message, open at the chat's start, "
    'when you turn the wheel up over the thread, '
    "then the thread's scrollbar shows no thumb.",
    (tester) async {
      final api = longTurn(pages: 1, lead: inYourTurn);
      await openRetryFix(tester, api);
      await readOn(tester);

      await turnWheel(tester, tester.getCenter(find.byType(ThreadView)), -120);
      await tester.pump(midMotion);
      await tester.pump(motionLimit);

      expect(thumbShare(tester), 0);
    },
    variant: desktop,
  );
}
