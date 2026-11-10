import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [sliver], the whole of a scroll view's content, with the selection's
/// edges handed to it where the pointer is, under a zoom too (`Zoom`).
///
/// Flutter 3.44's scroll view keeps a drag's edges as though its content
/// were scrolled back to its start: it moves each edge by how far it's
/// scrolled, on the screen, and back again, in its own points, as it hands
/// the edge on (`_ScrollableSelectionContainerDelegate`). Under a zoom the
/// two differ, and an edge landed off by the zoom's part of the scroll: 10%
/// of it on the desktop, 7% on the phone, a turn or two above the pointer in
/// a long thread scrolled up. Each part of the content takes its edges here
/// moved back by that much, as the scroll view hands them on, so a drag, and
/// what the scroll view hands on again as it scrolls under a held drag, lands
/// where it was.
///
/// It goes straight under the scroll view, over all of what it holds.
class ScrolledSelection extends StatefulWidget {
  const ScrolledSelection({super.key, required this.sliver});

  final Widget sliver;

  @override
  State<ScrolledSelection> createState() => _ScrolledSelectionState();
}

class _ScrolledSelectionState extends State<ScrolledSelection> {
  final _parts = _Parts();

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _parts.update(
      selection: SelectionContainer.maybeOf(context),
      scrollable: Scrollable.maybeOf(context),
    );
  }

  @override
  void dispose() {
    _parts.update(selection: null, scrollable: null);
    super.dispose();
  }

  // The same scope whether or not there's a selection over the scroll view,
  // so that its content isn't built anew as one comes or goes; with none,
  // what registers goes no further.
  @override
  Widget build(BuildContext context) =>
      SelectionRegistrarScope(registrar: _parts, child: widget.sliver);
}

/// What registers in the scroll view's content, each part handed on to the
/// scroll view's selection as an [_EdgesWhereDrawn] of it.
class _Parts implements SelectionRegistrar {
  /// The scroll view's selection, and the scroll view.
  SelectionRegistrar? _selection;
  ScrollableState? _scrollable;

  final _handedOn = <Selectable, _EdgesWhereDrawn>{};

  void update({
    required SelectionRegistrar? selection,
    required ScrollableState? scrollable,
  }) {
    _scrollable = scrollable;
    if (selection == _selection) return;
    for (final part in _handedOn.values) {
      _selection?.remove(part);
      selection?.add(part);
    }
    _selection = selection;
  }

  @override
  void add(Selectable selectable) {
    final part = _handedOn[selectable] = _EdgesWhereDrawn(selectable, this);
    _selection?.add(part);
  }

  @override
  void remove(Selectable selectable) {
    final part = _handedOn.remove(selectable);
    if (part != null) _selection?.remove(part);
  }

  /// [at], an edge the scroll view hands on, where it's drawn: less the
  /// zoom's part of how far the content is scrolled. The scroll view adds
  /// that much on the screen and takes it off in its own points.
  Offset whereDrawn(Offset at) {
    final scrollable = _scrollable;
    final box = scrollable?.context.findRenderObject();
    if (scrollable == null || box is! RenderBox || !box.attached) return at;
    if (!at.isFinite) return at;
    final pixels = scrollable.position.pixels;
    final scrolled = switch (scrollable.axisDirection) {
      AxisDirection.up => Offset(0, -pixels),
      AxisDirection.down => Offset(0, pixels),
      AxisDirection.left => Offset(-pixels, 0),
      AxisDirection.right => Offset(pixels, 0),
    };
    final toScreen = box.getTransformTo(null);
    final onScreen =
        MatrixUtils.transformPoint(toScreen, scrolled) -
        MatrixUtils.transformPoint(toScreen, Offset.zero);
    return at - (onScreen - scrolled);
  }
}

/// [part], with the edges the scroll view hands it put where they're drawn
/// ([_Parts.whereDrawn]).
class _EdgesWhereDrawn implements Selectable {
  _EdgesWhereDrawn(this.part, this.parts);

  final Selectable part;
  final _Parts parts;

  @override
  SelectionResult dispatchSelectionEvent(SelectionEvent event) =>
      part.dispatchSelectionEvent(switch (event) {
        SelectionEdgeUpdateEvent(type: SelectionEventType.startEdgeUpdate) =>
          SelectionEdgeUpdateEvent.forStart(
            globalPosition: parts.whereDrawn(event.globalPosition),
            granularity: event.granularity,
          ),
        SelectionEdgeUpdateEvent() => SelectionEdgeUpdateEvent.forEnd(
          globalPosition: parts.whereDrawn(event.globalPosition),
          granularity: event.granularity,
        ),
        _ => event,
      });

  @override
  SelectionGeometry get value => part.value;

  @override
  void addListener(VoidCallback listener) => part.addListener(listener);

  @override
  void removeListener(VoidCallback listener) => part.removeListener(listener);

  @override
  Size get size => part.size;

  @override
  Matrix4 getTransformTo(RenderObject? ancestor) =>
      part.getTransformTo(ancestor);

  @override
  List<Rect> get boundingBoxes => part.boundingBoxes;

  @override
  int get contentLength => part.contentLength;

  @override
  SelectedContentRange? getSelection() => part.getSelection();

  @override
  SelectedContent? getSelectedContent() => part.getSelectedContent();

  @override
  void pushHandleLayers(LayerLink? startHandle, LayerLink? endHandle) =>
      part.pushHandleLayers(startHandle, endHandle);

  /// [part] is its owner's to dispose of.
  @override
  void dispose() {}
}
