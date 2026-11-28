import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// A click or a tap on [child], [onClick], taken beside the gestures of
/// what it holds rather than in their arena, so that none of them wins it
/// away, as the terminal's own selection would: a press of the primary
/// button, or a touch, that comes up without having moved further than a
/// tap may. One that went further on the way, a drag, is none, even back
/// where it began.
class ClickBeside extends HookWidget {
  const ClickBeside({super.key, required this.onClick, required this.child});

  final VoidCallback onClick;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The press that may be a click, by its pointer, and where it went
    // down; none once it went further.
    final press = useRef<(int, Offset)?>(null);
    final gestures = MediaQuery.maybeGestureSettingsOf(context);
    bool near(PointerEvent event, Offset from) =>
        (event.position - from).distance <=
        computeHitSlop(event.kind, gestures);
    return Listener(
      onPointerDown: (event) => press.value =
          event.kind == PointerDeviceKind.mouse &&
              event.buttons != kPrimaryMouseButton
          ? null
          : (event.pointer, event.position),
      onPointerMove: (event) {
        if (press.value case (
          final pointer,
          final from,
        ) when pointer == event.pointer && !near(event, from)) {
          press.value = null;
        }
      },
      onPointerCancel: (event) {
        if (press.value?.$1 == event.pointer) press.value = null;
      },
      onPointerUp: (event) {
        final pressed = press.value;
        if (pressed?.$1 != event.pointer) return;
        press.value = null;
        if (near(event, pressed!.$2)) onClick();
      },
      child: child,
    );
  }
}
