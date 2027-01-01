import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

/// The one line that reads [words] as it's painted, with … at its end where its
/// place cuts it short.
String paintedLine(WidgetTester tester, String words) {
  final line = tester.renderObject<RenderParagraph>(
    find.descendant(
      of: find.text(words).hitTestable(),
      matching: find.byType(RichText),
    ),
  );
  return line.didExceedMaxLines ? '$words…' : words;
}
