import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'glyph.dart';
import 'state_fade.dart';

/// A small button that is its icon alone, on no ground until hovered
/// (app.css's `.btn.sm.icon.ghost`). With nothing to do it is drawn faded
/// (`.btn.off`).
class IconButtonGhost extends StatefulWidget {
  const IconButtonGhost({
    super.key,
    required this.glyph,
    required this.label,
    this.onPressed,
  });

  final GlyphData glyph;

  /// What it does, for screen readers (the page's `aria-label`).
  final String label;

  final VoidCallback? onPressed;

  @override
  State<IconButtonGhost> createState() => _IconButtonGhostState();
}

class _IconButtonGhostState extends State<IconButtonGhost> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final enabled = widget.onPressed != null;
    return Semantics(
      button: true,
      enabled: enabled,
      label: widget.label,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : MouseCursor.defer,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          onTap: widget.onPressed,
          // Whether it has anything to do is known with the first list, and
          // shows at once, as that list does.
          child: Opacity(
            opacity: enabled ? 1 : .45,
            child: StateFade(
              on: _hovered && enabled,
              builder: (context, t, glyph) => Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: palette.hoverRaised.withValues(
                    alpha: palette.hoverRaised.a * t,
                  ),
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                child: glyph,
              ),
              child: Glyph(widget.glyph, size: 14, color: palette.ink2),
            ),
          ),
        ),
      ),
    );
  }
}
