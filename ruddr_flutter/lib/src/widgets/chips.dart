import 'package:flutter/material.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'glide_size.dart';
import 'glyph.dart';
import 'state_fade.dart';
import 'touch_target.dart';

/// A chip in a chat's header that opens a menu (app.css's `.pchip`): its
/// choice and a chevron, on a pill. Given less room than its choice needs,
/// the choice ends in … and the chevron stays. Another choice's width glides
/// from the last one's (motion.md). On a ground of its own, it stands out
/// where it is, as the note dialog's project does (design page 20's
/// `.chip`).
class HeaderChip extends StatefulWidget {
  const HeaderChip({
    super.key,
    required this.label,
    required this.onTap,
    this.ground,
  });

  final String label;
  final VoidCallback onTap;

  /// Its ground until hovered: the surface's, as the header's, when null.
  final Color? ground;

  @override
  State<HeaderChip> createState() => _HeaderChipState();
}

class _HeaderChipState extends State<HeaderChip> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: GestureDetector(
            onTap: widget.onTap,
            child: StateFade(
              on: _hovered,
              builder: (context, t, row) => Container(
                height: 24,
                padding: const EdgeInsets.fromLTRB(10, 0, 6, 0),
                decoration: BoxDecoration(
                  color: Color.lerp(
                    widget.ground ?? palette.surface,
                    palette.hoverRaised,
                    t,
                  ),
                  borderRadius: BorderRadius.circular(999),
                ),
                child: row,
              ),
              child: GlideSize(
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Flexible(
                      child: Text(
                        widget.label,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          fontWeight: FontWeight.w500,
                          height: 1,
                          color: palette.ink2,
                        ),
                      ),
                    ),
                    const SizedBox(width: 3),
                    Glyph(Glyphs.chevronDown, size: 14, color: palette.ink2),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A choice of one among a few, side by side (app.css's `.tabs`): the chosen
/// one raised on the page's ground, which fades in under it. With [fill],
/// they fill the row, each as wide, and the raised ground slides from one
/// to the next as another is chosen (design page 12, a row's mark slides to
/// the pick; motion.md).
class Tabs<T> extends StatelessWidget {
  const Tabs({
    super.key,
    required this.values,
    required this.chosen,
    required this.labelOf,
    required this.onChosen,
    this.fill = false,
    this.height = 24,
  });

  final List<T> values;
  final T chosen;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChosen;

  /// Whether they fill the row, each as wide.
  final bool fill;

  /// How tall each is: 24, or 36 for the thumb, as in the phone's sheet.
  final double height;

  /// The room between them, and around them in their well.
  static const _gap = 2.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    return Container(
      padding: const EdgeInsets.all(_gap),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(8),
      ),
      child: fill
          ? LayoutBuilder(
              builder: (context, room) {
                final width =
                    (room.maxWidth - _gap * (values.length - 1)) /
                    values.length;
                final at = values.indexOf(chosen);
                return SizedBox(
                  height: height,
                  child: Stack(
                    children: [
                      if (at >= 0)
                        AnimatedPositioned(
                          duration: motion.medium,
                          curve: Motion.curve,
                          left: at * (width + _gap),
                          top: 0,
                          bottom: 0,
                          width: width,
                          child: const TabMark(),
                        ),
                      Row(
                        spacing: _gap,
                        children: [
                          for (final value in values)
                            SizedBox(
                              width: width,
                              child: _tab(context, value, raised: false),
                            ),
                        ],
                      ),
                    ],
                  ),
                );
              },
            )
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: _gap,
              children: [
                for (final value in values) _tab(context, value, raised: true),
              ],
            ),
    );
  }

  /// [value]'s tab: its label, and, [raised], the raised ground fading in
  /// under it while it is chosen.
  Widget _tab(BuildContext context, T value, {required bool raised}) {
    final palette = Palette.of(context);
    final brightness = Theme.of(context).brightness;
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: value == chosen,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => onChosen(value),
            child: StateFade(
              on: value == chosen,
              builder: (context, t, _) => Container(
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                alignment: Alignment.center,
                decoration: raised
                    ? BoxDecoration(
                        color: palette.page.withValues(alpha: t),
                        borderRadius: BorderRadius.circular(Radii.control),
                        // The raise fades in with the ground under it.
                        boxShadow: [
                          for (final shadow in Shadows.raised(brightness))
                            BoxShadow(
                              color: shadow.color.withValues(
                                alpha: shadow.color.a * t,
                              ),
                              offset: shadow.offset,
                              blurRadius: shadow.blurRadius,
                              spreadRadius: shadow.spreadRadius,
                            ),
                        ],
                      )
                    : null,
                child: Text(
                  labelOf(value),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: height > 24 ? FontSizes.m : FontSizes.s,
                    fontWeight: FontWeight.w500,
                    height: 1,
                    color: Color.lerp(palette.ink2, palette.ink, t),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The raised ground under a filling row's chosen tab ([Tabs.fill]), which
/// slides to the next one chosen.
class TabMark extends StatelessWidget {
  const TabMark({super.key});

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: Palette.of(context).page,
      borderRadius: BorderRadius.circular(Radii.control),
      boxShadow: Shadows.raised(Theme.of(context).brightness),
    ),
  );
}
