import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'form_factor.dart';
import 'tokens.dart';

/// How the phone's text follows the size its device's is set to, and what
/// the text's size gives the boxes around it (A496). A box drawn at a height
/// its words fit at 100 % stands as tall as they need under a larger text:
/// its height comes from its words, never the other way round. The desktop's
/// boxes keep the heights they're drawn at.
abstract final class TextSize {
  /// The most the phone's text grows, twice its size at 100 %, as Android's
  /// largest: an iPhone's largest, past three times, draws it at this too.
  static const most = 2.0;

  /// The most of a box's own room over and under its words that it keeps as
  /// they grow: one drawn tall for the thumb, as a sheet's row, has room for
  /// larger words before it grows itself.
  static const _keeps = 12.0;

  /// How tall a line of [fontSize] stands under [context], [height] times
  /// its size.
  static double line(
    BuildContext context,
    double fontSize, {
    double height = Fonts.height,
  }) => switch (FormFactor.of(context)) {
    FormFactor.desktop => fontSize * height,
    FormFactor.phone =>
      math.max(fontSize, MediaQuery.textScalerOf(context).scale(fontSize)) *
          height,
  };

  /// How many times its size at 100 % text of [fontSize] is drawn under
  /// [context], for a column as wide as its words, which grows as they do.
  static double times(BuildContext context, double fontSize) =>
      line(context, fontSize, height: 1) / fontSize;

  /// Whether the phone's text is larger than it is drawn at 100 %, as where
  /// words and buttons that share a line then take one each.
  static bool larger(BuildContext context) =>
      times(context, FontSizes.m) > 1.01;

  /// How wide a view is at the least under [context] for words that it shows
  /// from [drawn] wide on at 100 %: wider as its text is larger, on the desktop
  /// too, so that they give way before they run out of it.
  static double wordsFrom(BuildContext context, double drawn) {
    final scaler = MediaQuery.textScalerOf(context);
    return drawn * math.max(1, scaler.scale(FontSizes.m) / FontSizes.m);
  }

  /// How tall a box stands under [context] that is [drawn] tall at 100 %
  /// around words [fontSize] big, the small type's unless given, their line
  /// [height] times that, and those [under] them when it holds a second line.
  static double box(
    BuildContext context,
    double drawn, {
    double fontSize = FontSizes.s,
    double height = Fonts.height,
    double? under,
  }) {
    if (FormFactor.of(context) == FormFactor.desktop) return drawn;
    final at100 = fontSize * height + (under ?? 0) * height;
    final now =
        line(context, fontSize, height: height) +
        (under == null ? 0 : line(context, under, height: height));
    return math.max(drawn, now + math.min(drawn - at100, _keeps));
  }
}

/// [child] with its text no larger than [most] times its size, the phone's
/// largest unless given, in the phone's frame, and as its device sets it in
/// the desktop's. It rebuilds none of [child] as the window's insets move.
class TextSizeCap extends StatelessWidget {
  const TextSizeCap({
    super.key,
    this.most = TextSize.most,
    required this.child,
  });

  final double most;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    return MediaQuery(
      data: switch (FormFactor.of(context)) {
        FormFactor.desktop => media,
        FormFactor.phone => media.copyWith(
          textScaler: media.textScaler.clamp(maxScaleFactor: most),
        ),
      },
      child: child,
    );
  }
}
