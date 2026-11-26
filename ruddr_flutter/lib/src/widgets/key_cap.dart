import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';

/// A key as a sheet names it (`kbd`): its name in the code's type on a cap
/// of the raised hover's ground, its foot's line under it, as tall as its
/// least whatever room the row around it has.
class KeyCap extends StatelessWidget {
  const KeyCap(this.name, {super.key});

  final String name;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      constraints: const BoxConstraints(minWidth: 18, minHeight: 18),
      padding: const EdgeInsets.symmetric(horizontal: 5),
      decoration: BoxDecoration(
        color: palette.hoverRaised,
        borderRadius: BorderRadius.circular(4),
        border: Border(bottom: BorderSide(color: palette.line2)),
      ),
      child: Center(
        widthFactor: 1,
        heightFactor: 1,
        child: Text(
          name,
          style: TextStyle(
            fontFamily: Fonts.mono,
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            height: 1,
            color: palette.ink2,
          ),
        ),
      ),
    );
  }
}
