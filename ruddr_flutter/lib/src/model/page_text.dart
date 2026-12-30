import 'dart:math' as math;

import 'package:flutter/foundation.dart' show immutable;
import 'package:flutter/services.dart' show CharacterBoundary;
import 'package:markdown/markdown.dart' as md;
import 'package:ruddr_client/markdown_file.dart';
import 'package:ruddr_client/message_words.dart' show LineMarks, LineRun;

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
  _Letters(this.words, this.from, this.to);

  final PageWords words;
  final List<int> from;
  final List<int> to;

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

/// A row of the page you type in: a block's, or a blank line's that you made.
final class TypedRow {
  const TypedRow._(
    this.part,
    this.cardParts,
    this.fields, {
    this.lineBy = 0,
    this.isMade = false,
    this.isShut = false,
  });

  /// It as the page draws it, its lines counted from its section's first
  /// ([first] has the file's); and all the parts of the code block or the table
  /// it's one of.
  final PagePart part;
  final List<PagePart> cardParts;

  /// What of it you type in: a table's row's cells, one for any other; none for
  /// a picture.
  final List<TypedWords> fields;

  /// How many of the file's lines stand before its section, whose own lines what
  /// it stands in counts.
  final int lineBy;

  /// Whether it's a blank line that you made, which the page has no block for;
  /// and whether it's shut to typing ([TypedKind.shut]).
  final bool isMade;
  final bool isShut;

  TypedRow _movedBy(int lines, int letters) => lines == 0 && letters == 0
      ? this
      : TypedRow._(
          part,
          cardParts,
          [for (final field in fields) field._movedBy(letters)],
          lineBy: lineBy + lines,
          isMade: isMade,
          isShut: isShut,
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

/// A text's lines, by where each starts.
base class TextLines {
  TextLines(this.text) {
    var from = 0;
    for (var at = text.indexOf('\n'); at >= 0; at = text.indexOf('\n', from)) {
      starts.add(from);
      from = at + 1;
    }
    starts.add(from);
  }

  final String text;

  /// Where each line starts.
  final List<int> starts = [];

  /// The end of line [line], from 1, before its line break.
  int endOf(int line) => line < starts.length ? starts[line] - 1 : text.length;

  String lineAt(int line) => text.substring(starts[line - 1], endOf(line));

  /// The line [offset] stands on, from 1.
  int lineOf(int offset) {
    var low = 0;
    var high = starts.length - 1;
    while (low < high) {
      final middle = (low + high + 1) >> 1;
      if (starts[middle] <= offset) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low + 1;
  }
}

/// A Markdown file's text as you type in it, its lines ending in `\n` alone: read
/// by its sections, each from a heading to the next, so that a letter has its own
/// section alone read again. [before] is the text as it was, whose sections still
/// in it are the same ones.
final class PageText extends TextLines {
  PageText(super.text, {this.mdx = false, PageText? before}) {
    // Each stands in one place alone, though two read the same, so that what's
    // in one is never taken for the other's.
    final kept = <String, List<_Section>>{};
    for (final section in before?._sections ?? const <_Section>[]) {
      (kept[section.text] ??= []).add(section);
    }
    final firsts = _firsts();
    final owns = <String>[];
    for (final (at, first) in firsts.indexed) {
      final from = starts[first - 1];
      final end = at + 1 < firsts.length
          ? starts[firsts[at + 1] - 1]
          : text.length;
      owns.add(text.substring(from, end));
      _places.add((line: first - 1, at: from));
    }
    final same = [
      for (final own in owns)
        switch (kept[own]) {
          final those? when those.isNotEmpty => those.removeAt(0),
          _ => null,
        },
    ];
    // Those that changed, each after the one whose place it takes.
    final gone = [
      for (final section in before?._sections ?? const <_Section>[])
        if (kept[section.text]!.contains(section)) section,
    ].iterator;
    for (final (at, own) in owns.indexed) {
      _sections.add(
        same[at] ??
            _Section(
              own,
              mdx: mdx,
              before: gone.moveNext() ? gone.current : null,
            ),
      );
    }
  }

  /// Whether it's an `.mdx`'s.
  final bool mdx;

  final _sections = <_Section>[];
  final _places = <({int line, int at})>[];

  /// A line that ties a section to another, as where a link leads, in a quote or
  /// an item too, its name on one line or ending there, or what may hold a blank
  /// line and a `#` after it: such a file is read whole.
  static final _ties = RegExp(
    r'^(?:[ \t>]|[-*+][ \t]|\d{1,9}[.)][ \t])*\[[^\]\n]+\]:|'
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

  /// The line each section starts on.
  List<int> _firsts() {
    if (mdx || _start.hasMatch(text) || _ties.hasMatch(text)) return const [1];
    final firsts = [1];
    String? open;
    var room = 0;
    var isBlankOver = false;
    for (var line = 1; line <= starts.length; line++) {
      final whole = lineAt(line);
      final fence = _fence.firstMatch(whole);
      if (open != null) {
        // An item's code ends with its item, at a line further left, where the
        // page's own goes on: only the whole file says which it is.
        if (whole.trim().isNotEmpty && _roomOf(whole) < room) return const [1];
        if (fence != null &&
            fence[1]![0] == open[0] &&
            fence[1]!.length >= open.length &&
            fence[2]!.trim().isEmpty) {
          open = null;
        }
      } else if (fence != null &&
          !(fence[1]![0] == '`' && fence[2]!.contains('`'))) {
        open = fence[1];
        room = _roomOf(whole);
      } else if (line > 1 && isBlankOver && _heading.hasMatch(whole)) {
        firsts.add(line);
      }
      isBlankOver = whole.trim().isEmpty;
    }
    return firsts;
  }

  /// Its rows, down the page.
  late final List<TypedRow> rows = [
    for (final (at, section) in _sections.indexed)
      for (final row in section.rows)
        row._movedBy(_places[at].line, _places[at].at),
  ];

  /// [rows], and one for each blank line of [made], those that you made: the
  /// file's own part two blocks, however many there are, and take no room.
  List<TypedRow> rowsWith(Set<int> made) {
    final lines = [
      for (final line in made)
        if (line >= 1 && line <= starts.length && isBlank(line)) line,
    ]..sort();
    if (lines.isEmpty) {
      // The page always has a row to type in: with none, as in a file of a
      // picture alone, one at its foot.
      return rows.any((row) => row.fields.isNotEmpty)
          ? rows
          : [...rows, _made(starts.length, null)];
    }
    final all = <TypedRow>[];
    var next = 0;
    void upTo(int line) {
      for (; next < lines.length && lines[next] < line; next++) {
        if (all.lastOrNull case final over? when lines[next] <= over.last) {
          continue;
        }
        all.add(_made(lines[next], all.lastOrNull));
      }
    }

    for (final row in rows) {
      upTo(row.first);
      all.add(row);
    }
    upTo(starts.length + 1);
    return all;
  }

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

  /// The row and the words a caret at [offset] stands in, of [among]; null for
  /// none.
  (TypedRow, TypedWords)? placeOf(int offset, {List<TypedRow>? among}) {
    final line = lineOf(offset);
    for (final row in among ?? rows) {
      if (line < row.first || line > row.last) continue;
      for (final field in row.fields) {
        if (field.holds(offset)) return (row, field);
      }
    }
    return null;
  }
}

/// A section of a file, read once: its lines and its letters count from its own
/// start.
final class _Section extends TextLines {
  _Section(super.text, {required bool mdx, _Section? before})
    : _blocks = pageBlocksOf(text, mdx: mdx) {
    rows = _likeThose(_read(), before?.rows ?? const []);
  }

  final List<PageBlock> _blocks;
  late final List<TypedRow> rows;

  /// Those of its blocks that are shut to typing.
  final _shut = Set<PageBlock>.identity();

  List<TypedRow> _read() {
    final drawn = [for (final block in _blocks) ..._typed(block)];
    final cards = Map<Object, int>.identity();
    final parts = joinedParts([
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
    ]);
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
  /// ([PagePart.like]).
  static List<TypedRow> _likeThose(List<TypedRow> rows, List<TypedRow> olds) {
    final like = List<PagePart?>.filled(rows.length, null);
    final least = math.min(rows.length, olds.length);
    var head = 0;
    while (head < least && rows[head].part.drawnAs(olds[head].part)) {
      like[head] = olds[head].part;
      head++;
    }
    for (var foot = 1; foot <= least - head; foot++) {
      final old = olds[olds.length - foot].part;
      if (!rows[rows.length - foot].part.drawnAs(old)) break;
      like[rows.length - foot] = old;
    }
    if (like.nonNulls.isEmpty) return rows;
    // A code block's ground is as wide as its longest line, and a table's columns
    // as all its cells have them.
    final oldOf = Map<PagePart, TypedRow>.identity();
    for (final old in olds) {
      oldOf[old.part] = old;
    }
    final whole = <int?, bool>{};
    for (final (at, row) in rows.indexed) {
      final card = row.part.card;
      if (card == null || like[at] == null && row.kind == TypedKind.code) {
        continue;
      }
      final old = oldOf[like[at]]?.cardParts;
      whole[card] = row.kind == TypedKind.code
          ? whole[card] ?? _longestOf(row.cardParts) == _longestOf(old!)
          : (whole[card] ?? true) && old?.length == row.cardParts.length;
    }
    final parts = [
      for (final (at, row) in rows.indexed)
        switch (like[at]) {
          final its? when whole[row.part.card] ?? true => row.part.like(its),
          _ => row.part,
        },
    ];
    final cards = <int, List<PagePart>>{};
    for (final part in parts) {
      if (part.card case final card?) (cards[card] ??= []).add(part);
    }
    return [
      for (final (at, row) in rows.indexed)
        TypedRow._(
          parts[at],
          cards[parts[at].card] ?? [parts[at]],
          row.fields,
          isShut: row.isShut,
        ),
    ];
  }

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
    final from = <int>[];
    final to = <int>[];
    for (var at = 0; at < words.text.length; at++) {
      final its = places.rangeOf(at, at + 1);
      from.add(its.from);
      to.add(its.to);
    }
    final start = places.start;
    if (isCode) return TypedWords._(_Letters(words, from, to), start, 0);
    final done = to.lastOrNull ?? start;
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
    if (from.isNotEmpty &&
        PageText._closes.hasMatch(text.substring(done, end))) {
      // A cell keeps a space of its own before its bar.
      room = (isCell && whole > end ? whole - 1 : whole) - end;
      for (var at = end; at < end + room; at++) {
        from.add(at);
        to.add(at + 1);
      }
    }
    // An empty cell's room is a space each side of what's typed.
    final isRoom =
        isCell &&
        from.isEmpty &&
        start >= 2 &&
        text[start - 1] == ' ' &&
        text[start - 2] == ' ';
    return TypedWords._(
      _Letters(
        room == 0
            ? words
            : PageWords([
                ...words.runs,
                LineRun(' ' * room),
              ], places: words.places),
        from,
        to,
      ),
      isRoom ? start - 1 : start,
      0,
    );
  }
}
