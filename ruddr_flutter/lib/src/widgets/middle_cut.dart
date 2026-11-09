import 'package:flutter/widgets.dart';

/// [text] on one line, cut in its middle with … when it doesn't fit, so that
/// its start and its end both show (`ruddr_f…/shell`).
class MiddleCut extends StatelessWidget {
  const MiddleCut(this.text, {super.key, this.style});

  final String text;
  final TextStyle? style;

  @override
  Widget build(BuildContext context) {
    final style = DefaultTextStyle.of(context).style.merge(this.style);
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        bool fits(String text) {
          final painter = TextPainter(
            text: TextSpan(text: text, style: style),
            textDirection: direction,
            textScaler: scaler,
            maxLines: 1,
          )..layout();
          final width = painter.width;
          painter.dispose();
          return width <= constraints.maxWidth;
        }

        return Text(
          middleCut(text, fits),
          style: this.style,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.clip,
        );
      },
    );
  }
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
