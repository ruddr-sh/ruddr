import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// Whether clicks and taps reach a view: only while the gate is [open]. As it
/// closes, a press under way in the view comes to nothing. What the view
/// shows elsewhere, such as a popover's menu or sheet in the overlay, goes by
/// the same gate ([around]), and what follows it otherwise, such as the
/// keyboard of a sheet in a route of its own, hears it open and close.
class PointerGate extends ChangeNotifier {
  var _open = true;

  /// The pointers pressed in what the gate guards, which it lets go of as it
  /// closes.
  final _pressed = <int>{};

  bool get open => _open;

  /// Opens the gate or, as its view starts to leave, closes it: a click or
  /// tap that comes after reaches nothing it guards, and a press under way
  /// in it is cancelled, so that its tap never fires. Then it tells whoever
  /// listens, at once.
  set open(bool value) {
    if (value == _open) return;
    _open = value;
    if (!value) {
      _pressed.forEach(GestureBinding.instance.cancelPointer);
      _pressed.clear();
    }
    notifyListeners();
  }

  /// [child] under the gate, asked as each pointer goes down.
  Widget guard(Widget child) => _PointerWhile(
    takes: () => _open,
    child: Listener(
      // Every press in it, also one that a control's enlarged touch target
      // takes from beside the control, straight to the control.
      behavior: HitTestBehavior.translucent,
      onPointerDown: (event) => _pressed.add(event.pointer),
      onPointerUp: (event) => _pressed.remove(event.pointer),
      onPointerCancel: (event) => _pressed.remove(event.pointer),
      child: child,
    ),
  );

  /// [child], which a view above [context] shows outside its own subtree, as
  /// a popover's panel in the overlay, under that view's gate, if it has one.
  /// The gate hears every press within [child], so [child] is what the view
  /// shows and nothing around it: a menu's panel, not the box as wide as the
  /// window that places it.
  static Widget around(BuildContext context, Widget child) =>
      switch (context.getInheritedWidgetOfExactType<PointerGateScope>()) {
        final scope? => scope.gate.guard(child),
        null => child,
      };
}

/// [child], which takes clicks and taps only while [shown], under a gate of
/// its own: from the frame it starts to leave while it still shows, as what
/// a cross-fade fades out or a button that folds away, no click, tap or
/// screen reader's action reaches it, and a press under way in it comes to
/// nothing ([PointerGate.open]), so that lifting it calls nothing, neither
/// what [child] called as it was pressed nor what it calls by then.
class TapsWhileShown extends StatefulWidget {
  const TapsWhileShown({super.key, required this.shown, required this.child});

  final bool shown;

  final Widget child;

  @override
  State<TapsWhileShown> createState() => _TapsWhileShownState();
}

class _TapsWhileShownState extends State<TapsWhileShown> {
  final _gate = PointerGate();

  @override
  void initState() {
    super.initState();
    _gate.open = widget.shown;
  }

  @override
  void didUpdateWidget(TapsWhileShown oldWidget) {
    super.didUpdateWidget(oldWidget);
    _gate.open = widget.shown;
  }

  @override
  void dispose() {
    _gate.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      IgnorePointer(ignoring: !widget.shown, child: _gate.guard(widget.child));
}

/// Makes [gate] the gate of what [child] shows elsewhere ([PointerGate.around]).
class PointerGateScope extends InheritedWidget {
  const PointerGateScope({super.key, required this.gate, required super.child});

  final PointerGate gate;

  @override
  bool updateShouldNotify(PointerGateScope oldWidget) =>
      !identical(gate, oldWidget.gate);
}

/// Lets a click or tap reach its child only while [takes] says so, which it
/// asks as each comes.
class _PointerWhile extends SingleChildRenderObjectWidget {
  const _PointerWhile({required this.takes, super.child});

  final bool Function() takes;

  @override
  _RenderPointerWhile createRenderObject(BuildContext context) =>
      _RenderPointerWhile(takes);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPointerWhile renderObject,
  ) => renderObject.takes = takes;
}

class _RenderPointerWhile extends RenderProxyBox {
  _RenderPointerWhile(this.takes);

  bool Function() takes;

  @override
  bool hitTest(BoxHitTestResult result, {required Offset position}) =>
      takes() && super.hitTest(result, position: position);
}
