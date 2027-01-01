// The scroll view's selection below, `_ScrollableSelectionContainerDelegate`,
// is copied from Flutter 3.50.4's
// packages/flutter/lib/src/widgets/scrollable.dart, each change marked
// "Ruddr (A226)", so that an upgrade can diff it; its calls of
// `_getDeltaToScrollOrigin` read the public
// `ScrollableState.deltaToScrollOrigin`, the same sum. Flutter's notice:
//
// Copyright 2014 The Flutter Authors. All rights reserved.
//
// Redistribution and use in source and binary forms, with or without
// modification, are permitted provided that the following conditions are
// met:
//
//     * Redistributions of source code must retain the above copyright
//       notice, this list of conditions and the following disclaimer.
//     * Redistributions in binary form must reproduce the above
//       copyright notice, this list of conditions and the following
//       disclaimer in the documentation and/or other materials provided
//       with the distribution.
//     * Neither the name of Google Inc. nor the names of its
//       contributors may be used to endorse or promote products derived
//       from this software without specific prior written permission.
//
// THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS
// IS" AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO,
// THE IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR
// PURPOSE ARE DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT OWNER OR
// CONTRIBUTORS BE LIABLE FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL,
// EXEMPLARY, OR CONSEQUENTIAL DAMAGES (INCLUDING, BUT NOT LIMITED TO,
// PROCUREMENT OF SUBSTITUTE GOODS OR SERVICES; LOSS OF USE, DATA, OR
// PROFITS; OR BUSINESS INTERRUPTION) HOWEVER CAUSED AND ON ANY THEORY OF
// LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY, OR TORT (INCLUDING
// NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE OF THIS
// SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';

/// [child], a scroll view, with its selection: the edges of a drag stay
/// with what they were put on as it scrolls, and a drag past its edge
/// scrolls it there, under a zoom too (`Zoom`, A226): a chat's thread, and
/// a wide table in it, sideways.
///
/// Flutter's scroll view keeps a drag's edges as though its content were
/// scrolled back to its start: it adds how far it's scrolled in its own
/// points, then takes that off again on the screen, in the screen's points.
/// Under a zoom the two differ, so each edge it handed on stood 10% of the
/// scroll off the pointer, 7% on the phone: its text took it a turn or two
/// away in a long thread scrolled up, and its edge scrolling took a press
/// under the thread's top for one above it, and scrolled the thread up under
/// a still pointer; a table scrolled sideways took a drag a few words off.
/// Its selection is private, so this is its copy, which keeps the edges in
/// its own points, and the scroll view's own goes
/// ([SelectionContainer.disabled]).
///
/// It goes straight over the scroll view, and [ScrolledContent] inside it,
/// over all it holds.
class ScrolledSelection extends StatefulWidget {
  const ScrolledSelection({super.key, required this.child});

  final Widget child;

  /// How fast a drag past a scroll view's edge scrolls it, for how far past
  /// it is ([EdgeDraggingAutoScroller.velocityScalar]): a selection's here,
  /// and a finger's that takes lines of the phone's code (A530).
  static const velocity = _ScrollableSelectionContainerDelegate
      ._kDefaultSelectToScrollVelocityScalar;

  @override
  State<ScrolledSelection> createState() => _ScrolledSelectionState();
}

class _ScrolledSelectionState extends State<ScrolledSelection> {
  final _selection = _ScrollableSelectionContainerDelegate();

  @override
  void dispose() {
    _selection.dispose();
    super.dispose();
  }

  // The same containers whether or not there's a selection over it, so
  // that what it holds isn't built anew as one comes or goes; with none,
  // what registers goes no further.
  @override
  Widget build(BuildContext context) => SelectionContainer(
    delegate: _selection,
    child: SelectionContainer.disabled(
      child: _Selection(selection: _selection, child: widget.child),
    ),
  );
}

/// [child], all a [ScrolledSelection]'s scroll view holds, slivers or a
/// box, whose words register with its selection.
class ScrolledContent extends StatefulWidget {
  const ScrolledContent({super.key, required this.child});

  final Widget child;

  @override
  State<ScrolledContent> createState() => _ScrolledContentState();
}

class _ScrolledContentState extends State<ScrolledContent> {
  late _ScrollableSelectionContainerDelegate _selection;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _selection = context
        .dependOnInheritedWidgetOfExactType<_Selection>()!
        .selection;
    _selection.scrollable = Scrollable.of(context);
  }

  @override
  Widget build(BuildContext context) =>
      SelectionRegistrarScope(registrar: _selection, child: widget.child);
}

/// The selection of the scroll view under it, for its content to find.
class _Selection extends InheritedWidget {
  const _Selection({required this.selection, required super.child});

  final _ScrollableSelectionContainerDelegate selection;

  @override
  bool updateShouldNotify(_Selection oldWidget) =>
      selection != oldWidget.selection;
}

/// This updater handles the case where the selectables change frequently, and
/// it optimizes toward scrolling updates.
///
/// It keeps track of the drag start offset relative to scroll origin for every
/// selectable. The records are used to determine whether the selection is up to
/// date with the scroll position when it sends the drag update event to a
/// selectable.
class _ScrollableSelectionContainerDelegate
    extends MultiSelectableSelectionContainerDelegate {
  // Ruddr (A226): made over the scroll view, before it's built; the scroll
  // view's state comes from inside it ([scrollable]), with its position.
  _ScrollableSelectionContainerDelegate();

  // Pointer drag is a single point, it should not have a size.
  static const double _kDefaultDragTargetSize = 0;

  // An eye-balled value for a smooth scrolling speed.
  static const double _kDefaultSelectToScrollVelocityScalar = 30;

  // Ruddr (A226): the scroll view's state and its edge scrolling, from
  // [scrollable].
  ScrollableState get state => _state!;
  ScrollableState? _state;
  EdgeDraggingAutoScroller get _autoScroller => _scroller!;
  EdgeDraggingAutoScroller? _scroller;

  // Ruddr (A226): hands it the scroll view whose selection it is.
  set scrollable(ScrollableState scrollable) {
    if (scrollable != _state) {
      _scroller?.stopAutoScroll();
      _state = scrollable;
      _scroller = EdgeDraggingAutoScroller(
        scrollable,
        velocityScalar: _kDefaultSelectToScrollVelocityScalar,
      );
    }
    position = scrollable.position;
  }

  bool _scheduledLayoutChange = false;
  // Ruddr (A226): in the scroll view's own points, where Flutter keeps them
  // on the screen ([_whereNow]).
  Offset? _currentDragStartRelatedToOrigin;
  Offset? _currentDragEndRelatedToOrigin;

  // The scrollable only auto scrolls if the selection starts in the scrollable.
  bool _selectionStartsInScrollable = false;

  ScrollPosition get position => _position!;
  ScrollPosition? _position;
  set position(ScrollPosition other) {
    if (other == _position) {
      return;
    }
    _position?.removeListener(_scheduleLayoutChange);
    _position = other;
    other.addListener(_scheduleLayoutChange);
  }

  // The layout will only be updated a frame later than position changes.
  // Schedule PostFrameCallback to capture the accurate layout.
  void _scheduleLayoutChange() {
    if (_scheduledLayoutChange) {
      return;
    }
    _scheduledLayoutChange = true;
    SchedulerBinding.instance.addPostFrameCallback((Duration timeStamp) {
      if (!_scheduledLayoutChange) {
        return;
      }
      _scheduledLayoutChange = false;
      layoutDidChange();
    }, debugLabel: 'ScrollableSelectionContainer.layoutDidChange');
  }

  /// Stores the scroll offset when a scrollable receives the last
  /// [SelectionEdgeUpdateEvent].
  ///
  /// The stored scroll offset may be null if a scrollable never receives a
  /// [SelectionEdgeUpdateEvent].
  ///
  /// When a new [SelectionEdgeUpdateEvent] is dispatched to a selectable, this
  /// updater checks the current scroll offset against the one stored in these
  /// records. If the scroll offset is different, it synthesizes an opposite
  /// [SelectionEdgeUpdateEvent] and dispatches the event before dispatching the
  /// new event.
  ///
  /// For example, if a selectable receives an end [SelectionEdgeUpdateEvent]
  /// and its scroll offset in the records is different from the current value,
  /// it synthesizes a start [SelectionEdgeUpdateEvent] and dispatches it before
  /// dispatching the original end [SelectionEdgeUpdateEvent].
  final Map<Selectable, double> _selectableStartEdgeUpdateRecords =
      <Selectable, double>{};
  final Map<Selectable, double> _selectableEndEdgeUpdateRecords =
      <Selectable, double>{};

  @override
  void didChangeSelectables() {
    final Set<Selectable> selectableSet = selectables.toSet();
    _selectableStartEdgeUpdateRecords.removeWhere(
      (Selectable key, double value) => !selectableSet.contains(key),
    );
    _selectableEndEdgeUpdateRecords.removeWhere(
      (Selectable key, double value) => !selectableSet.contains(key),
    );
    super.didChangeSelectables();
  }

  @override
  SelectionResult handleClearSelection(ClearSelectionEvent event) {
    _selectableStartEdgeUpdateRecords.clear();
    _selectableEndEdgeUpdateRecords.clear();
    _currentDragStartRelatedToOrigin = null;
    _currentDragEndRelatedToOrigin = null;
    _selectionStartsInScrollable = false;
    return super.handleClearSelection(event);
  }

  @override
  SelectionResult handleSelectionEdgeUpdate(SelectionEdgeUpdateEvent event) {
    if (_currentDragEndRelatedToOrigin == null &&
        _currentDragStartRelatedToOrigin == null) {
      assert(!_selectionStartsInScrollable);
      _selectionStartsInScrollable = _globalPositionInScrollable(
        event.globalPosition,
      );
    }
    if (event.type == SelectionEventType.endEdgeUpdate) {
      _currentDragEndRelatedToOrigin = _inferPositionRelatedToOrigin(
        event.globalPosition,
      );
      // Ruddr (A226): [_whereNow].
      final Offset endOffset = _whereNow(_currentDragEndRelatedToOrigin!);
      event = SelectionEdgeUpdateEvent.forEnd(
        globalPosition: endOffset,
        granularity: event.granularity,
      );
    } else {
      _currentDragStartRelatedToOrigin = _inferPositionRelatedToOrigin(
        event.globalPosition,
      );
      // Ruddr (A226): [_whereNow].
      final Offset startOffset = _whereNow(_currentDragStartRelatedToOrigin!);
      event = SelectionEdgeUpdateEvent.forStart(
        globalPosition: startOffset,
        granularity: event.granularity,
      );
    }
    final SelectionResult result = super.handleSelectionEdgeUpdate(event);

    // Result may be pending if one of the selectable child is also a scrollable.
    // In that case, the parent scrollable needs to wait for the child to finish
    // scrolling.
    if (result == SelectionResult.pending) {
      _autoScroller.stopAutoScroll();
      return result;
    }
    if (_selectionStartsInScrollable) {
      // Paged scrollables (like PageView) disallow this; edge scrolling there
      // flips to an adjacent page instead of revealing more content.
      if (!(state.resolvedPhysics?.allowSelectionEdgeScrolling ?? true)) {
        _autoScroller.stopAutoScroll();
        return result;
      }
      _autoScroller.startAutoScrollIfNecessary(_dragTargetFromEvent(event));
      if (_autoScroller.scrolling) {
        return SelectionResult.pending;
      }
    }
    return result;
  }

  Offset _inferPositionRelatedToOrigin(Offset globalPosition) {
    final box = state.context.findRenderObject()! as RenderBox;
    final Offset localPosition = box.globalToLocal(globalPosition);
    if (!_selectionStartsInScrollable) {
      // If the selection starts outside of the scrollable, selecting across the
      // scrollable boundary will act as selecting the entire content in the
      // scrollable. This logic move the offset to the 0.0 or infinity to cover
      // the entire content if the input position is outside of the scrollable.
      if (localPosition.dy < 0 ||
          localPosition.dx < 0 ||
          localPosition.dy > box.size.height ||
          localPosition.dx > box.size.width) {
        // Ruddr (A266): before it or after it by its rows first, then its
        // columns, as a text's selection takes a point outside it; Flutter
        // took one below it and left of it for one before it, and selected
        // all it holds from its start. Ruddr (A226): in the scroll view's
        // own points.
        return switch (SelectionUtils.getResultBasedOnRect(
          Offset.zero & box.size,
          localPosition,
        )) {
          SelectionResult.previous => Offset.zero,
          _ => Offset.infinite,
        };
      }
    }
    final Offset deltaToOrigin = state.deltaToScrollOrigin;
    // Ruddr (A226): in the scroll view's own points.
    return localPosition.translate(deltaToOrigin.dx, deltaToOrigin.dy);
  }

  // Ruddr (A226): where an edge kept from the scroll's origin, [relatedToOrigin]
  // in the scroll view's own points, stands now on the screen. Flutter keeps
  // it on the screen and takes the scroll off there, in the screen's points,
  // which a zoom over the scroll view makes more than its own: an edge landed
  // 10% of the scroll off, and its edge scrolling took a press under the
  // thread's top for one above it.
  Offset _whereNow(Offset relatedToOrigin) {
    if (!relatedToOrigin.isFinite) {
      return relatedToOrigin;
    }
    final box = state.context.findRenderObject()! as RenderBox;
    final Offset deltaToOrigin = state.deltaToScrollOrigin;
    return box.localToGlobal(relatedToOrigin - deltaToOrigin);
  }

  /// Infers the [_currentDragStartRelatedToOrigin] and
  /// [_currentDragEndRelatedToOrigin] from the geometry.
  ///
  /// This method is called after a select word and select all event where the
  /// selection is triggered by none drag events. The
  /// [_currentDragStartRelatedToOrigin] and [_currentDragEndRelatedToOrigin]
  /// are essential to handle future [SelectionEdgeUpdateEvent]s.
  void _updateDragLocationsFromGeometries({
    bool forceUpdateStart = true,
    bool forceUpdateEnd = true,
  }) {
    final Offset deltaToOrigin = state.deltaToScrollOrigin;
    final box = state.context.findRenderObject()! as RenderBox;
    if (currentSelectionStartIndex != -1 &&
        (_currentDragStartRelatedToOrigin == null || forceUpdateStart)) {
      final SelectionGeometry geometry =
          selectables[currentSelectionStartIndex].value;
      assert(geometry.hasSelection);
      final SelectionPoint start = geometry.startSelectionPoint!;
      final Matrix4 childTransform = selectables[currentSelectionStartIndex]
          .getTransformTo(box);
      final Offset localDragStart = MatrixUtils.transformPoint(
        childTransform,
        start.localPosition + Offset(0, -start.lineHeight / 2),
      );
      // Ruddr (A226): in the scroll view's own points.
      _currentDragStartRelatedToOrigin = localDragStart + deltaToOrigin;
    }
    if (currentSelectionEndIndex != -1 &&
        (_currentDragEndRelatedToOrigin == null || forceUpdateEnd)) {
      final SelectionGeometry geometry =
          selectables[currentSelectionEndIndex].value;
      assert(geometry.hasSelection);
      final SelectionPoint end = geometry.endSelectionPoint!;
      final Matrix4 childTransform = selectables[currentSelectionEndIndex]
          .getTransformTo(box);
      final Offset localDragEnd = MatrixUtils.transformPoint(
        childTransform,
        end.localPosition + Offset(0, -end.lineHeight / 2),
      );
      // Ruddr (A226): in the scroll view's own points.
      _currentDragEndRelatedToOrigin = localDragEnd + deltaToOrigin;
    }
  }

  @override
  SelectionResult handleSelectAll(SelectAllSelectionEvent event) {
    assert(!_selectionStartsInScrollable);
    final SelectionResult result = super.handleSelectAll(event);
    assert(
      (currentSelectionStartIndex == -1) == (currentSelectionEndIndex == -1),
    );
    if (currentSelectionStartIndex != -1) {
      _updateDragLocationsFromGeometries();
    }
    return result;
  }

  @override
  SelectionResult handleSelectWord(SelectWordSelectionEvent event) {
    _selectionStartsInScrollable = _globalPositionInScrollable(
      event.globalPosition,
    );
    final SelectionResult result = super.handleSelectWord(event);
    _updateDragLocationsFromGeometries();
    return result;
  }

  @override
  SelectionResult handleGranularlyExtendSelection(
    GranularlyExtendSelectionEvent event,
  ) {
    final SelectionResult result = super.handleGranularlyExtendSelection(event);
    // The selection geometry may not have the accurate offset for the edges
    // that are outside of the viewport whose transform may not be valid. Only
    // the edge this event is updating is sure to be accurate.
    _updateDragLocationsFromGeometries(
      forceUpdateStart: !event.isEnd,
      forceUpdateEnd: event.isEnd,
    );
    if (_selectionStartsInScrollable) {
      _jumpToEdge(event.isEnd);
    }
    return result;
  }

  @override
  SelectionResult handleDirectionallyExtendSelection(
    DirectionallyExtendSelectionEvent event,
  ) {
    final SelectionResult result = super.handleDirectionallyExtendSelection(
      event,
    );
    // The selection geometry may not have the accurate offset for the edges
    // that are outside of the viewport whose transform may not be valid. Only
    // the edge this event is updating is sure to be accurate.
    _updateDragLocationsFromGeometries(
      forceUpdateStart: !event.isEnd,
      forceUpdateEnd: event.isEnd,
    );
    if (_selectionStartsInScrollable) {
      _jumpToEdge(event.isEnd);
    }
    return result;
  }

  void _jumpToEdge(bool isExtent) {
    final Selectable selectable;
    final double? lineHeight;
    final SelectionPoint? edge;
    if (isExtent) {
      selectable = selectables[currentSelectionEndIndex];
      edge = selectable.value.endSelectionPoint;
      lineHeight = selectable.value.endSelectionPoint!.lineHeight;
    } else {
      selectable = selectables[currentSelectionStartIndex];
      edge = selectable.value.startSelectionPoint;
      lineHeight = selectable.value.startSelectionPoint?.lineHeight;
    }
    if (lineHeight == null || edge == null) {
      return;
    }
    final scrollableBox = state.context.findRenderObject()! as RenderBox;
    final Matrix4 transform = selectable.getTransformTo(scrollableBox);
    final Offset edgeOffsetInScrollableCoordinates = MatrixUtils.transformPoint(
      transform,
      edge.localPosition,
    );
    final scrollableRect = Rect.fromLTRB(
      0,
      0,
      scrollableBox.size.width,
      scrollableBox.size.height,
    );
    switch (state.axisDirection) {
      case AxisDirection.up:
        final double edgeBottom = edgeOffsetInScrollableCoordinates.dy;
        final double edgeTop =
            edgeOffsetInScrollableCoordinates.dy - lineHeight;
        if (edgeBottom >= scrollableRect.bottom &&
            edgeTop <= scrollableRect.top) {
          return;
        }
        if (edgeBottom > scrollableRect.bottom) {
          position.jumpTo(position.pixels + scrollableRect.bottom - edgeBottom);
          return;
        }
        if (edgeTop < scrollableRect.top) {
          position.jumpTo(position.pixels + scrollableRect.top - edgeTop);
        }
        return;
      case AxisDirection.right:
        final double edge = edgeOffsetInScrollableCoordinates.dx;
        if (edge >= scrollableRect.right && edge <= scrollableRect.left) {
          return;
        }
        if (edge > scrollableRect.right) {
          position.jumpTo(position.pixels + edge - scrollableRect.right);
          return;
        }
        if (edge < scrollableRect.left) {
          position.jumpTo(position.pixels + edge - scrollableRect.left);
        }
        return;
      case AxisDirection.down:
        final double edgeBottom = edgeOffsetInScrollableCoordinates.dy;
        final double edgeTop =
            edgeOffsetInScrollableCoordinates.dy - lineHeight;
        if (edgeBottom >= scrollableRect.bottom &&
            edgeTop <= scrollableRect.top) {
          return;
        }
        if (edgeBottom > scrollableRect.bottom) {
          position.jumpTo(position.pixels + edgeBottom - scrollableRect.bottom);
          return;
        }
        if (edgeTop < scrollableRect.top) {
          position.jumpTo(position.pixels + edgeTop - scrollableRect.top);
        }
        return;
      case AxisDirection.left:
        final double edge = edgeOffsetInScrollableCoordinates.dx;
        if (edge >= scrollableRect.right && edge <= scrollableRect.left) {
          return;
        }
        if (edge > scrollableRect.right) {
          position.jumpTo(position.pixels + scrollableRect.right - edge);
          return;
        }
        if (edge < scrollableRect.left) {
          position.jumpTo(position.pixels + scrollableRect.left - edge);
        }
        return;
    }
  }

  bool _globalPositionInScrollable(Offset globalPosition) {
    final box = state.context.findRenderObject()! as RenderBox;
    final Offset localPosition = box.globalToLocal(globalPosition);
    final rect = Rect.fromLTWH(0, 0, box.size.width, box.size.height);
    return rect.contains(localPosition);
  }

  Rect _dragTargetFromEvent(SelectionEdgeUpdateEvent event) {
    return Rect.fromCenter(
      center: event.globalPosition,
      width: _kDefaultDragTargetSize,
      height: _kDefaultDragTargetSize,
    );
  }

  @override
  SelectionResult dispatchSelectionEventToChild(
    Selectable selectable,
    SelectionEvent event,
  ) {
    switch (event.type) {
      case SelectionEventType.startEdgeUpdate:
        _selectableStartEdgeUpdateRecords[selectable] = state.position.pixels;
        ensureChildUpdated(selectable);
      case SelectionEventType.endEdgeUpdate:
        _selectableEndEdgeUpdateRecords[selectable] = state.position.pixels;
        ensureChildUpdated(selectable);
      case SelectionEventType.granularlyExtendSelection:
      case SelectionEventType.directionallyExtendSelection:
        ensureChildUpdated(selectable);
        _selectableStartEdgeUpdateRecords[selectable] = state.position.pixels;
        _selectableEndEdgeUpdateRecords[selectable] = state.position.pixels;
      case SelectionEventType.clear:
        _selectableEndEdgeUpdateRecords.remove(selectable);
        _selectableStartEdgeUpdateRecords.remove(selectable);
      case SelectionEventType.selectAll:
      case SelectionEventType.selectWord:
      case SelectionEventType.selectParagraph:
        _selectableEndEdgeUpdateRecords[selectable] = state.position.pixels;
        _selectableStartEdgeUpdateRecords[selectable] = state.position.pixels;
    }
    return super.dispatchSelectionEventToChild(selectable, event);
  }

  @override
  void ensureChildUpdated(Selectable selectable) {
    final double newRecord = state.position.pixels;
    final double? previousStartRecord =
        _selectableStartEdgeUpdateRecords[selectable];
    if (_currentDragStartRelatedToOrigin != null &&
        (previousStartRecord == null ||
            (newRecord - previousStartRecord).abs() >
                precisionErrorTolerance)) {
      // Make sure the selectable has up to date events.
      // Ruddr (A226): [_whereNow].
      final Offset startOffset = _whereNow(_currentDragStartRelatedToOrigin!);
      selectable.dispatchSelectionEvent(
        SelectionEdgeUpdateEvent.forStart(globalPosition: startOffset),
      );
      // Make sure we track that we have synthesized a start event for this selectable,
      // so we don't synthesize events unnecessarily.
      _selectableStartEdgeUpdateRecords[selectable] = state.position.pixels;
    }
    final double? previousEndRecord =
        _selectableEndEdgeUpdateRecords[selectable];
    if (_currentDragEndRelatedToOrigin != null &&
        (previousEndRecord == null ||
            (newRecord - previousEndRecord).abs() > precisionErrorTolerance)) {
      // Make sure the selectable has up to date events.
      // Ruddr (A226): [_whereNow].
      final Offset endOffset = _whereNow(_currentDragEndRelatedToOrigin!);
      selectable.dispatchSelectionEvent(
        SelectionEdgeUpdateEvent.forEnd(globalPosition: endOffset),
      );
      // Make sure we track that we have synthesized an end event for this selectable,
      // so we don't synthesize events unnecessarily.
      _selectableEndEdgeUpdateRecords[selectable] = state.position.pixels;
    }
  }

  @override
  void dispose() {
    _selectableStartEdgeUpdateRecords.clear();
    _selectableEndEdgeUpdateRecords.clear();
    _scheduledLayoutChange = false;
    // Ruddr (A226): none before the scroll view was built.
    _scroller?.stopAutoScroll();
    super.dispose();
  }
}
