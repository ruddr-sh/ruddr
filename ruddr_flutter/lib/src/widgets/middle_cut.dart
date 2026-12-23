import 'package:flutter/widgets.dart';

/// [text] on one line, cut in its middle with … when it doesn't fit, so that
/// its start and its end both show (`ruddr_f…/shell`).
class MiddleCut extends StatelessWidget {
  const MiddleCut(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      _Cut(style: style, cut: (fits) => middleCut(text, fits));
}

/// [text] on one line, then [kept] after it, whole: [text] cut at its end
/// with … when both don't fit, so that what [kept] says always shows, as a
/// Work row's close after its PR's title (A202).
class EndCut extends StatelessWidget {
  const EndCut(this.text, {super.key, required this.kept, this.style});

  final String text;
  final String kept;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      _Cut(style: style, cut: (fits) => endCut(text, kept, fits));
}

/// [text] on one line, cut at its start with … when it doesn't fit, so that
/// its end always shows, as a folder's path does (`…/kit/transcripts`).
class StartCut extends StatelessWidget {
  const StartCut(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) =>
      _Cut(style: style, cut: (fits) => startCut(text, fits));
}

/// One line of what [cut] makes of a text, given whether a text fits its
/// place in [style], as [MiddleCut], [EndCut] and [StartCut] cut theirs.
class _Cut extends StatelessWidget {
  const _Cut({required this.style, required this.cut});

  final TextStyle? style;
  final String Function(bool Function(String text) fits) cut;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      bool fits(String text) =>
          lineWidthOf(context, text, style: style) <= constraints.maxWidth;

      return Text(
        cut(fits),
        style: style,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.clip,
      );
    },
  );
}

/// How wide [text] stands on one line in [style], over the context's own,
/// as the context scales its text.
double lineWidthOf(BuildContext context, String text, {TextStyle? style}) =>
    lineWidthIn(
      text,
      DefaultTextStyle.of(context).style.merge(style),
      scaler: MediaQuery.textScalerOf(context),
      direction: Directionality.of(context),
    );

/// How wide [text] stands on one line in [style] at [scaler], with no
/// context to read them from, as a layout measures.
double lineWidthIn(
  String text,
  TextStyle style, {
  required TextScaler scaler,
  TextDirection direction = TextDirection.ltr,
}) {
  final painter = TextPainter(
    text: TextSpan(text: text, style: style),
    textDirection: direction,
    textScaler: scaler,
    maxLines: 1,
  )..layout();
  final width = painter.width;
  painter.dispose();
  return width;
}

/// [text] as it [fits]: whole, or with as many of its characters as fit
/// around a … in their middle, its start taking the odd one.
String middleCut(String text, bool Function(String text) fits) {
  if (fits(text)) return text;
  final characters = text.characters.toList();
  String keeping(int kept) {
    final head = (kept + 1) ~/ 2;
    return '${characters.take(head).join()}…'
        '${characters.skip(characters.length - kept ~/ 2).join()}';
  }

  // The most characters that fit, each one more never narrower.
  var low = 0;
  var high = characters.length - 1;
  while (low < high) {
    final kept = (low + high + 1) ~/ 2;
    if (fits(keeping(kept))) {
      low = kept;
    } else {
      high = kept - 1;
    }
  }
  return keeping(low);
}

/// [text], then [kept], as they [fits]: whole, or with as many of [text]'s
/// first characters as fit before a …, [kept] after it whole; [kept] alone
/// where not even its … fits.
String endCut(String text, String kept, bool Function(String text) fits) {
  if (fits('$text$kept')) return '$text$kept';
  final characters = text.characters.toList();
  String keeping(int count) => '${characters.take(count).join()}…$kept';
  if (characters.isEmpty || !fits(keeping(0))) return kept;
  // The most characters that fit, each one more never narrower.
  var low = 0;
  var high = characters.length - 1;
  while (low < high) {
    final next = (low + high + 1) ~/ 2;
    if (fits(keeping(next))) {
      low = next;
    } else {
      high = next - 1;
    }
  }
  return keeping(low);
}

/// [text] as it [fits]: whole, or with as many of its last characters as fit
/// after a ….
String startCut(String text, bool Function(String text) fits) {
  if (fits(text)) return text;
  final characters = text.characters;
  String keeping(int count) => '…${characters.takeLast(count)}';
  // The most characters that fit, each one more never narrower.
  var low = 0;
  var high = characters.length - 1;
  while (low < high) {
    final next = (low + high + 1) ~/ 2;
    if (fits(keeping(next))) {
      low = next;
    } else {
      high = next - 1;
    }
  }
  return keeping(low);
}
