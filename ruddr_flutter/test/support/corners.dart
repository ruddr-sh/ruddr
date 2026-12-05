import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart' show ControlDecoration;

// The guard on the app's corners (look.md, *Corners*; A221): no widget
// writes a corner as a number, so each takes the rule the theme names.

/// The files the guard leaves to their own drawing: the theme, which
/// names the corners, and the icons' and the avatars' art, drawn on their
/// own grid as their SVGs are.
const cornersOwnDrawing = {
  'lib/src/theme/tokens.dart',
  'lib/src/widgets/glyph.dart',
  'lib/src/widgets/beam.dart',
};

final _number = r'(?:\d+\.?\d*|\.\d+)';

/// A corner written as a number, however its arguments are broken over
/// lines: a radius's, a border radius's, a `radius:` given one, or a
/// class's constant named for its corners.
final _writtenAsNumber = [
  RegExp('Radius\\.(?:circular|elliptical)\\(\\s*($_number)'),
  RegExp('BorderRadius\\.circular\\(\\s*($_number)\\s*,?\\s*\\)'),
  RegExp('\\bradius:\\s*($_number)\\s*[,)]'),
  RegExp(
    'static\\s+(?:const|final)\\s+(?:double\\s+)?\\w*(?:[Rr]adius|[Cc]orners)'
    '\\w*\\s*=\\s*($_number)\\s*;',
  ),
];

/// A comment, to the end of its line.
final _comment = RegExp(r'//[^\n]*');

/// The lines of [source], from the file at [path], on which a corner
/// written as a number other than none begins, each once, as
/// `path:line: the line`; comments read as none.
List<String> cornersWrittenIn(String path, String source) {
  final code = source.replaceAllMapped(
    _comment,
    (comment) => ' ' * comment.group(0)!.length,
  );
  final lines = source.split('\n');
  final at = <int>{
    for (final pattern in _writtenAsNumber)
      for (final found in pattern.allMatches(code))
        if (double.parse(found.group(1)!) != 0)
          '\n'.allMatches(code.substring(0, found.start)).length,
  };
  return [
    for (final index in at.toList()..sort())
      '$path:${index + 1}: ${lines[index].trim()}',
  ];
}

/// The lines of the app's code in `lib` that write a corner as a number,
/// as [cornersWrittenIn] reads them, but in [cornersOwnDrawing].
List<String> cornersWrittenInLib() => [
  for (final file in Directory('lib').listSync(recursive: true))
    if (file is File &&
        file.path.endsWith('.dart') &&
        !cornersOwnDrawing.contains(file.path))
      ...cornersWrittenIn(file.path, file.readAsStringSync()),
];

/// The top left corner the box of [ground], a [DecoratedBox], draws at the
/// size it's laid out at, and how far in from the left edge of [holder]
/// it stands, both in the holder's own points, whatever the app's zoom.
({double corner, double inset}) cornerIn(
  WidgetTester tester,
  Finder ground,
  Finder holder,
) {
  final box = tester.renderObject<RenderBox>(ground);
  final decoration =
      tester.widget<DecoratedBox>(ground).decoration as BoxDecoration;
  final drawn = decoration is ControlDecoration
      ? decoration.at(box.size)
      : decoration;
  return (
    corner: drawn.borderRadius?.resolve(TextDirection.ltr).topLeft.x ?? 0,
    inset: tester
        .renderObject<RenderBox>(holder)
        .globalToLocal(box.localToGlobal(Offset.zero))
        .dx,
  );
}
