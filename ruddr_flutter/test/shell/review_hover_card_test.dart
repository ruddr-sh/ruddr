import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart' show ReviewHover;

import '../support/motion.dart' show settle;
import '../support/phone.dart' show pumpFrame;

// What a name's language says, in its hover card (A102), reads clean at its
// edges (the owner, 2026-12-16: "Seems we need a margin here to avoid
// cutting on the very edges of the box. Scroll also seems to jump instead
// of roll the content inside the box"; L431): its words scroll inside room
// of their own, never against the box's edges, and the wheel rolls them, as
// every list's does.

/// What a name's language says, longer than the hover's room: twelve
/// paragraphs.
final _long = [
  for (var at = 1; at <= 12; at++)
    'Paragraph $at of what the name\'s language says of it, long enough to '
        'take its own line.',
].join('\n\n');

/// The hover saying [text] of `projectFolders`, at the top of a room
/// [high] tall.
Widget _hoverIn(String text, {required double high}) => Align(
  alignment: Alignment.topCenter,
  child: SizedBox(
    height: high,
    child: Align(
      alignment: Alignment.topCenter,
      child: ReviewHover(text, name: 'projectFolders'),
    ),
  ),
);

/// The hover's box.
Rect _box(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byType(ReviewHover),
        matching: find.byType(DecoratedBox),
      )
      .first,
);

/// Where the hover's words scroll, and are cut.
Finder get _scroll => find
    .descendant(of: find.byType(ReviewHover), matching: find.byType(Scrollable))
    .first;

/// How far the hover's words have scrolled.
double _scrolled(WidgetTester tester) =>
    tester.state<ScrollableState>(_scroll).position.pixels;

/// Turns a notch of the mouse's wheel over the hover's words, [by] down,
/// and gives how far they've scrolled a frame in, and once settled
/// (mechanics only).
Future<({double aFrameIn, double settled})> _turnWheel(
  WidgetTester tester, {
  required double by,
}) async {
  final wheel = TestPointer(1, PointerDeviceKind.mouse);
  await tester.sendEventToBinding(wheel.hover(tester.getCenter(_scroll)));
  await tester.sendEventToBinding(wheel.scroll(Offset(0, by)));
  await tester.pump();
  await tester.pump(const Duration(milliseconds: 16));
  final aFrameIn = _scrolled(tester);
  await settle(tester);
  return (aFrameIn: aFrameIn, settled: _scrolled(tester));
}

void main() {
  group('Given a hover whose words run past its room, 200 tall,', () {
    testWidgets(
      'when it shows, '
      'then its words scroll inside its box with room on each of its sides.',
      (tester) async {
        await pumpFrame(tester, _hoverIn(_long, high: 200));

        final box = _box(tester);
        final scroll = tester.getRect(_scroll);
        expect(
          (
            left: scroll.left > box.left,
            top: scroll.top > box.top,
            right: scroll.right < box.right,
            bottom: scroll.bottom < box.bottom,
          ),
          (left: true, top: true, right: true, bottom: true),
        );
      },
    );

    group('when a notch of the wheel turns over it, 40 down,', () {
      testWidgets('then a frame in, its words have rolled part of the way.', (
        tester,
      ) async {
        await pumpFrame(tester, _hoverIn(_long, high: 200));

        final (:aFrameIn, settled: _) = await _turnWheel(tester, by: 40);

        expect(aFrameIn, allOf(greaterThan(0), lessThan(40)));
      });

      testWidgets('then once settled, they have rolled the notch\'s 40.', (
        tester,
      ) async {
        await pumpFrame(tester, _hoverIn(_long, high: 200));

        final (aFrameIn: _, :settled) = await _turnWheel(tester, by: 40);

        expect(settled, 40);
      });
    });
  });
}
