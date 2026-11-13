import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';

/// A section's label (app.css's `.sec`): small capitals in the third ink,
/// as Needs you's sections are headed, and the rows of an agent's card
/// (design page 12, `.pk-l`).
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.padding});

  final String text;

  /// The room around it: app.css's `.sec`'s unless given.
  final EdgeInsetsGeometry? padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding ?? Sizes.of(context).section,
    child: Text(
      text.toUpperCase(),
      style: TextStyle(
        fontSize: FontSizes.xs,
        fontWeight: FontWeight.w600,
        height: 1.3,
        letterSpacing: .08 * FontSizes.xs,
        color: Palette.of(context).ink3,
      ),
    ),
  );
}
