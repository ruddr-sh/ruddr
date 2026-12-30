import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import 'glyph.dart';
import 'shown_fade.dart';
import 'state_fade.dart';
import 'tip.dart';
import 'touch_target.dart';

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

  /// The room at the foot of what it scrolls that [count] of them take on the
  /// phone, [between] apart, the lowest [above] that foot, their touch room and
  /// all: there the thumb's way ends (`ThumbFoot`; scroll.md, *The phone*).
  /// None on the desktop, where a click on them is no click on the thumb.
  static double footOf(
    BuildContext context, {
    required double above,
    int count = 1,
    double between = 0,
  }) => FormFactor.of(context) == FormFactor.phone
      ? reachOf(context, above: above, count: count, between: between)
      : 0;

  /// How far up from the foot of what it scrolls [count] of them reach, as
  /// [footOf] says, on the desktop too, where they have no touch room.
  static double reachOf(
    BuildContext context, {
    required double above,
    int count = 1,
    double between = 0,
  }) {
    final size = sizeOf(context);
    final touch = FormFactor.of(context) == FormFactor.phone
        ? (minTouch - size) / 2
        : 0.0;
    return above + count * size + (count - 1) * between + touch;
  }

  /// How wide the dot is, and the ring of the page's ground around it.
  static const _dot = 8.0;
  static const _ring = 2.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final size = sizeOf(context);
    // Its tip inside its touch room, which a touch beside it reaches, as
    // its press is; its icon alone says it, so the phone shows its tip too
    // (L270).
    final button = TouchTarget(
      child: Tip(
        tip: label,
        onPhone: true,
        excludeFromSemantics: true,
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
                      child: ShownFade(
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
      ),
    );
    return ShownFade(shown: shown, child: button);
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
