import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

export 'decisions_view.dart' show marksIn;

// How a chat's row draws its words, under what its Find marks or not (L651).

/// The weight and the colour the row [row] finds draws [words] in, where it
/// first has them.
({FontWeight? weight, Color? color}) lookOf(
  WidgetTester tester,
  Finder row,
  String words,
) {
  for (final text in tester.widgetList<RichText>(
    find.descendant(of: row, matching: find.byType(RichText)),
  )) {
    final at = text.text.toPlainText().indexOf(words);
    if (at < 0) continue;
    final style = _styleAt(text.text, at, const TextStyle(), 0).$1!;
    return (weight: style.fontWeight, color: style.color);
  }
  throw TestFailure('No row draws $words.');
}

/// The style [span], in [around], draws the letter [at] in, where its words
/// start [from] letters in, null when it's past them; and where they end.
(TextStyle?, int) _styleAt(
  InlineSpan span,
  int at,
  TextStyle around,
  int from,
) {
  final style = around.merge(span.style);
  if (span is! TextSpan) return (null, from + 1);
  var end = from + (span.text?.length ?? 0);
  if (at < end) return (style, end);
  for (final child in span.children ?? const <InlineSpan>[]) {
    final (found, ends) = _styleAt(child, at, style, end);
    if (found != null) return (found, ends);
    end = ends;
  }
  return (null, end);
}
