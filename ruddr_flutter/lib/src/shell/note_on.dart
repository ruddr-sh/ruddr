import 'dart:math' as math;

import 'package:ruddr_client/line_marks.dart';

import '../model/files.dart' show FilesNoted;
import '../model/quoted_words.dart';
import '../model/review.dart' show CodeSide;
import 'review_code.dart' show CodeLines;
import 'review_state.dart' show linesMoved;

/// What a note you begin on a file's lines is on, in Files (A617) or in a
/// review (A639): [lines], by their numbers in the text it was begun on, [at]
/// that commit in a review, and what it [noted] of that text, by which they're
/// found in what the file reads since; none in one that an app before it
/// began, or before that text came, which is on the lines of its numbers. Each
/// is its own, as its card's Send knows it by.
class NoteOn {
  NoteOn(this.lines, {this.at, this.noted, this.words});

  /// One begun on [lines] of a file that reads [text], as you read them, its
  /// lines' [marks] where they're made already.
  factory NoteOn.of(
    CodeLines lines, {
    String? at,
    required List<String>? text,
    String? marks,
    QuotedWords? words,
  }) => NoteOn(
    lines,
    at: at,
    words: words,
    noted: text == null || lines.last > text.length
        ? null
        : FilesNoted(
            lines: text.sublist(lines.first - 1, lines.last),
            marks: marks ?? lineMarksOf(text),
          ),
  );

  /// The one a box kept beside its words ([toKept]), on the file at [path]
  /// where it doesn't say which; null for none.
  static NoteOn? ofKept(Object? kept, {String? path}) => switch (kept) {
    {'first': final int first, 'last': final int last} && final Map map =>
      switch (map['file'] ?? path) {
        final String file => NoteOn(
          (
            file: file,
            first: first,
            last: last,
            side: CodeSide.values.asNameMap()[map['side']] ?? CodeSide.head,
          ),
          at: map['at'] as String?,
          noted: FilesNoted.ofJson(map['noted']),
          words: QuotedWords.fromJson(map['words']),
        ),
        _ => null,
      },
    _ => null,
  };

  /// [ofKept], read once for each a box keeps.
  static NoteOn? read(Object kept, {String? path}) =>
      _read[kept] ??= ofKept(kept, path: path);

  static final _read = Expando<NoteOn>();

  final CodeLines lines;
  final String? at;
  final FilesNoted? noted;

  /// The words of a page's it's on, in the blocks of its lines (A706); null for
  /// one on the lines.
  final QuotedWords? words;

  /// Its lines' text, one to a line, as you read them; null while it [noted]
  /// none of it.
  String? get text => noted?.lines.join('\n');

  /// It, for its box to keep.
  Map<String, Object?> toKept() => {
    'file': lines.file,
    'first': lines.first,
    'last': lines.last,
    'side': lines.side.name,
    'at': ?at,
    'noted': ?noted?.toJson(),
    'words': ?words?.toJson(),
  };

  /// Where its lines stand in the file as it reads [now], its lines' [marks]
  /// where they're made already: wherever they're found in it; or, one of them
  /// changed or gone, [outdated], in the place of what was there
  /// ([linesMoved]).
  ({CodeLines lines, bool outdated}) standsIn(
    List<String>? now, {
    String? marks,
  }) {
    final noted = this.noted;
    if (noted == null || now == null) return (lines: lines, outdated: false);
    if (_stood[now] case final at?) return at;
    CodeLines on(int first, int last) =>
        (file: lines.file, first: first, last: last, side: lines.side);
    final nowMarks = marks ?? lineMarksOf(now);
    final at = switch (linesStanding(
      noted.lines,
      first: lines.first,
      marks: noted.marks,
      now: now,
      nowMarks: nowMarks,
    )) {
      (:final first, :final last) => (lines: on(first, last), outdated: false),
      null => switch (linesMoved(
        lines,
        from: marksIn(noted.marks),
        to: marksIn(nowMarks),
      )) {
        final moved => (
          lines: on(
            math.min(moved.first, now.length),
            math.min(moved.last, now.length),
          ),
          outdated: true,
        ),
      },
    };
    return _stood[now] = at;
  }

  /// Where they were found in each text they were looked for in: what the
  /// file reads now, and what a Markdown file's page still shows of it.
  final _stood = Expando<({CodeLines lines, bool outdated})>();
}

/// Whether these lines, [to], take in the ones a note was begun on, [was],
/// whose words come along then (A704; page 142's *Lines that take in the ones
/// you began on*), as Shift and a click widen those of the box open (A358).
bool linesTakeIn(CodeLines to, CodeLines? was) =>
    was != null &&
    was.file == to.file &&
    was.side == to.side &&
    was.first >= to.first &&
    was.last <= to.last;
