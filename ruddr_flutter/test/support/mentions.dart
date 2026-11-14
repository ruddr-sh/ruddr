import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/mentions.dart';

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

/// The names of the agents the list shows, top to bottom.
List<String> namesListed(WidgetTester tester) => [
  for (final row in tester.widgetList<Semantics>(mentionRows))
    row.properties.label!,
];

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
