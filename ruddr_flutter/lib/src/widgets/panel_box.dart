import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'popover.dart';

/// What holds a part of a thing opened in the side panel, or one of a list
/// there, as a routine's (design page 117's `.gr` and `.rtk`) or a command's
/// (page 150's): [child] on the page's ground, a line around it, or on the
/// phone's sheet none.
class PanelBox extends StatelessWidget {
  const PanelBox({
    super.key,
    this.padding = EdgeInsets.zero,
    required this.child,
  });

  final EdgeInsets padding;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.card),
        border: Popover.inSheet(context)
            ? null
            : Border.all(color: palette.line2),
      ),
      child: child,
    );
  }
}

/// The [name] over a [PanelBox] under another, as `Instructions` (page 117's
/// `.rto h5`).
class PanelBoxName extends StatelessWidget {
  const PanelBoxName(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final sheet = Popover.inSheet(context);
    final side = sheet ? 14.0 : 13.0;
    return Padding(
      padding: EdgeInsets.fromLTRB(side, 17, side, 7),
      child: Text(
        name,
        style: TextStyle(
          fontSize: sheet ? 13 : 12,
          fontWeight: FontWeight.w500,
          color: Palette.of(context).ink3,
        ),
      ),
    );
  }
}
