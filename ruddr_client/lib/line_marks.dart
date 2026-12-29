/// What a text's lines are known by, so that lines of it are found again in
/// what it reads later with none of it kept (A617): a mark of each, which
/// the diff two texts compare by ([diffOf]) reads as it reads the lines.
/// Apart from the client's main library, as it holds no protocol.
library;

import 'word_edits.dart' show diffOf;

/// How long a line's mark is.
const _long = 4;

const _digits =
    'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-_';

/// The marks of [lines], a text's, one after another in their order: a
/// line's is the same wherever it stands, its line break's `\r` aside, and
/// two lines that differ share one once in sixteen million, so lines
/// found by them are compared as they read too ([linesStanding]).
String lineMarksOf(List<String> lines) {
  final marks = StringBuffer();
  for (final line in lines) {
    final own = _own(line);
    // FNV-1a, by the line's UTF-16 code units.
    var hash = 0x811c9dc5;
    for (var at = 0; at < own.length; at++) {
      hash = ((hash ^ own.codeUnitAt(at)) * 0x01000193) & 0xffffffff;
    }
    for (var digit = 0; digit < _long; digit++) {
      marks.write(_digits[hash & 63]);
      hash >>= 6;
    }
  }
  return marks.toString();
}

/// Each line's own of [marks] ([lineMarksOf]), in their order, for a diff to
/// read in the lines' place.
List<String> marksIn(String marks) => [
  for (var at = 0; at + _long <= marks.length; at += _long)
    marks.substring(at, at + _long),
];

/// Where [lines], the first numbered [first] in the text whose lines' marks
/// are [marks], stand in the text that reads [now] ([LinesSince.standing]).
/// [nowMarks] are [now]'s own, where they're made already.
({int first, int last})? linesStanding(
  List<String> lines, {
  required int first,
  required String marks,
  required List<String> now,
  String? nowMarks,
}) => LinesSince(
  marks,
  now: now,
  nowMarks: nowMarks,
).standing(lines, first: first);

/// Where the lines of a text, known by their marks ([lineMarksOf]), stand in
/// what it reads [now], by the diff of the two, which is made once, whatever
/// lines of it are asked for.
final class LinesSince {
  LinesSince(this._marks, {required List<String> now, String? nowMarks})
    : _now = now,
      _nowMarks = nowMarks ?? lineMarksOf(now);

  final String _marks;
  final List<String> _now;
  final String _nowMarks;

  /// Where each line stands now, both from 0, null for one that changed or
  /// went; null past what the diff reads.
  late final List<int?>? _stands = _standing();

  /// Where [lines], the first numbered [first] in the text, stand: moved by
  /// what came and went above them. Null once one of them changed or went, or
  /// a line came between them; and past what the diff reads, or for lines the
  /// text doesn't have so.
  ({int first, int last})? standing(List<String> lines, {required int first}) {
    final last = first + lines.length - 1;
    if (first < 1 || lines.isEmpty || last * _long > _marks.length) return null;
    final start = _marks == _nowMarks ? first - 1 : _stands?[first - 1];
    if (start == null) return null;
    for (final (at, line) in lines.indexed) {
      if (_marks != _nowMarks && _stands![first - 1 + at] != start + at) {
        return null;
      }
      // Two lines that differ may share a mark.
      if (_own(line) != _own(_now[start + at])) return null;
    }
    return (first: start + 1, last: start + lines.length);
  }

  List<int?>? _standing() {
    final from = marksIn(_marks);
    final diff = diffOf(from, marksIn(_nowMarks));
    if (diff == null) return null;
    final gone = diff.deleted.toSet(), came = diff.inserted.toSet();
    final stands = <int?>[];
    var now = 0;
    for (var at = 0; at < from.length; at++) {
      if (gone.contains(at)) {
        stands.add(null);
        continue;
      }
      while (came.contains(now)) {
        now++;
      }
      stands.add(now++);
    }
    return stands;
  }
}

/// [line] without the `\r` a `\r\n` leaves it.
String _own(String line) =>
    line.endsWith('\r') ? line.substring(0, line.length - 1) : line;
