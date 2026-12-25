import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';

/// Keeps where the last click or tap in the app landed, for as long as
/// another at its place is the same double click's, for [FirstClickOnly]. The
/// app's root holds it, over every screen and all that opens over one, since
/// the button a second click lands on needn't have been there at the first.
class Clicks extends StatefulWidget {
  const Clicks({super.key, required this.child});

  final Widget child;

  /// How long after a click another at its place is still the same double
  /// click's: Windows' own time for one.
  static const within = Duration(milliseconds: 500);

  /// How far from a click another still lands at its place, the pointer not
  /// moved: half a finger's own room.
  static const near = 24.0;

  @override
  State<Clicks> createState() => _ClicksState();
}

class _ClicksState extends State<Clicks> {
  /// Where the last one landed; null once its time is up.
  Offset? _last;
  Timer? _over;

  /// Whether the press [down], not yet told to [_pressed], comes in a double
  /// click after its first.
  bool _follows(PointerDownEvent down) => switch (_last) {
    final last? =>
      _clicks(down) && (down.position - last).distance <= Clicks.near,
    null => false,
  };

  /// Whether [down] is a touch or the mouse's own button, as a click is.
  static bool _clicks(PointerDownEvent down) => down.buttons == kPrimaryButton;

  void _pressed(PointerDownEvent down) {
    if (!_clicks(down)) return;
    _last = down.position;
    _over?.cancel();
    _over = Timer(Clicks.within, () => _last = null);
  }

  @override
  void dispose() {
    _over?.cancel();
    super.dispose();
  }

  // A press goes to what it lands on first and to what holds that after, so
  // a button asks [_follows] of it before it is the last one.
  @override
  Widget build(BuildContext context) => _ClicksScope(
    clicks: this,
    child: Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: _pressed,
      child: widget.child,
    ),
  );
}

class _ClicksScope extends InheritedWidget {
  const _ClicksScope({required this.clicks, required super.child});

  final _ClicksState clicks;

  @override
  bool updateShouldNotify(_ClicksScope oldWidget) => clicks != oldWidget.clicks;
}

/// [child], a button that stops, deletes or sends something at once, which
/// takes a click only as its first (L639): your own click can bring it under
/// the pointer, as To the latest brings the live line's Stop, and a double
/// click's second would press what you never aimed at. That one comes to
/// nothing, here and in what holds the button, until [Clicks.within] after
/// your last click there, or once the pointer has moved. A click with none
/// before it acts at once, as the keyboard and a screen reader always do.
///
/// It stands inside the button's touch room (TouchTarget), which gives it the
/// touches beside what it draws.
class FirstClickOnly extends StatelessWidget {
  const FirstClickOnly({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Listener(
    onPointerDown: (down) {
      final clicks = context
          .getInheritedWidgetOfExactType<_ClicksScope>()
          ?.clicks;
      if (clicks == null || !clicks._follows(down)) return;
      GestureBinding.instance.cancelPointer(down.pointer);
    },
    child: child,
  );
}
