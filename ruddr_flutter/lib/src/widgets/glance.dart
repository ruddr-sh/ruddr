import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'key_stops.dart' show NoKeyStop;

// A Glance's frame (live.md, *A Glance*; github-prs/p4 A; lifted from the
// live panel's Glance for an issue's, A397): what stands over a place,
// the place under it dimmed, a box grown from where it was asked, and what
// closes it, a click on the dimmed place or anywhere outside it.

/// A Glance over its place, the whole of what it's laid out in: the place
/// dimmed under it as far as it has [grown] and shows, [shown], a click on
/// it closing it ([onClose]) while it isn't [leaving]; then [child] at
/// [rect], as far as it has [grown] from [from], where it was asked, its
/// rect's middle when that's not told. Folding away, as [closing], it takes
/// nothing, so that the place under it has the pointer at once. A click
/// anywhere outside it closes it too, its place's head or the chat's
/// included, unless it's in [tapGroup], as a sheet the Glance opens. A
/// screen reader reads it as [label].
class GlanceFrame extends StatelessWidget {
  const GlanceFrame({
    super.key,
    required this.rect,
    required this.grown,
    this.shown = 1,
    this.from,
    required this.closing,
    required this.leaving,
    required this.onClose,
    required this.label,
    this.tapGroup,
    required this.child,
  });

  final Rect rect;
  final double grown;
  final double shown;
  final Offset? from;
  final bool closing;
  final bool leaving;
  final VoidCallback onClose;
  final String label;
  final Object? tapGroup;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final from = this.from ?? rect.center;
    return Stack(
      children: [
        // The place under it, dimmed; a click on it closes it.
        Positioned.fill(
          child: IgnorePointer(
            ignoring: closing,
            child: NoKeyStop(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: leaving ? null : onClose,
                child: ColoredBox(
                  color: palette.scrim.withValues(
                    alpha: palette.scrim.a * grown * shown,
                  ),
                ),
              ),
            ),
          ),
        ),
        Positioned.fromRect(
          rect: rect,
          child: IgnorePointer(
            ignoring: closing,
            child: Opacity(
              opacity: grown,
              child: Transform.scale(
                scale: grown,
                alignment: Alignment(
                  rect.width == 0
                      ? 0
                      : (from.dx - rect.left) / rect.width * 2 - 1,
                  rect.height == 0
                      ? 0
                      : (from.dy - rect.top) / rect.height * 2 - 1,
                ),
                // A click anywhere outside it closes it, in its place's
                // head or the chat too.
                child: TapRegion(
                  groupId: tapGroup,
                  onTapOutside: (_) => onClose(),
                  child: Semantics(container: true, label: label, child: child),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A Glance's box (page 50's `.gl`; page 98's `.glance`): [child] on the
/// page's ground, its corners [radius] round, on the float's shadow and a
/// hairline of its own.
class GlanceBox extends StatelessWidget {
  const GlanceBox({super.key, this.radius = Radii.float, required this.child});

  final double radius;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          ...palette.shadow2,
          BoxShadow(color: palette.line, spreadRadius: 1),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: ColoredBox(color: palette.page, child: child),
      ),
    );
  }
}
