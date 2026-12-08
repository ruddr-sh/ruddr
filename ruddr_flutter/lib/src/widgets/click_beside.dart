import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

/// A click or a tap on [child], [onClick], taken beside the gestures of
/// what it holds rather than in their arena, so that none of them wins it
/// away, as the terminal's own selection would: a press of the primary
/// button, or a touch, that comes up without having moved further than a
/// tap may, given where and how it came up. One that went further on the
/// way, a drag, is none, even back where it began; so is a touch held as
/// long as a long press, which selects.
class ClickBeside extends HookWidget {
  const ClickBeside({super.key, required this.onClick, required this.child});

  final void Function(PointerUpEvent up) onClick;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // The press that may be a click, by its pointer, and where it went
    // down; none once it went further.
    final press = useRef<(int, Offset)?>(null);
    // A touch's long press under way, which ends it as a click.
    final long = useRef<Timer?>(null);
    useEffect(
      () =>
          () => long.value?.cancel(),
      const [],
    );
    final gestures = MediaQuery.maybeGestureSettingsOf(context);
    bool near(PointerEvent event, Offset from) =>
        (event.position - from).distance <=
        computeHitSlop(event.kind, gestures);
    return Listener(
      onPointerDown: (event) {
        long.value?.cancel();
        if (event.kind == PointerDeviceKind.mouse) {
          press.value = event.buttons == kPrimaryMouseButton
              ? (event.pointer, event.position)
              : null;
          return;
        }
        press.value = (event.pointer, event.position);
        long.value = Timer(kLongPressTimeout, () {
          if (press.value?.$1 == event.pointer) press.value = null;
        });
      },
      onPointerMove: (event) {
        if (press.value case (
          final pointer,
          final from,
        ) when pointer == event.pointer && !near(event, from)) {
          press.value = null;
          long.value?.cancel();
        }
      },
      onPointerCancel: (event) {
        if (press.value?.$1 != event.pointer) return;
        press.value = null;
        long.value?.cancel();
      },
      onPointerUp: (event) {
        final pressed = press.value;
        if (pressed?.$1 != event.pointer) return;
        press.value = null;
        long.value?.cancel();
        if (near(event, pressed!.$2)) onClick(event);
      },
      child: child,
    );
  }
}
