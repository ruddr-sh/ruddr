import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';

/// Shows [line] alone, in the light theme.
Future<void> showLine(WidgetTester tester, Widget line) => tester.pumpWidget(
  MaterialApp(
    theme: AppTheme.light,
    home: Material(child: Center(child: line)),
  ),
);

/// Words with each mark a message's Markdown carries (A69): bold, code and a
/// link on their first line, then a list and a code block.
const markedWords =
    '**Bold** words, `code` and a [link](https://example.com/marks)\n'
    '\n'
    '- a listed item\n'
    '\n'
    '```\n'
    'a code line\n'
    '```';

/// What each paragraph under [within] draws, in their order: its words, each
/// run drawn apart from its paragraph's type between marks, `<b>` semibold
/// or bolder, `<i>` italic, `<s>` struck through and `<u>` underlined, and
/// any in the code's type between `<code>` marks; a list's disc as `•`, and
/// what a paragraph holds as a widget, such as a code span, in its place.
List<String> drawnMarks(WidgetTester tester, Finder within) {
  final drawn = <String>[];
  void visit(Element element) {
    if (element.widget is RichText) {
      drawn.add(_drawnIn(element));
    } else {
      element.visitChildren(visit);
    }
  }

  for (final element in within.evaluate()) {
    visit(element);
  }
  return [
    for (final paragraph in drawn)
      if (paragraph.isNotEmpty) paragraph,
  ];
}

/// The paragraph [element] draws, a [RichText]'s, with what its widgets draw
/// in their places.
String _drawnIn(Element element) {
  final widgets = <String>[];
  element.visitChildren((child) {
    final under = <String>[];
    void visit(Element element) {
      if (element.widget is ListDisc) {
        under.add('•');
      } else if (element.widget is RichText) {
        under.add(_drawnIn(element));
      } else {
        element.visitChildren(visit);
      }
    }

    visit(child);
    widgets.add(under.join());
  });
  final root = (element.widget as RichText).text;
  final runs = <(String, String)>[];
  var widget = 0;
  void visit(InlineSpan span, TextStyle style) {
    switch (span) {
      case TextSpan(:final text, :final children):
        final own = span.style == null ? style : style.merge(span.style);
        if (text != null && text.isNotEmpty) {
          runs.add((text, _marksOf(own, root.style ?? const TextStyle())));
        }
        for (final child in children ?? const <InlineSpan>[]) {
          visit(child, own);
        }
      case WidgetSpan():
        if (widget < widgets.length) runs.add((widgets[widget], ''));
        widget++;
      default:
        break;
    }
  }

  visit(root, root.style ?? const TextStyle());
  final drawn = StringBuffer();
  var index = 0;
  while (index < runs.length) {
    final marks = runs[index].$2;
    final words = StringBuffer();
    while (index < runs.length && runs[index].$2 == marks) {
      words.write(runs[index].$1);
      index++;
    }
    final tags = marks.isEmpty ? const <String>[] : marks.split(' ');
    drawn
      ..writeAll(tags.map((tag) => '<$tag>'))
      ..write(words)
      ..writeAll(tags.reversed.map((tag) => '</$tag>'));
  }
  return drawn.toString();
}

/// How [style] is drawn apart from [paragraph], its paragraph's type, as
/// [drawnMarks] marks it.
String _marksOf(TextStyle style, TextStyle paragraph) {
  bool bold(TextStyle style) =>
      (style.fontWeight ?? FontWeight.w400).value >= FontWeight.w600.value;
  bool has(TextStyle style, TextDecoration line) =>
      style.decoration?.contains(line) ?? false;
  return [
    if (bold(style) && !bold(paragraph)) 'b',
    if (style.fontStyle == FontStyle.italic &&
        paragraph.fontStyle != FontStyle.italic)
      'i',
    if (has(style, TextDecoration.lineThrough) &&
        !has(paragraph, TextDecoration.lineThrough))
      's',
    if (has(style, TextDecoration.underline) &&
        !has(paragraph, TextDecoration.underline))
      'u',
    if (style.fontFamily == Fonts.code) 'code',
  ].join(' ');
}
