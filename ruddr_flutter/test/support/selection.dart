import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/material.dart'
    show AdaptiveTextSelectionToolbar, RichText;
import 'package:flutter_test/flutter_test.dart';

// Selecting what you read outside the chat's thread (L144): a mouse's drag
// and right click on the desktop.

/// Drags a mouse from just inside the start of [from] to just inside the
/// end of [to], in one move, and lets go.
Future<void> dragAcross(
  WidgetTester tester, {
  required Finder from,
  required Finder to,
}) async {
  final mouse = await tester.startGesture(
    tester.getRect(from).centerLeft + const Offset(1, 0),
    kind: PointerDeviceKind.mouse,
  );
  await tester.pump();
  await mouse.moveTo(tester.getRect(to).centerRight - const Offset(1, 0));
  await tester.pump();
  await mouse.up();
  await tester.pump();
}

/// The paragraph that draws the words [text] finds, a text's own or, in a
/// selection, the one under its text cursor's region.
RenderParagraph paragraphOf(WidgetTester tester, Finder text) =>
    tester.renderObject<RenderParagraph>(
      find.descendant(
        of: text,
        matching: find.byType(RichText),
        matchRoot: true,
      ),
    );

/// The item [label] in a selection's menu, as Copy or Search.
Finder inMenu(String label) => find.descendant(
  of: find.byType(AdaptiveTextSelectionToolbar),
  matching: find.text(label),
);

/// Right-clicks the middle of [finder], as a selection's menu opens.
Future<void> rightClick(WidgetTester tester, Finder finder) async {
  final mouse = await tester.startGesture(
    tester.getCenter(finder),
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await mouse.up();
  await tester.pump();
}
