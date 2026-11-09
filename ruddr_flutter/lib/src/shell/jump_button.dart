import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';

/// A round button that jumps through the thread, as the one to the latest
/// does (the chat page's `.jump`): its glyph in ink-2, ink under the pointer,
/// on the page's ground with the floating shadow and no border. It fades in
/// while [shown] and out while not (motion.md).
class JumpButton extends StatelessWidget {
  const JumpButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.shown,
    this.dot = false,
    required this.onPressed,
  });

  final GlyphData glyph;

  /// What it does: its tooltip on the desktop (the page's `title`), and what
  /// screen readers say of it.
  final String label;

  final bool shown;

  /// Whether something calls you to where it jumps: the accent's dot at its
  /// top right (`.nd2`), which fades in and out as it does.
  final bool dot;

  final VoidCallback onPressed;

  /// How wide and tall it is, larger on the phone, for the thumb (app.css's
  /// `.phone .jump`).
  static double sizeOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? 36 : 32;

  /// How wide the dot is, and the ring of the page's ground around it.
  static const _dot = 8.0;
  static const _ring = 2.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final size = sizeOf(context);
    final button = TouchTarget(
      child: Semantics(
        button: true,
        label: label,
        child: _Hover(
          builder: (hovered) => GestureDetector(
            onTap: onPressed,
            child: SizedBox.square(
              dimension: size,
              // Its corner holds the dot, whose ring goes over its edge.
              child: Stack(
                clipBehavior: Clip.none,
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        color: palette.page,
                        shape: BoxShape.circle,
                        boxShadow: palette.shadow2,
                      ),
                    ),
                  ),
                  StateFade(
                    on: hovered,
                    builder: (context, t, _) => Glyph(
                      glyph,
                      size: 14,
                      color: Color.lerp(palette.ink2, palette.ink, t),
                    ),
                  ),
                  Positioned(
                    top: 0,
                    right: 0,
                    child: _Fade(
                      shown: dot,
                      child: Container(
                        width: _dot,
                        height: _dot,
                        decoration: BoxDecoration(
                          color: palette.accent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: palette.page,
                            width: _ring,
                            strokeAlign: BorderSide.strokeAlignOutside,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    return _Fade(
      shown: shown,
      child: FormFactor.of(context) == FormFactor.phone
          ? button
          : Tooltip(message: label, child: button),
    );
  }
}

/// What [builder] builds, told whether the pointer is over it.
class _Hover extends HookWidget {
  const _Hover({required this.builder});

  final Widget Function(bool hovered) builder;

  @override
  Widget build(BuildContext context) {
    final hovered = useState(false);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: builder(hovered.value),
    );
  }
}

/// [child], faded in while [shown] and out while not, on the one curve both
/// ways, in the time a small change of state takes (motion.md). Fading out,
/// it takes no taps, and screen readers don't find it.
class _Fade extends HookWidget {
  const _Fade({required this.shown, required this.child});

  final bool shown;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final duration = Motion.of(context).short;
    final controller = useAnimationController(
      duration: duration,
      initialValue: shown ? 1 : 0,
    );
    // Reduced motion reaches a fade that starts after it.
    controller.duration = duration;
    final opacity = useMemoized(() => Motion.curved(controller), [controller]);
    useEffect(() => opacity.dispose, [opacity]);
    useEffect(() {
      shown ? controller.forward() : controller.reverse();
      return null;
    }, [shown]);
    return IgnorePointer(
      ignoring: !shown,
      child: ExcludeSemantics(
        excluding: !shown,
        child: FadeTransition(opacity: opacity, child: child),
      ),
    );
  }
}
