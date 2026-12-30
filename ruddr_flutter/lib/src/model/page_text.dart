import 'dart:collection' show ListBase;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable, listEquals;
import 'package:flutter/services.dart' show CharacterBoundary;
import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/message_words.dart' show LineMarks, LineRun;

import 'code_grammar.dart' show TypedColours;
import 'page_change.dart';

// A Markdown file's text as the page you type in reads it (docs.md, *You type
// into the page*; A757): the same rows as the page you read ([PageBlock],
// [PagePart]), and where each letter they show stands in the file. No mark is a
// letter: those show in the whole Markdown alone.

/// A place in the page, as a caret's or an end's of what's selected: where in the
/// file, and which cell, where several stand at that one spot, as those that the
/// file leaves out of a table's row all stand at the row's end. Two are one only
/// where both are the same.
@immutable
final class PagePlace implements Comparable<PagePlace> {
  const PagePlace(this.offset, {required this.cell});

  /// One among letters that the file has, as those an edit wrote.
  const PagePlace.written(this.offset) : cell = null;

  /// Where it stands in the file, for what's written there.
  final int offset;

  /// The cell it's in, by its place in the row; none for one the file has.
  final int? cell;

  @override
  int compareTo(PagePlace other) => offset != other.offset
      ? offset.compareTo(other.offset)
      : (cell ?? -1).compareTo(other.cell ?? -1);

  @override
  bool operator ==(Object other) =>
      other is PagePlace && other.offset == offset && other.cell == cell;

  @override
  int get hashCode => Object.hash(offset, cell);

  @override
  String toString() => cell == null ? '$offset' : '$offset, cell $cell';
}

/// Some words you type in, a row's, or a cell's of a table's row: as they're
/// drawn, and where each of their letters stands in the file.
final class TypedWords {
  const TypedWords._(this._letters, this._start, this._by, {this._cell});

  /// [text] as the file writes it, from [start] on.
  TypedWords.written(String text, int start)
    : this._(
        _Letters(
          PageWords([if (text.isNotEmpty) LineRun(text)]),
          [for (var at = 0; at < text.length; at++) start + at],
          [for (var at = 1; at <= text.length; at++) start + at],
        ),
        start,
        0,
      );

  /// [text], from [start] on, as one thing: a caret stands at its edges alone.
  TypedWords.whole(String text, int start)
    : this._(
        _Letters(
          PageWords([if (text.isNotEmpty) LineRun(text)]),
          List.filled(text.length, start),
          List.filled(text.length, start + text.length),
        ),
        start,
        0,
      );

  /// The cell [cell] of a row that ends at [end], which the file leaves out.
  TypedWords.leftOut(int end, {required int cell})
    : this._(
        _Letters(PageWords(const []), const [], const []),
        end,
        0,
        cell: cell,
      );

  /// Its place in its row, where the file has nothing for it, as a cell past the
  /// last of a short row: all of those stand at the row's end ([PagePlace.cell]).
  final int? _cell;
  bool get isLeftOut => _cell != null;

  final _Letters _letters;
  final int _start;

  /// Where its section starts in the file.
  final int _by;

  TypedWords _movedBy(int by) =>
      by == 0 ? this : TypedWords._(_letters, _start, _by + by, cell: _cell);

  /// As the page draws them, the room typed after them too.
  PageWords get words => _letters.words;
  String get text => words.text;
  int get length => text.length;
  LineMarks marksOf(int at) => _letters.marks[at];

  /// What the letter [at] takes of the file: the same as the one beside it, where
  /// the file writes one thing for the two, as a picture for its name.
  int fromOf(int at) => _letters.from[at] + _by;
  int toOf(int at) => _letters.to[at] + _by;

  /// Where what's typed in it goes while it shows nothing.
  int get start => _start + _by;

  /// Where a caret before its letter [at] stands in the file: after the letter
  /// before it, so that what's typed goes on as that one is drawn.
  int fileAt(int at) => length == 0
      ? start
      : at <= 0
      ? fromOf(0)
      : toOf(math.min(at, length) - 1);

  /// That place, as a caret's.
  PagePlace placeAt(int at) => PagePlace(fileAt(at), cell: _cell);

  /// The letter a caret at [offset] of the file stands before.
  int shownAt(int offset) {
    for (var at = 0; at < length; at++) {
      if (offset <= fromOf(at) || offset < toOf(at)) return at;
    }
    return length;
  }

  /// Whether a caret at [offset] of the file may stand in it.
  bool holds(int offset) => length == 0
      ? offset == start
      : offset >= fromOf(0) && offset <= toOf(length - 1);

  /// Whether [place] is one of its own, and not that of another cell at the same
  /// spot.
  bool has(PagePlace place) => place.cell == _cell && holds(place.offset);

  /// The place a letter on from [at], or back: a sign of several code units is
  /// one, and so is what the file writes as one thing.
  int after(int at) {
    if (at >= length) return length;
    var to = CharacterBoundary(text).getTrailingTextBoundaryAt(at) ?? length;
    while (to < length && fromOf(to) == fromOf(to - 1)) {
      to++;
    }
    return to;
  }

  int before(int at) {
    if (at <= 0) return 0;
    var to = CharacterBoundary(text).getLeadingTextBoundaryAt(at - 1) ?? 0;
    while (to > 0 && fromOf(to) == fromOf(to - 1)) {
      to--;
    }
    return to;
  }
}

final class _Letters {
  _Letters(this.words, List<int> from, List<int> to)
    : _place = (() => (from: from, to: to));

  /// Those of [words] by their [places], and the [room] letters after them, which
  /// stand from [end] on: worked out once one is asked for, as few of a page's are.
  _Letters.placed(
    this.words,
    MarkdownPlaces places, {
    int room = 0,
    int end = 0,
  }) : _place = (() {
         final from = <int>[];
         final to = <int>[];
         for (var at = 0; at < words.text.length - room; at++) {
           final its = places.rangeOf(at, at + 1);
           from.add(its.from);
           to.add(its.to);
         }
         for (var at = end; at < end + room; at++) {
           from.add(at);
           to.add(at + 1);
         }
         return (from: from, to: to);
       });

  final PageWords words;
  final ({List<int> from, List<int> to}) Function() _place;
  late final _placed = _place();
  List<int> get from => _placed.from;
  List<int> get to => _placed.to;

  /// Each letter's marks.
  late final marks = [
    for (final run in words.runs)
      for (var at = 0; at < run.words.length; at++) run.marks,
  ];
}

/// What a row you type in is, for what a key does there.
enum TypedKind {
  words,
  heading,
  cells,
  code,
  rule,

  /// A line of what a page can't draw, which stands as the file writes it.
  written,

  /// A block whose letters' places in the file can't be told: it stands as the
  /// file writes it, and takes a caret at its edges alone, never one in it by a
  /// guess.
  shut,
}

/// What the ground of a code block you type in holds by: how many letters its
/// longest line [was] as you came into it, and the [most] one has had since.
typedef CodeHeld = ({int was, int most});

/// One thing that a page draws in place of what the file writes for it, from [from]
/// up to [to]: a picture, or a Mermaid drawing, its fences too. It's one letter to the
/// caret (A760). Among words, [first] says which letter of the row's words [each] it
/// begins at; null for one that its row draws alone.
typedef PageThing = ({int from, int to, int each, int? first});

/// The lines you opened to write a picture in, and what the ground they stand on holds
/// by, as a code block's does.
typedef PageOpened = ({FileLines lines, CodeHeld held});

/// A row of the page you type in: a block's, or a blank line's that you made.
final class TypedRow {
  const TypedRow._(
    this.part,
    this.cardParts,
    this.fields, {
    this.lineBy = 0,
    this.isMade = false,
    this.isShut = false,
    this.isOpened = false,
    this.stands = false,
    this.held,
    this.colours,
    this._isClosed = false,
  });

  /// It as the page draws it, its lines counted from its section's first
  /// ([first] has the file's); and all the parts of the code block or the table
  /// it's one of: of a table that [stands], those it had as you came into it.
  final PagePart part;
  final List<PagePart> cardParts;

  /// Whether it's a row of a table or a line of a code block that changed as you
  /// typed in it, whose columns or whose ground stand as they were until you leave
  /// it ([PageText.settled]); and what that ground holds by.
  final bool stands;
  final CodeHeld? held;

  /// The colours of the code block it's a line of, the same for each of its lines
  /// and for as long as the block stands; null for any other.
  final TypedColours? colours;

  /// What of it you type in: a table's row's cells, one for any other; none for
  /// a picture, nor for a line of a Mermaid block that's drawn.
  final List<TypedWords> fields;

  /// How many of the file's lines stand before its section, whose own lines what
  /// it stands in counts.
  final int lineBy;

  /// Whether it's a blank line that you made, which the page has no block for;
  /// and whether it's shut to typing ([TypedKind.shut]).
  final bool isMade;
  final bool isShut;

  /// Whether it's one of the lines you opened to write a picture in, as the file has
  /// them (A760).
  final bool isOpened;

  /// Whether it's a line of a Mermaid block that stands as it's written, as while you
  /// write in the block; else the block is drawn, or says under it why it can't be
  /// (A764).
  bool get asLines => !_isClosed && isDiagram;
  final bool _isClosed;

  /// It, a line of a Mermaid block that you don't write in: with no words of its own
  /// where that [isDrawn], so that the caret goes past the drawing.
  TypedRow _closed({required bool isDrawn}) => TypedRow._(
    part,
    cardParts,
    isDrawn ? const [] : fields,
    lineBy: lineBy,
    isShut: isShut,
    stands: stands,
    held: held,
    colours: colours,
    isClosed: true,
  );

  TypedRow _movedBy(int lines, int letters) => lines == 0 && letters == 0
      ? this
      : TypedRow._(
          part,
          cardParts,
          [for (final field in fields) field._movedBy(letters)],
          lineBy: lineBy + lines,
          isMade: isMade,
          isShut: isShut,
          stands: stands,
          held: held,
          colours: colours,
          isClosed: _isClosed,
        );

  MarkdownBlock get block => part.block.block;
  List<MarkdownHolder> get within => block.within;

  /// How many of what it stands in begin with it, the innermost of them.
  int get begins => part.block.begins;

  /// The file's lines it stands on, from 1.
  int get first => part.block.lines.first + lineBy;
  int get last => part.block.lines.last + lineBy;

  TypedKind get kind => switch (block) {
    _ when isShut => TypedKind.shut,
    MarkdownHeading() => TypedKind.heading,
    MarkdownRow() => TypedKind.cells,
    MarkdownCodeLine() => TypedKind.code,
    MarkdownBreak() => TypedKind.rule,
    MarkdownWritten() => TypedKind.written,
    MarkdownParagraph() => TypedKind.words,
  };

  /// The code block or the table it's a piece of; null for any other.
  Object? get card => switch (block) {
    MarkdownCodeLine(:final code) => code,
    MarkdownRow(:final table) => table,
    _ => null,
  };

  /// Whether it's a line of a Mermaid block.
  bool get isDiagram => switch (block) {
    MarkdownCodeLine(:final code) => code.language == 'mermaid',
    _ => false,
  };

  /// Whether it's a table's head.
  bool get isHead => switch (block) {
    MarkdownRow(:final isHead) => isHead,
    _ => false,
  };

  /// The innermost item it stands in; null for none.
  MarkdownItem? get item => switch (within.lastOrNull) {
    final MarkdownItem item => item,
    _ => null,
  };
}

/// Where the rows of a page aren't as they were: those from [from] up to [to] took the
/// place of those up to [was], and any other is the one it was, wherever it stands now.
typedef RowsChange = ({int from, int to, int was});

/// The rows of a page you type in, down it, each worked out as it's asked for. Those of
/// a section count its lines and its letters from its own start, so that a letter moves
/// what's after it with none of that gone through.
final class TypedRows extends ListBase<TypedRow> {
  TypedRows._(this._runs) {
    for (final (:rows, line: _, at: _) in _runs) {
      _starts.add(_length);
      _length += rows.length;
    }
  }

  /// Its rows by their sections, and how many lines and letters stand before each; and
  /// which row each of them begins at.
  final List<_Run> _runs;
  final _starts = <int>[];

  @override
  int get length => _length;
  var _length = 0;
  @override
  set length(int _) => throw UnsupportedError('A page has the rows it has');

  late final _asked = List<TypedRow?>.filled(_length, null);

  @override
  TypedRow operator [](int index) => _asked[index] ??= _rowAt(index);
  @override
  void operator []=(int _, TypedRow _) =>
      throw UnsupportedError('A page has the rows it has');

  TypedRow _rowAt(int index) {
    final each = _runAt(index);
    final (:rows, :line, :at) = _runs[each];
    return rows[index - _starts[each]]._movedBy(line, at);
  }

  /// The run that the row at [index] is in: of those that begin there, the last, as one
  /// with no row does too.
  int _runAt(int index) {
    var low = 0;
    var high = _runs.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (_starts[middle] <= index) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  /// The first that ends on the file's [line] or under it; as many as there are, for
  /// none.
  int endingFrom(int line) => _first((row) => row.last >= line);

  /// The first that begins under the file's [line].
  int _under(int line) => _first((row) => row.first > line);

  /// The first that is so, where all after it are too.
  int _first(bool Function(TypedRow row) isSo) {
    var low = 0;
    var high = _length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (isSo(this[middle])) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    return low;
  }

  /// Those from the row at [from] up to the one at [to], by their sections.
  Iterable<_Run> _between(int from, int to) sync* {
    for (var each = from < to ? _runAt(from) : _runs.length; ; each++) {
      if (each >= _runs.length || _starts[each] >= to) return;
      final (:rows, :line, :at) = _runs[each];
      final first = math.max(0, from - _starts[each]);
      final end = math.min(rows.length, to - _starts[each]);
      yield first == 0 && end == rows.length
          ? _runs[each]
          : (rows: rows.sublist(first, end), line: line, at: at);
    }
  }

  /// Where they aren't as in [olds]: found by the sections, so that one that's the same
  /// is asked for none of its rows.
  RowsChange since(TypedRows olds) {
    final least = math.min(_length, olds._length);
    final head = _alike(olds, least, isFoot: false);
    final foot = _alike(olds, least - head, isFoot: true);
    return (from: head, to: _length - foot, was: olds._length - foot);
  }

  /// How many of the first [most], or of the last at the [isFoot], are as in [olds].
  int _alike(TypedRows olds, int most, {required bool isFoot}) {
    List<TypedRow> run(TypedRows of, int each) =>
        of._runs[isFoot ? of._runs.length - 1 - each : each].rows;
    TypedRow row(List<TypedRow> of, int each) =>
        of[isFoot ? of.length - 1 - each : each];
    var count = 0;
    // The run it's at in each, and how many rows into it.
    var (each, at) = (0, 0);
    var (other, past) = (0, 0);
    while (count < most) {
      final its = run(this, each);
      final old = run(olds, other);
      if (at == its.length) {
        (each, at) = (each + 1, 0);
      } else if (past == old.length) {
        (other, past) = (other + 1, 0);
      } else if (at == 0 && past == 0 && identical(its, old)) {
        count += its.length;
        (each, other) = (each + 1, other + 1);
      } else if (_isOne(row(its, at), row(old, past))) {
        count++;
        at++;
        past++;
      } else {
        return count;
      }
    }
    return math.min(count, most);
  }

  static bool _isOne(TypedRow row, TypedRow old) =>
      identical(row, old) ||
      row.isMade && old.isMade && row.part.drawnAs(old.part);
}

/// Some rows of a page, their lines and letters counted from a section's start, after
/// [line] lines and [at] letters of the file.
typedef _Run = ({List<TypedRow> rows, int line, int at});

/// A text's lines, by where each starts: those of [was], where it was that one before,
/// but for what changed since.
base class TextLines {
  TextLines(this.text, {TextLines? was})
    : since = was == null ? null : changedIn(was.text, text) {
    final (:start, :end) = since ?? (start: 0, end: 0);
    final olds = was?.starts ?? const <int>[0];
    starts.addAll(olds.getRange(0, _firstAfter(olds, start)));
    final until = text.length - end;
    for (
      var at = text.indexOf('\n', start);
      at >= 0 && at < until;
      at = text.indexOf('\n', at + 1)
    ) {
      starts.add(at + 1);
    }
    if (was == null) return;
    final by = text.length - was.text.length;
    for (
      var each = _firstAfter(olds, was.text.length - end);
      each < olds.length;
      each++
    ) {
      starts.add(olds[each] + by);
    }
  }

  final String text;

  /// How much of it is as the one before it had it; null with none before it.
  final ({int start, int end})? since;

  /// Where each line starts.
  final List<int> starts = [];

  /// Which of [starts] is the first after [offset].
  static int _firstAfter(List<int> starts, int offset) {
    var low = 0;
    var high = starts.length;
    while (low < high) {
      final middle = (low + high) >> 1;
      if (starts[middle] > offset) {
        high = middle;
      } else {
        low = middle + 1;
      }
    }
    return low;
  }

  /// The end of line [line], from 1, before its line break.
  int endOf(int line) => line < starts.length ? starts[line] - 1 : text.length;

  String lineAt(int line) => text.substring(starts[line - 1], endOf(line));

  /// The line [offset] stands on, from 1.
  int lineOf(int offset) => math.max(1, _firstAfter(starts, offset));
}

/// A Markdown file's text as you type in it, its lines ending in `\n` alone: read
/// by its sections, each from a heading or a list's item to the next, so that a
/// letter has its own section alone read again. [before] is the text as it was,
/// whose sections still in it are the same ones.
final class PageText extends TextLines {
  PageText(super.text, {this.mdx = false, PageText? before})
    : super(was: before) {
    final (:head, :foot) = _divide(before);
    final olds = before?._sections ?? const <_Section>[];
    _sections.addAll(olds.take(head));
    _read(olds.sublist(head, olds.length - foot), _firsts.length - foot);
    _sections.addAll(olds.skip(olds.length - foot));
  }

  /// The sections up to the [end]th, after those it has, in the place of [olds].
  void _read(List<_Section> olds, int end) {
    final first = _sections.length;
    // Each stands in one place alone, though two read the same, so that what's
    // in one is never taken for the other's.
    final kept = <String, List<_Section>>{};
    for (final section in olds) {
      (kept[section.text] ??= []).add(section);
    }
    final owns = [
      for (var at = first; at < end; at++)
        text.substring(
          _startOf(at),
          at + 1 < _firsts.length ? _startOf(at + 1) : text.length,
        ),
    ];
    final same = [
      for (final own in owns)
        switch (kept[own]) {
          final those? when those.isNotEmpty => those.removeAt(0),
          _ => null,
        },
    ];
    // Those that changed, each after the one whose place it takes.
    final gone = [
      for (final section in olds)
        if (kept[section.text]!.contains(section)) section,
    ].iterator;
    final blocks = [
      for (final (at, own) in owns.indexed)
        same[at]?._blocks ?? pageBlocksOf(own, mdx: mdx),
    ];
    // Whether the one [at] goes on the list of the one before it: neither the
    // first nor what's after the last does, each at a heading.
    bool joins(int at) =>
        at > 0 &&
        at < owns.length &&
        _firsts[first + at].inList &&
        _isItsWords(blocks[at - 1].lastOrNull) &&
        _isItsWords(blocks[at].firstOrNull);
    for (final (at, own) in owns.indexed) {
      final old = same[at];
      final (its, next) = (joins(at), joins(at + 1));
      _sections.add(
        old != null && old._joins == its && old._joined == next
            ? old
            : _Section(
                own,
                blocks[at],
                joins: its,
                joined: next,
                before: old ?? (gone.moveNext() ? gone.current : null),
              ),
      );
    }
  }

  /// Whether [block] is words of an item, which go on the item before it, and not
  /// the ground of a code block or a table there, which stands apart.
  static bool _isItsWords(PageBlock? block) => switch (block?.block) {
    MarkdownParagraph() || MarkdownHeading() || MarkdownBreak() => true,
    _ => false,
  };

  /// The same text, its tables' columns and its code blocks' grounds as wide as
  /// what's in them now, but for those of [but], the one you're in; itself where
  /// all are.
  PageText settled({Object? but}) =>
      _sections.any((section) => section._isHeld(but))
      ? PageText._settled(this, but)
      : this;

  PageText._settled(PageText was, Object? but)
    : mdx = was.mdx,
      super(was.text, was: was) {
    _isWhole = was._isWhole;
    _firsts = was._firsts;
    _sections.addAll([
      for (final section in was._sections) section._settled(but),
    ]);
  }

  /// Whether it's an `.mdx`'s.
  final bool mdx;

  final _sections = <_Section>[];

  /// Where the section [at] starts in the file.
  int _startOf(int at) => starts[_firsts[at].line - 1];

  /// How many lines stand before each section that starts with an item of the list
  /// of the one over it ([TypedRow.lineBy]).
  late final Set<int> listsGoOn = {
    for (final (:line, :inList) in _firsts)
      if (inList) line - 1,
  };

  /// A line that ties a section to another, as where a link leads, in a quote or
  /// an item too, its name on one line or ending there, or what may hold a blank
  /// line and a `#` after it: such a file is read whole.
  static final _ties = RegExp(
    r'^(?:[ \t>]|[-*+][ \t]|\d{1,9}[.)][ \t]|\[[ xX]\][ \t])*\[[^\]\n]+\]:|'
    r'^[^\[\]\n]*\]:|'
    r'<!|<\?|<(?:pre|script|style|textarea)\b',
    multiLine: true,
    caseSensitive: false,
  );
  static final _start = RegExp(r'^---[ \t]*\n');
  static final _heading = RegExp(r'^#{1,6}[ \t]');
  static final _fence = RegExp(r'^ {0,3}(`{3,}|~{3,})([^\n]*)$');

  /// How far in [line]'s words start.
  static int _roomOf(String line) => line.length - line.trimLeft().length;

  /// An item of a list at the page's own depth, by its mark: a list's first, and
  /// any after it, which may have no words; and one with a number.
  static final _item = RegExp(r'^([-*+])[ \t]+\S');
  static final _nextItem = RegExp(r'^([-*+])(?:[ \t]|$)');
  static final _numbered = RegExp(r'^\d{1,9}[.)](?:[ \t]|$)');
  static final _html = const md.HtmlBlockSyntax().pattern;
  static final _across = RegExp(r'^(?:(?:\*[ \t]*){3,}|(?:-[ \t]*){3,})$');

  /// The line each section starts on: a heading; or an item, where it goes on a
  /// list with no blank line in it, whose items read the same each alone.
  late final List<_First> _firsts;

  /// Whether it's read whole, as one section ([_ties]).
  late final bool _isWhole;

  /// Finds [_firsts]: of a text that was [before], those between the headings
  /// around what changed alone. Returns how many at its head and at its foot are
  /// that one's own sections.
  ({int head, int foot}) _divide(PageText? before) {
    if (mdx || _start.matchAsPrefix(text) != null) return _whole();
    if (before != null && !before._isWhole && !before.mdx) {
      final (:start, :end) = since!;
      final first = lineOf(start);
      final last = lineOf(text.length - end);
      if (_ties.hasMatch(text.substring(starts[first - 1], endOf(last)))) {
        return _whole();
      }
      final olds = before._firsts;
      final by = starts.length - before.starts.length;
      final head = math.max(
        0,
        olds.lastIndexWhere((its) => !its.inList && its.line < first),
      );
      // The heading under it that stood there, with the same line over it.
      var under = head + 1;
      bool isKnown(int line) {
        while (under < olds.length &&
            (olds[under].inList || olds[under].line + by < line)) {
          under++;
        }
        return line > last + 1 &&
            under < olds.length &&
            olds[under].line + by == line;
      }

      final found = _firstsFrom(olds[head].line, isKnown);
      if (found == null) return _whole();
      final (:firsts, :isMet) = found;
      if (!isMet) under = olds.length;
      _isWhole = false;
      _firsts = [
        ...olds.take(head),
        ...firsts,
        // Each where it stood, but as a line comes or goes.
        if (by == 0)
          ...olds.skip(under)
        else
          for (final (:line, :inList) in olds.skip(under))
            (line: line + by, inList: inList),
      ];
      return (head: head, foot: olds.length - under);
    }
    final found = _ties.hasMatch(text) ? null : _firstsFrom(1, (_) => false);
    if (found == null) return _whole();
    _isWhole = false;
    _firsts = found.firsts;
    return (head: 0, foot: 0);
  }

  ({int head, int foot}) _whole() {
    _isWhole = true;
    _firsts = const [(line: 1, inList: false)];
    return (head: 0, foot: 0);
  }

  /// The first lines from the section at the line [from] on, up to a heading that
  /// [isKnown], and whether one was met; null for a text to read whole.
  ({List<_First> firsts, bool isMet})? _firstsFrom(
    int from,
    bool Function(int line) isKnown,
  ) {
    final firsts = <_First>[(line: from, inList: false)];
    String? open;
    var room = 0;
    var isBlankOver = false;
    // HTML goes on to the next blank line, unless a paragraph or an item it's in
    // has it as words of its own: only the whole file says which.
    var isHtml = false;
    // The list that's open, by its items' mark, those after its first, and
    // whether it may still be read by its items.
    String? mark;
    final items = <int>[];
    var isTight = true;
    void close() {
      if (isTight) {
        firsts.addAll([for (final line in items) (line: line, inList: true)]);
      }
      items.clear();
      mark = null;
      isTight = true;
    }

    for (var line = from; line <= starts.length; line++) {
      final whole = lineAt(line);
      final isBlank = _isRoom.hasMatch(whole);
      final fence = _fence.firstMatch(whole);
      if (open != null) {
        // An item's code ends with its item, at a line further left, where the
        // page's own goes on: only the whole file says which it is.
        if (!isBlank && _roomOf(whole) < room) return null;
        if (isBlank) isTight = false;
        if (fence != null &&
            fence[1]![0] == open[0] &&
            fence[1]!.length >= open.length &&
            fence[2]!.trim().isEmpty) {
          open = null;
        }
        isBlankOver = false;
        continue;
      }
      if (isBlank) {
        isBlankOver = true;
        isHtml = false;
        continue;
      }
      final item = _across.hasMatch(whole)
          ? null
          : (mark == null ? _item : _nextItem).firstMatch(whole)?[1];
      if (item != null) {
        if (mark == null || mark != item) {
          close();
          mark = item;
          if (isHtml) isTight = false;
        } else if (isHtml) {
          isTight = false;
        } else if (isBlankOver) {
          isTight = false;
        } else {
          items.add(line);
        }
      } else if (mark != null) {
        if (whole[0] == ' ' || whole[0] == '\t') {
          if (isBlankOver) isTight = false;
        } else if (isBlankOver || _numbered.hasMatch(whole)) {
          close();
        } else {
          // Words that go on an item's, or what ends the list.
          isTight = false;
        }
      }
      if (fence != null && !(fence[1]![0] == '`' && fence[2]!.contains('`'))) {
        if (isHtml) return null;
        open = fence[1];
        room = _roomOf(whole);
      } else if (line > from && isBlankOver && _heading.hasMatch(whole)) {
        if (isKnown(line)) return (firsts: firsts, isMet: true);
        firsts.add((line: line, inList: false));
      }
      if (_html.hasMatch(whole)) isHtml = true;
      isBlankOver = false;
    }
    close();
    return (firsts: firsts, isMet: false);
  }

  /// Its rows, down the page.
  late final rows = _rowsBy((section) => section.rows);

  /// The rows that [of] says of each section.
  TypedRows _rowsBy(List<TypedRow> Function(_Section section) of) =>
      TypedRows._([
        for (final (at, section) in _sections.indexed)
          (rows: of(section), line: _firsts[at].line - 1, at: _startOf(at)),
      ]);

  /// Its Mermaid blocks, by what each of their rows is a piece of ([TypedRow.card]):
  /// their words, and their rows.
  late final Map<Object, ({String words, List<TypedRow> rows})> diagrams = () {
    final all = Map<Object, List<TypedRow>>.identity();
    for (final (at, section) in _sections.indexed) {
      if (section._diagrams.isEmpty) continue;
      final from = rows._starts[at];
      for (var each = 0; each < section.rows.length; each++) {
        final row = rows[from + each];
        if (row.isDiagram) (all[row.card!] ??= []).add(row);
      }
    }
    return {
      for (final MapEntry(key: code, value: lines) in all.entries)
        code: (
          words: [
            for (final line in lines) line.part.block.words.first.text,
          ].join('\n'),
          rows: lines,
        ),
    };
  }();

  /// [rows], and one for each blank line of [made], those that you made: the
  /// file's own part two blocks, however many there are, and take no room. Each of
  /// the [closed], those of [diagrams] you don't write in, is drawn, or its lines
  /// where it says that it can't be; and in the place of what stands on the lines
  /// [opened], those lines.
  TypedRows rowsWith(
    Set<int> made, {
    Map<Object, bool> closed = const {},
    PageOpened? opened,
  }) {
    var rows = diagrams.isEmpty
        ? this.rows
        : _rowsBy((section) => section._closedAs(closed));
    if (opened != null) {
      final (:first, :last) = opened.lines;
      rows = TypedRows._([
        ...rows._between(0, rows.endingFrom(first)),
        (rows: _opened(opened), line: 0, at: 0),
        ...rows._between(rows._under(last), rows.length),
      ]);
    }
    final lines = [
      for (final line in made)
        if (line >= 1 && line <= starts.length && isBlank(line))
          // One of those opened has its row.
          if (opened == null ||
              line < opened.lines.first ||
              line > opened.lines.last)
            line,
    ]..sort();
    if (lines.isEmpty) {
      // The page always has a row to type in: with none, as in a file of a
      // picture or a drawing alone, one at its foot.
      return rows.any((row) => row.fields.isNotEmpty)
          ? rows
          : TypedRows._([
              ...rows._runs,
              (rows: [_made(starts.length, null)], line: 0, at: 0),
            ]);
    }
    final runs = <_Run>[];
    var next = 0;
    TypedRow? over;
    for (final line in lines) {
      final under = rows._under(line);
      if (under > next) {
        runs.addAll(rows._between(next, under));
        over = rows[under - 1];
        next = under;
      }
      if (over != null && line <= over.last) continue;
      over = _made(line, over);
      runs.add((rows: [over], line: 0, at: 0));
    }
    return TypedRows._([...runs, ...rows._between(next, rows.length)]);
  }

  /// The lines [opened], each a row, as a code block's stand on their ground.
  List<TypedRow> _opened(PageOpened opened) {
    final (:first, :last) = opened.lines;
    final code = MarkdownCode(opened.lines, 'markdown', own: opened.lines);
    final fields = [
      for (var line = first; line <= last; line++)
        TypedWords.written(lineAt(line), starts[line - 1]),
    ];
    final parts = [
      for (final (at, field) in fields.indexed)
        PagePart(
          stands: PageStands.same,
          now: PageBlock(
            MarkdownCodeLine(
              (first: first + at, last: first + at),
              const [],
              code: code,
              text: field.text,
            ),
            (first: first + at, last: first + at),
            (first: first + at, last: first + at),
            words: [field.words],
          ),
          nowLines: (first: first + at, last: first + at),
          // No other block's: a page's own are counted from 0.
          card: -1,
          joins: at > 0,
          joined: at < fields.length - 1,
        ),
    ];
    return [
      for (final (at, field) in fields.indexed)
        TypedRow._(
          parts[at],
          parts,
          [field],
          isOpened: true,
          stands: true,
          held: opened.held,
        ),
    ];
  }

  /// [lines] and the rest of each block of words that they reach into.
  FileLines wholeLines(FileLines lines) {
    final (:first, :last) = lines;
    final (from, to) = (rows.endingFrom(first), rows._under(last));
    return from >= to
        ? lines
        : (
            first: math.min(first, rows[from].first),
            last: math.max(last, rows[to - 1].last),
          );
  }

  /// What the ground of [lines], just opened, holds by.
  CodeHeld heldAt(FileLines lines) {
    final longest = longestIn(lines);
    return (was: longest, most: longest);
  }

  /// How many letters the longest of [lines] has.
  int longestIn(FileLines lines) {
    var most = 0;
    for (var line = lines.first; line <= lines.last; line++) {
      most = math.max(most, endOf(line) - starts[line - 1]);
    }
    return most;
  }

  /// The things [row] draws, in their order: its pictures among words, or the one it
  /// is; that of its block for each line of a Mermaid block that's drawn.
  List<PageThing> thingsOf(TypedRow row) {
    if (row.fields.isEmpty) {
      final lines = switch (row.block) {
        MarkdownParagraph(picture: _?) => (first: row.first, last: row.last),
        MarkdownCodeLine(:final code) when row.isDiagram => (
          first: code.lines.first + row.lineBy,
          last: code.lines.last + row.lineBy,
        ),
        _ => null,
      };
      return [if (lines != null) thingOn(lines)];
    }
    return [
      for (final (each, field) in row.fields.indexed)
        if (field.words.runs.any((run) => run.marks.picture != null))
          for (var at = 0; at < field.length; at++)
            if (field.marksOf(at).picture != null &&
                (at == 0 || field.fromOf(at) != field.fromOf(at - 1)))
              (
                from: field.fromOf(at),
                to: field.toOf(at),
                each: each,
                first: at,
              ),
    ];
  }

  /// All that [lines] write but for what they stand in, as an item's marker.
  PageThing thingOn(FileLines lines) => (
    from: starts[lines.first - 1] + _held.firstMatch(lineAt(lines.first))!.end,
    to: endOf(lines.last),
    each: 0,
    first: null,
  );

  /// What a line says of the quotes and the items it stands in.
  static final _held = RegExp(
    r'^(?:[ \t]|>|(?:[-*+]|\d{1,9}[.)])[ \t]+(?:\[[ xX]\][ \t]+)?)*',
  );

  /// The row of the blank [line], under [over]: in its quote, where the line has
  /// that one's mark.
  TypedRow _made(int line, TypedRow? over) {
    final part = PagePart(
      stands: PageStands.same,
      now: PageBlock(
        MarkdownParagraph(
          (first: line, last: line),
          [
            if (over != null && lineAt(line).contains('>'))
              ...over.within.whereType<MarkdownQuote>(),
          ],
          md.Element('p', const []),
        ),
        (first: line, last: line),
        (first: line, last: line),
      ),
    );
    return TypedRow._(
      part,
      [part],
      [TypedWords.written('', endOf(line))],
      isMade: true,
    );
  }

  /// A line with no words: a quote's too.
  static final _isBlank = RegExp(r'^[ \t>]*$');

  /// A line with nothing on it, as the reader has it: any other room, as one no line
  /// breaks at, is a letter to it.
  static final _isRoom = RegExp(r'^[ \t\r]*$');

  static bool isBlankLine(String line) => _isBlank.hasMatch(line);
  bool isBlank(int line) => isBlankLine(lineAt(line));

  /// The blank lines from [line] up and down.
  FileLines blanksAt(int line) {
    var (first, last) = (line, line);
    while (first > 1 && isBlank(first - 1)) {
      first--;
    }
    while (last < starts.length && isBlank(last + 1)) {
      last++;
    }
    return (first: first, last: last);
  }

  /// Whether what's left past a field's last letter closes its marks alone.
  static final _closes = RegExp(
    r'^(?:[*_~`]+|\]\([^)\n]*\)|\]\[[^\]\n]*\]|\]|>)*$',
  );

  /// What closes a field's marks past its last letter.
  static final _closing = RegExp(
    r'(?:[*_~`]+|\]\([^)\n]*\)|\]\[[^\]\n]*\]|\]|>)+',
  );

  /// Where [field] ends in the file, past the marks after its last letter.
  int endOfField(TypedWords field) {
    if (field.length == 0) return field.start;
    final last = field.toOf(field.length - 1);
    return _closing.matchAsPrefix(text, last)?.end ?? last;
  }

  /// What the file has before the letter [at] of [field] that isn't drawn: the
  /// marks there, or past its last letter those that close it.
  String marksAt(TypedWords field, int at) {
    if (field.length == 0) return '';
    final from = at == 0 ? field.start : field.toOf(at - 1);
    final to = at == field.length ? endOfField(field) : field.fromOf(at);
    return from < to ? text.substring(from, to) : '';
  }

  /// The row and the words a caret at [offset] stands in; null for none.
  (TypedRow, TypedWords)? placeOf(int offset) {
    final line = lineOf(offset);
    for (var at = rows.endingFrom(line); at < rows.length; at++) {
      final row = rows[at];
      if (row.first > line) return null;
      for (final field in row.fields) {
        if (field.holds(offset)) return (row, field);
      }
    }
    return null;
  }
}

/// The line a section starts on, and whether it's an item that may go on the list
/// of the one before it.
typedef _First = ({int line, bool inList});

/// How much of [was] and [now] is the same, at their start and then at their end.
({int start, int end}) changedIn(String was, String now) {
  if (identical(was, now)) return (start: was.length, end: 0);
  final least = math.min(was.length, now.length);
  var start = 0;
  while (start < least && was.codeUnitAt(start) == now.codeUnitAt(start)) {
    start++;
  }
  var end = 0;
  while (end < least - start &&
      was.codeUnitAt(was.length - 1 - end) ==
          now.codeUnitAt(now.length - 1 - end)) {
    end++;
  }
  return (start: start, end: end);
}

/// A section of a file, a heading's or an item's, read once: its lines and its
/// letters count from its own start.
final class _Section extends TextLines {
  _Section(
    super.text,
    this._blocks, {
    this._joins = false,
    this._joined = false,
    _Section? before,
  }) {
    rows = _likeThose(_read(), before?.rows ?? const []);
  }

  /// [was], its tables and code blocks settled, but for [but].
  _Section._settledFrom(_Section was, Object? but)
    : _blocks = was._blocks,
      _joins = was._joins,
      _joined = was._joined,
      super(was.text) {
    rows = _likeThose(_read(), was.rows, settles: true, but: but);
  }

  _Section _settled(Object? but) =>
      _isHeld(but) ? _Section._settledFrom(this, but) : this;

  /// Whether a table or a code block of it stands as it was, but for [but].
  bool _isHeld(Object? but) => _holds.any((card) => !identical(card, but));
  late final _holds = {
    for (final row in rows)
      if (row.stands) row.card,
  };

  /// Its Mermaid blocks, each by what its rows are pieces of.
  late final _diagrams = {
    for (final row in rows)
      if (row.isDiagram) row.card!,
  };

  /// [rows], those of the [closed] as they stand while you don't write in them: the same
  /// ones for as long as they stand so.
  List<TypedRow> _closedAs(Map<Object, bool> closed) {
    if (_diagrams.isEmpty) return rows;
    final stand = [for (final code in _diagrams) closed[code]];
    if (listEquals(stand, _stand)) return _stood;
    _stand = stand;
    return _stood = [
      for (final row in rows)
        switch (closed[row.card]) {
          final isDrawn? => row._closed(isDrawn: isDrawn),
          null => row,
        },
    ];
  }

  List<bool?>? _stand;
  var _stood = const <TypedRow>[];

  final List<PageBlock> _blocks;

  /// Whether its first item goes on the list of the section before it, and its
  /// last in the one after.
  final bool _joins;
  final bool _joined;
  late final List<TypedRow> rows;

  /// Those of its blocks that are shut to typing.
  final _shut = Set<PageBlock>.identity();

  List<TypedRow> _read() {
    final drawn = [for (final block in _blocks) ..._typed(block)];
    final cards = Map<Object, int>.identity();
    final parts = joinedParts(
      [
        for (final (block, _) in drawn)
          PagePart(
            stands: PageStands.same,
            now: block,
            nowLines: block.reach,
            card: switch (block.block) {
              MarkdownCodeLine(:final code) => cards[code] ??= cards.length,
              MarkdownRow(:final table) => cards[table] ??= cards.length,
              _ => null,
            },
          ),
      ],
      joins: _joins,
      joined: _joined,
    );
    final held = <int, List<PagePart>>{};
    for (final part in parts) {
      if (part.card case final card?) (held[card] ??= []).add(part);
    }
    return [
      for (final (at, part) in parts.indexed)
        TypedRow._(
          part,
          held[part.card] ?? [part],
          drawn[at].$2,
          isShut: _shut.contains(drawn[at].$1),
        ),
    ];
  }

  /// [rows], each that's drawn as one of [olds] told so, at the head of both and
  /// at their foot: it stands as tall, wherever its lines went
  /// ([PagePart.like]). A table keeps the columns it had and a code block its
  /// ground, whatever changed in them; those that [settles] lets go of have their
  /// own again, all but [but].
  static List<TypedRow> _likeThose(
    List<TypedRow> rows,
    List<TypedRow> olds, {
    bool settles = false,
    Object? but,
  }) {
    final least = math.min(rows.length, olds.length);
    var head = 0;
    while (head < least && rows[head].part.drawnAs(olds[head].part)) {
      head++;
    }
    var foot = 0;
    while (foot < least - head &&
        rows[rows.length - 1 - foot].part.drawnAs(
          olds[olds.length - 1 - foot].part,
        )) {
      foot++;
    }
    bool isAlike(int at) => at < head || at >= rows.length - foot;
    TypedRow? oldOf(int at) => at >= rows.length - foot
        ? olds[at - rows.length + olds.length]
        : at < head || rows.length == olds.length
        ? olds[at]
        // The first of those that changed, as a line that Enter broke in two.
        : at == head && at < olds.length - foot
        ? olds[at]
        : null;
    bool isLeft(TypedRow old) =>
        settles && old.stands && !identical(old.card, but);
    // What each code block and table was, where a table's columns stand as they
    // did.
    final was = <int, TypedRow?>{};
    final changed = <int>{};
    for (final (at, row) in rows.indexed) {
      final card = row.part.card;
      if (card == null) continue;
      if (!isAlike(at)) changed.add(card);
      final old = was[card] ?? oldOf(at);
      if (old == null || old.kind != row.kind || was.containsKey(card)) {
        continue;
      }
      if (old.cardParts.length != row.cardParts.length) changed.add(card);
      final stays = switch (row.kind) {
        TypedKind.code => true,
        _ =>
          row.part.block.words.length == old.part.block.words.length &&
              !isLeft(old),
      };
      was[card] = stays ? old : null;
    }
    bool stays(TypedRow row) => switch (row.part.card) {
      final card? => was[card] != null,
      null => true,
    };
    final parts = [
      for (final (at, row) in rows.indexed)
        isAlike(at) && stays(row) ? row.part.like(oldOf(at)!.part) : row.part,
    ];
    final cards = <int, List<PagePart>>{};
    for (final part in parts) {
      if (part.card case final card?) (cards[card] ??= []).add(part);
    }
    final held = {
      for (final MapEntry(key: card, value: old) in was.entries)
        if (old != null && old.kind == TypedKind.code && !isLeft(old))
          if (old.stands || changed.contains(card))
            card: _heldFrom(old, cards[card]!),
    };
    // A block that a fence broke in two goes on with its colours in the first.
    final colours = <int, TypedColours>{};
    for (final MapEntry(key: card, value: lines) in cards.entries) {
      if (lines.first.block.block is! MarkdownCodeLine) continue;
      final its = was[card]?.colours;
      colours[card] = its == null || colours.containsValue(its)
          ? TypedColours()
          : its;
    }
    return [
      for (final (at, row) in rows.indexed)
        switch (was[row.part.card]) {
          final old? when row.kind == TypedKind.cells => TypedRow._(
            parts[at],
            old.cardParts,
            row.fields,
            stands: old.stands || changed.contains(row.part.card),
          ),
          _ => TypedRow._(
            parts[at],
            cards[parts[at].card] ?? [parts[at]],
            row.fields,
            isShut: row.isShut,
            stands: held.containsKey(row.part.card),
            held: held[row.part.card],
            colours: colours[row.part.card],
          ),
        },
    ];
  }

  /// What the ground of the code block of [old] holds by, now that it's [lines].
  static CodeHeld _heldFrom(TypedRow old, List<PagePart> lines) {
    final (:was, :most) = old.held ?? _heldAt(_longestOf(old.cardParts));
    return (was: was, most: math.max(most, _longestOf(lines)));
  }

  static CodeHeld _heldAt(int longest) => (was: longest, most: longest);

  static int _longestOf(List<PagePart> lines) => lines.fold(
    0,
    (most, line) => math.max(most, line.block.words.first.text.length),
  );

  /// What [block] is as you type in it, and the words of it you type in.
  Iterable<(PageBlock, List<TypedWords>)> _typed(PageBlock block) sync* {
    PageBlock withWords(List<TypedWords> fields) => PageBlock(
      block.block,
      block.lines,
      block.reach,
      begins: block.begins,
      words: [for (final field in fields) field.words],
    );
    // As the file writes it, whole.
    (PageBlock, List<TypedWords>) shut() {
      final start = starts[block.lines.first - 1];
      final field = switch (block.block) {
        MarkdownCodeLine(:final text) => TypedWords._(
          _Letters(
            block.words.single,
            List.filled(text.length, start),
            List.filled(text.length, endOf(block.lines.last)),
          ),
          start,
          0,
        ),
        _ => TypedWords.whole(
          text.substring(start, endOf(block.lines.last)),
          start,
        ),
      };
      final its = PageBlock(
        switch (block.block) {
          final MarkdownCodeLine line => line,
          final other => MarkdownWritten(
            block.lines,
            other.within,
            MarkdownUndrawn.unread,
          ),
        },
        block.lines,
        block.reach,
        begins: block.begins,
        words: [field.words],
      );
      _shut.add(its);
      return (its, [field]);
    }

    switch (block.block) {
      case MarkdownParagraph(picture: _?):
        yield (block, const []);
      case MarkdownHeading(places: _?) || MarkdownParagraph(places: _?):
        final fields = [_field(block.words.single, block.words.single.places!)];
        yield (withWords(fields), fields);
      case MarkdownRow(:final places) when places.any((its) => its != null):
        final fields = [
          for (final (cell, words) in block.words.indexed)
            switch (words.places) {
              final places? => _field(words, places, isCell: true),
              null => TypedWords.leftOut(endOf(block.lines.first), cell: cell),
            },
        ];
        yield (withWords(fields), fields);
      case MarkdownCodeLine(places: final places?):
        yield (block, [_field(block.words.single, places, isCode: true)]);
      case MarkdownCodeLine(:final code, :final lines) when code.lines == lines:
        // One with no line of its own, between its fences.
        yield (block, const []);
      case MarkdownBreak():
        yield (block, [TypedWords.written('', starts[block.lines.first - 1])]);
      case MarkdownWritten():
        final line = block.lines.first;
        final field = TypedWords.written(lineAt(line), starts[line - 1]);
        yield (withWords([field]), [field]);
      case MarkdownHeading() ||
          MarkdownParagraph() ||
          MarkdownRow() ||
          MarkdownCodeLine():
        yield shut();
    }
  }

  /// [words] with their letters' [places], and the room typed after them on
  /// their last line, or in their cell: Markdown drops it, and a caret goes on
  /// through it. A line of code has it as its own.
  TypedWords _field(
    PageWords words,
    MarkdownPlaces places, {
    bool isCell = false,
    bool isCode = false,
  }) {
    final start = places.start;
    if (isCode) {
      return TypedWords._(_Letters.placed(words, places), start, 0);
    }
    final count = words.text.length;
    final done = count == 0 ? start : places.rangeOf(count - 1, count).to;
    var whole = endOf(lineOf(done));
    if (isCell) {
      for (var at = done; at < whole; at++) {
        if (text[at] == r'\') {
          at++;
        } else if (text[at] == '|') {
          whole = at;
        }
      }
    }
    var end = whole;
    while (end > done && ' \t'.contains(text[end - 1])) {
      end--;
    }
    var room = 0;
    if (count > 0 && PageText._closes.hasMatch(text.substring(done, end))) {
      // A cell keeps a space of its own before its bar.
      room = (isCell && whole > end ? whole - 1 : whole) - end;
    }
    // An empty cell's room is a space each side of what's typed.
    final isRoom =
        isCell &&
        count == 0 &&
        start >= 2 &&
        text[start - 1] == ' ' &&
        text[start - 2] == ' ';
    return TypedWords._(
      _Letters.placed(
        room == 0
            ? words
            : PageWords([
                ...words.runs,
                LineRun(' ' * room),
              ], places: words.places),
        places,
        room: room,
        end: end,
      ),
      isRoom ? start - 1 : start,
      0,
    );
  }
}
