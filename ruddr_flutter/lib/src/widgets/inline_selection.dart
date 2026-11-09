import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child], a box set in a line of text as a [WidgetSpan]'s, selected as the
/// line's own words are: a selection edge anywhere in the line's height is
/// taken at [child]'s height ([_OnItsLine.onItsLine]).
///
/// Text takes an edge by its line's whole height. A box shorter than its
/// line, as a code span is, took an edge at the line's foot or head as below
/// or above it, where the words beside it took the same edge as on the line;
/// a drag up past the line's foot left of its words left the box out of the
/// selection, between words it held.
class InlineSelection extends StatefulWidget {
  const InlineSelection({super.key, required this.child});

  final Widget child;

  @override
  State<InlineSelection> createState() => _InlineSelectionState();
}

class _InlineSelectionState extends State<InlineSelection> {
  late final _onItsLine = _OnItsLine(this);

  @override
  void dispose() {
    _onItsLine.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      SelectionContainer(delegate: _onItsLine, child: widget.child);
}

class _OnItsLine extends StaticSelectionContainerDelegate {
  _OnItsLine(this._state);

  /// The state whose context holds the box.
  final State _state;

  /// How far inside the box an edge put at its height goes, in logical
  /// pixels, so that rounding keeps it there.
  static const _inside = 0.5;

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) =>
      super.dispatchSelectionEvent(switch (event) {
        SelectionEdgeUpdateEvent() => onItsLine(event),
        _ => event,
      });

  /// [event], with its edge at the box's height when it lies in the box's
  /// line but above or below the box. An edge at the line's very head is
  /// above the line and one at its very foot on it, as text takes them.
  SelectionEdgeUpdateEvent onItsLine(SelectionEdgeUpdateEvent event) {
    final box = _state.mounted ? _state.context.findRenderObject() : null;
    if (box is! RenderBox || !box.attached || !box.hasSize) return event;
    final line = _lineOf(box);
    if (line == null) return event;
    final own = MatrixUtils.transformRect(
      box.getTransformTo(null),
      Offset.zero & box.size,
    );
    final at = event.globalPosition;
    if (at.dy <= line.top || at.dy > line.bottom) return event;
    if (at.dy >= own.top && at.dy < own.bottom) return event;
    final height = at.dy.clamp(own.top + _inside, own.bottom - _inside);
    final moved = Offset(at.dx, height);
    return event.type == SelectionEventType.startEdgeUpdate
        ? SelectionEdgeUpdateEvent.forStart(
            globalPosition: moved,
            granularity: event.granularity,
          )
        : SelectionEdgeUpdateEvent.forEnd(
            globalPosition: moved,
            granularity: event.granularity,
          );
  }

  /// The line of text that [box] is set in, on the screen, from its head to
  /// its foot; or null when [box] is in none.
  static Rect? _lineOf(RenderBox box) {
    var text = box.parent;
    while (text != null && text is! RenderParagraph) {
      text = text.parent;
    }
    if (text is! RenderParagraph) return null;
    final middle = MatrixUtils.transformPoint(
      box.getTransformTo(text),
      box.size.center(Offset.zero),
    );
    final length = text.text.toPlainText(includeSemanticsLabels: false).length;
    final lines = text.getBoxesForSelection(
      TextSelection(baseOffset: 0, extentOffset: length),
      boxHeightStyle: ui.BoxHeightStyle.max,
    );
    for (final line in lines) {
      if (line.top <= middle.dy && middle.dy < line.bottom) {
        return MatrixUtils.transformRect(
          text.getTransformTo(null),
          line.toRect(),
        );
      }
    }
    return null;
  }
}
