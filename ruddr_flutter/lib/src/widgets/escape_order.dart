import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Escape, one step at a time (navigation.md, *‹ goes up one level*; A79):
/// what Escape closes or takes up a level joins the order as it opens, and
/// a press goes to the last to join that takes it, and to that one alone,
/// wherever the focus is ([EscapeKeys]): a menu over the window before the
/// chat's state under its header, that before a page's sheet on the phone,
/// and that before the side panel's level. A field takes it first while you
/// write in it, as a note's box does. Each was a keyboard handler of its
/// own once, which one press reached all of.
abstract final class EscapeOrder {
  static final _takers = <_Taker>[];

  /// Joins [take], which takes a press of Escape and says whether it did:
  /// as the last to join it hears the press before those that joined
  /// before it, and once it takes it, they don't. What it returns leaves
  /// the order.
  static VoidCallback join(bool Function() take) {
    final taker = _Taker(take);
    _takers.add(taker);
    return () => _takers.remove(taker);
  }

  /// Gives a press of Escape to the last to join that takes it; whether
  /// one did.
  static bool take() {
    // Last first, as they stand now: one may leave or join as it takes it.
    for (final taker in _takers.reversed.toList()) {
      if (taker.take()) return true;
    }
    return false;
  }
}

/// A place in [EscapeOrder], left by itself even when another joins with
/// the same callback.
final class _Taker {
  _Taker(this.take);

  final bool Function() take;
}

/// Hears Escape under [child], the window's screens, their menus and tips,
/// for [EscapeOrder]: wherever the focus is, a press that what has it
/// doesn't answer itself goes to the order. A field that puts back what you
/// typed, or the agent's screen, which sends it on to the agent, answers it
/// first; a dialog's own Escape comes after the order, which none of its
/// takers covered by it takes.
class EscapeKeys extends StatelessWidget {
  const EscapeKeys({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onKeyEvent: (_, event) =>
        event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape &&
            EscapeOrder.take()
        ? KeyEventResult.handled
        : KeyEventResult.ignored,
    child: child,
  );
}
