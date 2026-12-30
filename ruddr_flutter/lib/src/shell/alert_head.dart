import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:ruddr_client/github_alerts.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/glyph.dart';

/// What one of GitHub's alerts of [kind] draws its bar, its icon and its name
/// in; null for a plain quote. None is gold, which says that something needs
/// you (A714).
Color? alertTone(AlertKind? kind, Palette palette) => switch (kind) {
  null => null,
  AlertKind.tip => palette.positive,
  AlertKind.caution => palette.negative,
  AlertKind.note || AlertKind.important || AlertKind.warning => palette.ink,
};

/// The line over the words of one of GitHub's alerts: its [kind]'s icon and its
/// name, on one line, in the type of the words around it ([DefaultTextStyle])
/// and as many times larger as the text is. The room under it is its holder's.
class AlertHead extends StatelessWidget {
  const AlertHead(this.kind, {super.key});

  final AlertKind kind;

  static const _icon = 14.0;
  static const _gap = 6.0;

  /// How tall one stands over [words], at [scaler], at any width.
  static double heightOf(TextStyle words, TextScaler scaler) => math.max(
    _icon * AmongWords.times(words, scaler),
    scaler.scale(words.fontSize ?? FontSizes.m) *
        (words.height ?? Fonts.height),
  );

  @override
  Widget build(BuildContext context) {
    final words = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final times = AmongWords.times(words, scaler);
    final tone = alertTone(kind, Palette.of(context));
    return SizedBox(
      height: heightOf(words, scaler),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _gap * times,
        children: [
          Glyph(
            switch (kind) {
              AlertKind.note => Glyphs.info,
              AlertKind.tip => Glyphs.idea,
              AlertKind.important => Glyphs.important,
              AlertKind.warning => Glyphs.alert,
              AlertKind.caution => Glyphs.caution,
            },
            size: _icon * times,
            color: tone,
          ),
          Flexible(
            child: Text(
              kind.label,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.clip,
              style: TextStyle(fontWeight: FontWeight.w600, color: tone),
            ),
          ),
        ],
      ),
    );
  }
}
