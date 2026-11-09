import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What [child] holds of a selection, copied as a page copies it: a line
/// break between its lines, a space between the words of one line that room
/// parts, as a table's cells or a line's parts, and nothing between those
/// that touch, as a code span and the words around it. Flutter's own
/// containers join what they hold with nothing between
/// (`MultiSelectableSelectionContainerDelegate.getSelectedContent`). A
/// selection that runs on past its end ends with a line break, so that what
/// follows starts on a line of its own.
class SelectionLines extends StatefulWidget {
  const SelectionLines({super.key, required this.child});

  final Widget child;

  @override
  State<SelectionLines> createState() => _SelectionLinesState();
}

class _SelectionLinesState extends State<SelectionLines> {
  final _lines = _Lines();

  @override
  void dispose() {
    _lines.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: _lines, child: widget.child);
}

class _Lines extends StaticSelectionContainerDelegate {
  /// How far apart, in logical pixels, two pieces of a selection are before
  /// they read as apart: less is a rounding of where they meet.
  static const _slack = 1.0;

  @override
  SelectedContent? getSelectedContent() {
    final text = StringBuffer();
    Rect? end;
    Selectable? last;
    for (final selectable in selectables) {
      final content = selectable.getSelectedContent();
      if (content == null) continue;
      final boxes = selectable.boundingBoxes;
      if (boxes.isNotEmpty) {
        final transform = selectable.getTransformTo(null);
        final start = MatrixUtils.transformRect(transform, boxes.first);
        if (end != null) _part(text, end, start);
        end = MatrixUtils.transformRect(transform, boxes.last);
      }
      text.write(content.plainText);
      last = selectable;
    }
    if (last == null) return null;
    if (identical(last, selectables.last) && _toItsEnd(last)) {
      _breakLine(text);
    }
    return SelectedContent(plainText: text.toString());
  }

  /// Writes what parts a piece that [end]s where the next [start]s.
  static void _part(StringBuffer text, Rect end, Rect start) {
    if (start.top >= end.bottom - _slack) {
      _breakLine(text);
    } else if (start.left - end.right > _slack) {
      text.write(' ');
    }
  }

  static void _breakLine(StringBuffer text) {
    if (text.isNotEmpty && !text.toString().endsWith('\n')) text.write('\n');
  }

  /// Whether [selectable]'s selection reaches its end.
  static bool _toItsEnd(Selectable selectable) {
    final range = selectable.getSelection();
    return range != null &&
        math.max(range.startOffset, range.endOffset) >=
            selectable.contentLength;
  }
}
