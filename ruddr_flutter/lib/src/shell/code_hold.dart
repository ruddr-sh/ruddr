import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

import '../widgets/scrolled_selection.dart' show ScrolledSelection;
import 'code_layout.dart';
import 'review_code.dart' show CodeLines, CodeRow, linesOfRows;

/// The phone's code, [child], whose lines a finger takes for a note (A530;
/// review.md; design page 127, *A note on several lines, on the phone*):
/// held half a second on a line, it takes it, with the phone's own short
/// vibration; dragged on, up or down, it takes the lines it passes, and
/// gives them up as it goes back, the code scrolling on under it near the
/// view's top or foot, faster nearer the edge; and the note opens as it
/// lifts, on all of them ([onNote]). A second finger, or what takes the
/// screen from the app, lets them all go.
///
/// It's one listener over the code, not one a line: a line goes as it
/// scrolls away, and the finger's hold with it. Which line it went down on,
/// its line says ([heldAt]). A screen reader takes a line by its line's own
/// long press.
class CodeHold extends StatefulWidget {
  const CodeHold({
    super.key,
    required this.layout,
    required this.scroll,
    required this.pinned,
    required this.covered,
    required this.heldAt,
    required this.onHeld,
    required this.onNote,
    required this.child,
  });

  final CodeLayout layout;
  final ScrollController scroll;

  /// How far down the view what's pinned over its lines reaches now, and
  /// how much of its foot a sheet covers: the lines in sight stand between.
  final double Function()? pinned;
  final ValueListenable<double> covered;

  /// The line a pointer went down on, by its row's id ([CodeRow.id]); none
  /// for one that went down anywhere else, which holds nothing.
  final Object? Function(int pointer) heldAt;

  /// Told the lines the finger holds as they change, and none once it lets
  /// them go or lifts.
  final ValueChanged<CodeLines?> onHeld;

  /// Starts a note on the lines the finger held as it lifts; none where the
  /// code takes no note, which a hold does nothing on.
  final ValueChanged<CodeLines>? onNote;

  final Widget child;

  /// How near the first or the last line in sight a finger scrolls the code
  /// on: some two lines.
  static const _near = 40.0;

  @override
  State<CodeHold> createState() => _CodeHoldState();
}

class _CodeHoldState extends State<CodeHold> {
  /// The finger that holds, and the row it held first; none while none does.
  int? _pointer;
  Object? _from;

  /// Where it stands on the screen, and whether it moved as far as a drag
  /// takes to start: until it did, it's on the line it held, however it
  /// trembles.
  var _at = Offset.zero;
  var _drags = false;

  CodeLines? _lines;
  EdgeDraggingAutoScroller? _scroller;

  bool get _holds => _pointer != null;

  @override
  void didUpdateWidget(CodeHold oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_holds &&
        (widget.onNote == null ||
            !identical(oldWidget.layout, widget.layout) ||
            !identical(oldWidget.scroll, widget.scroll))) {
      _letGo(told: false);
    }
  }

  @override
  void dispose() {
    _letGo(told: false);
    super.dispose();
  }

  /// The view its rows scroll in.
  ScrollableState? get _view => switch (widget.scroll) {
    ScrollController(hasClients: true, :final position) =>
      switch (position.context) {
        final ScrollableState view => view,
        _ => null,
      },
    _ => null,
  };

  void _start(int pointer, LongPressStartDetails details) {
    final from = widget.heldAt(pointer);
    final at = from == null ? null : widget.layout.indexOf(from);
    final view = _view;
    if (at == null || view == null) return;
    final lines = linesOfRows(widget.layout.rows, at, at);
    if (lines == null) return;
    _pointer = pointer;
    _from = from;
    _at = details.globalPosition;
    _drags = false;
    _scroller = EdgeDraggingAutoScroller(
      view,
      velocityScalar: ScrolledSelection.velocity,
      onScrollViewScrolled: _reach,
    );
    GestureBinding.instance.pointerRouter.addGlobalRoute(_others);
    unawaited(Feedback.forLongPress(context));
    _hold(lines);
  }

  /// What else touches the screen while the finger holds: a second finger,
  /// or the finger's own end by another's hand, as a call's.
  void _others(PointerEvent event) {
    final second = event is PointerDownEvent && event.pointer != _pointer;
    if (second || event is PointerCancelEvent) _letGo();
  }

  void _move(LongPressMoveUpdateDetails details) {
    if (!_holds) return;
    _at = details.globalPosition;
    _drags = _drags || details.offsetFromOrigin.distance > kTouchSlop;
    if (_drags) _reach();
  }

  /// Takes the lines from the one it held first to the one under it now, and
  /// scrolls the code on while it's near the view's edge.
  void _reach() {
    if (!_holds) return;
    final view = _view?.context.findRenderObject();
    final from = widget.layout.indexOf(_from!);
    // Its line gone under it, it takes none, as the desktop's drag.
    if (view is! RenderBox || !view.hasSize || from == null) return _letGo();
    // All in the view's own points, which the phone draws larger on its
    // screen, the finger's.
    final tall = view.size.height;
    final top = widget.pinned?.call() ?? 0;
    final foot = math.max(top, tall - widget.covered.value);
    final down = view.globalToLocal(_at).dy;
    final to = widget.layout.rowInView(
      math.max(top, math.min(down, foot - 1)),
      widget.scroll.position.pixels,
    );
    if (to == null) return _letGo();
    _hold(linesOfRows(widget.layout.rows, from, to));
    // The scroller reads how far past the view's own edge its target
    // stands: as far as the finger came nearer than [CodeHold._near] to
    // where the lines in sight end; in its middle, it scrolls no more.
    final near = math.min(CodeHold._near, (foot - top) / 2);
    final target = switch (down) {
      _ when down > foot - near => tall + down - (foot - near),
      _ when down < top + near => down - (top + near),
      _ => tall / 2,
    };
    _scroller?.startAutoScrollIfNecessary(
      view.localToGlobal(Offset(0, target)) & Size.zero,
    );
  }

  void _hold(CodeLines? lines) {
    if (lines == _lines) return;
    _lines = lines;
    widget.onHeld(lines);
  }

  void _lift() {
    if (!_holds) return;
    final lines = _lines;
    _letGo();
    if (lines != null) widget.onNote?.call(lines);
  }

  void _letGo({bool told = true}) {
    if (!_holds) return;
    _pointer = null;
    _from = null;
    _lines = null;
    _scroller?.stopAutoScroll();
    _scroller = null;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_others);
    if (told) widget.onHeld(null);
  }

  @override
  Widget build(BuildContext context) => RawGestureDetector(
    excludeFromSemantics: true,
    gestures: {
      if (widget.onNote != null)
        _LineHold: GestureRecognizerFactoryWithHandlers<_LineHold>(
          _LineHold.new,
          (hold) => hold
            ..onLine = ((pointer) => widget.heldAt(pointer) != null)
            ..onLongPressStart = ((details) => _start(hold.pointer!, details))
            ..onLongPressMoveUpdate = _move
            ..onLongPressEnd = ((_) => _lift())
            ..onLongPressCancel = _letGo,
        ),
    },
    child: widget.child,
  );
}

/// A long press that starts on a line of the code alone, so that a tap held
/// on anything else among them, as a fold's button, is still its own.
class _LineHold extends LongPressGestureRecognizer {
  /// Whether the pointer went down on a line.
  late bool Function(int pointer) onLine;

  /// The pointer it follows.
  int? pointer;

  @override
  bool isPointerAllowed(PointerDownEvent event) =>
      onLine(event.pointer) && super.isPointerAllowed(event);

  @override
  void addAllowedPointer(PointerDownEvent event) {
    // The first of them, as a second changes nothing of the press.
    if (state == GestureRecognizerState.ready) pointer = event.pointer;
    super.addAllowedPointer(event);
  }
}
