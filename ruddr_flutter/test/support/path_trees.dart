import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'descendant.dart';
import 'package:ruddr_flutter/src/shell/path_tree.dart';

// A tree's rows as the review's list and Files' tree draw them (A149), as
// their tests read them.

/// The lines [row], a tree's row ([PathTreeRow]), draws through it, the
/// outermost folder's first, each where a folder's line stands
/// ([TreeSizes.lineAt]): `runs` down the whole row; `closes` down to its
/// middle, then along to the corner's end ([TreeSizes.corner]); `gone`
/// where none is drawn; none on a row with no line. Read from what its
/// painter draws on a recording canvas, as the row lays it out.
List<String> linesDrawnIn(WidgetTester tester, Finder row) {
  final painted = descendant(
    of: row,
    matching: find.byWidgetPredicate(
      (widget) => widget is CustomPaint && widget.painter is TreeLinesPainter,
    ),
  );
  if (painted.evaluate().isEmpty) return const [];
  final paint = tester.renderObject<RenderCustomPaint>(painted.first);
  final size = paint.size;
  final canvas = TestRecordingCanvas();
  paint.painter!.paint(canvas, size);
  // What it drew, each where it stands in the row, as its translations
  // move it.
  final drawn = <Rect>[];
  final moves = <Offset>[Offset.zero];
  for (final call in canvas.invocations) {
    final invocation = call.invocation;
    final args = invocation.positionalArguments;
    switch (invocation.memberName) {
      case #save:
        moves.add(moves.last);
      case #restore:
        moves.removeLast();
      case #translate:
        moves.last += Offset(args[0] as double, args[1] as double);
      case #drawRect:
        drawn.add((args[0] as Rect).shift(moves.last));
      case #drawPath:
        drawn.add((args[0] as Path).getBounds().shift(moves.last));
    }
  }
  String lineAt(int depth) {
    final x = TreeSizes.lineAt(depth);
    final here = [
      for (final rect in drawn)
        if (rect.left >= x - .5 && rect.left <= x + TreeSizes.corner) rect,
    ];
    if (here.isEmpty) return 'gone';
    final top = here.map((rect) => rect.top).reduce((a, b) => a < b ? a : b);
    final bottom = here
        .map((rect) => rect.bottom)
        .reduce((a, b) => a > b ? a : b);
    final right = here
        .map((rect) => rect.right)
        .reduce((a, b) => a > b ? a : b);
    if (top <= .5 && bottom >= size.height - .5) return 'runs';
    if (top <= .5 &&
        (bottom - size.height / 2).abs() <= 1 &&
        right >= x + TreeSizes.corner - .5) {
      return 'closes';
    }
    return 'drawn from $top to $bottom, along to $right';
  }

  var deepest = -1;
  for (var depth = 0; TreeSizes.lineAt(depth) < size.width; depth++) {
    final x = TreeSizes.lineAt(depth);
    if (drawn.any((rect) => rect.left >= x - .5 && rect.left <= x + .5)) {
      deepest = depth;
    }
  }
  return [for (var depth = 0; depth <= deepest; depth++) lineAt(depth)];
}
