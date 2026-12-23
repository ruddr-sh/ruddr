import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

// What a head of the window's draws and where it draws nothing, which on a
// desktop moves the window: for a test, and for the real window of
// integration_test/mac_window.dart.

/// Where [head] stands in the window.
Rect rectOf(Element head) {
  final box = head.renderObject! as RenderBox;
  return MatrixUtils.transformRect(
    box.getTransformTo(null),
    Offset.zero & box.size,
  );
}

/// Where each glyph and each line of words under [head] is drawn, in the
/// window.
List<Rect> drawnUnder(Element head) {
  final drawn = <Rect>[];
  void visit(Element element) {
    if (element.widget is Glyph) drawn.add(rectOf(element));
    if (element.renderObject case final RenderParagraph words
        when element is RenderObjectElement) {
      final all = TextSelection(
        baseOffset: 0,
        extentOffset: words.text.toPlainText().length,
      );
      for (final line in words.getBoxesForSelection(all)) {
        drawn.add(
          MatrixUtils.transformRect(words.getTransformTo(null), line.toRect()),
        );
      }
    }
    element.visitChildren(visit);
  }

  visit(head);
  return drawn;
}

/// The middle of the widest part of [head], between two things it draws,
/// where it draws nothing.
Offset emptyUnder(Element head) {
  final drawn = drawnUnder(head)
    ..sort((one, other) => one.left.compareTo(other.left));
  var end = drawn.first.right;
  var empty = (from: end, to: end);
  for (final each in drawn.skip(1)) {
    if (each.left - end > empty.to - empty.from) {
      empty = (from: end, to: each.left);
    }
    if (each.right > end) end = each.right;
  }
  return Offset((empty.from + empty.to) / 2, rectOf(head).center.dy);
}
