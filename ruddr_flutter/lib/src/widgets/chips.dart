import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'glide_size.dart';
import 'glyph.dart';
import 'state_fade.dart';
import 'touch_target.dart';

/// A chip in a chat's header that opens a menu (app.css's `.pchip`): its
/// choice and a chevron, on a pill. Given less room than its choice needs,
/// the choice ends in … and the chevron stays. Another choice's width glides
/// from the last one's (motion.md).
class HeaderChip extends StatefulWidget {
  const HeaderChip({super.key, required this.label, required this.onTap});

  final String label;
  final VoidCallback onTap;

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
                  color: Color.lerp(palette.surface, palette.hoverRaised, t),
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
/// one raised on the page's ground.
class Tabs<T> extends StatelessWidget {
  const Tabs({
    super.key,
    required this.values,
    required this.chosen,
    required this.labelOf,
    required this.onChosen,
  });

  final List<T> values;
  final T chosen;
  final String Function(T value) labelOf;
  final ValueChanged<T> onChosen;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final brightness = Theme.of(context).brightness;
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          for (final value in values)
            TouchTarget(
              child: Semantics(
                button: true,
                selected: value == chosen,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  child: GestureDetector(
                    onTap: () => onChosen(value),
                    child: StateFade(
                      on: value == chosen,
                      builder: (context, t, _) => Container(
                        height: 24,
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        alignment: Alignment.center,
                        decoration: BoxDecoration(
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
                        ),
                        child: Text(
                          labelOf(value),
                          style: TextStyle(
                            fontSize: FontSizes.s,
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
            ),
        ],
      ),
    );
  }
}
