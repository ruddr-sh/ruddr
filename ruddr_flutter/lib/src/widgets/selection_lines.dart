import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

import '../model/quoted_words.dart' show Stretch;

/// What [child] holds of a selection, copied as a page copies it: a line
/// break between its lines, a space between the words of one line that room
/// parts, as a table's cells or a line's parts, and nothing between those
/// that touch, as a code span and the words around it. Flutter's own
/// containers join what they hold with nothing between
/// (`MultiSelectableSelectionContainerDelegate.getSelectedContent`). A
/// selection that runs on past its end ends with a line break, so that what
/// follows starts on a line of its own. A [row] of a list counts one that a
/// drag ends on its last word as ending there, with no line break, so that
/// a row copied alone is its words alone (A194).
///
/// A drag selects all of it that lies between where it started and where the
/// pointer is, however far the pointer goes in one move, up or down
/// ([_Lines.handleSelectionEdgeUpdate]).
class SelectionLines extends StatefulWidget {
  const SelectionLines({
    super.key,
    required this.child,
    this.row = false,
    this.held,
    this.says,
    this.keeps = false,
    this.whole = false,
  });

  final Widget child;

  /// What reads the selection it holds, as a chat's message's words do to
  /// start a thread on them (docs.md, *A note on words*); none for none.
  final SelectionHeld? held;

  /// Whether it is a row of a list, as a `GlideList`'s, whose line break
  /// after it parts it from the rows after it: written only where the
  /// selection's far edge lies below it.
  final bool row;

  /// What it holds of a selection reads as, in place of its parts' own text, as
  /// a review's pages' does, whose words that went are drawn among them; null
  /// for none.
  final String? Function()? says;

  /// Whether the list it's a row of keeps it built while it holds any of the
  /// selection, scrolled away too, as Flutter's own lists keep theirs
  /// (`SliverChildBuilderDelegate.addAutomaticKeepAlives`).
  final bool keeps;

  /// Whether it is one line that goes on in rows under itself, as a long line
  /// of code does: three clicks on any of them take it whole.
  final bool whole;

  @override
  State<SelectionLines> createState() => _SelectionLinesState();
}

class _SelectionLinesState extends State<SelectionLines>
    with AutomaticKeepAliveClientMixin {
  final _lines = _Lines();
  var _holds = false;

  @override
  bool get wantKeepAlive => widget.keeps && _holds;

  @override
  void initState() {
    super.initState();
    _lines
      ..row = widget.row
      ..says = widget.says
      ..whole = widget.whole
      ..addListener(_moved);
    widget.held?._lines = _lines;
  }

  void _moved() {
    final holds = _lines.value.hasSelection;
    if (holds == _holds) return;
    _holds = holds;
    if (widget.keeps) updateKeepAlive();
  }

  @override
  void didUpdateWidget(SelectionLines oldWidget) {
    super.didUpdateWidget(oldWidget);
    _lines
      ..row = widget.row
      ..says = widget.says
      ..whole = widget.whole;
    if (oldWidget.held != widget.held) {
      if (identical(oldWidget.held?._lines, _lines)) {
        oldWidget.held?._lines = null;
      }
      widget.held?._lines = _lines;
    }
  }

  @override
  void dispose() {
    if (identical(widget.held?._lines, _lines)) widget.held?._lines = null;
    _lines.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return SelectionContainer(delegate: _lines, child: widget.child);
  }
}

/// What a [SelectionLines] holds of one of its parts: [words], in the part's own
/// text, null for none of them; or [all] of one whose words have no room of their
/// own, where Flutter says it holds none (`_Lines._passes`); and whether the
/// selection comes from [before] all of that text (`_Lines._comesBefore`), as over a
/// picture that begins it, which Flutter counts in no part.
typedef PartHeld = ({Stretch? words, bool all, bool before});

/// The words a [SelectionLines] holds of the selection, read as they're
/// asked for.
class SelectionHeld {
  _Lines? _lines;

  /// The words it holds, as they copy, their whitespace at either end left
  /// out, and where they start in its parts' own text, joined with nothing
  /// between, as Flutter's containers count it
  /// (`MultiSelectableSelectionContainerDelegate.getSelection`); null while
  /// it holds none, or isn't built.
  ({String text, int start})? get words {
    final lines = _lines;
    final range = lines?.getSelection();
    if (lines == null || range == null) return null;
    final copied = lines.getSelectedContent()?.plainText ?? '';
    final text = copied.trim();
    if (text.isEmpty) return null;
    final lead = copied.length - copied.trimLeft().length;
    return (
      text: text,
      start: math.min(range.startOffset, range.endOffset) + lead,
    );
  }

  /// What it holds of each of its parts, in their order.
  List<PartHeld> get parts => [
    for (final part in _lines?.selectables ?? const <Selectable>[])
      (
        words: switch (part.getSelection()) {
          final range? when range.startOffset != range.endOffset => (
            from: math.min(range.startOffset, range.endOffset),
            to: math.max(range.startOffset, range.endOffset),
          ),
          _ => null,
        },
        all: _lines!._passes(part),
        before: _lines!._comesBefore(part),
      ),
  ];

  /// Whether [at], in the window, stands on what it holds, by what each of its
  /// parts does: Flutter's containers say where a selection of several stands
  /// only for one made downward
  /// (`MultiSelectableSelectionContainerDelegate.getSelectionGeometry`).
  bool isOn(Offset at) =>
      (_lines?.selectables ?? const <Selectable>[]).any((part) {
        final place = part.getTransformTo(null);
        return part.value.selectionRects.any(
          (rect) => MatrixUtils.transformRect(place, rect).contains(at),
        );
      });

  /// Lets go of what it holds.
  void clear() {
    if (_lines case final lines? when lines.value.hasSelection) {
      lines.dispatchSelectionEvent(const ClearSelectionEvent());
    }
  }
}

class _Lines extends StaticSelectionContainerDelegate {
  /// How far apart, in logical pixels, two pieces of a selection are before
  /// they read as apart: less is a rounding of where they meet.
  static const _slack = 1.0;

  /// Whether it holds a row of a list ([SelectionLines.row]).
  var row = false;

  /// What it reads as ([SelectionLines.says]).
  String? Function()? says;

  /// Whether three clicks take all it holds ([SelectionLines.whole]).
  var whole = false;

  @override
  SelectionResult handleSelectParagraph(SelectParagraphSelectionEvent event) {
    if (!whole || event.absorb || selectables.isEmpty) {
      return super.handleSelectParagraph(event);
    }
    for (final selectable in selectables) {
      dispatchSelectionEventToChild(
        selectable,
        SelectParagraphSelectionEvent(
          globalPosition: event.globalPosition,
          absorb: true,
        ),
      );
    }
    currentSelectionStartIndex = 0;
    currentSelectionEndIndex = selectables.length - 1;
    didReceiveSelectionBoundaryEvents();
    return SelectionResult.end;
  }

  /// Its parts in the order they read. Flutter orders two by the room each takes
  /// whole, one whose room holds the other's first
  /// (`MultiSelectableSelectionContainerDelegate._compareHorizontally`): of a page's
  /// text, a [RichText] that a picture parts, the words after the picture came before
  /// those before it where they go on to another line, and a selection across it lost
  /// those. A [Text], as a chat's, orders its own. Where one's room holds the
  /// other's, they're in the order they begin.
  @override
  Comparator<Selectable> get compareOrder => _compare;

  int _compare(Selectable a, Selectable b) {
    if (a.boundingBoxes.length > 1 || b.boundingBoxes.length > 1) {
      final (one, other) = (_roomOf(a), _roomOf(b));
      if (_holds(one.whole, other.whole) || _holds(other.whole, one.whole)) {
        final (first, second) = (one.first, other.first);
        if (first.bottom - second.top <= _slack) return -1;
        if (second.bottom - first.top <= _slack) return 1;
        return first.left.compareTo(second.left);
      }
    }
    return super.compareOrder(a, b);
  }

  /// The room [part] takes in the window: its [first] line's, and its [whole].
  static ({Rect first, Rect whole}) _roomOf(Selectable part) {
    final toWindow = part.getTransformTo(null);
    final boxes = part.boundingBoxes;
    return (
      first: MatrixUtils.transformRect(toWindow, boxes.first),
      whole: MatrixUtils.transformRect(
        toWindow,
        boxes.reduce((all, box) => all.expandToInclude(box)),
      ),
    );
  }

  static bool _holds(Rect room, Rect other) =>
      other.left - room.left >= -_slack &&
      other.top - room.top >= -_slack &&
      room.right - other.right >= -_slack &&
      room.bottom - other.bottom >= -_slack;

  /// Where the selection's start and end were last put, as the base class
  /// keeps them.
  Offset? _start;
  Offset? _end;

  /// The parts that hold the start and the end, as the base class counts
  /// them.
  final _holdingStart = <Selectable>{};
  final _holdingEnd = <Selectable>{};

  /// The parts that the start and the end were last put past, as each said.
  final _startPast = <Selectable>{};
  final _endPast = <Selectable>{};

  /// The parts that the start and the end were last put before all the text of
  /// ([_isBefore]).
  final _startBefore = <Selectable>{};
  final _endBefore = <Selectable>{};

  /// Puts the selection's [event] edge where it says. An edge put here
  /// anew, with the other one here already, is looked for from the part
  /// that holds the other one, toward where it goes, so that each part
  /// between the two takes it, as Flutter 3.45 does
  /// (flutter/flutter#184423). Flutter 3.44 looks from the first part
  /// instead (`MultiSelectableSelectionContainerDelegate._initSelection`)
  /// and stops at the first the edge lies before: a selection dragged up
  /// past these lines in one move held their first alone, a message's time.
  @override
  SelectionResult handleSelectionEdgeUpdate(SelectionEdgeUpdateEvent event) {
    final isEnd = event.type == SelectionEventType.endEdgeUpdate;
    final at = isEnd ? currentSelectionEndIndex : currentSelectionStartIndex;
    final other = isEnd ? currentSelectionStartIndex : currentSelectionEndIndex;
    if (at != -1 || other == -1) return super.handleSelectionEdgeUpdate(event);
    updateLastSelectionEdgeLocation(
      globalSelectionEdgeLocation: event.globalPosition,
      forEnd: isEnd,
    );
    var index = other;
    var found = -1;
    bool? forward;
    SelectionResult? result;
    while (index >= 0 && index < selectables.length && result == null) {
      switch (dispatchSelectionEventToChild(selectables[index], event)) {
        case SelectionResult.next when forward == false:
          result = SelectionResult.end;
        case SelectionResult.next:
          forward = true;
          found = index;
        case SelectionResult.none:
          found = index;
        case SelectionResult.end:
          found = index;
          result = SelectionResult.end;
        case SelectionResult.previous when index == 0:
          found = 0;
          result = SelectionResult.previous;
        case SelectionResult.previous when forward ?? false:
          result = SelectionResult.end;
        case SelectionResult.previous:
          forward = false;
          found = index;
        case SelectionResult.pending:
          found = index;
          result = SelectionResult.pending;
      }
      index += (forward ?? true) ? 1 : -1;
    }
    if (found == -1) return SelectionResult.none;
    if (isEnd) {
      currentSelectionEndIndex = found;
    } else {
      currentSelectionStartIndex = found;
    }
    _clearOutside();
    return result ?? SelectionResult.next;
  }

  /// Clears what each part outside the selection holds of it.
  void _clearOutside() {
    final first = math.min(
      currentSelectionStartIndex,
      currentSelectionEndIndex,
    );
    final last = math.max(currentSelectionStartIndex, currentSelectionEndIndex);
    for (final (index, part) in selectables.indexed) {
      if (index < first || index > last) {
        dispatchSelectionEventToChild(part, const ClearSelectionEvent());
      }
    }
  }

  /// Gives [selectable] the edge [event] moves, and, if it lacks either
  /// edge, both, as [_takeBoth] does.
  @override
  SelectionResult dispatchSelectionEventToChild(
    Selectable selectable,
    SelectionEvent event,
  ) {
    if (event is SelectionEdgeUpdateEvent &&
        _start != null &&
        _end != null &&
        !_holdsBoth(selectable)) {
      return _takeBoth(selectable, event);
    }
    final result = super.dispatchSelectionEventToChild(selectable, event);
    switch (event) {
      case SelectionEdgeUpdateEvent():
        _put(selectable, event, result);
      // A text selected whole is from its first picture on.
      case SelectAllSelectionEvent() || SelectParagraphSelectionEvent():
        _startBefore.add(selectable);
      case SelectWordSelectionEvent():
        _startBefore.remove(selectable);
        _endBefore.remove(selectable);
      default:
    }
    return result;
  }

  /// [edge] was put in [part], or by it, which [said] where that is.
  void _put(
    Selectable part,
    SelectionEdgeUpdateEvent edge,
    SelectionResult said,
  ) {
    final isEnd = edge.type == SelectionEventType.endEdgeUpdate;
    final past = isEnd ? _endPast : _startPast;
    said == SelectionResult.next ? past.add(part) : past.remove(part);
    final before = isEnd ? _endBefore : _startBefore;
    _isBefore(part, edge.globalPosition)
        ? before.add(part)
        : before.remove(part);
  }

  /// Whether the selection comes from before all the text [part] is of, downward or
  /// upward.
  bool _comesBefore(Selectable part) =>
      _startBefore.contains(part) || _endBefore.contains(part);

  /// Whether [at], in the window, stands before all the text [part] is of: over
  /// its first line, or beside that line's start. An edge at the first letter after
  /// a picture that begins it isn't, where [part] says the same of both
  /// (`_SelectableFragment._updateSelectionEdge`).
  static bool _isBefore(Selectable part, Offset at) {
    final toText = Matrix4.tryInvert(part.getTransformTo(null));
    if (toText == null) return false;
    final own = MatrixUtils.transformPoint(toText, at);
    return own.dy < 0 ||
        own.dx < 0 &&
            part.boundingBoxes.isNotEmpty &&
            own.dy <= part.boundingBoxes.first.bottom;
  }

  /// Gives a part that joins the selection between its edges both of them,
  /// as [_takeBoth] does.
  @override
  void ensureChildUpdated(Selectable selectable) {
    if (_start != null && _end != null && !_holdsBoth(selectable)) {
      _takeBoth(selectable, null);
      return;
    }
    super.ensureChildUpdated(selectable);
  }

  bool _holdsBoth(Selectable part) =>
      _holdingStart.contains(part) && _holdingEnd.contains(part);

  /// Gives [part] both edges afresh, the one that comes first first, with
  /// [moved] in place of the edge it moves; and returns what [part] says of
  /// [moved]. A part may look for the second edge it takes from its own
  /// first part, as Flutter 3.44's text does with a code span in it, and the
  /// parts between take that edge only when it's the later one.
  SelectionResult _takeBoth(Selectable part, SelectionEdgeUpdateEvent? moved) {
    final start = moved?.type == SelectionEventType.startEdgeUpdate
        ? moved!
        : SelectionEdgeUpdateEvent.forStart(globalPosition: _start!);
    final end = moved?.type == SelectionEventType.endEdgeUpdate
        ? moved!
        : SelectionEdgeUpdateEvent.forEnd(globalPosition: _end!);
    _clear(part);
    var atStart = part.dispatchSelectionEvent(start);
    var atEnd = part.dispatchSelectionEvent(end);
    if (_runsBack(part)) {
      _clear(part);
      atEnd = part.dispatchSelectionEvent(end);
      atStart = part.dispatchSelectionEvent(start);
    }
    didReceiveSelectionEventFor(selectable: part);
    _put(part, start, atStart);
    _put(part, end, atEnd);
    return identical(moved, start) ? atStart : atEnd;
  }

  void _clear(Selectable part) {
    part.dispatchSelectionEvent(const ClearSelectionEvent());
    clearInternalSelectionStateForSelectable(part);
  }

  /// Whether [part]'s selection runs from its end back to its start.
  static bool _runsBack(Selectable part) {
    final range = part.getSelection();
    return range != null && range.endOffset < range.startOffset;
  }

  /// Whether the selection runs past [part] from end to end, which says it holds
  /// nothing: Flutter's text puts no edge in words that have no room, as the
  /// letters a picture among words is named by, but for its first
  /// (`_SelectableFragment._updateSelectionEdge`).
  bool _passes(Selectable part) =>
      _holdsBoth(part) &&
      part.getSelection() == null &&
      _startPast.contains(part) != _endPast.contains(part);

  /// Flutter reads where its edges are off the parts that hold them, and throws
  /// where those hold nothing (`_calculateLocalRange`), as words with no room do
  /// ([_passes]): a click under a line that a picture ends threw there. They are
  /// before such a part or past it.
  @override
  SelectedContentRange? getSelection() {
    final (start, end) = (currentSelectionStartIndex, currentSelectionEndIndex);
    if (start == -1 || end == -1) return null;
    final holds = start == end
        ? selectables[start].getSelection() != null
        : selectables.any((part) => part.getSelection() != null);
    if (holds) return super.getSelection();
    return SelectedContentRange(
      startOffset: _lettersTo(start, _startPast),
      endOffset: _lettersTo(end, _endPast),
    );
  }

  /// How many letters its parts have before an edge put at the one at [index], that
  /// one's own too where the edge is [past] it.
  int _lettersTo(int index, Set<Selectable> past) => selectables
      .take(past.contains(selectables[index]) ? index + 1 : index)
      .fold(0, (sum, part) => sum + part.contentLength);

  @override
  void updateLastSelectionEdgeLocation({
    required Offset globalSelectionEdgeLocation,
    required bool forEnd,
  }) {
    super.updateLastSelectionEdgeLocation(
      globalSelectionEdgeLocation: globalSelectionEdgeLocation,
      forEnd: forEnd,
    );
    if (forEnd) {
      _end = globalSelectionEdgeLocation;
    } else {
      _start = globalSelectionEdgeLocation;
    }
  }

  @override
  void didReceiveSelectionEventFor({
    required Selectable selectable,
    bool? forEnd,
  }) {
    super.didReceiveSelectionEventFor(selectable: selectable, forEnd: forEnd);
    if (forEnd != false) _holdingEnd.add(selectable);
    if (forEnd != true) _holdingStart.add(selectable);
  }

  @override
  void clearInternalSelectionStateForSelectable(Selectable selectable) {
    super.clearInternalSelectionStateForSelectable(selectable);
    _holdingStart.remove(selectable);
    _holdingEnd.remove(selectable);
    _startPast.remove(selectable);
    _endPast.remove(selectable);
    _startBefore.remove(selectable);
    _endBefore.remove(selectable);
  }

  @override
  void clearInternalSelectionState() {
    super.clearInternalSelectionState();
    _start = null;
    _end = null;
  }

  @override
  SelectedContent? getSelectedContent() {
    if (says case final says?) {
      final said = says();
      return said == null ? null : SelectedContent(plainText: said);
    }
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
    if (identical(last, selectables.last) &&
        _toItsEnd(last) &&
        (!row || _runsOnPast(last))) {
      _breakLine(text);
    }
    return SelectedContent(plainText: text.toString());
  }

  /// Whether the selection, which reaches [last]'s end, runs on past all
  /// this row holds into a row below: its far edge, where a drag put it,
  /// lies below the row, rather than across it, as where a drag ends on its
  /// last word or past it in the margin beside it. A selection whose edges
  /// no drag put, as one of all, does.
  bool _runsOnPast(Selectable last) {
    final edge = _runsBack(last) ? _start : _end;
    if (edge == null || !hasSize) return true;
    final box = MatrixUtils.transformRect(
      getTransformTo(null),
      Offset.zero & containerSize,
    );
    return edge.dy > box.bottom;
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
