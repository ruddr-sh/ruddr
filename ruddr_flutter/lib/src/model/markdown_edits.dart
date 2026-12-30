import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:ruddr_client/word_edits.dart' show diffOf;

import 'page_work.dart';

// Your changes to a Markdown page where you read it (docs.md, *Read, Edit,
// Markdown*; A268): the version you edit, its text as it was, and the
// changes you made to it, a block's or the whole Markdown's, which Save
// writes as the page's next version (S408).

/// A change you made to a version's text: its lines [from] to [to], from 1,
/// as the version has them, and the [lines] that stand in their place. One
/// that only adds lines has [to] one less than [from], its lines going
/// before line [from]; one that only takes lines out has no [lines].
@immutable
final class MarkdownEdit {
  const MarkdownEdit({
    required this.from,
    required this.to,
    required this.lines,
    this.saved = false,
    this.refused = false,
  });

  final int from;
  final int to;
  final List<String> lines;

  /// Whether a save wrote it, while others of yours didn't save (docs.md,
  /// *Build notes*): it stays in the text you edit, but isn't counted or
  /// sent again.
  final bool saved;

  /// Whether the last save left it out, its agent having changed its lines
  /// since the version you edit: it stays, with your words.
  final bool refused;

  /// One as [toJson] kept it; null for what isn't one.
  static MarkdownEdit? fromJson(Object? json) => switch (json) {
    {
      'from': final int from,
      'to': final int to,
      'lines': final List<Object?> lines,
    } =>
      MarkdownEdit(
        from: from,
        to: to,
        lines: List.unmodifiable(lines.whereType<String>()),
        saved: json['saved'] == true,
        refused: json['refused'] == true,
      ),
    _ => null,
  };

  Map<String, Object?> toJson() => {
    'from': from,
    'to': to,
    'lines': lines,
    if (saved) 'saved': true,
    if (refused) 'refused': true,
  };

  /// How many of the version's lines it takes the place of.
  int get span => to - from + 1;

  MarkdownEdit copyWith({bool? saved, bool? refused}) => MarkdownEdit(
    from: from,
    to: to,
    lines: lines,
    saved: saved ?? this.saved,
    refused: refused ?? this.refused,
  );

  /// Whether [other] is the same change, saved or not alike, whether or not the last
  /// save left each out.
  bool waitsAs(MarkdownEdit other) =>
      other.from == from &&
      other.to == to &&
      other.saved == saved &&
      listEquals(other.lines, lines);

  @override
  bool operator ==(Object other) =>
      other is MarkdownEdit && waitsAs(other) && other.refused == refused;

  @override
  int get hashCode =>
      Object.hash(from, to, Object.hashAll(lines), saved, refused);

  @override
  String toString() =>
      'MarkdownEdit($from-$to, ${lines.length} lines'
      '${saved ? ', saved' : ''}${refused ? ', refused' : ''})';
}

/// What a save of your changes did (S408's `MarkdownSaved`): the page's
/// version it wrote, null when none saved; the changes that saved, and
/// those that didn't, its agent having changed their lines since the
/// version you edited, each by its lines in that version.
typedef MarkdownSaved = ({
  int? version,
  List<({int from, int to})> saved,
  List<({int from, int to})> refused,
});

/// Your changes to version [version] of a Markdown page, whose text was
/// [original], line by line: each a [MarkdownEdit] of its lines, in order,
/// none over another. The text you edit, [lines], is the version's with
/// each of them in place, and its lines are where the page you edit names
/// its blocks (S408's `data-lines`), from 1.
@immutable
final class MarkdownEdits {
  const MarkdownEdits._(this.version, this.original, this.changes);

  /// Version [version], its text [text], with no change yet.
  factory MarkdownEdits.of(int version, String text) =>
      MarkdownEdits._(version, List.unmodifiable(linesOf(text)), const []);

  /// Version [version], its text [text], with your [changes] to it as they were kept
  /// ([MarkdownEdit.toJson]).
  factory MarkdownEdits.kept(
    int version,
    String text,
    List<MarkdownEdit> changes,
  ) => MarkdownEdits._(
    version,
    List.unmodifiable(linesOf(text)),
    List.unmodifiable(changes),
  );

  final int version;
  final List<String> original;
  final List<MarkdownEdit> changes;

  /// The changes Save sends: each it hasn't written yet.
  List<MarkdownEdit> get pending => [
    for (final change in changes)
      if (!change.saved) change,
  ];

  /// How many changes wait for Save.
  int get count => pending.length;

  /// How many of them the last save left out, their lines its agent changed
  /// since [version].
  int get refused => changes.where((change) => change.refused).length;

  /// The text you edit, line by line.
  List<String> get lines => _with(changes);

  /// The version's text with what a save wrote of your changes, line by line:
  /// the one [writtenOf] counts its lines in; [original] while none did.
  List<String> get written => changes.any((change) => change.saved)
      ? _with(changes.where((change) => change.saved))
      : original;

  /// [original] with each of [changes], some of its own, in place.
  List<String> _with(Iterable<MarkdownEdit> changes) {
    assert(worksThrough(PageWork.lines, original.length));
    final lines = <String>[];
    var at = 0;
    for (final change in changes) {
      lines
        ..addAll(original.sublist(at, change.from - 1))
        ..addAll(change.lines);
      at = change.to;
    }
    return lines..addAll(original.sublist(at));
  }

  /// The text you edit, as Markdown, its lines ending as [original]'s did.
  String get text => lines.join('\n');

  /// The lines of [lines] a change of yours waiting for Save made or
  /// changed, from 1: those it adds that the version didn't have where it
  /// stands, as a review marks a change's added lines.
  Set<int> get changedLines {
    final marked = <int>{};
    var shift = 0;
    for (final change in changes) {
      final start = change.from - 1 + shift;
      if (!change.saved) {
        final was = original.sublist(change.from - 1, change.to);
        final diff = diffOf(was, change.lines);
        if (diff == null) {
          for (var at = 0; at < change.lines.length; at++) {
            marked.add(start + at + 1);
          }
        } else {
          for (final at in diff.inserted) {
            marked.add(start + at + 1);
          }
        }
      }
      shift += change.lines.length - change.span;
    }
    return marked;
  }

  /// The pending change whose lines in [lines] hold line [line], from 1,
  /// as its first and last lines there; none for a line none changed.
  ({int first, int last})? changeAt(int line) {
    var shift = 0;
    for (final change in changes) {
      final first = change.from + shift;
      final last = first + change.lines.length - 1;
      if (!change.saved && line >= first && line <= last) {
        return (first: first, last: last);
      }
      shift += change.lines.length - change.span;
    }
    return null;
  }

  /// The lines each of your changes waiting for Save stands in, in
  /// [lines], from 1: its first and last; none for one that only took
  /// lines out.
  List<({int first, int last})> get changedRuns {
    final found = <({int first, int last})>[];
    var shift = 0;
    for (final change in changes) {
      final first = change.from + shift;
      if (!change.saved && change.lines.isNotEmpty) {
        found.add((first: first, last: first + change.lines.length - 1));
      }
      shift += change.lines.length - change.span;
    }
    return found;
  }

  /// The lines of the file as Save last wrote it, from 1, that lines
  /// [first] to [last] of [lines] stand for, as a note on them is on the
  /// file's lines while the page you edit names its blocks by [lines]
  /// (A301): a line no change waiting for Save made stands for its own
  /// there; one such a change made, for the lines it takes the place of,
  /// or, for one that only adds lines, the line before them.
  ({int first, int last}) writtenOf(int first, int last) => (
    first: _across(first, toWritten: true).first,
    last: _across(last, toWritten: true).last,
  );

  /// Where lines [first] to [last] of the file as Save last wrote it, from
  /// 1, stand in [lines], as [writtenOf] reads them back: a line no change
  /// waiting for Save takes the place of, at its own; one such a change
  /// does, at the lines it made, or, for one that only took lines out, the
  /// line before them.
  ({int first, int last}) editedOf(int first, int last) => (
    first: _across(first, toWritten: false).first,
    last: _across(last, toWritten: false).last,
  );

  /// Where [line], from 1, of [lines], or of the file as written once
  /// [toWritten] says not, stands in the other: the lines it stands for.
  /// A change a save wrote holds the same lines in both.
  ({int first, int last}) _across(int line, {required bool toWritten}) {
    // How many lines stand before the next change, in each, and in the
    // version.
    var edited = 0, written = 0, version = 0;
    for (final change in changes) {
      final before = change.from - 1 - version;
      final e0 = edited + before, w0 = written + before;
      final eLength = change.lines.length;
      final wLength = change.saved ? eLength : change.span;
      final (from, length, to, toLength) = toWritten
          ? (e0, eLength, w0, wLength)
          : (w0, wLength, e0, eLength);
      if (line <= from || (line <= from + length && change.saved)) {
        final at = line - from + to;
        return (first: at, last: at);
      }
      if (line <= from + length) {
        if (toLength == 0) {
          final at = math.max(1, to);
          return (first: at, last: at);
        }
        return (first: to + 1, last: to + toLength);
      }
      edited = e0 + eLength;
      written = w0 + wLength;
      version = change.to;
    }
    final at = toWritten ? line - edited + written : line - written + edited;
    return (first: at, last: at);
  }

  /// It with none of your changes: the version as it was, as Discard
  /// leaves it.
  MarkdownEdits dropped() => MarkdownEdits._(version, original, const []);

  /// It as a new save sends it: none of its changes left out, the last
  /// save's refusal no more its news; itself when none was.
  MarkdownEdits unrefused() => refused == 0
      ? this
      : MarkdownEdits._(
          version,
          original,
          List.unmodifiable([
            for (final change in changes) change.copyWith(refused: false),
          ]),
        );

  /// Each change left out by the last save, as its lines in [lines] stand,
  /// from 1: its first and last.
  List<({int first, int last})> get refusedLines {
    final found = <({int first, int last})>[];
    var shift = 0;
    for (final change in changes) {
      final first = change.from + shift;
      if (change.refused) {
        found.add((first: first, last: first + change.lines.length - 1));
      }
      shift += change.lines.length - change.span;
    }
    return found;
  }

  /// With lines [first] to [last] of [lines], from 1, [last] one less than
  /// [first] for none, made [put]: a block you closed, or what you typed in
  /// the whole Markdown. A change of yours it reaches into becomes one with
  /// it, so that no two changes stand over the same lines; one that ends
  /// the same as the version's lines goes.
  MarkdownEdits replaced(int first, int last, List<String> put) {
    // Half open, from 0: the edit's lines, and each change's, in [lines].
    final e0 = first - 1, e1 = last;
    final starts = <int>[];
    var shift = 0;
    for (final change in changes) {
      starts.add(change.from - 1 + shift);
      shift += change.lines.length - change.span;
    }
    bool touches(int index) {
      final c0 = starts[index], c1 = c0 + changes[index].lines.length;
      final edits = e1 > e0, made = c1 > c0;
      if (edits && made) return e0 < c1 && c0 < e1;
      // Lines added at a change's start or end join it, so that two added
      // at one of the version's lines keep the order you gave them.
      if (!edits && made) return c0 <= e0 && e0 <= c1;
      if (edits && !made) return e0 < c0 && c0 < e1;
      return e0 == c0;
    }

    final touched = [
      for (var index = 0; index < changes.length; index++)
        if (touches(index)) index,
    ];
    // Where the edit's ends stand in the version's lines, past the changes
    // wholly before it; one inside a change, whose lines aren't the version's,
    // at that change's own.
    int versionAt(int at, {required bool start}) {
      var shift = 0;
      for (final (index, change) in changes.indexed) {
        final c0 = starts[index], c1 = c0 + change.lines.length;
        if (c0 < at && at < c1) return start ? change.from - 1 : change.to;
        final before = change.lines.isEmpty
            ? (start ? c0 <= at : c0 < at)
            : c1 <= at;
        if (before) shift += change.lines.length - change.span;
      }
      return at - shift;
    }

    var w0 = e0, w1 = e1;
    var o0 = versionAt(e0, start: true), o1 = versionAt(e1, start: false);
    for (final index in touched) {
      final change = changes[index];
      w0 = math.min(w0, starts[index]);
      w1 = math.max(w1, starts[index] + change.lines.length);
      o0 = math.min(o0, change.from - 1);
      o1 = math.max(o1, change.to);
    }
    final now = lines;
    final made = MarkdownEdit(
      from: o0 + 1,
      to: o1,
      lines: List.unmodifiable([
        ...now.sublist(w0, e0),
        ...put,
        ...now.sublist(e1, w1),
      ]),
    );
    final kept = [
      for (final (index, change) in changes.indexed)
        if (!touched.contains(index)) change,
    ];
    if (!listEquals(made.lines, original.sublist(o0, o1))) {
      kept
        ..add(made)
        ..sort(
          (a, b) => a.from != b.from
              ? a.from - b.from
              // One that only adds lines goes before one standing in the
              // place of the line it goes before.
              : a.span - b.span,
        );
    }
    return MarkdownEdits._(version, original, List.unmodifiable(kept));
  }

  /// With the whole text you edit made [text], as in the Markdown, a line
  /// for each of its newlines and one after the last: what changed from
  /// [lines], as one run of lines between those that stayed
  /// at its start and its end, made a change ([replaced]). A text with nothing in
  /// it has no line, so that its save writes nothing, no line end either.
  MarkdownEdits typed(String text) {
    final was = lines;
    if (text.isEmpty && was.length <= 1 && was.join().isEmpty) return this;
    return _typedIn(was, 0, was.length, [
      if (text.isNotEmpty) ...text.split('\n'),
    ]);
  }

  /// As [typed], of a text that is as [lines] have it but from line [first] to line
  /// [last], from 1, which are [put] now: a letter's, of which no other line is asked.
  MarkdownEdits retyped(int first, int last, List<String> put) {
    final was = lines;
    return _typedIn(was, first - 1, math.min(last, was.length), put);
  }

  /// With those of [was], its [lines], from [from] up to [to] made [put].
  MarkdownEdits _typedIn(List<String> was, int from, int to, List<String> put) {
    final now = [for (final line in put) _own(line)];
    var start = 0;
    while (from + start < to &&
        start < now.length &&
        was[from + start] == now[start]) {
      start++;
    }
    var endWas = to, endNow = now.length;
    while (endWas > from + start &&
        endNow > start &&
        was[endWas - 1] == now[endNow - 1]) {
      endWas--;
      endNow--;
    }
    if (from + start == endWas && start == endNow) return this;
    return replaced(from + start + 1, endWas, now.sublist(start, endNow));
  }

  /// As a save left it: [saved] written, [refused] left out, each by its
  /// lines in [version], as Save sent them.
  MarkdownEdits savedAs({
    required List<({int from, int to})> saved,
    required List<({int from, int to})> refused,
  }) => MarkdownEdits._(
    version,
    original,
    List.unmodifiable([
      for (final change in changes)
        if (saved.contains((from: change.from, to: change.to)))
          change.copyWith(saved: true, refused: false)
        else if (refused.contains((from: change.from, to: change.to)))
          change.copyWith(refused: true)
        else
          change,
    ]),
  );

  /// [text]'s lines, as the server splits a file's (`linesIn`): its last
  /// newline ends its last line; each line's own words, the `\r` a `\r\n`
  /// leaves it aside, as the server compares them.
  static List<String> linesOf(String text) {
    final lines = text.split('\n');
    if (text.endsWith('\n')) lines.removeLast();
    return [for (final line in lines) _own(line)];
  }

  /// [line] without the `\r` a `\r\n` leaves it.
  static String _own(String line) =>
      line.endsWith('\r') ? line.substring(0, line.length - 1) : line;
}
