import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/selection_lines.dart';
import '../widgets/view_swap.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'machine_state.dart';
import 'out_of_reach.dart' show SheetUnreached;
import 'read_selection.dart';

/// A panel over an end of the status bar (design page 24's `.mp`;
/// machine.md, *Two panels*): Providers over its left end, Machine over its
/// right. Its head names it, its [system] muted after its name, and ✕ at
/// its end, over its line; under it its [children], each [gap] from the
/// next.
///
/// It floats [inset] in from the window's edge on its own end, [width]
/// wide, its line around it; of its children only one that flexes, as
/// Machine's rows, scrolls once they're taller than the room left. In the
/// phone's sheet it is a sheet at the phone's size: its title and system,
/// and since when the PC can't be reached while it can't, then its children,
/// the whole of it scrolling.
class BarPanel extends StatelessWidget {
  const BarPanel({
    super.key,
    required this.title,
    this.system,
    required this.width,
    this.left = false,
    this.onBack,
    this.trailing,
    required this.onClose,
    required this.children,
    this.foot,
  });

  final String title;

  /// What its ‹ before its name does, for a view in its place, as Add a
  /// subscription in Providers': it brings the panel's own back. None
  /// without it.
  final VoidCallback? onBack;

  /// The system the machine runs, as Windows 11 · WSL.
  final String? system;

  /// What stands at its head's end in the phone's sheet, which has no ✕, as
  /// Machine's Unpair….
  final Widget? trailing;

  /// Its width, as the page gives it. Its line goes around it, as the page's
  /// outline does.
  final double width;

  /// Whether it floats over the bar's left end rather than its right.
  final bool left;

  /// What its ✕ does: it closes the panel.
  final VoidCallback onClose;

  final List<Widget> children;

  /// What stands at the desktop panel's foot, across it, whatever scrolls
  /// over it, as what keeps the computer awake in Machine's (design page
  /// 139's `.awr`). The phone's sheet, which scrolls whole, has its foot
  /// among its [children].
  final Widget? foot;

  /// How far it stands in from the window's edge.
  static const inset = 8.0;

  /// The size of its words in the phone's sheet.
  static const sheetWords = 14.0;

  /// How thick its line is.
  static const _line = 1.0;

  /// The room between its children, on the desktop and in the phone's
  /// sheet.
  static double gap(BuildContext context) => Popover.inSheet(context) ? 10 : 14;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final system = this.system;
    if (Popover.inSheet(context)) {
      final muted = TextStyle(
        fontSize: 13,
        fontWeight: FontWeight.w400,
        color: palette.ink3,
      );
      return SheetPanel(
        width: width,
        padding: EdgeInsets.zero,
        child: ReadSelection(
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: sheetWords, color: palette.ink),
            // Fading at its foot while more stands below (A96).
            child: SheetFade(
              child: GlideScrollView(
                controller: Popover.scrollOf(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: gap(context),
                  children: [
                    SheetTitle(
                      line: const SheetUnreached(),
                      trailing: [?trailing],
                      title: Row(
                        spacing: 8,
                        children: [
                          if (onBack case final back?)
                            PanelBack(onPressed: back),
                          Flexible(
                            // Its system stands under it where the phone's
                            // larger text leaves both no room on one line.
                            child: TextSize.larger(context) && system != null
                                ? Wrap(
                                    spacing: 8,
                                    crossAxisAlignment:
                                        WrapCrossAlignment.center,
                                    children: [
                                      Text(title),
                                      Text(system, style: muted),
                                    ],
                                  )
                                : Text.rich(
                                    TextSpan(
                                      text: title,
                                      children: [
                                        if (system != null)
                                          TextSpan(
                                            text: '  $system',
                                            style: muted,
                                          ),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    ...children,
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }
    final panel = Container(
      width: width + 2 * _line,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.float),
        border: PixelBorder.allOf(context, color: palette.line, width: _line),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
        child: SelectionLines(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _Head(
                name: title,
                system: system,
                onBack: onBack,
                onClose: onClose,
              ),
              Flexible(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: gap(context),
                    children: children,
                  ),
                ),
              ),
              ?foot,
            ],
          ),
        ),
      ),
    );
    return Padding(
      padding: left
          ? const EdgeInsets.only(left: inset)
          : const EdgeInsets.only(right: inset),
      child: ReadSelection(child: panel),
    );
  }
}

/// The panel's head (design page 24's `.mp-h`): its name and the machine's
/// system, and ✕, over its line.
class _Head extends StatelessWidget {
  const _Head({
    required this.name,
    this.system,
    this.onBack,
    required this.onClose,
  });

  final String name;
  final String? system;
  final VoidCallback? onBack;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: 42,
      padding: const EdgeInsets.only(left: 14, right: 8),
      decoration: BoxDecoration(
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: Row(
        spacing: 8,
        children: [
          if (onBack case final back?) PanelBack(onPressed: back),
          RouteTitle(
            child: Text(
              name,
              style: const TextStyle(
                fontSize: FontSizes.m,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
          // The system's name takes the room up to ✕, so ✕ stands at the
          // end: a loose Flexible beside a Spacer kept half of it (L208).
          if (system case final system?)
            Expanded(
              child: Text(
                system,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(color: palette.ink3),
              ),
            )
          else
            const Spacer(),
          IconButtonGhost(glyph: Glyphs.x, label: 'Close', onPressed: onClose),
        ],
      ),
    );
  }
}

/// The panel's ‹, the one back arrow wherever a view goes back: as its head
/// has it for a view in its place, Machine's detail's head, a decision's
/// header ([BackButtonGhost]), a review's bar, a unit's item's in its sheet,
/// and the head beside a page of Ruddr's, back to Pages or the site's own ←
/// (L370), its tip saying where ([label]) and the key that does the same
/// ([keys]); dimmed with nowhere to go. In the phone's sheet, Android's Back
/// does what it does, until its view goes ([SheetBack], [ViewSwap.goingOf];
/// A225): a step back, the sheet closing on Back only from the view it came
/// back to.
class PanelBack extends StatelessWidget {
  const PanelBack({
    super.key,
    required this.onPressed,
    this.label = 'Back',
    this.keys,
  });

  /// How wide it stands, as a small icon button does: what a head keeps
  /// for it.
  static final side = IconButtonGhost.sideOf(small: true);

  final VoidCallback? onPressed;

  /// Where it goes back to, for screen readers and its tip.
  final String label;

  /// The key that does what it does, which its tip names.
  final SingleActivator? keys;

  @override
  Widget build(BuildContext context) => SheetBack(
    onBack: () => onPressed?.call(),
    takes: onPressed != null && !ViewSwap.goingOf(context),
    child: IconButtonGhost(
      glyph: Glyphs.back,
      label: label,
      keys: keys,
      color: Palette.of(context).ink2,
      onPressed: onPressed,
    ),
  );
}

/// A level's colour, or none for a figure drawn plain.
Color? levelColour(Palette palette, Level? level) => switch (level) {
  Level.ok => palette.levelOk,
  Level.warn => palette.levelWarn,
  Level.bad => palette.levelBad,
  null => null,
};
