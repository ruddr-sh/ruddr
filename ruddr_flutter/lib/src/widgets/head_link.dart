import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'state_fade.dart';
import 'touch_target.dart';

/// A link in a thing's head (design page 14's `.dec-h a.up`; navigation.md,
/// *A thing's head carries its links*): [child], which takes a ground as
/// the pointer rests on it, a little past its edges, so that it stands
/// where plain words would. One that opens a menu, as the repository a
/// project's PRs read (design page 115's `.rpo`), says whether it's open
/// ([open]), and keeps its ground while it is.
class HeadLink extends HookWidget {
  const HeadLink({
    super.key,
    required this.label,
    required this.onPressed,
    required this.child,
    this.open,
    this.title,
    this.headingLevel,
  });

  /// Where it goes, for screen readers.
  final String label;

  /// The linked item's name, when [label] describes where the link goes.
  final String? title;

  /// The heading level when the link is also the title of the screen.
  final int? headingLevel;

  final VoidCallback onPressed;
  final Widget child;

  /// For one that opens a menu, whether the menu is open: a button then,
  /// for screen readers, that says so; null for a link.
  final bool? open;

  /// How far past its words its ground reaches (`margin: -3px -6px`).
  static const _reach = EdgeInsets.symmetric(horizontal: 6, vertical: 3);

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final open = this.open;
    return TouchTarget.heard(
      child: Semantics(
        link: open == null,
        button: open != null,
        expanded: open,
        headingLevel: headingLevel,
        label: title ?? label,
        hint: title == null ? null : label,
        onTap: onPressed,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onPressed,
            child: Stack(
              clipBehavior: Clip.none,
              children: [
                Positioned(
                  left: -_reach.left,
                  top: -_reach.top,
                  right: -_reach.right,
                  bottom: -_reach.bottom,
                  child: StateFade(
                    on: hovered.value || (open ?? false),
                    builder: (context, t, _) => DecoratedBox(
                      decoration: ControlDecoration(
                        color: Color.lerp(
                          palette.hoverRaised.withValues(alpha: 0),
                          palette.hoverRaised,
                          t,
                        ),
                      ),
                    ),
                  ),
                ),
                child,
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// [child], a line of text, dotted under, a little below its baseline
/// (`text-decoration: underline dotted var(--ink-4)`, offset 3px).
class DottedUnder extends SingleChildRenderObjectWidget {
  const DottedUnder({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderDottedUnder(Palette.of(context).ink4);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderDottedUnder renderObject,
  ) => renderObject.color = Palette.of(context).ink4;
}

/// What draws [DottedUnder]: its child, and the dots under its baseline.
class RenderDottedUnder extends RenderProxyBox {
  RenderDottedUnder(this._color);

  Color _color;
  set color(Color color) {
    if (color == _color) return;
    _color = color;
    markNeedsPaint();
  }

  /// How far under the baseline the dots stand: the font's own underline,
  /// about a pixel down, and the drawing's 3 under it.
  static const _under = 4.0;

  /// A dot's side, and the step from one to the next.
  static const _dot = 1.0;
  static const _step = 2.0;

  @override
  void performLayout() {
    super.performLayout();
    _baseline = child?.getDistanceToBaseline(
      TextBaseline.alphabetic,
      onlyReal: true,
    );
  }

  /// Where its text's baseline stands, as it was laid out.
  double? _baseline;

  @override
  void paint(PaintingContext context, Offset offset) {
    super.paint(context, offset);
    if (child == null) return;
    final y = offset.dy + (_baseline ?? size.height) + _under;
    final paint = Paint()..color = _color;
    for (var x = 0.0; x + _dot <= size.width; x += _step) {
      context.canvas.drawRect(
        Rect.fromLTWH(offset.dx + x, y, _dot, _dot),
        paint,
      );
    }
  }
}
