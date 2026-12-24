import 'package:ruddr_client/word_edits.dart' show diffOf;

import '../decisions/code_lines.dart' show linesIn;
import '../generated/protocol.dart';
import '../serial.dart';

/// What your [changes] to a Markdown file do to it as it stands now, the
/// text [now], made on [edited], the text you edited: a page's version, or
/// a file in Files as you opened it (S408; docs.md, Read, Edit, Markdown).
/// Each is lines of [edited] and the lines that take their place. The lines
/// you didn't change stay as [now] has them, so what its agent wrote
/// elsewhere since stays; [edited]'s lines are found in [now] by the diff
/// two lists take, as a page's versions compare ([diffOf]).
///
/// A change whose lines its agent changed since doesn't save, nor one
/// adding lines where its agent added or took out a line next to them:
/// nothing is overwritten (docs.md, Build notes). The others save, in
/// their places in [now]. Each that saved has the lines it took the place
/// of, [MarkdownChange.was], and where its lines start in what's written,
/// [MarkdownChange.at]; each that didn't, [MarkdownChange.was]. With more
/// differences between [edited] and [now] than the diff reads, none saves.
/// Returns the text to write: [now]'s own lines as they are, each of a
/// change's ending as [now]'s lines do, `\r\n` where [now] has it, and its
/// last line ending as [now]'s does, or not.
///
/// Throws [FormatException] for no change, or one whose lines aren't
/// [edited]'s, or that comes before or inside another.
({String text, List<MarkdownChange> saved, List<MarkdownChange> refused})
savedOn({
  required String edited,
  required String now,
  required List<MarkdownChange> changes,
}) {
  final editedLines = linesIn(edited), nowLines = linesIn(now);
  if (changes.isEmpty) throw const FormatException('no change to save');
  var after = 0;
  for (final change in changes) {
    final MarkdownChange(:from, :to) = change;
    if (from < 1 || to < from - 1 || to > editedLines.length) {
      throw FormatException(
        'lines $from to $to aren\'t the text\'s: it has '
        '${editedLines.length}, from 1',
      );
    }
    if (from <= after) {
      throw FormatException(
        'lines $from to $to come before or inside another change\'s: '
        'changes come in order, none inside another',
      );
    }
    after = to < from ? from - 1 : to;
  }
  MarkdownChange withWas(MarkdownChange change) => change.copyWith(
    was: [
      for (final line in editedLines.sublist(change.from - 1, change.to))
        _own(line),
    ],
  );
  // A line's words alone, its `\r` aside: a last line that ended in
  // nothing gains one once lines come after it, and is the same line.
  final mapped = _mapped(
    [for (final line in editedLines) _own(line)],
    [for (final line in nowLines) _own(line)],
  );
  if (mapped == null) {
    return (
      text: now,
      saved: const [],
      refused: changes.map(withWas).toList(),
    );
  }
  // Each change that saves, by where its lines go in [now], and up to where
  // they stand in place of [now]'s.
  final edits = <({int start, int end, MarkdownChange change})>[];
  final refused = <MarkdownChange>[];
  for (final change in changes) {
    final first = change.from - 1, last = change.to - 1;
    final place = last < first
        ? _insertedAt(mapped, first, nowLines.length)
        : _replaced(mapped, first, last);
    if (place == null) {
      refused.add(withWas(change));
    } else {
      edits.add((start: place.start, end: place.end, change: change));
    }
  }
  // Each line written, and whether it's yours or [now]'s last: those take
  // [now]'s line end.
  final lines = <({String text, bool ends})>[];
  final saved = <MarkdownChange>[];
  final ended = now.endsWith('\n');
  void keep(int from, int to) => lines.addAll([
    for (var at = from; at < to; at++)
      (text: nowLines[at], ends: !ended && at == nowLines.length - 1),
  ]);
  var cursor = 0;
  for (final (:start, :end, :change) in edits) {
    keep(cursor, start);
    saved.add(withWas(change).copyWith(at: lines.length + 1));
    lines.addAll([
      for (final line in change.lines) (text: _own(line), ends: true),
    ]);
    cursor = end;
  }
  keep(cursor, nowLines.length);
  final crlf = now.contains('\r\n');
  return (
    text:
        [
          for (final (at, (:text, :ends)) in lines.indexed)
            if (at == lines.length - 1 && !ended)
              _own(text)
            else if (ends && crlf)
              '${_own(text)}\r'
            else
              text,
        ].join('\n') +
        (ended && lines.isNotEmpty ? '\n' : ''),
    saved: saved,
    refused: refused,
  );
}

/// [line] without the `\r` a `\r\n` leaves it.
String _own(String line) =>
    line.endsWith('\r') ? line.substring(0, line.length - 1) : line;

/// The saves of a file, one at a time by its real path (S408), so each
/// reads the file as the one before wrote it: a page's and Files', whose
/// file may be the same.
final fileSaves = KeyedSerial<String>('file saves');

/// Where each line of [edited] stands in [now], from 0: null for one taken
/// out or changed since. Null when the diff doesn't reach.
List<int?>? _mapped(List<String> edited, List<String> now) {
  final diff = diffOf(edited, now);
  if (diff == null) return null;
  final deleted = diff.deleted.toSet(), inserted = diff.inserted.toSet();
  final mapped = List<int?>.filled(edited.length, null);
  var i = 0, j = 0;
  while (i < edited.length) {
    if (deleted.contains(i)) {
      i++;
    } else if (inserted.contains(j)) {
      j++;
    } else {
      mapped[i++] = j++;
    }
  }
  return mapped;
}

/// The lines of [now] that [edited]'s lines [first] to [last], from 0,
/// stand as: each of them still there, one after the other; null when one
/// changed or went, or a line came among them.
({int start, int end})? _replaced(List<int?> mapped, int first, int last) {
  for (var at = first; at <= last; at++) {
    final here = mapped[at];
    if (here == null) return null;
    if (at > first && here != mapped[at - 1]! + 1) return null;
  }
  return (start: mapped[first]!, end: mapped[last]! + 1);
}

/// Where lines added before [edited]'s line [first], from 0, go in [now],
/// [length] lines long: between the lines around them, each still there,
/// one right after the other, the file's start and end counting as such;
/// null when one changed or went, or a line came between them.
({int start, int end})? _insertedAt(List<int?> mapped, int first, int length) {
  final before = first == 0 ? -1 : mapped[first - 1];
  final after = first == mapped.length ? length : mapped[first];
  if (before == null || after == null || after != before + 1) return null;
  return (start: after, end: after);
}

/// The line its chat's agent is told of a save (S408): [head], naming the
/// file and, for a page, its new version, then each change of [saved], its
/// lines in the text you edited, [edited] naming it, as `v1`, or none for a
/// file in Files, and where they stand now; each line it took the place of
/// after `- `, and each that took it after `+ `.
String savedLine(
  String head,
  List<MarkdownChange> saved, {
  String? edited,
}) {
  final of = edited == null ? '' : ' of $edited';
  String lines(int from, int to) =>
      from == to ? 'line $from' : 'lines $from-$to';
  return [
    head,
    for (final MarkdownChange(:from, :to, lines: added, :was, :at)
        in saved) ...[
      if (to < from)
        '  ${from == 1 ? 'at the top' : 'after line ${from - 1}'}$of, now '
            '${lines(at!, at + added.length - 1)}:'
      else if (added.isEmpty)
        '  ${lines(from, to)}$of, gone:'
      else
        '  ${lines(from, to)}$of, now ${lines(at!, at + added.length - 1)}:',
      for (final line in was ?? const <String>[]) '  - $line',
      for (final line in added) '  + $line',
    ],
  ].join('\n');
}
