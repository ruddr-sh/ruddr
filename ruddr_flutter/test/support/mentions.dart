import 'package:flutter/rendering.dart' show BoxParentData;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart';

import 'motion.dart' show motionLimit;

// The list @ opens in a box, and the mentions it makes (A85).

/// The list @ opens, while it shows.
final mentionList = find.byType(MentionList);

/// Its rows, top to bottom, as a screen reader has each.
Finder get mentionRows => find.descendant(
  of: mentionList,
  matching: find.byWidgetPredicate(
    (widget) => widget is Semantics && (widget.properties.button ?? false),
  ),
);

/// The ground an agent's row [row] finds stands on, in the @ list or in
/// Send to an agent, as it is drawn: its own box's, the first under it.
Color? groundOf(WidgetTester tester, Finder row) =>
    (tester
                .widget<Container>(
                  find
                      .descendant(of: row, matching: find.byType(Container))
                      .first,
                )
                .decoration
            as BoxDecoration?)
        ?.color;

/// The names of the agents the list shows, top to bottom.
List<String> namesListed(WidgetTester tester) => [
  for (final row in tester.widgetList<Semantics>(mentionRows))
    row.properties.label!,
];

/// The names of the agents on the list's rows that a screen reader comes to as
/// it goes through the window, in the order it reads them.
List<String> namesHeard(WidgetTester tester) {
  final rows = {
    for (var at = 0; at < mentionRows.evaluate().length; at++)
      tester.getSemantics(mentionRows.at(at)).id,
  };
  return [
    for (final node in tester.semantics.simulatedAccessibilityTraversal())
      if (rows.contains(node.id)) node.label,
  ];
}

/// Every line the list draws, top to bottom: its parts' headings, and each
/// row's name, what it is and how it stands.
List<String> linesListed(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(
    find.descendant(of: mentionList, matching: find.byType(RichText)),
  ))
    text.text.toPlainText(),
];

/// The words the list draws bold in its line that reads [line].
List<String> boldListed(WidgetTester tester, String line) {
  final text = tester.widget<RichText>(
    find.descendant(
      of: mentionList,
      matching: find.byWidgetPredicate(
        (widget) => widget is RichText && widget.text.toPlainText() == line,
      ),
    ),
  );
  final bold = <String>[];
  text.text.visitChildren((span) {
    if (span is TextSpan &&
        span.style?.fontWeight == FontWeight.w700 &&
        span.text != null) {
      bold.add(span.text!);
    }
    return true;
  });
  return bold;
}

/// The chip of the mention named [name] under [where].
Finder chipNamed(String name, {Finder? where}) => find.ancestor(
  of: where == null
      ? find.text(name)
      : find.descendant(of: where, matching: find.text(name)),
  matching: find.byType(MentionChip),
);

/// The weight [field] draws the run of its words that holds [words] in.
FontWeight? weightInField(WidgetTester tester, Finder field, String words) {
  FontWeight? found;
  void visit(InlineSpan span, TextStyle? outer) {
    final style = outer?.merge(span.style) ?? span.style;
    if (span is! TextSpan) return;
    if (found == null && (span.text?.contains(words) ?? false)) {
      found = style?.fontWeight ?? FontWeight.w400;
    }
    for (final child in span.children ?? const <InlineSpan>[]) {
      visit(child, style);
    }
  }

  visit(tester.state<EditableTextState>(field).renderEditable.text!, null);
  return found;
}

/// How far the list has grown in: its opacity, which grows with it.
double listGrown(WidgetTester tester) => tester
    .widget<FadeTransition>(
      find
          .ancestor(of: mentionList, matching: find.byType(FadeTransition))
          .first,
    )
    .opacity
    .value;

/// Where the list stands as it's laid out, before its fold scales it, and,
/// while it folds or grows, the point it folds back to, both in the window
/// (A281): `stands x,y` and `from x,y`, read from the box it floats in.
({String stands, String? from}) listPlaceOf(WidgetTester tester) {
  final faded = tester.renderObject<RenderBox>(
    find.ancestor(of: mentionList, matching: find.byType(FadeTransition)).first,
  );
  final float = faded.parent! as RenderBox;
  final stands = (faded.parentData! as BoxParentData).offset;
  final transform = Matrix4.identity();
  float.applyPaintTransform(faded, transform);
  // How far across it's scaled: its fold scales it across and down alike.
  final scale = transform.entry(0, 0);
  final moved = transform.getTranslation();
  final origin = float.localToGlobal(Offset.zero);
  String at(Offset point) =>
      '${point.dx.toStringAsFixed(1)},${point.dy.toStringAsFixed(1)}';
  return (
    stands: at(origin + stands),
    from: scale >= 1
        ? null
        : at(
            origin + (Offset(moved.x, moved.y) - stands * scale) / (1 - scale),
          ),
  );
}

/// [listPlaceOf] on each frame the list folds on, from the frame its fold
/// starts until it's gone, a frame every [step], for no longer than
/// [motionLimit].
Future<List<({String stands, String? from})>> listFoldOf(
  WidgetTester tester, {
  Duration step = const Duration(milliseconds: 16),
}) async {
  final frames = <({String stands, String? from})>[];
  for (
    var passed = Duration.zero;
    passed <= motionLimit && mentionList.evaluate().isNotEmpty;
    passed += step
  ) {
    frames.add(listPlaceOf(tester));
    await tester.pump(step);
  }
  return frames;
}
