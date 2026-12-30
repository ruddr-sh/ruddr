import 'highlight.dart';

// The words of a line of a check's log (A750; design page 149, *What holds for
// all*: "The log is drawn as the review's code is"): its text without what a
// terminal reads in it, its colours as the code's own tokens, and the files it
// names.

/// A line of a log as it's drawn: its [text], with nothing of what a terminal
/// reads in it, and its colours, in order along it, as the code's are.
typedef LogText = ({String text, List<CodeToken> tokens});

/// What a terminal reads in a line, and never shows: a colour (`ESC[1;31m`),
/// any other order (`ESC[2K`), a link or a title (`ESC]…`), and one of a
/// letter alone.
final _escapes = RegExp(
  '\x1b(?:'
  r'\[([0-9;:]*)([@-~])'
  '|'
  r'\][^\x07\x1b]*(?:\x07|\x1b\\)?'
  '|[@-Z\\\\^_]'
  ')',
);

/// [raw], a line of a log as it was written, as it's drawn. A line written over
/// itself, as a download's progress is, shows what it said last.
LogText logTextOf(String raw) {
  final line = _overwritten(raw);
  if (!line.contains('\x1b')) return (text: line, tokens: _timeIn(line));
  final text = StringBuffer();
  final tokens = <CodeToken>[];
  var ink = const _Ink();
  var at = 0;
  void take(int to) {
    if (to <= at) return;
    final kind = ink.kind;
    if (kind != null) tokens.add(CodeToken(text.length, to - at, kind));
    text.write(line.substring(at, to));
  }

  for (final escape in _escapes.allMatches(line)) {
    take(escape.start);
    at = escape.end;
    if (escape[2] == 'm') ink = ink.after(escape[1]!);
  }
  take(line.length);
  final drawn = text.toString();
  return (
    text: drawn,
    tokens: tokens.isEmpty ? _timeIn(drawn) : List.unmodifiable(tokens),
  );
}

/// The time that begins a line, with its day or without, as what wrote it says.
final _time = RegExp(
  r'^\s*(\[?(?:\d{4}-\d\d-\d\d[T ])?\d\d:\d\d:\d\d(?:[.,]\d+)?'
  r'(?:Z|[+-]\d\d:?\d\d)?\]?)(?=\s)',
);

/// The time [text] begins with, which stands back; none for one with none.
List<CodeToken> _timeIn(String text) => switch (_time.firstMatch(text)) {
  final match? => [
    CodeToken(match.end - match[1]!.length, match[1]!.length, CodeKind.faint),
  ],
  null => const [],
};

/// What of [raw] stands once it's written whole: past its last return to its
/// start, but for one that ends it.
String _overwritten(String raw) {
  final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
  return line.substring(line.lastIndexOf('\r') + 1);
}

/// The ink a terminal writes in: one of its colours, faint or not.
class _Ink {
  const _Ink({this.colour, this.faint = false});

  /// From 0, black, to 7, white, as a terminal numbers them; null for its own.
  final int? colour;
  final bool faint;

  /// The kind of code it's drawn as; null for the code's own ink. A terminal's
  /// yellow is the code's ink too: Ruddr's gold says what's yours (look.md).
  CodeKind? get kind => switch (colour) {
    1 => CodeKind.failed,
    2 => CodeKind.passed,
    4 => CodeKind.keyword,
    5 => CodeKind.control,
    6 => CodeKind.key,
    // Grey, as a terminal's bright black.
    0 => CodeKind.faint,
    _ => faint ? CodeKind.faint : null,
  };

  /// It after [orders], a colour's numbers, as `1;31`: none of them takes all
  /// back.
  _Ink after(String orders) {
    final numbers = [
      for (final each in orders.split(RegExp('[;:]'))) int.tryParse(each) ?? 0,
    ];
    var now = this;
    for (var at = 0; at < numbers.length; at++) {
      final number = numbers[at];
      switch (number) {
        case 0:
          now = const _Ink();
        case 2:
          now = _Ink(colour: now.colour, faint: true);
        case 22:
          now = _Ink(colour: now.colour);
        case >= 30 && <= 37:
          // A dark terminal's black is its ground: the code's ink.
          now = _Ink(
            colour: number == 30 ? null : number - 30,
            faint: now.faint,
          );
        case >= 90 && <= 97:
          now = _Ink(colour: number - 90, faint: now.faint);
        case 39:
          now = _Ink(faint: now.faint);
        // One of 256, or by its red, green and blue; a ground's is passed by.
        case 38 || 48:
          final (int? colour, int took) = switch (numbers.elementAtOrNull(
            at + 1,
          )) {
            5 => (_ofMany(numbers.elementAtOrNull(at + 2) ?? 0), 2),
            2 when at + 4 < numbers.length => (
              _nearest(numbers[at + 2], numbers[at + 3], numbers[at + 4]),
              4,
            ),
            _ => (now.colour, numbers.length),
          };
          if (number == 38) now = _Ink(colour: colour, faint: now.faint);
          at += took;
      }
    }
    return now;
  }

  /// The one of the eight that [colour], of a terminal's 256, is nearest to.
  static int? _ofMany(int colour) => switch (colour) {
    < 8 => colour == 0 ? null : colour,
    < 16 => colour - 8,
    < 232 => _nearest(
      _step((colour - 16) ~/ 36),
      _step((colour - 16) ~/ 6 % 6),
      _step((colour - 16) % 6),
    ),
    // Its greys: the darker half faint.
    < 244 => 0,
    _ => null,
  };

  static int _step(int of6) => of6 == 0 ? 0 : 55 + of6 * 40;

  /// The one of the eight that [red], [green] and [blue] are nearest to; null
  /// for near white, and a grey as faint as it's dark.
  static int? _nearest(int red, int green, int blue) {
    final most = [red, green, blue].reduce((a, b) => a > b ? a : b);
    final least = [red, green, blue].reduce((a, b) => a < b ? a : b);
    if (most - least < 48) return most < 160 ? 0 : null;
    final half = (most + least) / 2;
    return (red > half ? 1 : 0) +
        (green > half ? 2 : 0) +
        (blue > half ? 4 : 0);
  }
}

/// A file a line of a log names, as it's written there: its [path], where it
/// stands in the line, its line's number with it, and that number; none for
/// none.
typedef LogPlace = ({int start, int end, String path, int? line});

/// A path, then, as each tool writes it, its line: `a/b.dart:41:7`,
/// `a/b.dart 41:7`, `a/b.ts(41,7)` and `"a/b.py", line 41`. Never one in an
/// address on the web.
final _places = RegExp(
  r'(?<![\w./:@\\-])'
  r'((?:package:|file:/{0,3})?(?:[A-Za-z]:)?[\w.@+~\\/-]*[\w-]\.[A-Za-z]\w{0,11})'
  r'(?::(\d+)(?::\d+)?|\((\d+)(?:,\d+)?\)|", line (\d+)| (\d+):\d+)?'
  r'(?![\w/\\])',
);

/// A file of no extension, as `Makefile:12` and `docker/Dockerfile:17:3`: with its
/// line alone, which tells it from a word, and never a time, as `at:09:06:30`.
final _bare = RegExp(
  r'(?<![\w./:@\\-])'
  r'((?:[A-Za-z]:)?(?:[\w.@+~-]*[/\\])*\.?[A-Za-z_][\w+-]*)'
  r'(?::(\d+)(?::\d+)?|", line (\d+))'
  r'(?![\w/\\]|:\d)',
);

/// The files [text], a line of a log, names, in order: each a path of a folder
/// and a file, or a file with its line.
List<LogPlace> logPlacesIn(String text) {
  final named = [
    for (final match in _places.allMatches(text))
      if (int.tryParse(match[2] ?? match[3] ?? match[4] ?? match[5] ?? '')
          case final line when line != null || match[1]!.contains(_folders))
        (start: match.start, end: match.end, path: match[1]!, line: line),
  ];
  return [
    ...named,
    for (final match in _bare.allMatches(text))
      if (int.tryParse(match[2] ?? match[3]!) case final line?
          when named.every(
            (place) => match.end <= place.start || place.end <= match.start,
          ))
        (start: match.start, end: match.end, path: match[1]!, line: line),
  ]..sort((a, b) => a.start.compareTo(b.start));
}

final _folders = RegExp(r'[/\\]');

/// [tokens] with each of [places] a token of its own, cutting those it stands
/// over.
List<CodeToken> withPlaces(List<CodeToken> tokens, List<LogPlace> places) {
  if (places.isEmpty) return tokens;
  final out = <CodeToken>[];
  void rest(CodeToken token, int from) {
    var at = from;
    for (final place in places) {
      if (place.end <= at) continue;
      if (place.start >= token.end) break;
      if (place.start > at) {
        out.add(CodeToken(at, place.start - at, token.kind));
      }
      at = place.end;
    }
    if (at < token.end) out.add(CodeToken(at, token.end - at, token.kind));
  }

  for (final token in tokens) {
    rest(token, token.start);
  }
  out.addAll([
    for (final place in places)
      CodeToken(place.start, place.end - place.start, CodeKind.place),
  ]);
  return List.unmodifiable(out..sort((a, b) => a.start.compareTo(b.start)));
}
