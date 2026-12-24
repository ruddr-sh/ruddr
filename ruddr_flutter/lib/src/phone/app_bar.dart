import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/whole_line.dart';

/// The title of the phone's app bar over a list or a page (app.css's
/// `.ab-t`): [title], and under it [detail], what it is of, muted, each on
/// one line cut short; [leading] before both, as a live page's site icon.
class PhoneBarTitle extends StatelessWidget {
  const PhoneBarTitle({
    super.key,
    required this.title,
    this.detail,
    this.leading,
    this.named,
    this.detailed,
  });

  final String title;

  /// What stands in its title's place, in the title's type, when given:
  /// a name that renames what it names, as a thread's title does.
  final Widget Function(TextStyle style)? named;

  /// What stands in [detail]'s place, in its type, when given: a name that
  /// renames what it names, as a project's under its Overview's title.
  final Widget Function(TextStyle style)? detailed;

  /// What it is of, such as the chat's name; none while it isn't known.
  final String? detail;

  final Widget? leading;

  /// The type size of its first line (`.ab-t b`).
  static const titleSize = 16.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final detail = this.detail;
    final detailed = this.detailed;
    final style = TextStyle(
      fontSize: titleSize,
      fontWeight: FontWeight.w600,
      height: 1.25,
      color: palette.ink,
    );
    final under = TextStyle(
      fontSize: FontSizes.s,
      height: 1.25,
      color: palette.ink3,
    );
    final words = DefaultTextStyle.merge(
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          named?.call(style) ?? WholeLine(child: Text(title, style: style)),
          if (detailed != null)
            detailed(under)
          else if (detail != null)
            WholeLine(child: Text(detail, style: under)),
        ],
      ),
    );
    return switch (leading) {
      final leading? => Row(
        spacing: 8,
        children: [
          leading,
          Expanded(child: words),
        ],
      ),
      null => words,
    };
  }
}

/// The phone's app bar (app.css's `.appbar`): ← when it goes back, its title,
/// then its actions at its end, 8 px apart, in a bar 56 px tall at 100 %
/// ([heightOf]) with 16 px before the title, or 8 before ←, and 8 after the
/// last action. Its ← is in the second ink, or in [ink] over a ground of its
/// own, as Scan's over the camera (design page 84's `.nw-top`; A315).
class PhoneAppBar extends StatelessWidget {
  const PhoneAppBar({
    super.key,
    this.onBack,
    required this.title,
    this.actions = const [],
    this.ink,
  });

  /// How tall the bar is drawn at 100 %, and how tall its two lines are of
  /// their type's size.
  static const _height = 56.0;
  static const _lines = 1.25;

  /// How tall the bar stands under [context]: as tall as a title and what's
  /// under it need where the phone's text is larger ([TextSize]), whether
  /// or not it has a second line, so that every screen's stands alike.
  static double heightOf(BuildContext context) => TextSize.box(
    context,
    _height,
    fontSize: PhoneBarTitle.titleSize,
    height: _lines,
    under: FontSizes.s,
  );

  /// How far apart its actions stand.
  static const gap = 8.0;

  /// What ← does, when the bar has it (`.appbar .back`).
  final VoidCallback? onBack;

  final Widget title;

  final List<Widget> actions;

  /// Its ←'s ink, where the second ink isn't.
  final Color? ink;

  @override
  Widget build(BuildContext context) {
    final onBack = this.onBack;
    return Container(
      height: heightOf(context),
      padding: EdgeInsets.fromLTRB(onBack == null ? 16 : 8, 0, 8, 0),
      child: Row(
        children: [
          if (onBack != null) ...[
            IconButtonGhost(
              glyph: Glyphs.back,
              label: 'Back',
              small: false,
              color: ink,
              onPressed: onBack,
            ),
            const SizedBox(width: 8),
          ],
          Expanded(child: title),
          for (final action in actions) ...[const SizedBox(width: gap), action],
        ],
      ),
    );
  }
}
