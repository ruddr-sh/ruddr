import 'dart:math' as math;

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
  const EndCut(this.text, {super.key, required this.kept, this.style})
    : spans = const [],
      keptAs = null;

  /// The words of [spans], each drawn in its own style over [style], as a
  /// PR's title's code is, and cut where they stand as they're drawn.
  const EndCut.spans(this.spans, {super.key, required this.kept, this.style})
    : text = null,
      keptAs = null;

  /// As [EndCut.spans], what it keeps being [keptAs], drawn in its own styles, as
  /// a change's size is.
  EndCut.before(TextSpan this.keptAs, this.spans, {super.key, this.style})
    : text = null,
      kept = keptAs.toPlainText();

  final String? text;
  final List<TextSpan> spans;
  final String kept;
  final TextSpan? keptAs;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final text = this.text ?? [for (final span in spans) span.text].join();
    return _Cut(
      style: style,
      cut: (fits) => endCut(text, kept, fits),
      draw: spans.isEmpty ? null : (shown) => _drawn(text, shown),
    );
  }

  /// [shown], what [endCut] made of [text], as its spans draw what it
  /// keeps of [text].
  TextSpan _drawn(String text, String shown) {
    var left = shown == '$text$kept'
        ? text.length
        : math.max(0, shown.length - '…$kept'.length);
    final after = shown.substring(left);
    final children = <TextSpan>[];
    for (final span in spans) {
      final words = span.text ?? '';
      final here = math.min(left, words.length);
      if (here == 0) continue;
      left -= here;
      children.add(TextSpan(text: words.substring(0, here), style: span.style));
    }
    return TextSpan(
      children: [
        ...children,
        if (keptAs case final keptAs?) ...[
          if (after != kept) TextSpan(text: after.replaceFirst(kept, '')),
          keptAs,
        ] else
          TextSpan(text: after),
      ],
    );
  }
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
/// place in [style], as [MiddleCut], [EndCut] and [StartCut] cut theirs, and
/// as [draw] draws a text, when given.
class _Cut extends StatelessWidget {
  const _Cut({required this.style, required this.cut, this.draw});

  final TextStyle? style;
  final String Function(bool Function(String text) fits) cut;
  final TextSpan Function(String text)? draw;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final width = constraints.maxWidth;
      if (draw case final draw?) {
        return Text.rich(
          draw(
            cut(
              (text) => spanWidthOf(context, draw(text), style: style) <= width,
            ),
          ),
          style: style,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
        );
      }
      return Text(
        cut((text) => lineWidthOf(context, text, style: style) <= width),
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
    spanWidthOf(context, TextSpan(text: text), style: style);

/// How wide [span] stands on one line over [style], as [lineWidthOf]
/// measures a text.
double spanWidthOf(BuildContext context, TextSpan span, {TextStyle? style}) =>
    _widthIn(
      TextSpan(
        style: DefaultTextStyle.of(context).style.merge(style),
        children: [span],
      ),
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
}) => _widthIn(
  TextSpan(text: text, style: style),
  scaler: scaler,
  direction: direction,
);

double _widthIn(
  TextSpan span, {
  required TextScaler scaler,
  required TextDirection direction,
}) {
  final painter = TextPainter(
    text: span,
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

/// Where [text] starts on a row's one line, so that the words found at [first]
/// show in it, as what a Find found does: at its start, or, where they'd stand
/// too far along, at the first word that starts near enough before them.
int _startNear(String text, int first) {
  // How many characters stay before them, at the most.
  const before = 12;
  if (first <= before) return 0;
  final from = first - before;
  // None starts there in a long word, which it cuts.
  final word = text.substring(from - 1, first).indexOf(' ');
  return word < 0 ? from : from + word;
}

/// What of [text] a line shows, a … ending it where it doesn't fit, so that the
/// words found in it, from [first] to [end], show; and where they stand in it.
/// It starts where [text] does while they show from there; else near them
/// ([_startNear]), after a …, and nearer still in a row too narrow for that; and
/// with no room for a … beside them, it's the words themselves. [fits] says
/// whether a line has the room for a text whose found words, and the … after
/// them, stand from a place in it to its end.
({String text, int at}) showingFound(
  String text,
  int first,
  int end,
  bool Function(String text, int at) fits,
) {
  final found = text.substring(first, end);
  final after = end == text.length ? '' : '…';
  if (fits(text, first) || fits('${text.substring(0, end)}$after', first)) {
    return (text: text, at: first);
  }
  for (var start = _startNear(text, first); start <= first; start++) {
    // Between the two halves of a character, as an emoji's, none starts.
    if (text.codeUnitAt(start) & 0xFC00 == 0xDC00) continue;
    final before = '…${text.substring(start, first)}';
    if (fits('$before$found$after', before.length)) {
      return (text: '…${text.substring(start)}', at: before.length);
    }
  }
  return (text: fits('$found$after', 0) ? text.substring(first) : found, at: 0);
}
