import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';

/// Find's line while it found nothing (the decisions page's `.dv-none`), as
/// the issues' Find's (A400), in its list's [padding].
class NoneFound extends StatelessWidget {
  const NoneFound(
    this.words, {
    super.key,
    this.padding = const EdgeInsets.fromLTRB(8, 4, 8, 6),
  });

  final String words;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) => Padding(
    padding: padding,
    child: Text(
      words,
      style: TextStyle(fontSize: FontSizes.s, color: Palette.of(context).ink3),
    ),
  );
}
