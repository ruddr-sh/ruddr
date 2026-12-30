import 'dart:ui' show BoxHeightStyle;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// An hour of 12 as the app draws it, its two parts never apart.
final _ofTwelve = RegExp(r'\b\d{1,2}:\d\d\u00A0[AP]M\b');

/// What each line in [place] that has an hour of 12 says, and those whose hour
/// isn't whole on one line: cut, wrapped, or past its box.
({List<String> say, List<String> cut}) hoursIn(
  WidgetTester tester,
  Finder place,
) {
  final say = <String>[];
  final cut = <String>[];
  for (final paragraph in tester.renderObjectList<RenderParagraph>(
    find.descendant(of: place, matching: find.byType(RichText)),
  )) {
    final words = paragraph.text.toPlainText();
    final hours = _ofTwelve.allMatches(words).toList();
    if (hours.isEmpty) continue;
    say.add(words);
    if (!hours.every((hour) => _whole(paragraph, hour))) cut.add(words);
  }
  return (say: say, cut: cut);
}

/// Whether [hour] stands whole on one line of [paragraph].
bool _whole(RenderParagraph paragraph, Match hour) {
  // A pixel's rounding.
  const hair = .6;
  // Each as tall as its line: as tall as the type itself, one set closer than
  // its type, as the strip's word is, would reach out of its own line.
  final boxes = paragraph.getBoxesForSelection(
    TextSelection(baseOffset: hour.start, extentOffset: hour.end),
    boxHeightStyle: BoxHeightStyle.max,
  );
  if (boxes.isEmpty) return false;
  final style = TextPainter(
    text: TextSpan(text: hour[0], style: paragraph.text.style),
    textDirection: TextDirection.ltr,
    textScaler: paragraph.textScaler,
  )..layout();
  final drawn = boxes.last.right - boxes.first.left;
  final least = style.width * .75;
  style.dispose();
  return boxes.every((box) => (box.top - boxes.first.top).abs() < hair) &&
      drawn >= least &&
      boxes.last.right <= paragraph.size.width + hair &&
      boxes.last.bottom <= paragraph.size.height + hair;
}
