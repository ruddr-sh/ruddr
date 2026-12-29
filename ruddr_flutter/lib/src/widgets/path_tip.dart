import 'package:flutter/widgets.dart';

import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import 'tip.dart';

/// A file's whole path as the tip of what names it on the desktop, and
/// under it what a click there does, [does], as Click to copy where it
/// copies the path, or Click to open where it opens the file (A529), as the
/// chat page's tip draws it: in the page's colour on its ink, at most as
/// wide as the page's. On the phone, which shows none, a screen reader hears
/// the path alone.
class PathTip extends StatelessWidget {
  const PathTip({
    super.key,
    required this.path,
    this.does = 'Click to copy',
    required this.child,
  });

  final String path;

  /// What a click does; null where it does nothing with the file.
  final String? does;

  final Widget child;

  /// The page's tip's width.
  static const _width = 258.0;

  /// The type of the path, and of what a click does, 4 px under it.
  static const _size = 11.0;
  static const _hint = 1.2;
  static const _gap = 4.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final does = FormFactor.of(context) == FormFactor.phone ? null : this.does;
    // Its words keep their own type over the tip's.
    final pathStyle = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: _size,
      fontWeight: FontWeight.w400,
      height: Fonts.height,
      color: palette.page,
    );
    return Tip.rich(
      TextSpan(
        style: pathStyle,
        children: [
          TextSpan(text: does == null ? path : '$path\n'),
          // Its line holds the gap above it, and as much under it, which
          // the tip's foot gives back.
          if (does != null)
            TextSpan(
              text: does,
              style: TextStyle(
                fontFamily: Fonts.ui,
                fontWeight: FontWeight.w500,
                height: (_size * _hint + 2 * _gap) / _size,
                color: palette.page.withValues(alpha: .72),
              ),
            ),
        ],
      ),
      padding: tipPadding.copyWith(
        bottom: does == null ? null : tipPadding.bottom - _gap,
      ),
      widest: _width,
      child: child,
    );
  }
}
