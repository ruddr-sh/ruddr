import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import 'glyph.dart';
import 'quiet_scrollbar.dart';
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
    this.givesWay = false,
    this.dot = false,
    required this.onPressed,
  });

  final GlyphData glyph;

  /// What it does: its tooltip on the desktop (the page's `title`), and what
  /// screen readers say of it.
  final String label;

  final bool shown;

  /// Whether the day beside the thumb of what it scrolls stands, as while you
  /// hold that thumb ([ThumbHoldNotification]): on the phone, where the day
  /// lies over it, it fades out meanwhile (scroll.md, *The phone*).
  final bool givesWay;

  /// Whether something calls you to where it jumps: the accent's dot at its
  /// top right (`.nd2`), which fades in and out as it does.
  final bool dot;

  final VoidCallback onPressed;

  /// How wide and tall it is, larger on the phone, for the thumb (app.css's
  /// `.phone .jump`).
  static double sizeOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone ? 36 : 32;

  /// How far in from the edge of what it scrolls it stands at the least: on
  /// the phone, its touch room clear of the thumb's, which takes a touch all
  /// along that edge (scroll.md, *The phone*).
  static double fromEdgeOf(BuildContext context) =>
      FormFactor.of(context) == FormFactor.phone
      ? QuietScrollbar.phoneReach + (minTouch - sizeOf(context)) / 2
      : 0;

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
    final gives = givesWay && FormFactor.of(context) == FormFactor.phone;
    return ShownFade(shown: shown && !gives, child: button);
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
