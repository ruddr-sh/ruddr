import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'buttons.dart';
import 'whole_pixels.dart';

// A notification in the window (app.css's `.toast`), the quiet toast of a
// call (shell.md, *A quiet toast*) and a kept note's (design page 20, v2).

/// How long a notification shows, its time running while it isn't hovered
/// (calls.md, *A42's answers*; motion.md, *Toast*).
const toastStays = Duration(seconds: 6);

/// What a notification stands on (app.css's `.toast`): the surface, outlined
/// and floating, its corners rounded as what floats is. Its line goes around
/// it, as the page's outline does.
class ToastFrame extends StatelessWidget {
  const ToastFrame({super.key, required this.child});

  final Widget child;

  /// How thick its line is.
  static const line = 1.0;

  /// How wide a notification is on the desktop, as drawn, inside its line.
  static const width = 344.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(context, color: palette.line, width: line),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: child,
    );
  }
}

/// What a notification says (app.css's `.toast .tt`, `.ts` and `.btn`): its
/// [head], the [line] under it, when it has one, and its [action] at its
/// end, over both: Open, or Undo as a chat started fresh says (design page
/// 17); none with no [onOpen], as a refusal says only why (A101).
class ToastBody extends StatelessWidget {
  const ToastBody({
    super.key,
    required this.head,
    this.line,
    required this.onOpen,
    this.action = 'Open',
  });

  final Widget head;
  final Widget? line;
  final VoidCallback? onOpen;

  /// What its button says.
  final String action;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(14, 11, 10, 11),
    child: Row(
      spacing: 12,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 2,
            children: [head, ?line],
          ),
        ),
        if (onOpen case final onOpen?)
          Button(
            label: action,
            small: true,
            firstClickOnly: true,
            onPressed: onOpen,
          ),
      ],
    ),
  );
}

/// A notification at its place, as it comes and goes (motion.md, *Toast*):
/// the one [showing], its [child] keyed by it, rises in at its place, and
/// the one it replaces, or whose time is up, fades out where it stands.
class ToastSwitcher extends StatelessWidget {
  const ToastSwitcher({
    super.key,
    required this.showing,
    required this.child,
    this.alignment = Alignment.topCenter,
  });

  /// The key of the notification that shows; null while none does.
  final Key? showing;

  /// The notification keyed [showing], or nothing.
  final Widget child;

  /// Where what leaves and what comes stand against each other.
  final AlignmentGeometry alignment;

  /// How far it rises as it comes in.
  static const rise = 8.0;

  @override
  Widget build(BuildContext context) {
    final motion = Motion.of(context);
    return AnimatedSwitcher(
      duration: motion.medium,
      reverseDuration: motion.short,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.curve,
      layoutBuilder: (current, previous) =>
          Stack(alignment: alignment, children: [...previous, ?current]),
      transitionBuilder: (child, animation) {
        final coming = showing != null && child.key == showing;
        return FadeTransition(
          opacity: animation,
          child: coming
              ? AnimatedBuilder(
                  animation: animation,
                  builder: (context, child) => Transform.translate(
                    offset: Offset(0, rise * (1 - animation.value)),
                    child: child,
                  ),
                  child: child,
                )
              : child,
        );
      },
      child: child,
    );
  }
}

/// [child], a notification, which goes once it has shown [stays]: its time
/// runs while the pointer isn't on it, and starts again as the pointer
/// leaves it (motion.md, *Toast*). Another [shown] starts it again. Its
/// time runs only while [runs], from when it turns true, the pointer's rest
/// on it kept from before: one card that shows something else first, as
/// the star's ask turns into its thanks in place (A452).
class ToastStay extends HookWidget {
  const ToastStay({
    super.key,
    required this.shown,
    required this.onGone,
    this.stays = toastStays,
    this.runs = true,
    required this.child,
  });

  /// What it shows, whose time it runs.
  final Object? shown;

  /// How long it shows, its time running while it isn't hovered: a
  /// notification's [toastStays], unless what floats says otherwise, as the
  /// band over a page that slept does (live.md, *Round 2*).
  final Duration stays;

  /// Takes it down, once its time is up.
  final VoidCallback onGone;

  /// Whether its time runs.
  final bool runs;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final hovered = useState(false);
    final gone = useRef(onGone)..value = onGone;
    useEffect(() {
      hovered.value = false;
      return null;
    }, [shown]);
    useEffect(() {
      if (!runs || hovered.value) return null;
      return Timer(stays, () => gone.value()).cancel;
    }, [shown, stays, hovered.value, runs]);
    return MouseRegion(
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: child,
    );
  }
}
