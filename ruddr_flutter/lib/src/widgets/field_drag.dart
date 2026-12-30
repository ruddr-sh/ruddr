import 'package:flutter/material.dart' show TextField;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// [child], a field where a drag selects from the letter you pressed, however
/// far its words, or the scroll it stands in, go meanwhile, as past the edge
/// of either (A718): the drag of a double click and of a triple one too, and
/// a finger's that rested on a word.
///
/// Flutter 3.44's gestures take the point you pressed back by how far the
/// field and the scroll nearest it went since, in their own points, on the
/// screen, whose points a zoom makes larger (`Zoom`): at the window's 1.1, a
/// selection's start slipped a line for each ten that scrolled, and the field
/// then went back to show it. They miss what moves the field with no scroll of
/// that one's, as a list around it. 3.50.4 keeps the same sums
/// (`TextSelectionGestureDetectorBuilder.onDragSelectionUpdate`), and a field
/// takes no gestures but its own. It asks the scroll nearest it how far it
/// went, though, through [Scrollable.maybeOf]: the one here, which scrolls
/// nothing, and tells it how far the field's words went on the screen.
class FieldDrag extends StatefulWidget {
  const FieldDrag({super.key, required this.child});

  final TextField child;

  @override
  State<FieldDrag> createState() => _FieldDragState();
}

class _FieldDragState extends State<FieldDrag> {
  late final _place = _PlaceController(_went);

  /// Where its words started on the screen as you pressed, for the drag that
  /// starts there: what the press brings into sight, or anything else, can
  /// move them before it does.
  double? _pressed;

  /// Whether it's one line, which scrolls sideways.
  bool get _oneLine => widget.child.maxLines == 1;

  @override
  void dispose() {
    _place.dispose();
    super.dispose();
  }

  /// The field's own text, laid out; null before.
  RenderEditable? get _text {
    RenderEditable? found;
    void look(RenderObject object) {
      if (found != null) return;
      if (object is RenderEditable) {
        found = object;
      } else {
        object.visitChildren(look);
      }
    }

    if (context.findRenderObject() case final object?) look(object);
    final text = found;
    return text != null && text.hasSize && text.offset.hasPixels ? text : null;
  }

  /// Where the words of [text] start on the screen, down it, or across it for
  /// one line.
  double _startOf(RenderEditable text) {
    final went = text.offset.pixels;
    return _oneLine
        ? text.localToGlobal(Offset(-went, 0)).dx
        : text.localToGlobal(Offset(0, -went)).dy;
  }

  /// How far the scroll nearest the field says it went: as far as its words
  /// did on the screen, less what the field counts of its own scroll. Asked
  /// first as a drag starts, it's from where they stood as you pressed.
  double _went() {
    final text = _text;
    if (text == null) return 0;
    final start = _pressed ?? _startOf(text);
    _pressed = null;
    return -start - text.offset.pixels;
  }

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (_) => _pressed = switch (_text) {
      final text? => _startOf(text),
      null => null,
    },
    // No selection around it asks this scroll where its words went: of the
    // field, a selection takes none, its hint neither.
    child: SelectionContainer.disabled(
      child: _StillScroll(
        controller: _place,
        axisDirection: _oneLine ? AxisDirection.right : AxisDirection.down,
        child: widget.child,
      ),
    ),
  );
}

/// [child], in a scroll that scrolls nothing and draws nothing: a type of its
/// own, for what looks for a real one.
class _StillScroll extends Scrollable {
  _StillScroll({
    required super.controller,
    required super.axisDirection,
    required Widget child,
  }) : super(
         physics: const NeverScrollableScrollPhysics(),
         scrollBehavior: const _Bare(),
         hitTestBehavior: HitTestBehavior.deferToChild,
         excludeFromSemantics: true,
         viewportBuilder: (_, _) => child,
       );
}

/// With no scrollbar and no glow.
class _Bare extends ScrollBehavior {
  const _Bare();

  @override
  Widget buildScrollbar(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;

  @override
  Widget buildOverscrollIndicator(
    BuildContext context,
    Widget child,
    ScrollableDetails details,
  ) => child;
}

class _PlaceController extends ScrollController {
  _PlaceController(this.went) : super(keepScrollOffset: false);

  final double Function() went;

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _Place(physics: physics, context: context, went: went);
}

/// The place of a [_StillScroll], which [went] tells, and which nothing moves:
/// what brings the field into sight goes on to the scrolls around it.
class _Place extends ScrollPositionWithSingleContext {
  _Place({required super.physics, required super.context, required this.went})
    : super(keepScrollOffset: false);

  final double Function() went;

  @override
  double get pixels => went();

  @override
  double get minScrollExtent => 0;

  @override
  double get maxScrollExtent => 0;

  @override
  double get viewportDimension => 0;

  @override
  bool get outOfRange => false;

  @override
  bool get atEdge => true;

  @override
  Future<void> ensureVisible(
    RenderObject object, {
    double alignment = 0.0,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
    ScrollPositionAlignmentPolicy alignmentPolicy =
        ScrollPositionAlignmentPolicy.explicit,
    RenderObject? targetRenderObject,
  }) async {}

  @override
  void jumpTo(double value) {}

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) async {}

  @override
  void pointerScroll(double delta) {}
}
