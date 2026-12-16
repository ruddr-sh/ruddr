import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// [child], a row, a chip, a tab or a button you press, its words no part
/// of a selection around it, such as the thread's (`ReadSelection`): it
/// keeps its press, a double click or a long press on it keeps what it
/// did, and a mouse's drag that starts on it selects nothing, since it
/// takes the drag itself. A touch's drag goes on to what scrolls or swipes,
/// as before; with no selection around, it takes no drag either.
///
/// An item's row whose words are what you read, as a state item's or a
/// page's, [joins] a selection all the same: a drag that starts on it still
/// selects nothing, but one from around it takes its words in, and so does
/// a long press on the phone, where the row has none of its own.
class Unselected extends StatelessWidget {
  const Unselected({super.key, this.joins = false, required this.child});

  /// Whether its words join a selection that reaches them from around it.
  final bool joins;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The same widgets either way, so that what it holds keeps its state.
    return RawGestureDetector(
      gestures: unselectedDrag(context),
      child: joins ? child : SelectionContainer.disabled(child: child),
    );
  }
}

/// What takes a mouse's drag that starts on a control, which then selects
/// nothing, for its [RawGestureDetector.gestures]: [Unselected]'s, and a
/// control piece's own. Nothing where no selection is around [context].
Map<Type, GestureRecognizerFactory> unselectedDrag(BuildContext context) => {
  if (SelectionContainer.maybeOf(context) != null)
    _MouseDrag: GestureRecognizerFactoryWithHandlers<_MouseDrag>(
      _MouseDrag.new,
      (drag) => drag.onStart = (_) {},
    ),
};

/// A mouse's drag, which a selection around would take otherwise.
class _MouseDrag extends PanGestureRecognizer {
  _MouseDrag() : super(supportedDevices: const {PointerDeviceKind.mouse});
}
