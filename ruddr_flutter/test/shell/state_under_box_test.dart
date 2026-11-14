import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';

import '../support/captures.dart';
import '../support/quiet_fixtures.dart';
import '../support/state_strip.dart';

// Where things stand open over the thread and the message box under it (the
// owner, 2026-11-14: "it happens when the "where things stand" panel is
// opened and passes below the message box. This divider should no
// appear."; L110): a state taller than the thread goes under the box as the
// thread does, with no line above the box; a shorter one keeps its line at
// its foot.

/// The colour of the window's pixel [above] points over the message box's
/// top, 6 points in from the chat's start, inside the state's own margin.
Future<Color> aboveTheBox(WidgetTester tester, {double above = .5}) async {
  final box = tester.getRect(find.byType(Composer));
  final painted = await paintWindow(tester);
  return painted.at(
    Offset(tester.getRect(stateStrip).left + 6, box.top - above),
  );
}

void main() {
  testWidgets("Given Round 2's state open in a window 420 pixels tall, at "
      "the app's 1.1 pixels a point, taller than the thread, the box's top "
      '294.6 pixels down, past half a pixel, '
      'when the window is painted, '
      'then the pixel row the box starts in is the state, no line on it.', (
    tester,
  ) async {
    await showRound2(
      tester,
      QuietPage.backend(chats: QuietPage.chatsAtRest),
      window: const Size(1280, 420),
    );
    await openState(tester);

    final above = await aboveTheBox(tester);

    expect(above, Palette.of(tester.element(stateStrip)).page);
  });

  testWidgets("Given Round 2's state open in the quiet page's window, "
      'shorter than the thread, '
      'when the window is painted, '
      'then its foot keeps its line.', (tester) async {
    await showRound2(tester, QuietPage.backend(chats: QuietPage.chatsAtRest));
    await openState(tester);
    final foot = tester.getRect(statePlace).bottom;

    final painted = await paintWindow(tester);

    expect(
      painted.at(Offset(tester.getRect(stateStrip).left + 6, foot - .5)),
      isNot(Palette.of(tester.element(stateStrip)).page),
    );
  });

  testWidgets("Given Round 2's state closed in a window 420 points tall, "
      'when the window is painted, '
      'then the row above the message box is the thread, no line on it.', (
    tester,
  ) async {
    await showRound2(
      tester,
      QuietPage.backend(chats: QuietPage.chatsAtRest),
      window: const Size(1280, 420),
    );

    final above = await aboveTheBox(tester);

    expect(above, Palette.of(tester.element(stateStrip)).page);
  });
}
