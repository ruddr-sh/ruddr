import 'package:flutter/material.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';

/// A control's tip: [tip], and after it the [keys] that do what it does,
/// fainter, on the ink, as the note button's names Ctrl+Shift+N (design
/// page 20's `.qtip`) and Send's names Ctrl+S (design page 22's `.tipb
/// .kc`); with no keys, the app's plain tip.
class Tip extends StatelessWidget {
  const Tip({
    super.key,
    required this.tip,
    this.keys,
    this.excludeFromSemantics = false,
    required this.child,
  });

  final String tip;
  final String? keys;

  /// Whether screen readers leave it out, as where the control says it.
  final bool excludeFromSemantics;

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final keys = this.keys;
    if (keys == null) {
      return Tooltip(
        message: tip,
        excludeFromSemantics: excludeFromSemantics,
        child: child,
      );
    }
    final palette = Palette.of(context);
    return Tooltip(
      richMessage: TextSpan(
        children: [
          TextSpan(text: tip),
          const WidgetSpan(child: SizedBox(width: 8)),
          TextSpan(
            text: keys,
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w600,
              color: palette.page.withValues(alpha: .66),
            ),
          ),
        ],
      ),
      textStyle: TextStyle(
        fontFamily: Fonts.ui,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        height: 1,
        color: palette.page,
      ),
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      decoration: BoxDecoration(
        color: palette.ink,
        borderRadius: BorderRadius.circular(Radii.control),
        boxShadow: palette.shadow2,
      ),
      excludeFromSemantics: excludeFromSemantics,
      child: child,
    );
  }
}
