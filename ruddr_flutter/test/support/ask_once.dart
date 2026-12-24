import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/ask_once.dart';

import 'motion.dart' show drawnOpacityOf;

// What can't be undone, asked once (S574; unpair/p1 B): a subscription's
// Remove and a phone's Unpair, in place on the desktop, at the screen's
// centre on the phone, as the phone's Reset now and a chat's Delete (L538).

/// The question that shows.
final question = find.byType(AskedOnce);

/// What [finder] finds in the question.
Finder inQuestion(Finder finder) =>
    find.descendant(of: question, matching: finder);

/// The question's box: at the phone's centre, its surface and its line.
final questionBox = find
    .ancestor(of: question, matching: find.byType(DecoratedBox))
    .first;

/// How far [questionBox]'s centre stands from the window's.
Offset questionOffCentre(WidgetTester tester) =>
    tester.getCenter(questionBox) -
    (tester.view.physicalSize / tester.view.devicePixelRatio).center(
      Offset.zero,
    );

/// The words the question reads, in order, its buttons' last.
List<String> questionWords(WidgetTester tester) => [
  for (final element in inQuestion(find.byType(RichText)).evaluate())
    if ((element.widget as RichText).text.toPlainText() case final words
        when words.isNotEmpty)
      words,
];

/// Whether the question at the phone's centre dims the whole screen: its
/// scrim reaches each of the window's sides, drawn whole.
bool screenDimmed(WidgetTester tester) {
  final scrimColour = Palette.of(tester.element(question)).scrim;
  final scrim = find.descendant(
    of: find.ancestor(of: question, matching: find.byType(Stack)).first,
    matching: find.byWidgetPredicate(
      (widget) => widget is ColoredBox && widget.color == scrimColour,
    ),
  );
  final dims = tester.getRect(scrim);
  final window =
      Offset.zero & tester.view.physicalSize / tester.view.devicePixelRatio;
  return dims.inflate(.5).contains(window.topLeft) &&
      dims.inflate(.5).contains(window.bottomRight) &&
      drawnOpacityOf(tester, scrim) == 1;
}
